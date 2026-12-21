import Foundation
import Testing
@testable import SonanceEQ

/// Local storage and a separate actual loopback HTTP server. The receiver
/// owns its acceptance protocol; these tests never impersonate PostHog.
final class JourneyAcceptanceServer {
    let directory: URL
    let process = Process()
    let token = UUID().uuidString
    private let output: FileHandle

    init() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let script = directory.appendingPathComponent("accept.py")
        try """
        import http.server,json,pathlib,sys
        root=pathlib.Path(sys.argv[1]); token=sys.argv[2]
        class Receiver(http.server.BaseHTTPRequestHandler):
            def log_message(self,*args): pass
            def do_POST(self):
                length=int(self.headers.get('Content-Length','0'))
                body=json.loads(self.rfile.read(length))
                if body.get('api_key')!=token:
                    self.send_response(401); self.end_headers(); return
                (root/'received.json').write_text(json.dumps(body))
                self.send_response(307 if self.path=='/redirect' else 403 if self.path=='/reject' else 202)
                if self.path=='/redirect': self.send_header('Location','/followed')
                self.end_headers()
                (root/'path.txt').write_text(self.path)
                if self.path=='/oversized': self.wfile.write(b'x'*131072)
        server=http.server.HTTPServer(('127.0.0.1',0),Receiver)
        (root/'port.txt').write_text(str(server.server_port))
        server.serve_forever()
        """.write(to: script, atomically: true, encoding: .utf8)
        let log = directory.appendingPathComponent("server.log")
        FileManager.default.createFile(atPath: log.path, contents: nil)
        output = try FileHandle(forWritingTo: log)
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["python3", script.path, directory.path, token]
        process.standardOutput = output; process.standardError = output
        try process.run()
    }

    func endpoint(_ path: String = "/accept") async throws -> URL {
        let deadline = ContinuousClock.now.advanced(by: .seconds(5))
        let portFile = directory.appendingPathComponent("port.txt")
        while !FileManager.default.fileExists(atPath: portFile.path), process.isRunning, ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(20))
        }
        let port = try String(contentsOf: portFile, encoding: .utf8)
        return try #require(URL(string: "http://127.0.0.1:\(port)\(path)"))
    }

    func body() throws -> [String: Any] {
        try #require(JSONSerialization.jsonObject(with: Data(contentsOf: directory.appendingPathComponent("received.json"))) as? [String: Any])
    }

    func close() {
        if process.isRunning { process.terminate(); process.waitUntilExit() }
        try? output.close(); try? FileManager.default.removeItem(at: directory)
    }
}

@MainActor @Suite(.serialized, .timeLimit(.minutes(1)))
struct ProductJourneyTrackerTests {
    private func fresh() throws -> (ProductJourneyTracker, URL, URL) {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let file = folder.appendingPathComponent("journey-v1.json")
        return (ProductJourneyTracker(file: file, configuration: nil), file, folder)
    }

    @Test func unwritableConsentCannotQueueOrSend() async throws {
        let (tracker, _, folder) = try fresh()
        defer { try? FileManager.default.removeItem(at: folder) }
        // A real regular file blocks creation of the containing directory.
        try Data("occupied".utf8).write(to: folder)
        tracker.setConsent(true)
        tracker.observeSession()
        await tracker.flush()
        #expect(tracker.storageFailed)
        #expect(!tracker.optedIn && tracker.delivery == .disabled && tracker.pendingCount == 0)
        #expect(try Data(contentsOf: folder) == Data("occupied".utf8))
        try FileManager.default.removeItem(at: folder)
        tracker.setConsent(true)
        #expect(tracker.optedIn && !tracker.storageFailed)
        tracker.setConsent(false)
    }

    @Test func damagedStateAndRemovalFailureKeepSharingOff() throws {
        let (_, file, folder) = try fresh()
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("{".utf8).write(to: file)
        let tracker = ProductJourneyTracker(file: file, configuration: nil)
        #expect(!tracker.optedIn && tracker.storageFailed)
        tracker.setConsent(false)
        #expect(!tracker.storageFailed && !FileManager.default.fileExists(atPath: file.path))
        tracker.setConsent(true)
        try FileManager.default.removeItem(at: file)
        try FileManager.default.createDirectory(at: file, withIntermediateDirectories: false)
        tracker.setConsent(false)
        #expect(!tracker.optedIn && tracker.storageFailed)
        #expect(FileManager.default.fileExists(atPath: file.path))
        try FileManager.default.removeItem(at: file)
        tracker.setConsent(false)
        #expect(!tracker.storageFailed)
    }

