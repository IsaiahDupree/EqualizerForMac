import SwiftUI

@main
struct RAWStudioApp: App {
    @State private var store = RAWStudioStore.shared

    var body: some Scene {
        WindowGroup {
            RAWStudioHomeView()
                .environment(store)
        }
    }
}
