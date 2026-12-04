import SwiftUI

@main
struct PersonalInventoryApp: App {
    @StateObject private var store = InventoryStore()

    var body: some Scene {
        WindowGroup {
            InventoryListView()
                .environmentObject(store)
        }
    }
}