    @Test func noConsentCreatesNoQueueAndNoNetworkRead() async throws {
        let (tracker, _, folder) = try fresh()
        defer { try? FileManager.default.removeItem(at: folder) }
        tracker.observeSession(); tracker.observeAudioFlow(true)
        await tracker.flush()
        #expect(!tracker.optedIn); #expect(tracker.pendingCount == 0); #expect(tracker.delivery == .disabled)
        #expect(!FileManager.default.fileExists(atPath: folder.path))
    }

    @Test func consentRevocationClearsPersistenceAndRotatesSubject() throws {
        let (tracker, file, folder) = try fresh()
        defer { try? FileManager.default.removeItem(at: folder) }
        tracker.setConsent(true); tracker.observeSession()
        #expect(ProductJourneyTracker(file: file, configuration: nil).pendingCount == 1)
        tracker.setConsent(false)
        let reloaded = ProductJourneyTracker(file: file, configuration: nil)
        #expect(!reloaded.optedIn); #expect(reloaded.pendingCount == 0)
        tracker.setConsent(true); #expect(tracker.pendingCount == 0)
    }

    @Test func routeObservationRequiresFlowAndQueueStaysBounded() throws {
        let (tracker, _, folder) = try fresh()
        defer { try? FileManager.default.removeItem(at: folder) }
        tracker.setConsent(true); tracker.observeAudioFlow(false)
        #expect(tracker.pendingCount == 0)
        tracker.observeAudioFlow(true); tracker.observeAudioFlow(true)
        #expect(tracker.pendingCount == 1)
        for _ in 0..<110 { tracker.observeSession() }
        #expect(tracker.pendingCount == 100); #expect(tracker.discardedCount == 11)
    }

    @Test func handoffRejectsAmbiguityIdentityAndWrongProduct() throws {
        let (tracker, _, folder) = try fresh()
        defer { try? FileManager.default.removeItem(at: folder) }
        tracker.setConsent(true)
        let base = "sonanceeq://campaign?cie_product_id=sonance-eq&cie_click_id=probe-click&cie_campaign_id=probe-campaign"
        #expect(tracker.receive(try #require(URL(string: base))))
        for text in [base + "&cie_click_id=other", base + "&email=private", base + "#fragment",
                     base.replacingOccurrences(of: "sonance-eq", with: "everreach"),
                     base.replacingOccurrences(of: "probe-click", with: "name%40example.com")] {
            #expect(!tracker.receive(try #require(URL(string: text))))
        }
        #expect(tracker.pendingCount == 1)
        #expect(ProductJourneyTracker.Configuration(projectToken: "phx_reader", origin: "https://us.i.posthog.com") == nil)
        #expect(ProductJourneyTracker.Configuration(projectToken: "phc_project", origin: "https://us.i.posthog.com@other.example") == nil)
    }

    @Test func actualHTTPDeliveryHasPrivateFieldsAndNoInventedLineage() async throws {
        let server = try JourneyAcceptanceServer(); defer { server.close() }
        let (tracker, _, folder) = try fresh()
        defer { try? FileManager.default.removeItem(at: folder) }
        tracker.setConsent(true)
        #expect(tracker.receive(try #require(URL(string: "sonanceeq://campaign?cie_product_id=sonance-eq&cie_click_id=probe-click&cie_campaign_id=probe-campaign"))))
        tracker.observeAudioFlow(true)
        await tracker.deliverToLocalAcceptanceServer(try await server.endpoint(), token: server.token)
        #expect(tracker.delivery == .accepted); #expect(tracker.pendingCount == 0)
        let body = try server.body(), batch = try #require(body["batch"] as? [[String: Any]])
        #expect(batch.count == 2)
        let subjects = Set(batch.compactMap { $0["distinct_id"] as? String })
        #expect(subjects.count == 1)
        for item in batch {
            let properties = try #require(item["properties"] as? [String: Any])
            #expect(properties["$process_person_profile"] as? Bool == false)
            #expect(properties["$geoip_disable"] as? Bool == true)
            #expect(properties["audibility_verified"] as? Bool == false)
            #expect(properties["is_test"] as? Bool == true)
            #expect(properties["cie_click_id"] == nil); #expect(properties["click_id"] == nil)
            #expect(properties["email"] == nil); #expect(properties["revenue"] == nil)
        }
    }

