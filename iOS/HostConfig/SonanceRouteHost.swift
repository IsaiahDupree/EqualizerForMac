import Combine
import SonanceEQPlayer
import SwiftUI

/// Keep the receiver running while the editor is visible, including when
/// Control Center covers it. The Effects panel already has its own timer.
struct SonanceRouteHost: View {
    let showProUpgrade: Bool
    let onUpgrade: () -> Void
    @Environment(\.scenePhase) private var scenePhase
    @State private var showingEffects = false
    @State private var prepared = false
    @State private var route = SonanceRouteSession { playing in
        AudioIO.shared.setSonancePlayerActive(playing)
    }
    private let clock = Timer.publish(every: 0.3, on: .main, in: .common).autoconnect()

    var body: some View {
        SonancePlayerView(showProUpgrade: showProUpgrade, onUpgrade: onUpgrade, route: route) {
            SonancePlayerView.pauseForEffects()
            showingEffects = true
        }
        .task {
            guard !prepared else { return }
            let io = AudioIO.shared
            do {
                io.sonanceEQ = try await route.prepare()
            } catch {
                guard !Task.isCancelled else { return }
                // Keep the existing effects chain available if the AU cannot load.
                io.sonanceEQ = nil
            }
            prepared = true
            io.setSonancePlayerActive(route.state == .file)
            refresh()
        }
        .onReceive(clock) { _ in refresh() }
        .onChange(of: scenePhase) { _, phase in
            if prepared && !showingEffects && route.state != .file {
                AudioIO.shared.setBackground(phase == .background)
            }
        }
        .fullScreenCover(isPresented: $showingEffects) {
            VStack(spacing: 0) {
                Button {
                    showingEffects = false
                } label: {
                    Label("Back to player", systemImage: "chevron.left")
                        .frame(minHeight: 44)
                }
                .accessibilityIdentifier("backToPlayer")
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)
                PipelineView(openLocalPlayer: { showingEffects = false })
            }
        }
    }

    private func refresh() {
        guard prepared, route.state != .file else { return }
        let io = AudioIO.shared
        if !showingEffects { io.tick() }
        let link = ETLinkReceiver.shared
        route.monitor(running: io.running && io.sonanceEQ?.engine != nil && link.listening,
                      connected: link.hasPeer, frames: link.receivedFrames, loopback: io.loopback)
    }
}
