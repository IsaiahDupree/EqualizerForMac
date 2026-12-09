import AppIntents
import Foundation

struct ResumeLatestSpokenStudyIntent: AppIntent {
    static var title: LocalizedStringResource = "Resume Latest Spoken Study Audio"
    static var description = IntentDescription("Open Spoken Study and resume the most recently imported audio file.")
    static var openAppWhenRun: Bool { true }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let store = SpokenStudyStore.shared
        store.errorMessage = nil
        guard let latest = store.tracks.first else {
            return .result(dialog: "Import an audio file in Spoken Study before asking to resume one.")
        }
        if store.player.currentTrack?.id == latest.id {
            await store.togglePlayback(trackID: latest.id)
        } else {
            await store.startPlayback(trackID: latest.id)
        }
        if store.player.errorMessage != nil {
            return .result(dialog: "Audio resumed, but system playback controls are unavailable right now.")
        }
        if store.errorMessage != nil {
            return .result(dialog: "Spoken Study could not resume that audio. Open the app to review the library status.")
        }
        return .result(dialog: "Opening Spoken Study and resuming your latest audio.")
    }
}

struct SpokenStudyAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: ResumeLatestSpokenStudyIntent(),
            phrases: [
                "Resume my latest study audio in \(.applicationName)",
                "Continue listening in \(.applicationName)"
            ],
            shortTitle: "Resume Latest Audio",
            systemImageName: "headphones"
        )
    }
}
