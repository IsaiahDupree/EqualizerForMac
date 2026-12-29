import XCTest
import StoreKitTest

extension XCTestCase {
    /// Processing tests need a verified local transaction on simulators that
    /// have already completed the seven-day trial. Never change the trial clock.
    @MainActor
    func startLocalProSession() async throws {
        let configuration = try XCTUnwrap(Bundle(for: type(of: self)).url(forResource: "SonanceStoreKit", withExtension: "storekit"))
        let store = try SKTestSession(contentsOf: configuration)
        store.disableDialogs = true
        store.clearTransactions()
        addTeardownBlock {
            store.clearTransactions()
            store.resetToDefaultState()
        }
        _ = try await store.buyProduct(identifier: "com.isaiahdupree.SonanceEQ.Mobile.pro")
    }
}

/// Both iPhone targets run this against the bundled 440 Hz + 997 Hz PCM file.
@MainActor
final class PlayerVisualizerTests: XCTestCase {
    private let app = XCUIApplication()
    private var transport: XCUIElement { app.buttons["playAudio"] }
    private var plot: XCUIElement { app.descendants(matching: .any)["eqResponse"].firstMatch }
    private var meter: XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Mono output'")).firstMatch
    }

    private func setPlayerVisible(_ visible: Bool) {
        if app.buttons["openAudio"].isHittable != visible {
            app.buttons["playerMore"].tap()
            app.buttons["toggleAudioPlayer"].tap()
        }
    }

    private func expect(_ control: XCUIElement, _ match: String) {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label MATCHES %@", match), object: control)
        XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 9), .completed, "Expected \(match) in \(control)")
    }

    private func openLiveLevels() {
        app.buttons["playerMore"].tap()
        app.buttons["liveLevels"].tap()
        XCTAssertTrue(app.buttons["backToEQ"].waitForExistence(timeout: 5))
    }

    private func peak() -> Double? {
        guard let value = meter.value as? String, value.hasSuffix("dBFS peak"),
              let number = value.split(separator: " ").first else { return nil }
        return Double(number.replacingOccurrences(of: "−", with: "-").replacingOccurrences(of: ",", with: "."))
    }

    func testAudioControlsStayAboveEditorAndNoInlineVisualizerReturns() {
        continueAfterFailure = false
        app.launch()
        let open = app.buttons["openAudio"]
        XCTAssertTrue(app.buttons["playerMore"].waitForExistence(timeout: 10))
        setPlayerVisible(false)
        XCTAssertFalse(open.isHittable)
        setPlayerVisible(true)
        XCTAssertTrue(open.waitForExistence(timeout: 10))
        XCTAssertFalse(transport.exists)
        XCTAssertFalse(app.staticTexts["visualizerStyle"].exists)
        XCTAssertLessThan(open.frame.maxY, app.scrollViews.firstMatch.frame.minY + 2)
        app.scrollViews.firstMatch.swipeUp()
        XCTAssertTrue(open.isHittable)
        XCTAssertLessThan(open.frame.maxY, app.scrollViews.firstMatch.frame.minY + 2)
        app.terminate()
        app.launch()
        XCTAssertTrue(open.waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["visualizerStyle"].exists)
        XCTAssertTrue(open.isHittable)
        setPlayerVisible(false)
        XCTAssertFalse(open.isHittable)
    }

    func testLiveOutputTracksCurveEditAndBypass() async throws {
        continueAfterFailure = false
        try await startLocalProSession()
        app.launchArguments = ["--sonance-ui-test-playback-fixture"]
        app.launch()
        XCTAssertTrue(app.buttons["playerMore"].waitForExistence(timeout: 10))
        setPlayerVisible(true)
        XCTAssertTrue(transport.waitForExistence(timeout: 10))
        app.buttons["quick-Flat"].tap()
        transport.tap()
        let status = app.switches["enableEQ"].firstMatch
        expect(status, "EQ on.*")
        openLiveLevels()
        expect(app.staticTexts["spectrumPeak"], "(445|431) Hz peak")
        XCTAssertTrue(meter.waitForExistence(timeout: 5))
        let meterReady = NSPredicate { _, _ in self.peak() != nil }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: meterReady, object: nil)], timeout: 8), .completed)
        let before = try XCTUnwrap(peak())
        app.buttons["backToEQ"].tap()
        let point = plot.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(
            dx: 36 + (plot.frame.width - 58) * log10(500 / 20.0) / 3,
            dy: 16 + (plot.frame.height - 42) / 2
        ))
        point.press(forDuration: 0.08, thenDragTo: point.withOffset(CGVector(dx: 0, dy: -45)))
        expect(app.staticTexts["curveTitle"], "Flat · Edited")
        openLiveLevels()
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: meterReady, object: nil)], timeout: 8), .completed)
        let edited = try XCTUnwrap(peak())
        XCTAssertGreaterThan(edited - before, 4)
        app.buttons["backToEQ"].tap()
        status.tap()
        expect(status, "EQ off.*")
        openLiveLevels()
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: meterReady, object: nil)], timeout: 8), .completed)
        XCTAssertEqual(try XCTUnwrap(peak()), before, accuracy: 0.6)
        XCTAssertEqual(transport.label, "Pause")
        transport.tap()
        let cleared = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "Waiting for audio"), object: meter)
        XCTAssertEqual(XCTWaiter.wait(for: [cleared], timeout: 8), .completed)
    }

    func testPopOutVisualizerKeepsPlaybackAndEQState() async throws {
        continueAfterFailure = false
        try await startLocalProSession()
        app.launchArguments = ["--sonance-ui-test-playback-fixture"]
        app.launch()
        XCTAssertTrue(app.buttons["playerMore"].waitForExistence(timeout: 10))
        setPlayerVisible(true)
        XCTAssertTrue(transport.waitForExistence(timeout: 10))
        app.buttons["quick-Vocal"].tap()
        transport.tap()
        expect(app.switches["enableEQ"].firstMatch, "EQ on.*")
        setPlayerVisible(false)
        app.buttons["playerMore"].tap()
        let popOut = app.buttons["popOutVisualizer"]
        guard popOut.waitForExistence(timeout: 5) else {
            throw XCTSkip("Picture in Picture is unavailable on this device")
        }
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: popOut)
        guard XCTWaiter.wait(for: [ready], timeout: 8) == .completed else {
            throw XCTSkip("iOS did not make Picture in Picture available")
        }
        popOut.tap()
        app.buttons["playerMore"].tap()
        expect(popOut, "Close pop-out visualizer")
        popOut.tap()
        setPlayerVisible(true)
        XCTAssertEqual(transport.label, "Pause")
        XCTAssertTrue(app.buttons["quick-Vocal"].isSelected)
        XCTAssertFalse(app.staticTexts["visualizerStyle"].exists)
    }
}
