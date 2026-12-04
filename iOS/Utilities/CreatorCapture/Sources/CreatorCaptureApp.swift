import SwiftUI

@main
struct CreatorCaptureApp: App {
    @StateObject private var store = CreatorCaptureStore()

    var body: some Scene {
        WindowGroup {
            CreatorProjectListView()
                .environmentObject(store)
        }
    }
}
