import SwiftUI

@main
struct ReceiptVaultApp: App {
    @StateObject private var store = ReceiptVaultStore()

    var body: some Scene {
        WindowGroup {
            ReceiptLibraryView()
                .environmentObject(store)
        }
    }
}
