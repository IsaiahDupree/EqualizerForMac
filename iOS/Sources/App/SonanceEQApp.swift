import SwiftUI

@main
struct SonanceEQApp: App {
    var body: some Scene {
        WindowGroup {
            SonanceAccessGate { access, onUpgrade in
                SonancePlayerView(showProUpgrade: !access.hasPro, onUpgrade: onUpgrade)
            }
        }
    }
}
