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
            Text("Open Sonance EQ and wait for EQ ready. Choose Sonance EQ in Control Center, then resume playback in the source app.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Text("If iOS rejects the source, choose a different player. Some SoundCloud sessions switch back to iPhone Speaker.")
                .font(.footnote)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
        }
        .padding(32)
    }
}
