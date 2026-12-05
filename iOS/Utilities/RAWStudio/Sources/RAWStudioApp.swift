import SwiftUI

@main
struct RAWStudioApp: App {
    @State private var store = RAWStudioStore.shared

    var body: some Scene {
        WindowGroup {
            RAWStudioHomeView()
                .environment(store)
                .onOpenURL { url in
                    guard url.isFileURL else { return }
                    Task { await store.importRAW(from: url) }
                }
        }
    }
}
