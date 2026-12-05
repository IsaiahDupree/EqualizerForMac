import SwiftUI

@main
struct PersonalInventoryApp: App {
    @StateObject private var store = InventoryStore.shared

    init() {
        PersonalInventoryShortcuts.updateAppShortcutParameters()
    }

    var body: some Scene {
        WindowGroup {
            InventoryListView()
                .environmentObject(store)
        }
    }
}
