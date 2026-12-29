import AudioToolbox
import AVFAudio
import Observation

/// The combined host owns the receiver. File playback must release that
/// engine synchronously before changing the shared AVAudioSession.
@MainActor @Observable
public final class SonanceRouteSession {
    public enum State: Equatable {
        case starting, ready, receiving, interrupted, unavailable, file
    }
    public private(set) var state: State = .starting
    @ObservationIgnored private var effect: AVAudioUnit?
    @ObservationIgnored private var parameters: AUParameterTree?
    @ObservationIgnored private let switchToFile: (Bool) -> Void
    @ObservationIgnored private var previousFrames: UInt64 = 0
    @ObservationIgnored private var lastInput: TimeInterval?

    public init(switchToFile: @escaping (Bool) -> Void) {
        self.switchToFile = switchToFile
    }

    public func prepare() async throws -> AVAudioUnit {
        let player = EqualizerSession.shared.player
        player.route = self
        if player.state != .idle { beginFile() }
        if let effect { return effect }
        let unit = try await AVAudioUnit.instantiate(with: MobileEQ.component, options: .loadOutOfProcess)
        try Task.checkCancellation()
        let parameters: AUParameterTree?
        if #available(iOS 27, *) {
            parameters = unit.withAUAudioUnit { $0.parameterTree }
        } else {
            parameters = unit.auAudioUnit.parameterTree
        }
        guard let tree = parameters else { throw CocoaError(.featureUnsupported) }
        player.settings.apply(to: tree)
        effect = unit
        self.parameters = tree
        return unit
    }

    func apply(_ settings: MobileEQSettings, previous: MobileEQSettings) {
        guard let tree = parameters else { return }
        settings.apply(to: tree, changedFrom: previous)
    }

    func beginFile() {
        guard state != .file else { return }
        state = .file
        lastInput = nil
        switchToFile(true)
    }

    func resumeRoute() {
        guard state == .file else { return }
        state = .starting
        switchToFile(false)
    }

    public func monitor(running: Bool, connected: Bool, frames: UInt64, loopback: Bool) {
        guard state != .file else { return }
        let now = ProcessInfo.processInfo.systemUptime
        defer { previousFrames = frames }
        if connected && frames > previousFrames { lastInput = now }
        let next: State
        if !running || loopback {
            next = .unavailable
        } else if let lastInput {
            next = connected && now - lastInput < 1.5 ? .receiving : .interrupted
        } else {
            next = .ready
        }
        if next != state { state = next }
    }
}
