import AppIntents
import Foundation

struct SearchSavedMusicIntent: AppIntent {
    static var title: LocalizedStringResource = "Search Saved Music"
    static var description = IntentDescription("Search the musical descriptors of audio files you imported into TuneIndex on this device.")
    static var authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(title: "Search terms", requestValueDialog: "What should I search for in your saved music?")
    var searchTerms: String

    static var parameterSummary: some ParameterSummary {
        Summary("Search saved music for \(\.$searchTerms)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let query = searchTerms.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else {
            return .result(dialog: "Say what musical details you want to find.")
        }
        guard query.count <= 120 else {
            return .result(dialog: "Use a shorter search phrase.")
        }

        let store = MusicDiscoveryStore.shared
        guard store.canSearchWithIntent else {
            return .result(dialog: "I couldn't read the saved music catalog. Open TuneIndex to review its library status.")
        }
        let matches = store.findIntentMatches(for: query)
        guard !matches.isEmpty else {
            return .result(dialog: "No saved tracks matched \(query).")
        }

        let heading = matches.count == 1 ? "Found one saved track:" : "Found \(matches.count) saved tracks:"
        return .result(dialog: "\(heading) \(matches.joined(separator: "; ")).")
    }
}

struct MusicDiscoveryShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: SearchSavedMusicIntent(),
            phrases: [
                "Search my saved music in \(.applicationName)",
                "Find a track in \(.applicationName)"
            ],
            shortTitle: "Search Saved Music",
            systemImageName: "magnifyingglass"
        )
    }
}
