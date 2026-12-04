import SwiftUI

@main
struct SpokenStudyApp: App {
    @State private var store = SpokenStudyStore()

    var body: some Scene {
        WindowGroup {
            SpokenStudyLibraryView()
                .environment(store)
        }
    }
}
