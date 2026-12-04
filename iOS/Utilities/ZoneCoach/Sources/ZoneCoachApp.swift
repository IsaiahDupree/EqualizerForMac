import SwiftUI

@main
struct ZoneCoachApp: App {
    @StateObject private var store = ZoneCoachStore()

    var body: some Scene {
        WindowGroup {
            ZoneCoachHomeView()
                .environmentObject(store)
        }
    }
}
