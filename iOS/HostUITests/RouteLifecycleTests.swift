#if targetEnvironment(simulator)
import XCTest

/// The simulator lacks MediaDevice. Exercise the driver's gain code and
/// actual loopback transport from the test process into the running host.
private final class RouteSignal {
    private let queue = DispatchQueue(label: "Sonance.RouteLifecycle")
    private var timer: DispatchSourceTimer?
    let sender = ETLinkSender.shared

    func play(hz: Double = 750, volume: Float = 1, muted: Bool = false) {
        pause()
        let source = DispatchSource.makeTimerSource(queue: queue)
        let tone: [Float] = (0..<960).flatMap { n -> [Float] in
            let sample = Float(0.003 * sin(2 * .pi * hz * Double(n) / 48000))
            return [sample, sample / 2]
        }
        var scaled = tone
        SonanceApplyRouteGain(&scaled, 960, 2, volume, volume, muted)
        let packet = scaled
        source.setEventHandler { ETLinkSenderPushInterleaved(packet, 960, 2) }
        source.schedule(deadline: .now(), repeating: .milliseconds(20))
        timer = source
        source.resume()
    }

    func pause() {
        timer?.cancel()
        timer = nil
        queue.sync {}
    }

    func stop() {
        pause()
        sender.stop()
    }
}

@MainActor
final class RouteLifecycleTests: XCTestCase {
    private let app = XCUIApplication()
    private var status: XCUIElement { app.descendants(matching: .any)["enableEQ"].firstMatch }
    private var reading: XCUIElement { app.staticTexts["meterReading"] }

    private func wait(_ element: XCUIElement, _ pattern: String, timeout: Double = 7,
                      file: StaticString = #filePath, line: UInt = #line) {
        let match = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label MATCHES %@", pattern), object: element)
        XCTAssertEqual(XCTWaiter.wait(for: [match], timeout: timeout), .completed,
                       "Expected \(pattern), got \(element.label)", file: file, line: line)
    }

    private func connect(_ signal: RouteSignal) {
        signal.sender.start()
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in signal.sender.connected }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 5), .completed)
    }

    private func launch() -> RouteSignal {
        continueAfterFailure = false
        app.launchArguments = ["-player.controls.visible", "NO"]
        app.launch()
        wait(status, ".*Select Sonance EQ.*", timeout: 22)
        app.buttons["quick-Flat"].tap()
        let signal = RouteSignal()
        connect(signal)
        signal.play()
        wait(status, ".*Receiving audio.*")
        return signal
    }

    private func visualize() {
        app.buttons["playerMore"].tap()
        app.buttons["popOutVisualizer"].tap()
        wait(reading, "7[2-8][0-9] Hz peak")
    }

    private func capture(_ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testVolumeDownZeroMuteAndRestoreWhileReceiving() {
        let signal = launch()
        defer { signal.stop() }
        app.buttons["playerMore"].tap()
        app.buttons["liveLevels"].tap()
        let peak = app.staticTexts["spectrumPeak"]
        wait(peak, "7[2-8][0-9] Hz peak")
        let left = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Left output'")).firstMatch
        func expectLevel(_ target: Double, file: StaticString = #filePath, line: UInt = #line) {
            let check = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                guard left.exists, let value = left.value as? String,
                      let level = Double(value.prefix(while: { $0 != " " }).replacingOccurrences(of: "−", with: "-")) else { return false }
                return abs(level - target) < 1
            }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [check], timeout: 7), .completed,
                           "Expected \(target) dBFS. Got \(String(describing: left.value))", file: file, line: line)
        }
        expectLevel(-50.5)
        signal.play(volume: 0.25)
        expectLevel(-62.5)
        signal.play(volume: 0)
        expectLevel(-96)
        XCTAssertTrue(peak.waitForNonExistence(timeout: 3))
        XCTAssertTrue(status.label.contains("Receiving audio"))
        capture("Silent frames with live connection")
        signal.play(volume: 0.25)
        expectLevel(-62.5)
        signal.play(volume: 0.25, muted: true)
        expectLevel(-96)
        signal.play(volume: 0.25, muted: false)
        expectLevel(-62.5)
        signal.play()
        expectLevel(-50.5)
        wait(peak, "7[2-8][0-9] Hz peak")
    }

    func testDeselectAndReselectRequiresFreshAudio() {
        let signal = launch()
        defer { signal.stop() }
        visualize()
        signal.stop()
        wait(status, ".*Audio stopped.*")
        wait(reading, "Waiting for audio")
        connect(signal)
        XCTAssertTrue(status.label.contains("Audio stopped"))
        XCTAssertEqual(reading.label, "Waiting for audio")
        capture("Waiting after deselection")
        signal.play(hz: 1500)
        wait(status, ".*Receiving audio.*")
        wait(reading, "1(4[6-9]|5[0-4])[0-9] Hz peak")
        // A quick second selection can occur between two host polls.
        signal.stop()
        signal.sender.start()
        wait(status, ".*Audio stopped.*")
        signal.play()
        wait(reading, "7[2-8][0-9] Hz peak")
        XCTAssertTrue(status.label.contains("Receiving audio"))
    }

    func testForceCloseReopenAndSelectAgain() {
        let signal = launch()
        defer { signal.stop() }
        visualize()
        signal.pause()
        app.terminate()
        XCTAssertTrue(app.wait(for: .notRunning, timeout: 6))
        // Even a quiet sender must notice a closed receiver without a write.
        let closed = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            signal.sender.sonanceCheckPeer()
            return !signal.sender.connected
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [closed], timeout: 5), .completed)
        signal.stop()
        app.launch()
        wait(status, ".*Select Sonance EQ.*", timeout: 22)
        XCTAssertFalse(reading.exists)
        connect(signal)
        signal.play(hz: 1500)
        wait(status, ".*Receiving audio.*")
        app.buttons["playerMore"].tap()
        app.buttons["popOutVisualizer"].tap()
        wait(reading, "1(4[6-9]|5[0-4])[0-9] Hz peak")
        capture("New signal after relaunch")
    }

    func testOutputControlsKeepReceiverAlive() {
        let signal = launch()
        defer { signal.stop() }
        app.descendants(matching: .any)["sonanceRoutePicker"].firstMatch.buttons["AirPlay"].tap()
        XCTAssertTrue(app.buttons["automaticOutput"].waitForExistence(timeout: 6))
        capture("Sonance EQ output controls")
        for id in ["speakerOutput", "automaticOutput"] {
            app.buttons[id].tap()
            XCTAssertFalse(app.alerts.firstMatch.exists)
            XCTAssertTrue(signal.sender.connected)
            XCTAssertTrue(app.descendants(matching: .any)["currentPlaybackOutput"].firstMatch.exists)
        }
        app.buttons["Done"].tap()
        wait(status, ".*Receiving audio.*")
        visualize()
    }
}
#endif
