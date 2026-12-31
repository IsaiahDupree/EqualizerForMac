import SwiftUI

@main
struct SonanceEQRouteInstallerApp: App {
    var body: some Scene {
        WindowGroup {
            RouteInstallerView()
        }
    }
}

private struct RouteInstallerView: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "arrow.triangle.branch")
                .font(.system(size: 42, weight: .medium))
                .foregroundStyle(.tint)
            Text("Sonance EQ Routing")
                .font(.title2.weight(.semibold))
            Text("Open the Sonance EQ editor and wait for EQ ready. With the editor on screen, choose Sonance EQ in Control Center, then press Play.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Text("If you see Unable to Connect, choose iPhone Speaker, pause playback and return to the editor before trying again.")
                .font(.footnote)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            if let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String {
                Text("Route build \(build) · Use the same build of Sonance EQ.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .padding(32)
    }
}
