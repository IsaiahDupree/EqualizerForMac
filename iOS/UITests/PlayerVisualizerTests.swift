import XCTest

/// Both iPhone targets run this against the bundled 440 Hz + 997 Hz PCM file.
@MainActor
final class PlayerVisualizerTests: XCTestCase {
    private let app = XCUIApplication()

    private var style: XCUIElement { app.staticTexts["visualizerStyle"] }
    private var reading: XCUIElement { app.staticTexts["visualizerReading"] }
    private var transport: XCUIElement { app.buttons["playAudio"] }
    private var plot: XCUIElement { app.descendants(matching: .any)["eqResponse"].firstMatch }
    private var show: XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Show visualizer'")).firstMatch
    }

    private var meter: XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Mono output'")).firstMatch
    }

    private func openMenu(captureParent: Bool = false) {
        app.buttons["playerMore"].tap()
        if captureParent { capture("more") }
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Visualizers'")).firstMatch.tap()
        XCTAssertTrue(show.waitForExistence(timeout: 5))
    }

    private func capture(_ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Visualizer \(name)"
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func expect(_ control: XCUIElement, _ match: String) {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label MATCHES %@", match),
                                                     object: control)
        XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 9), .completed,
                       "Expected \(match) in \(control)")
    }

    private func expectPlaying(_ name: String) {
        XCTAssertTrue(style.waitForExistence(timeout: 5))
        XCTAssertEqual(style.label, name)
        XCTAssertEqual(transport.label, "Pause")
        XCTAssertTrue(app.buttons["quick-Vocal"].isSelected)
        XCTAssertTrue(plot.isHittable)
        XCTAssertFalse(app.tabBars.firstMatch.exists)
    }

    func testSwitchVisualizersWhilePlayingAndRestoreLastSelection() {
        continueAfterFailure = false
        app.launchArguments = ["--sonance-ui-test-playback-fixture"]
        app.launch()
        XCTAssertTrue(transport.waitForExistence(timeout: 10))
        if style.exists {
            openMenu()
            show.tap()
            XCTAssertTrue(style.waitForNonExistence(timeout: 4))
        }
        app.buttons["quick-Vocal"].tap()
        transport.tap()
        expect(app.switches["enableEQ"].firstMatch, "EQ on.*")
        openMenu(captureParent: true)
        capture("menu")
        app.buttons["Spectrum"].firstMatch.tap()
        // 2,048 sample FFT. The nearest bin is 445 Hz at 48 kHz or 431 Hz at 44.1 kHz.
        expect(reading, "(445|431) Hz peak")
        expectPlaying("Spectrum")
        capture("spectrum")

        openMenu()
        app.buttons["Waveform"].firstMatch.tap()
        expect(reading, "[-−]?[0-9]+[.,][0-9]+ dBFS")
        expectPlaying("Waveform")
        capture("waveform")

        openMenu()
        app.buttons["Output levels"].firstMatch.tap()
        expect(reading, "Peak dBFS")
        XCTAssertTrue(meter.waitForExistence(timeout: 4))
        XCTAssertTrue((meter.value as? String)?.contains("dBFS peak") == true)
        expectPlaying("Output levels")
        capture("levels")

        openMenu()
        capture("enabled")
        show.tap()
        XCTAssertTrue(style.waitForNonExistence(timeout: 4))
        XCTAssertFalse(meter.exists)
        XCTAssertEqual(transport.label, "Pause")
        XCTAssertTrue(app.buttons["quick-Vocal"].isSelected)
        XCTAssertTrue(plot.isHittable)
        expect(app.switches["enableEQ"].firstMatch, "EQ on.*")
        capture("off")
        openMenu()
        show.tap()
        expect(reading, "Peak dBFS")
        expectPlaying("Output levels")
        transport.tap()
        expect(reading, "Paused")
        capture("paused")
        transport.tap()
        expect(reading, "Peak dBFS")
        expectPlaying("Output levels")
    }

    func testInlineOutputTracksCurveEditAndBypass() throws {
        continueAfterFailure = false
        app.launchArguments = ["--sonance-ui-test-playback-fixture"]
        app.launch()
        XCTAssertTrue(transport.waitForExistence(timeout: 10))
        app.buttons["quick-Flat"].tap()
        transport.tap()
        let status = app.switches["enableEQ"].firstMatch
        expect(status, "EQ on.*")
        openMenu()
        app.buttons["Output levels"].firstMatch.tap()
        expect(reading, "Peak dBFS")

        func peak() -> Double? {
            guard let value = meter.value as? String, value.hasSuffix("dBFS peak"),
                  let number = value.split(separator: " ").first else { return nil }
            return Double(number.replacingOccurrences(of: "−", with: "-").replacingOccurrences(of: ",", with: "."))
        }
        let before = try XCTUnwrap(peak())
        let point = plot.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(
            dx: 36 + (plot.frame.width - 58) * log10(500 / 20.0) / 3,
            dy: 16 + (plot.frame.height - 42) / 2
        ))
        point.press(forDuration: 0.08, thenDragTo: point.withOffset(CGVector(dx: 0, dy: -45)))
        expect(app.staticTexts["curveTitle"], "Flat · Edited")
        let edited = try XCTUnwrap(peak())
        XCTAssertGreaterThan(edited - before, 4)
        capture("edited")
        status.tap()
        expect(status, "EQ off.*")
        expect(reading, "Peak dBFS")
        let bypassed = try XCTUnwrap(peak())
        XCTAssertEqual(bypassed, before, accuracy: 0.6)
        XCTAssertEqual(transport.label, "Pause")
        capture("bypass")
        print("Inline peaks in dBFS. Flat \(before), edited \(edited), bypassed \(bypassed)")
        openMenu()
        show.tap()
        XCTAssertTrue(style.waitForNonExistence(timeout: 4))
        expect(status, "EQ off.*")
        XCTAssertEqual(app.staticTexts["curveTitle"].label, "Flat · Edited")
    }

    func testSelectionSurvivesRelaunchWithoutAudioAndOffStaysOff() {
        continueAfterFailure = false
        app.launch()
        XCTAssertTrue(app.buttons["openAudio"].waitForExistence(timeout: 10))
        openMenu()
        app.buttons["Waveform"].firstMatch.tap()
        expect(reading, "Open audio")
        XCTAssertFalse(transport.exists)
        app.terminate()
        app.launch()
        XCTAssertTrue(style.waitForExistence(timeout: 10))
        XCTAssertEqual(style.label, "Waveform")
        XCTAssertEqual(reading.label, "Open audio")
        XCTAssertTrue(app.buttons["openAudio"].isHittable)
        capture("idle")
        openMenu()
        show.tap()
        XCTAssertTrue(style.waitForNonExistence(timeout: 4))
        app.terminate()
        app.launch()
        XCTAssertTrue(plot.waitForExistence(timeout: 10))
        XCTAssertFalse(style.exists)
        XCTAssertFalse(reading.exists)
    }
}
