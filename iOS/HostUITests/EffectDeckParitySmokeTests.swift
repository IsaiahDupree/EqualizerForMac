import XCTest
import StoreKitTest

/// Interaction checks for the EffectDeck workflows inside the Sonance EQ host.
/// The routing case launches with a disposable seeded chain on the simulator.
final class EffectDeckParitySmokeTests: XCTestCase {
    @MainActor
    private func capture(_ title: String, _ app: XCUIApplication) {
        let image = XCTAttachment(screenshot: app.screenshot())
        image.name = title
        image.lifetime = .keepAlways
        add(image)
    }

    @MainActor
    func testFilterFollowsSelectedDotWithoutDisclosure() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-player.controls.visible", "NO"]
        app.launch()
        XCTAssertTrue(app.buttons["quick-Flat"].waitForExistence(timeout: 20))
        app.buttons["quick-Flat"].tap()
        let plot = app.descendants(matching: .any)["eqResponse"].firstMatch
        func tap(_ hz: Double) {
            plot.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(
                dx: 36 + (plot.frame.width - 58) * log10(hz / 20) / 3,
                dy: 16 + (plot.frame.height - 42) / 2)).tap()
        }
        tap(250)
        let mode = app.buttons["eqFilterMode"]
        XCTAssertTrue(mode.isHittable)
        XCTAssertEqual(mode.value as? String, "Bell")
        mode.tap()
        for key in ["peaking","lowShelf","highShelf","lowPass","highPass","notch","bandPass","allPass"] {
            XCTAssertTrue(app.buttons["filterMode-\(key)"].exists, key)
        }
        capture("Filter modes", app)
        app.buttons["filterMode-highPass"].tap()
        XCTAssertEqual(mode.value as? String, "High Pass")
        XCTAssertFalse(app.sliders["eqGain"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["eqSlope"].firstMatch.exists)
        tap(1000)
        XCTAssertEqual(mode.value as? String, "Bell")
        XCTAssertTrue(app.sliders["eqGain"].exists)
        tap(250)
        XCTAssertEqual(mode.value as? String, "High Pass")
        capture("Selected band", app)
        app.buttons["undoEQ"].tap()
        XCTAssertTrue(app.buttons["redoEQ"].isEnabled)
        app.buttons["quick-Flat"].tap()
    }

    #if targetEnvironment(simulator)
    @MainActor
    func testExportOpensSystemFilePicker() async throws {
        continueAfterFailure = false
        try await startLocalProSession()
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["Presets"].waitForExistence(timeout: 20))
        app.buttons["Presets"].tap()
        XCTAssertTrue(app.buttons["exportPresets"].waitForExistence(timeout: 5))
        app.buttons["exportPresets"].tap()
        app.buttons["Export Current EQ"].tap()
        let systemSave = app.buttons.matching(NSPredicate(format: "label == 'Save' AND identifier != 'saveCurrentPreset'")).firstMatch
        XCTAssertTrue(systemSave.waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(systemSave.isHittable)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "System export"
        shot.lifetime = .keepAlways
        add(shot)
    }

    @MainActor
    func testPresetToolsOfferProAndLoadingStaysAvailable() async throws {
        continueAfterFailure = false
        let config = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "SonanceStoreKit", withExtension: "storekit"))
        let store = try SKTestSession(contentsOf: config)
        store.disableDialogs = true
        store.clearTransactions()
        defer { store.clearTransactions(); store.resetToDefaultState() }
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["Presets"].waitForExistence(timeout: 20))
        app.buttons["Presets"].tap()
        XCTAssertTrue(app.buttons["presetPro"].waitForExistence(timeout: 6))
        capture("Preset library", app)
        for key in ["saveCurrentPreset", "importPresets", "exportPresets"] {
            app.buttons[key].tap()
            XCTAssertTrue(app.staticTexts["proTitle"].waitForExistence(timeout: 6))
            if key == "saveCurrentPreset" { capture("Preset upgrade", app) }
            app.buttons["closePresetUpgrade"].tap()
            XCTAssertTrue(app.buttons["presetPro"].waitForExistence(timeout: 5))
        }
        app.buttons["preset-Bass Boost"].tap()
        XCTAssertTrue(app.buttons["quick-Bass Boost"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["quick-Bass Boost"].isSelected)
        _ = try await store.buyProduct(identifier: "com.isaiahdupree.SonanceEQ.Mobile.pro")
        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["Presets"].waitForExistence(timeout: 20))
        app.buttons["Presets"].tap()
        XCTAssertTrue(app.buttons["saveCurrentPreset"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["presetPro"].exists)
        app.buttons["saveCurrentPreset"].tap()
        let name = "Studio \(UUID().uuidString.prefix(5))"
        let alert = app.alerts["Save Preset"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.textFields.firstMatch.tap()
        alert.textFields.firstMatch.typeText(name)
        alert.buttons["Save"].tap()
        let row = app.buttons["savedPreset-\(name)"]
        XCTAssertTrue(row.waitForExistence(timeout: 6))
        app.buttons["exportPresets"].tap()
        XCTAssertTrue(app.buttons["Export Current EQ"].waitForExistence(timeout: 5))
        let libraryExport = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Export Library")).firstMatch
        XCTAssertTrue(libraryExport.isEnabled)
        app.buttons["Export Current EQ"].tap()
        let systemSave = app.buttons.matching(NSPredicate(format: "label == 'Save' AND identifier != 'saveCurrentPreset'")).firstMatch
        XCTAssertTrue(systemSave.waitForExistence(timeout: 10))
        app.terminate()
        store.clearTransactions()
        app.launch()
        XCTAssertTrue(app.buttons["Presets"].waitForExistence(timeout: 20))
        app.buttons["Presets"].tap()
        XCTAssertTrue(app.buttons["presetPro"].waitForExistence(timeout: 6))
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        XCTAssertTrue(app.staticTexts["curveTitle"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["curveTitle"].label, name)
    }

    @MainActor
    func testRoutedAudioFeedsMetersAndVisualizerWithoutAFile() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-player.controls.visible", "NO"]
        app.launch()
        let status = app.descendants(matching: .any)["enableEQ"].firstMatch
        XCTAssertTrue(status.waitForExistence(timeout: 20))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS %@", "Select Sonance EQ"), object: status)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 18), .completed)
        let sender = ETLinkSender.shared
        sender.start()
        let connected = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in sender.connected }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [connected], timeout: 5), .completed)
        // A quiet 750 Hz stereo calibration signal. 960 samples = 20 ms at 48 kHz.
        let samples: [Float] = (0..<960).flatMap { n -> [Float] in
            let sample = Float(0.003 * sin(Double(n) * .pi / 32))
            return [sample, sample * 0.5]
        }
        let queue = DispatchQueue(label: "Sonance.RouteMeterTest")
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now(), repeating: .milliseconds(20))
        timer.setEventHandler { ETLinkSenderPushInterleaved(samples, 960, 2) }
        timer.resume()
        defer { timer.cancel(); queue.sync {}; sender.stop() }
        let receiving = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS %@", "Receiving audio"), object: status)
        XCTAssertEqual(XCTWaiter.wait(for: [receiving], timeout: 6), .completed)
        XCTAssertTrue(status.label.contains("Output "), status.label)
        capture("Receiving audio on device", app)
        app.buttons["playerMore"].tap()
        XCTAssertTrue(app.buttons["popOutVisualizer"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["openEffects"].exists)
        XCTAssertFalse(app.buttons["A/B Compare"].exists)
        capture("Sonance EQ menu during routed audio", app)
        app.buttons["liveLevels"].tap()
        XCTAssertFalse(app.buttons["chooseLiveAudio"].exists)
        let peak = app.staticTexts["spectrumPeak"]
        let measured = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label MATCHES %@", "7[2-8][0-9] Hz peak"), object: peak)
        XCTAssertEqual(XCTWaiter.wait(for: [measured], timeout: 10), .completed, app.debugDescription)
        capture("Routed live levels", app)
        app.buttons["backToEQ"].tap()
        app.buttons["playerMore"].tap()
        app.buttons["popOutVisualizer"].tap()
        let reading = app.staticTexts["meterReading"]
        let live = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label MATCHES %@", "7[2-8][0-9] Hz peak"), object: reading)
        XCTAssertEqual(XCTWaiter.wait(for: [live], timeout: 8), .completed, app.debugDescription)
        capture("Floating visualizer", app)

        // Leave for longer than the previous two-second PiP timeout. Change
        // the signal in the sender process while the receiver is backgrounded.
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 6))
        let higher: [Float] = (0..<960).flatMap { n -> [Float] in
            let sample = Float(0.003 * sin(Double(n) * .pi / 16))
            return [sample, sample * 0.5]
        }
        timer.setEventHandler { ETLinkSenderPushInterleaved(higher, 960, 2) }
        Thread.sleep(forTimeInterval: 3)
        XCTAssertTrue(sender.connected)
        XCTAssertEqual(app.state, .runningBackground)
        let outside = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        outside.name = "Home during routed playback"
        outside.lifetime = .keepAlways
        add(outside)
        app.activate()
        let changed = XCTNSPredicateExpectation(predicate: NSPredicate(
            format: "label MATCHES %@", "1(4[6-9]|5[0-4])[0-9] Hz peak"), object: reading)
        XCTAssertEqual(XCTWaiter.wait(for: [changed], timeout: 8), .completed)
        capture("Visualizer after returning", app)
        app.buttons["closeVisualizer"].tap()
        XCTAssertFalse(reading.exists)
        XCTAssertTrue(status.label.contains("Receiving audio"))
        XCTAssertFalse(app.buttons["openAudio"].isHittable)
    }
    #endif

    @MainActor
    private func showAudioPlayer(_ app: XCUIApplication) {
        XCTAssertTrue(app.buttons["playerMore"].waitForExistence(timeout: 20))
        if !app.buttons["openAudio"].isHittable {
            app.buttons["playerMore"].tap()
            app.buttons["toggleAudioPlayer"].tap()
        }
        XCTAssertTrue(app.buttons["openAudio"].waitForExistence(timeout: 10))
    }

    @MainActor
    private func openLive(_ app: XCUIApplication) {
        app.buttons["playerMore"].tap()
        app.buttons["liveLevels"].tap()
    }

    @MainActor
    private func openEffects(_ app: XCUIApplication) {
        let menu = app.buttons["playerMore"]
        XCTAssertTrue(menu.waitForExistence(timeout: 20))
        XCTAssertFalse(app.tabBars.firstMatch.exists)
        menu.tap()
        let effects = app.buttons["openEffects"]
        XCTAssertTrue(effects.waitForExistence(timeout: 5))
        XCTAssertTrue(effects.label.contains("Pauses file playback"))
        let menuCapture = XCTAttachment(screenshot: app.screenshot())
        menuCapture.name = "More with Effects"
        menuCapture.lifetime = .keepAlways
        add(menuCapture)
        effects.tap()
    }

    @MainActor
    func testMoreLeavesPlaybackRunningWithoutEffectsScreen() async throws {
        continueAfterFailure = false
        try await startLocalProSession()
        let app = XCUIApplication()
        app.launchArguments = ["--sonance-ui-test-playback-fixture", "-player.controls.visible", "YES"]
        app.launch()
        let play = app.buttons["playAudio"]
        XCTAssertTrue(play.waitForExistence(timeout: 20))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == YES"), object: play)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        play.tap()
        let playing = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", "Pause"), object: play)
        XCTAssertEqual(XCTWaiter.wait(for: [playing], timeout: 15), .completed)
        app.buttons["AirPlay"].tap()
        XCTAssertTrue(app.buttons["switchToReceiver"].waitForExistence(timeout: 6))
        app.buttons["Done"].tap()
        XCTAssertEqual(play.label, "Pause")
        app.buttons["playerMore"].tap()
        XCTAssertTrue(app.buttons["popOutVisualizer"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["toggleAudioPlayer"].exists)
        XCTAssertFalse(app.buttons["openEffects"].exists)
        XCTAssertFalse(app.buttons["A/B Compare"].exists)
        app.buttons["liveLevels"].tap()
        XCTAssertTrue(app.staticTexts["spectrumPeak"].waitForExistence(timeout: 10))
        XCTAssertEqual(play.label, "Pause")
        XCTAssertFalse(app.buttons["backToPlayer"].exists)
        app.buttons["backToEQ"].tap()
        XCTAssertTrue(app.buttons["quick-Flat"].waitForExistence(timeout: 5))
        XCTAssertEqual(play.label, "Pause")
    }

    @MainActor
    func testMainEQEditChangesPlayerOutput() async throws {
        continueAfterFailure = false
        try await startLocalProSession()
        let app = XCUIApplication()
        app.launchArguments.append("--sonance-ui-test-playback-fixture")
        app.launch()
        showAudioPlayer(app)
        let audio = app.buttons["openAudio"]
        let selected = NSPredicate { _, _ in
            (audio.value as? String)?.contains("SonanceBackgroundVerification.wav") == true
        }
        expectation(for: selected, evaluatedWith: audio)
        waitForExpectations(timeout: 15)
        app.buttons["quick-Flat"].tap()
        let play = app.buttons["playAudio"]
        XCTAssertTrue(play.waitForExistence(timeout: 10))
        play.tap()
        let playing = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", "Pause"), object: play)
        XCTAssertEqual(XCTWaiter.wait(for: [playing], timeout: 15), .completed, app.debugDescription)
        openLive(app)
        let meter = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Mono output")).firstMatch
        XCTAssertTrue(meter.waitForExistence(timeout: 10))
        let ready = NSPredicate { _, _ in
            guard let value = meter.value as? String else { return false }
            return value.contains("dBFS")
        }
        expectation(for: ready, evaluatedWith: meter)
        waitForExpectations(timeout: 15)
        func peak() throws -> Double {
            let value = try XCTUnwrap(meter.value as? String).replacingOccurrences(of: "−", with: "-")
            return try XCTUnwrap(Double(value.split(separator: " ").first ?? ""), "Invalid meter value: \(value)")
        }
        let before = try peak()
        app.buttons["backToEQ"].tap()
        let plot = app.descendants(matching: .any)["eqResponse"].firstMatch
        XCTAssertTrue(plot.waitForExistence(timeout: 10))
        let point = plot.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(
            dx: 36 + (plot.frame.width - 58) * log10(500 / 20.0) / 3,
            dy: 16 + (plot.frame.height - 42) / 2
        ))
        point.press(forDuration: 0.08, thenDragTo: point.withOffset(CGVector(dx: 0, dy: -45)))
        openLive(app)
        XCTAssertTrue(meter.waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 2)
        let after = try peak()
        XCTAssertGreaterThan(after - before, 4, "The edited EQ did not raise the measured output: \(before) to \(after) dBFS")
    }

    @MainActor
    func testSystemRoutePickerButtonIsTappable() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        let route = app.descendants(matching: .any)["sonanceRoutePicker"].firstMatch
        XCTAssertTrue(route.waitForExistence(timeout: 20))
        XCTAssertTrue(route.isHittable)
        let airPlay = route.buttons["AirPlay"]
        XCTAssertTrue(airPlay.waitForExistence(timeout: 5))
        airPlay.tap()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 5))
        XCTAssertTrue(app.navigationBars["Sonance EQ routing"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["currentPlaybackOutput"].firstMatch.exists)
        capture("Physical output and routing", app)
        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["playerMore"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testReceiverArmsOnEditorWithoutOpeningEffects() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments.append("--sonance-ui-test-effects")
        app.launch()
        let status = app.descendants(matching: .any)["enableEQ"].firstMatch
        XCTAssertTrue(status.waitForExistence(timeout: 20))
        let ready = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label CONTAINS %@", "Select Sonance EQ in Control Center"),
            object: status)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 18), .completed, status.label)
        XCTAssertFalse(app.buttons["backToPlayer"].exists)
        #if targetEnvironment(simulator)
        // MediaDevice itself is absent on the simulator. Send silent stereo
        // frames from this separate process through the real extension transport.
        let sender = ETLinkSender.shared
        sender.start()
        defer { sender.stop() }
        let connected = XCTNSPredicateExpectation(
            predicate: NSPredicate { _, _ in sender.connected }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [connected], timeout: 4), .completed)
        let silence = [Float](repeating: 0, count: 2048)
        let receiving = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            ETLinkSenderPushInterleaved(silence, 1024, 2)
            return status.label.contains("Audio is arriving through Sonance EQ")
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [receiving], timeout: 5), .completed, status.label)
        sender.stop()
        let stopped = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label CONTAINS %@", "Audio stopped"), object: status)
        XCTAssertEqual(XCTWaiter.wait(for: [stopped], timeout: 5), .completed, status.label)
        #endif
        openEffects(app)
        XCTAssertTrue(app.buttons["backToPlayer"].waitForExistence(timeout: 12))
        app.buttons["backToPlayer"].tap()
        XCTAssertTrue(status.waitForExistence(timeout: 8))
        #if targetEnvironment(simulator)
        XCTAssertTrue(status.label.contains("Audio stopped"), status.label)
        #else
        XCTAssertTrue(status.label.contains("Select Sonance EQ in Control Center"), status.label)
        #endif
    }

    @MainActor
    func testSonancePlayerFeedsLiveSpectrumInCombinedHost() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments.append("--sonance-ui-test-playback-fixture")
        app.launchArguments.append("--sonance-ui-test-effects")
        app.launch()
        showAudioPlayer(app)

        let audio = app.buttons["openAudio"]
        let selected = NSPredicate { _, _ in
            (audio.value as? String)?.contains("SonanceBackgroundVerification.wav") == true
        }
        expectation(for: selected, evaluatedWith: audio)
        waitForExpectations(timeout: 15)
        let play = app.buttons["playAudio"]
        XCTAssertTrue(play.waitForExistence(timeout: 10))
        XCTAssertTrue(play.isEnabled)
        play.tap()
        let playing = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", "Pause"), object: play)
        XCTAssertEqual(XCTWaiter.wait(for: [playing], timeout: 15), .completed, app.debugDescription)
        openLive(app)
        XCTAssertTrue(app.staticTexts["spectrumPeak"].waitForExistence(timeout: 15),
                      "The in-app player did not feed live spectrum analysis: \(app.debugDescription)")
        openEffects(app)
        XCTAssertTrue(app.buttons["moreMenu"].waitForExistence(timeout: 10))
        app.buttons["backToPlayer"].tap()
        XCTAssertTrue(play.waitForExistence(timeout: 10))
        XCTAssertEqual(play.label, "Play", "Switching to Effects must pause the file player")
        play.tap()
        let resumed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", "Pause"), object: play)
        XCTAssertEqual(XCTWaiter.wait(for: [resumed], timeout: 15), .completed, app.debugDescription)
        XCTAssertTrue(app.staticTexts["spectrumPeak"].waitForExistence(timeout: 15))
    }

    @MainActor
    func testSonanceEditorAndLiveWorkspaceInCombinedHost() {
        let app = XCUIApplication()
        app.launchArguments.append("--sonance-ui-test-effects")
        app.launch()

        let plot = app.descendants(matching: .any)["eqResponse"].firstMatch
        XCTAssertTrue(plot.waitForExistence(timeout: 20), "Sonance EQ response is missing")
        XCTAssertTrue(app.descendants(matching: .any)["sonanceRoutePicker"].firstMatch.isHittable,
                      "Audio route picker is missing")
        app.buttons["playerMore"].tap()
        app.buttons["Headphones"].tap()
        XCTAssertTrue(app.buttons["Output Correction"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Output Correction"].isHittable,
                      "Output correction control is missing")
        app.buttons["Output Correction"].tap()
        app.buttons["Done"].tap()
        openLive(app)
        XCTAssertTrue(app.staticTexts["Live Audio"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["chooseLiveAudio"].exists)
        app.buttons["backToEQ"].tap()
        XCTAssertTrue(plot.waitForExistence(timeout: 10))
        openEffects(app)
        XCTAssertTrue(app.buttons["backToPlayer"].waitForExistence(timeout: 10))
    }

    @MainActor
    func testRoutingAndEffectBrowserOpenAndDismiss() {
        let app = XCUIApplication()
        app.launchArguments.append("--sonance-ui-test-effects")
        app.launch()

        openEffects(app)

        let moreMenu = app.buttons["moreMenu"]
        XCTAssertTrue(moreMenu.waitForExistence(timeout: 10), "Effects toolbar is missing")
        moreMenu.tap()

        let routingAction = app.buttons["Routing"]
        XCTAssertTrue(routingAction.waitForExistence(timeout: 10), "Routing action is missing")
        routingAction.tap()

        XCTAssertTrue(app.navigationBars["Routing"].waitForExistence(timeout: 10),
                      "Routing screen did not open")
        XCTAssertTrue(app.staticTexts["Signal flow"].exists,
                      "Routing screen does not show the signal-flow list")

        let done = app.buttons["Done"]
        XCTAssertTrue(done.exists, "Routing screen has no Done action")
        done.tap()

        let addEffect = app.buttons["Add Effect"]
        XCTAssertTrue(addEffect.waitForExistence(timeout: 10), "Add Effect action is missing")
        addEffect.tap()

        XCTAssertTrue(app.navigationBars["Available Effects"].waitForExistence(timeout: 10),
                      "Effect browser did not open")
        XCTAssertTrue(app.searchFields["Search effects"].exists,
                      "Effect browser search field is missing")

        let cancel = app.buttons["Cancel"]
        XCTAssertTrue(cancel.exists, "Effect browser has no Cancel action")
        cancel.tap()
        XCTAssertTrue(moreMenu.waitForExistence(timeout: 10),
                      "Effect browser did not return to the chain")
    }

    @MainActor
    func testRoutingEditsChannelAndBusOnASeededChain() {
        let app = XCUIApplication()
        app.launchArguments = ["-ETSeed", "VolumePlugin,CompressorPlugin"]
        app.launchArguments.append("--sonance-ui-test-effects")
        app.launch()

        openEffects(app)

        let moreMenu = app.buttons["moreMenu"]
        XCTAssertTrue(moreMenu.waitForExistence(timeout: 10), "Effects toolbar is missing")
        moreMenu.tap()
        let routingAction = app.buttons["Routing"]
        XCTAssertTrue(routingAction.waitForExistence(timeout: 10), "Routing action is missing")
        routingAction.tap()
        XCTAssertTrue(app.navigationBars["Routing"].waitForExistence(timeout: 10),
                      "Routing screen did not open")

        let outputBus = app.buttons.matching(
            NSPredicate(format: "label BEGINSWITH %@", "Out")).firstMatch
        XCTAssertTrue(outputBus.waitForExistence(timeout: 10), "Output bus control is missing")
        outputBus.tap()
        let busOne = app.buttons["1"].firstMatch
        XCTAssertTrue(busOne.waitForExistence(timeout: 5), "Output bus choices did not open")
        busOne.tap()

        let channel = app.buttons["Channel"].firstMatch
        XCTAssertTrue(channel.waitForExistence(timeout: 10), "Channel control is missing")
        channel.tap()
        let left = app.buttons["Left"].firstMatch
        XCTAssertTrue(left.waitForExistence(timeout: 5), "Channel choices did not open")
        left.tap()

        app.navigationBars["Routing"].buttons["Done"].tap()
        let routeBadge = app.staticTexts.matching(
            NSPredicate(format: "label CONTAINS %@", "0→1 Left")).firstMatch
        XCTAssertTrue(routeBadge.waitForExistence(timeout: 10),
                      "The chain card did not reflect its changed bus and channel")

        moreMenu.tap()
        app.buttons["Routing"].tap()
        XCTAssertTrue(app.staticTexts["Left"].waitForExistence(timeout: 10),
                      "The routing screen did not restore the selected channel")
    }
}
