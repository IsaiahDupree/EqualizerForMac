import Combine
import SonanceEQPlayer
import SwiftUI
import AVKit
import Accelerate
import Synchronization

// The AU outputs 48 kHz stereo even when the mixer feeds a mono speaker.
// Accumulate only a peak for status. The ring copies audio only for live meters.
enum SonanceRouteTap {
    private static let peak = Atomic<UInt32>(0)

    static func install(on unit: AVAudioUnit) throws {
        peak.store(0, ordering: .relaxed)
        try unit.installAudioTap(onBus: 0, bufferSize: 1024, format: nil) { buffer, _ in
            let frames = buffer.frameLength
            guard frames > 0, buffer.format.channelCount == 2, !buffer.format.isInterleaved,
                  case .float(let l) = buffer.channelData(0), case .float(let r) = buffer.channelData(1)
            else { return }
            l.withUnsafeBufferPointer { left in
                r.withUnsafeBufferPointer { right in
                    guard let a = left.baseAddress, let b = right.baseAddress else { return }
                    SonanceMeterWriteStereo(Int32(ET_METER_TAP_OUTPUT), a, b, UInt32(frames))
                    var lMax: Float = 0, rMax: Float = 0
                    vDSP_maxmgv(a, 1, &lMax, vDSP_Length(frames))
                    vDSP_maxmgv(b, 1, &rMax, vDSP_Length(frames))
                    // Zero denotes no callback. Positive float bits sort by magnitude.
                    let value = max(lMax, rMax)
                    if value.isFinite { _ = peak.max(value.bitPattern + 1, ordering: .relaxed) }
                }
            }
        }
    }

    static func takePeak() -> Float? {
        let value = peak.exchange(0, ordering: .relaxed)
        return value == 0 ? nil : Float(bitPattern: value - 1)
    }
}

@MainActor
private final class RouteMeters: SonanceRouteMeters {
    private var pip: ETPiPVisualizer { .shared }
    private let output = Int32(ET_METER_TAP_OUTPUT)
    private var monitoring = false
    private var firstFrame: UInt64 = 0
    private var lastEnd: UInt64 = 0
    private var lastUpdate: TimeInterval = 0

    func prepare() { pip.prepare() }
    private var inAppOnly = false
    var presentation: RouteVisualizerPresentation {
        if inAppOnly { return .inApp }
        guard pip.selected != nil else { return .off }
        return pip.sonanceVisible ? .pictureInPicture : .requestingPictureInPicture
    }
    var inputSelected: Bool { pip.point == Int32(ET_METER_TAP_INPUT) }

    func show(_ enabled: Bool) {
        inAppOnly = enabled && !AVPictureInPictureController.isPictureInPictureSupported()
        if enabled {
            guard !inAppOnly else { return }
            pip.select(output)
        } else if pip.selected != nil || pip.point != nil || pip.sonanceVisible {
            pip.select(nil)
        }
    }

    func monitor(_ enabled: Bool) {
        if enabled && !monitoring {
            _ = ETMeterTap_Read(0, nil, 0, &firstFrame)
            lastEnd = firstFrame
            lastUpdate = 0
        }
        monitoring = enabled
        if pip.point == nil {
            ETMeterTap_SetPoint(enabled ? output : Int32(ET_METER_TAP_OFF))
        }
    }

    func read(into stereo: inout [Float]) -> Double? {
        guard monitoring else { return nil }
        // PiP releases its tap on dismissal. Keep Live Audio independent.
        if pip.point == nil { ETMeterTap_SetPoint(output) }
        let frames = UInt32(stereo.count / 2)
        var end: UInt64 = 0
        guard ETMeterTap_Read(firstFrame, &stereo, frames, &end) == frames else { return nil }
        let now = ProcessInfo.processInfo.systemUptime
        if end != lastEnd { lastEnd = end; lastUpdate = now }
        return now - lastUpdate < 0.25 ? AudioIO.shared.sampleRate : nil
    }
}

/// Keep the receiver running while the editor is visible, including when
/// Control Center covers it.
struct SonanceRouteHost: View {
    let showProUpgrade: Bool
    let onUpgrade: () -> Void
    @Environment(\.scenePhase) private var scenePhase
    #if DEBUG
    @State private var showingEffects = false
    #endif
    @State private var prepared = false
    @State private var route = SonanceRouteSession(meters: RouteMeters(), usePhone: {
        AudioIO.shared.playOnPhone()
    }) { playing in
        AudioIO.shared.setSonancePlayerActive(playing)
    }
    private let clock = Timer.publish(every: 0.3, on: .main, in: .common).autoconnect()

    var body: some View {
        SonancePlayerView(showProUpgrade: showProUpgrade, onUpgrade: onUpgrade, route: route)
        .task {
            route.meters.prepare()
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
            if prepared && managesReceiver && route.state != .file {
                // A listener may have become defunct while suspended. Check
                // immediately on return or Control Center, before the 5s probe.
                if phase != .background { ETLinkReceiver.shared.sonanceCheckListener() }
                AudioIO.shared.setBackground(phase == .background)
            }
        }
        #if DEBUG
        .environment(\.effectDeckTestPresentation,
                     ProcessInfo.processInfo.arguments.contains("--sonance-ui-test-effects") ? $showingEffects : nil)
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
        #endif
    }

    private var managesReceiver: Bool {
        #if DEBUG
        // PipelineView owns its own timer while the parity test visits it.
        if showingEffects { return false }
        #endif
        return true
    }

    private func refresh() {
        guard prepared, route.state != .file else { return }
        let io = AudioIO.shared
        if managesReceiver { io.tick() }
        let link = ETLinkReceiver.shared
        route.monitor(listening: link.listening && io.sonanceEQ != nil,
                      running: io.running && io.sonanceEQ?.engine != nil,
                      ownsOutput: io.ownsSonanceOutput, routePercent: Int(link.sonanceRoutePercent),
                      peak: SonanceRouteTap.takePeak(),
                      connected: link.hasPeer, frames: link.sonancePeerFrames, loopback: io.loopback,
                      waitingForOutput: io.waitingForOutput)
    }
}
