import Foundation

// Standalone Simulator test. Use a new temporary CFFIXED_USER_HOME for every run.
@main
struct VerifyFirstImport {
    @MainActor
    static func main() async throws {
        let manager = FileManager.default
        guard CommandLine.arguments.count == 2,
              let home = ProcessInfo.processInfo.environment["CFFIXED_USER_HOME"],
              home.contains("/tmp/TrackCheck.") else { fatalError("Use a disposable Simulator test directory") }
        let support = try manager.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                      appropriateFor: nil, create: true)
        let folder = support.appendingPathComponent("TrackStudy")
        let index = folder.appendingPathComponent("track.json")
        precondition(folder.resolvingSymlinksInPath().path.hasPrefix(URL(fileURLWithPath: home).resolvingSymlinksInPath().path + "/"))
        precondition(!manager.fileExists(atPath: folder.path))
        let file = URL(fileURLWithPath: CommandLine.arguments[1])
        let store = TrackStudyStore()
        precondition(store.canModifyLibrary && store.tracks.isEmpty && store.errorMessage == nil)
        await store.importTracks(from: [file])
        precondition(store.tracks.count == 1 && store.duration > 0 && store.errorMessage == nil)
        precondition(store.addMarker(title: "Opening", at: 0))
        let reopened = TrackStudyStore()
        precondition(reopened.canModifyLibrary && reopened.errorMessage == nil)
        precondition(reopened.track?.id == store.track?.id && reopened.track?.markers.first?.title == "Opening")

        // Truncate the real saved index and make sure a new import cannot overwrite it.
        let truncated = try Data(contentsOf: index).dropLast()
        try truncated.write(to: index)
        let damaged = TrackStudyStore()
        precondition(!damaged.canModifyLibrary && damaged.errorMessage != nil)
        await damaged.importTracks(from: [file])
        let after = try Data(contentsOf: index)
        precondition(after == truncated && damaged.tracks.isEmpty)
        print("First import, saved marker, reopen, and damaged index protection passed")
    }
}
