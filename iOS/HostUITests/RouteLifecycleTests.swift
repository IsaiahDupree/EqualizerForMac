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
        sender.sonanceRoutePercent = muted ? 101 : Int32((volume * 100).rounded(.up))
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
        // XCTest can stop a test at the first failed assertion. Always
        // release its sender before launching the next receiver.
        addTeardownBlock { signal.stop() }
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

    private func expectLevel(_ target: Double, file: StaticString = #filePath, line: UInt = #line) {
        let left = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Left output'")).firstMatch
        let check = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            guard left.exists, let value = left.value as? String,
                  let level = Double(value.prefix(while: { $0 != " " }).replacingOccurrences(of: "−", with: "-")) else { return false }
            return abs(level - target) < 1
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [check], timeout: 7), .completed,
                       "Expected \(target) dBFS. Got \(String(describing: left.value))", file: file, line: line)
    }

    func testVolumeDownZeroMuteAndRestoreWhileReceiving() {
        let signal = launch()
        defer { signal.stop() }
        app.buttons["playerMore"].tap()
        app.buttons["liveLevels"].tap()
        let peak = app.staticTexts["spectrumPeak"]
        wait(peak, "7[2-8][0-9] Hz peak")
        expectLevel(-50.5)
        signal.play(volume: 0.25)
        expectLevel(-62.5)
        signal.play(volume: 0)
        expectLevel(-96)
        wait(status, ".*Sonance volume is zero.*")
        XCTAssertTrue(peak.waitForNonExistence(timeout: 3))
        XCTAssertTrue(status.label.contains("Receiving audio"))
        capture("Silent frames with live connection")
        signal.play(volume: 0.25)
        expectLevel(-62.5)
        signal.play(volume: 0.25, muted: true)
        expectLevel(-96)
        wait(status, ".*Sonance is muted.*")
        signal.play(volume: 0.25, muted: false)
        expectLevel(-62.5)
        signal.play()
        expectLevel(-50.5)
        wait(peak, "7[2-8][0-9] Hz peak")
    }

    func testQuietRoutePersistsThroughBypassAndReleasesOutputOnDisconnect() {
        let signal = launch()
        defer { signal.stop() }
        signal.play(volume: 0.0625)
        wait(status, ".*Sonance volume is low.*")
        func toggleEQ() {
            status.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        }
        toggleEQ()
        wait(status, ".*EQ off.*Sonance volume is low.*")
        signal.play()
        wait(status, ".*EQ off.*Audio is arriving.*")
        toggleEQ()
        wait(status, ".*Receiving audio.*Audio is arriving.*")
        let picker = app.descendants(matching: .any)["sonanceRoutePicker"].firstMatch.buttons["AirPlay"]
        picker.tap()
        let speaker = app.buttons["speakerOutput"]
        XCTAssertTrue(speaker.waitForExistence(timeout: 6))
        XCTAssertTrue(speaker.isEnabled)
        speaker.tap()
        signal.stop()
        let released = app.descendants(matching: .any)["outputReleased"].firstMatch
        XCTAssertTrue(released.waitForExistence(timeout: 6))
        XCTAssertFalse(speaker.isEnabled)
        // Wait beyond both the engine retry interval and the old override retry.
        Thread.sleep(forTimeInterval: 3.5)
        XCTAssertTrue(released.exists)
        XCTAssertFalse(speaker.isEnabled)
        capture("Output released after deselection")
        connect(signal)
        XCTAssertFalse(speaker.isEnabled)
        signal.play()
        XCTAssertTrue(released.waitForNonExistence(timeout: 6))
        XCTAssertTrue(speaker.isEnabled)
        app.buttons["Done"].tap()
        wait(status, ".*Receiving audio.*")
    }

    func testLiveOutputIncludesPreampAndBypass() async throws {
        try await startLocalProSession()
        let signal = launch()
        defer { signal.stop() }
        let preamp = app.sliders["eqPreamp"]
        if !preamp.isHittable { app.swipeUp() }
        XCTAssertTrue(preamp.isHittable)
        preamp.adjust(toNormalizedSliderPosition: 0.25)
        let value = try XCTUnwrap(preamp.value as? String).replacingOccurrences(of: "−", with: "-")
        let cut = try XCTUnwrap(Double(value.prefix { $0 != " " }))
        XCTAssertLessThan(cut, -8)
        app.swipeDown()
        app.buttons["playerMore"].tap()
        app.buttons["liveLevels"].tap()
        expectLevel(-50.5 + cut)
        capture("Routed post-EQ signal")
        status.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        expectLevel(-50.5)
        app.buttons["backToEQ"].tap()
        app.buttons["quick-Flat"].tap()
    }

    func testConnectBeforePlaybackThenRetry() {
        continueAfterFailure = false
        app.launchArguments = ["-player.controls.visible", "NO"]
        app.launch()
        wait(status, ".*Select Sonance EQ.*", timeout: 22)
        let signal = RouteSignal()
        addTeardownBlock { signal.stop() }
        connect(signal)
        wait(status, ".*Waiting for audio.*Press Play.*")
        XCTAssertFalse(status.label.contains("Receiving audio"))
        signal.stop()
        wait(status, ".*Select Sonance EQ.*")
        connect(signal)
        wait(status, ".*Waiting for audio.*")
        signal.play()
        wait(status, ".*Receiving audio.*")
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
