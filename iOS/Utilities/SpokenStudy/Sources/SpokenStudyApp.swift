import SwiftUI

@main
struct SpokenStudyApp: App {
    @State private var store = SpokenStudyStore.shared

    var body: some Scene {
        WindowGroup {
            SpokenStudyLibraryView()
                .environment(store)
        }
    }
}
