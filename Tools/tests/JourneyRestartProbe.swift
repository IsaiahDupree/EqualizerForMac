import Foundation

// Compiled with the unchanged licensing sources, using an isolated sandbox.
@main struct JourneyRestartProbe {
    struct Failure: Error { var check: String }
    @MainActor static func main() async {
        do {
            try await verify()
        } catch {
            print("Verification failed", error)
            exit(1)
        }
    }

    @MainActor static func verify() async throws {
        func check(_ value: Bool, _ name: String) throws {
            if !value { throw Failure(check: name) }
        }
        let args = CommandLine.arguments
        guard args.count == 3, let identity = Bundle.main.bundleIdentifier,
              identity.hasPrefix("com.isaiahdupree.SonanceEQ.RestartCheck."),
              FileManager.default.homeDirectoryForCurrentUser.path.contains("/Containers/" + identity + "/")
        else { throw Failure(check: "isolated sandbox") }
        let phase = args[1]
        let file = ProductJourneyTracker.storageURL
        let tracker = ProductJourneyTracker()
        try check(!tracker.configured, "external reporting unavailable")
        switch phase {
        case "clean":
            try check(!tracker.optedIn && tracker.pendingCount == 0, "fresh state")
            tracker.observeSession()
            tracker.observeStep(.finderOpened)
            try check(!FileManager.default.fileExists(atPath: file.path), "no state before consent")
        case "join", "rejoin":
            try check(!tracker.optedIn && tracker.pendingCount == 0, "no stored consent")
            tracker.setConsent(true)
            tracker.observeSession()
            tracker.observeStep(.finderOpened)
            try check(tracker.pendingCount == 2, "first visit")
        case "return":
            try check(tracker.optedIn && tracker.pendingCount == 2, "first launch queue")
            tracker.observeSession()
            tracker.observeStep(.resultsFound)
            try check(tracker.pendingCount == 4, "return visit")
        case "reject", "accept":
            #if DEBUG
            try check(tracker.optedIn && tracker.pendingCount == 4, "persisted outgoing queue")
            guard let token = readLine(), let port = UInt16(args[2]), port > 1024,
                  let endpoint = URL(string:"http://127.0.0.1:\(port)/\(phase)")
            else { throw Failure(check: "loopback endpoint") }
            await tracker.deliverToLocalAcceptanceServer(endpoint, token: token)
            try check(phase == "reject" ? tracker.delivery == .failed && tracker.pendingCount == 4 :
                      tracker.delivery == .accepted && tracker.pendingCount == 0, "acknowledgement")
            #else
            throw Failure(check: "debug receiver only")
            #endif
        case "withdraw":
            try check(tracker.optedIn && tracker.pendingCount == Int(args[2]), "queue after relaunch")
            tracker.setConsent(false)
            tracker.observeSession()
            try check(!tracker.optedIn && tracker.pendingCount == 0 && !FileManager.default.fileExists(atPath: file.path),
                      "withdrawal")
        default: throw Failure(check: "phase")
        }
        var report: [String: Any] = ["phase": phase, "pid": ProcessInfo.processInfo.processIdentifier,
            "optedIn": tracker.optedIn, "queued": tracker.pendingCount]
        try check(!tracker.storageFailed, "no storage errors")
        if FileManager.default.fileExists(atPath: file.path) {
            let data = try Data(contentsOf: file)
            guard let record = try JSONSerialization.jsonObject(with: data) as? [String:Any],
                  let subject = record["subject"] as? String,
                  let events = record["queue"] as? [[String:Any]]
            else { throw Failure(check: "persisted state") }
            report["subject"] = subject
            report["ids"] = events.compactMap { $0["id"] as? String }
            report["events"] = events.compactMap { $0["kind"] as? String }
        }
        print(String(decoding: try JSONSerialization.data(withJSONObject:report), as: UTF8.self))
    }
}
