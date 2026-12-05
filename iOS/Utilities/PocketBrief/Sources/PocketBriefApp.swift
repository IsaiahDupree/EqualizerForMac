import SwiftUI

@main
struct PocketBriefApp: App {
    @StateObject private var store = PocketBriefStore.shared

    init() {
        PocketBriefAppShortcuts.updateAppShortcutParameters()
    }

    var body: some Scene {
        WindowGroup {
            PocketBriefHomeView()
                .environmentObject(store)
        }
    }
}
