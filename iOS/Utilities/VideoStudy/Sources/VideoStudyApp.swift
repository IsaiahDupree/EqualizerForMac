import SwiftUI

@main
struct VideoStudyApp: App {
    @State private var store = VideoStudyStore.shared

    init() {
        VideoStudyAppShortcuts.updateAppShortcutParameters()
    }

    var body: some Scene {
        WindowGroup {
            VideoStudyHomeView()
                .environment(store)
        }
    }
}
