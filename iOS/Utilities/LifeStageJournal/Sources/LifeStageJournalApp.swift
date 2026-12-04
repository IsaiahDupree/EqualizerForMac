import SwiftUI

@main
struct LifeStageJournalApp: App {
    @StateObject private var store = LifeStageJournalStore()

    var body: some Scene {
        WindowGroup {
            JournalHomeView()
                .environmentObject(store)
        }
    }
}