    @Test func followUpRequiresSevenDayPurchaseAndThirtyElapsedDays() {
        let first = Date()
        let day: TimeInterval = 86_400
        func due(_ elapsed: TimeInterval, _ observed: TimeInterval) -> Bool {
            ProductJourneyTracker.isFollowUpDue(first: first, purchase: first.addingTimeInterval(elapsed),
                                                read: first.addingTimeInterval(observed))
        }
        #expect(!due(-1, 30 * day))
        #expect(!due(0, 30 * day - 1))
        #expect(due(0, 30 * day))
        #expect(due(7 * day - 1, 31 * day))
        #expect(!due(7 * day, 31 * day))
    }

    @Test func finderAndCheckoutAreConsentBoundAndCannotReportSales() async throws {
        let (tracker, file, folder) = try fresh()
        defer { try? FileManager.default.removeItem(at: folder) }
        for step in ProductJourneyTracker.Step.allCases { tracker.observeStep(step) }
        tracker.observeCheckout(.paywallShown)
        #expect(tracker.pendingCount == 0)
        tracker.setConsent(true)
        tracker.observeSession()
        tracker.observeStep(.finderOpened)
        tracker.observeStep(.noResults)
        tracker.observeStep(.filteredOut)
        tracker.observeStep(.showAllMatches)
        tracker.observeStep(.resultsFound)
        tracker.observeStep(.applyRequested)
        tracker.observeStep(.headphonePaywall)
        tracker.observeCheckout(.paywallShown)
        tracker.observeCheckout(.purchaseStarted)
        tracker.observeCheckout(.purchaseCancelled)
        tracker.observeCheckout(.restoreCompleted)
        tracker.observeCheckout(.purchaseCompleted)
        let reloaded = ProductJourneyTracker(file: file, configuration: nil)
        reloaded.observeSession()
        let server = try JourneyAcceptanceServer()
        defer { server.close() }
        await reloaded.deliverToLocalAcceptanceServer(try await server.endpoint(), token: server.token)
        let body = try server.body()
        let batch = try #require(body["batch"] as? [[String: Any]])
        let names = batch.compactMap { $0["event"] as? String }
        #expect(names == ["first_consented_session", "eq_finderOpened", "eq_noResults",
                          "eq_filteredOut", "eq_showAllMatches",
                          "eq_resultsFound", "eq_applyRequested", "eq_headphonePaywall",
                          "eq_paywallShown", "eq_checkoutStarted", "eq_checkoutCancelled",
                          "eq_restoreSucceeded", "eq_checkoutCallback", "return_session"])
        #expect(reloaded.pendingCount == 0)
        for item in batch {
            let props = try #require(item["properties"] as? [String: Any])
            #expect(props["revenue_verified"] as? Bool == false)
            #expect(props["store_transaction_key"] == nil)
            #expect(props["query"] == nil && props["model"] == nil && props["device_name"] == nil)
        }
        reloaded.setConsent(false)
        reloaded.observeStep(.finderOpened)
        #expect(reloaded.pendingCount == 0)
    }

    @Test func actualHTTPRejectionAndRedirectPreserveUnsentQueue() async throws {
        let server = try JourneyAcceptanceServer(); defer { server.close() }
        let (tracker, _, folder) = try fresh()
        defer { try? FileManager.default.removeItem(at: folder) }
        tracker.setConsent(true); tracker.observeSession()
        await tracker.deliverToLocalAcceptanceServer(try await server.endpoint("/reject"), token: server.token)
        #expect(tracker.delivery == .failed); #expect(tracker.pendingCount == 1)
        let rejected = try server.body()
        await tracker.deliverToLocalAcceptanceServer(try await server.endpoint("/redirect"), token: server.token)
        #expect(tracker.delivery == .failed); #expect(tracker.pendingCount == 1)
        let redirected = try server.body()
        #expect(try String(contentsOf: server.directory.appendingPathComponent("path.txt"), encoding: .utf8) == "/redirect")
        #expect(try JSONSerialization.data(withJSONObject: rejected, options: .sortedKeys)
                == JSONSerialization.data(withJSONObject: redirected, options: .sortedKeys))
        await tracker.deliverToLocalAcceptanceServer(try await server.endpoint("/oversized"), token: server.token)
        #expect(tracker.delivery == .failed); #expect(tracker.pendingCount == 1)
    }
}
