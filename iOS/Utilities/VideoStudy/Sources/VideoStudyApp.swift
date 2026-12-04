import SwiftUI

@main
struct VideoStudyApp: App {
    @State private var store = VideoStudyStore()

    var body: some Scene {
        WindowGroup {
            VideoStudyHomeView()
                .environment(store)
        }
    }
}
