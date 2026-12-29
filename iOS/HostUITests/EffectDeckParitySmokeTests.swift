import XCTest

/// Interaction checks for the EffectDeck workflows inside the Sonance EQ host.
/// The routing case launches with a disposable seeded chain on the simulator.
final class EffectDeckParitySmokeTests: XCTestCase {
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
    func testMainEQEditChangesPlayerOutput() throws {
        continueAfterFailure = false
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
        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["playerMore"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testReceiverArmsOnEditorWithoutOpeningEffects() {
        continueAfterFailure = false
        let app = XCUIApplication()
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
