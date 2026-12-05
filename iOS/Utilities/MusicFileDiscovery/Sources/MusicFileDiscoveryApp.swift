import SwiftUI

@main
struct MusicFileDiscoveryApp: App {
    @StateObject private var store = MusicDiscoveryStore.shared

    var body: some Scene {
        WindowGroup {
            MusicDiscoveryLibraryView()
                .environmentObject(store)
        }
    }
}
