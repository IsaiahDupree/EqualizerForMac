import AudioToolbox
import AVFAudio
import Observation

/// A pending system window keeps the in-app meters visible until AVKit takes over.
public enum RouteVisualizerPresentation {
    case off, inApp, requestingPictureInPicture, pictureInPicture
}

/// The host supplies EffectDeck's existing stereo ring and Mini Meters PiP.
/// Both readers have independent cursors. Neither changes the playback graph.
@MainActor public protocol SonanceRouteMeters: AnyObject {
    func prepare()
    func show(_ enabled: Bool)
    var presentation: RouteVisualizerPresentation { get }
    var inputSelected: Bool { get }
    func monitor(_ enabled: Bool)
    func read(into stereo: inout [Float]) -> Double?
}

/// The combined host owns the receiver. File playback must release that
/// engine synchronously before changing the shared AVAudioSession.
@MainActor @Observable
public final class SonanceRouteSession {
    public enum State: Equatable {
        case starting, ready, receiving, interrupted, unavailable, file
    }
    public private(set) var state: State = .starting
    public let meters: SonanceRouteMeters
    private(set) var outputName: String?
    private(set) var waitingForOutput = false
    @ObservationIgnored let usePhone: () -> Void

    // This is the receiver's own audio session. A shared picker would move
    // the source app away from the Sonance MediaDevice.
    func selectOutput(_ port: AVAudioSession.PortOverride) throws {
        let session = AVAudioSession.sharedInstance()
        guard state != .file, session.category == .playAndRecord else {
            throw CocoaError(.featureUnsupported)
        }
        try session.overrideOutputAudioPort(port)
        if port == .speaker { usePhone() }
        outputName = PlaybackDestination.current
    }
    public private(set) var visualizer: RouteVisualizerPresentation = .off

    func showVisualizer(_ enabled: Bool) {
        meters.show(enabled)
        visualizer = meters.presentation
    }

    @ObservationIgnored private var analysis: AudioAnalysisMonitor?
    @ObservationIgnored private var stereo = [Float](repeating: 0, count: 2 * Int(SonanceAnalysisFrameCount))
    @ObservationIgnored private var effect: AVAudioUnit?
    @ObservationIgnored private var parameters: AUParameterTree?
    @ObservationIgnored private let switchToFile: (Bool) -> Void
    @ObservationIgnored private var previousFrames: UInt64 = 0
    @ObservationIgnored private var lastInput: TimeInterval?

    public init(meters: SonanceRouteMeters, usePhone: @escaping () -> Void,
                switchToFile: @escaping (Bool) -> Void) {
        self.usePhone = usePhone
        self.meters = meters
        self.switchToFile = switchToFile
    }

    func readAnalysis() -> AudioAnalysisFrame? {
        guard state == .receiving, let rate = meters.read(into: &stereo) else { return nil }
        if analysis == nil { analysis = AudioAnalysisMonitor() }
        return analysis?.read(stereo: stereo, rate: rate)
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
        showVisualizer(false)
        meters.monitor(false)
        outputName = nil
        waitingForOutput = false
        state = .file
        lastInput = nil
        previousFrames = 0
        analysis?.reset()
        switchToFile(true)
    }

    func resumeRoute() {
        guard state == .file else { return }
        state = .starting
        switchToFile(false)
    }

    public func monitor(running: Bool, connected: Bool, frames: UInt64, loopback: Bool,
                        waitingForOutput: Bool) {
        guard state != .file else { return }
        let destination = loopback ? nil : PlaybackDestination.current
        if outputName != destination { outputName = destination }
        if self.waitingForOutput != waitingForOutput { self.waitingForOutput = waitingForOutput }
        // Sample AVKit alongside the receiver. A delayed start or a temporary
        // suspension is not a request to switch the visualizer off.
        let presentation = meters.presentation
        if visualizer != presentation { visualizer = presentation }
        let now = ProcessInfo.processInfo.systemUptime
        defer { previousFrames = frames }
        // A new socket is not evidence of playback. The receiver counts
        // only this peer's frames, including silence sent at zero volume.
        let next: State
        if !running || loopback {
            next = .unavailable
        } else if !connected || frames == 0 {
            next = lastInput == nil ? .ready : .interrupted
        } else if frames != previousFrames {
            lastInput = now
            next = .receiving
        } else if state == .receiving, let lastInput, now - lastInput < 1.5 {
            next = .receiving
        } else {
            next = lastInput == nil ? .ready : .interrupted
        }
        if state == .receiving && next != .receiving { analysis?.reset() }
        if next != state { state = next }
    }
}
