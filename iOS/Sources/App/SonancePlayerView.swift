import AVFAudio
import MediaPlayer
import SwiftUI
import UniformTypeIdentifiers

#if DEBUG
// Only the host's opt-in parity tests present the original EffectDeck editor.
extension EnvironmentValues {
    @Entry public var effectDeckTestPresentation: Binding<Bool>?
}
#endif

// Let iOS adjust volume without writing the user's setting or presenting
// a second route picker that could move the source away from Sonance.
private struct SystemVolumeSlider: UIViewRepresentable {
    func makeUIView(context: Context) -> MPVolumeView {
        let view = MPVolumeView(frame: .zero)
        view.showsRouteButton = false
        return view
    }
    func updateUIView(_ view: MPVolumeView, context: Context) {}
}

private struct ReceiverOutputSection: View {
    let route: SonanceRouteSession
    @State private var failed = false

    var body: some View {
        Section {
            Label(route.outputName ?? "No output", systemImage: "speaker.wave.2")
                .accessibilityIdentifier("currentPlaybackOutput")
            if route.controlsOutput {
                if let level = route.routePercent {
                    LabeledContent("Sonance volume", value: level == 101 ? "Muted" : "\(level)%")
                        .accessibilityIdentifier("sonanceVolume")
                }
                if let percent = route.systemPercent {
                    VStack(alignment: .leading, spacing: 8) {
                        LabeledContent("System volume", value: "\(percent)%")
                        #if !targetEnvironment(simulator)
                        SystemVolumeSlider().frame(height: 32)
                        #endif
                    }
                }
                if let warning = route.levelWarning {
                    Text(warning).font(.subheadline).foregroundStyle(.secondary)
                }
            } else if route.outputReleased {
                Text(route.waitingForSource
                     ? "The receiver is connected. Start playback in your music app."
                     : "Select Sonance EQ in Control Center and start playback to adjust the output.")
                    .font(.subheadline).foregroundStyle(.secondary)
                    .accessibilityIdentifier("outputReleased")
            }
            if route.waitingForOutput {
                Text("Output muted. Reconnect your headphones or car, or choose the speaker.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        } header: {
            Text("Current output")
        }
        Section {
            Button { choose(.none) } label: {
                Label("Automatic", systemImage: "headphones")
            }
            .accessibilityIdentifier("automaticOutput")
            Button { choose(.speaker) } label: {
                Label("Use iPhone Speaker", systemImage: "iphone")
            }
            .accessibilityIdentifier("speakerOutput")
        } header: {
            Text("Sonance EQ output")
        } footer: {
            Text("Automatic follows the output iOS chooses, including Bluetooth or CarPlay. The speaker choice lasts until the route changes. Keep Sonance EQ selected in Control Center to keep applying EQ.")
        }
        .disabled(!route.controlsOutput)
        .alert("Couldn’t switch output", isPresented: $failed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Check the connected device and try again when the receiver is ready.")
        }
    }

    private func choose(_ port: AVAudioSession.PortOverride) {
        do { try route.selectOutput(port) }
        catch { failed = true }
    }
}

private struct EqualizerView: View {
    let session: EqualizerSession
    let showProUpgrade: Bool
    let onUpgrade: () -> Void
    let route: SonanceRouteSession?
    @State private var showingRouteHelp = false
    @State private var pickingFile = false
    @State private var showingPresets = false
    @State private var showingHeadphoneCatalog = false
    @State private var showingCorrection = false
    @State private var showingProfile = false
    @State private var showingGuide = false
    @State private var workspace = AudioWorkspace.equalizer
    @State private var floatingCurve = FloatingCurve()
    @State private var filePopOut = false
    @Environment(\.scenePhase) private var phase
    @AppStorage("player.controls.visible") private var showsPlayer = false
#if DEBUG
    @Environment(\.effectDeckTestPresentation) private var effectDeckTestPresentation
    @State private var didCheckPlaybackFixture = false
#endif

    private var player: PreviewPlayer { session.player }
    private var routed: Bool { route != nil && route?.state != .file }
    private var routeWindow: RouteVisualizerPresentation { route?.visualizer ?? .off }
    private var popOut: Bool { routed ? routeWindow != .off : filePopOut }
    private var systemWindow: Bool { routed ? routeWindow == .pictureInPicture : floatingCurve.isActive }
    private var receiving: Bool { routed ? route?.state == .receiving : player.state == .playing }
    private var needsMeter: Bool {
        routed && phase == .active && (workspace == .live || (popOut && !systemWindow))
    }
    private func readSignal() -> AudioAnalysisFrame? {
        routed ? route?.readAnalysis() : player.readAnalysis()
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { scroll in
                VStack(spacing: 0) {
                    playerHeader(scroll)
                        .frame(maxWidth: 600)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 4)
                    FloatingPlayer(player: player, curve: floatingCurve) { pickingFile = true }
                        .frame(maxWidth: 600)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 6)
                        .frame(height: showsPlayer ? nil : 0, alignment: .top)
                        .clipped()
                        .allowsHitTesting(showsPlayer)
                        .accessibilityHidden(!showsPlayer)
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            PlayerEQStatus(session: session, route: route).id("playerTop")
                            if let route, route.waitingForOutput {
                                Button("Play on iPhone", systemImage: "speaker.wave.2", action: route.usePhone)
                                    .buttonStyle(.bordered)
                                    .accessibilityIdentifier("usePhoneOutput")
                            }
                            if workspace == .live {
                                Button("Back to equalizer", systemImage: "chevron.left") { workspace = .equalizer }
                                    .frame(minHeight: 44)
                                    .accessibilityIdentifier("backToEQ")
                                LiveAudioView(active: receiving,
                                              waitingMessage: routed ? "Choose Sonance EQ in Control Center and play audio in your source app." : "Play a file in the audio player to see its levels.",
                                              read: readSignal, readMetrics: { routed ? nil : player.readRenderMetrics() },
                                              sourceLabel: routed && route?.meters.inputSelected == true ? "Route input" : "Post EQ",
                                              onChooseAudio: { showsPlayer = true; pickingFile = true })
                            } else {
                                editor
                            }
                        }
                        .frame(maxWidth: 600)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity)
                    }
                    .id(workspace)
                }
                .background(Color(uiColor: .systemGroupedBackground))
                .overlay {
                    if popOut && !systemWindow {
                        MeterWindow(active: receiving, read: readSignal,
                                    retryPiP: routeWindow == .requestingPictureInPicture ? retryPiP : nil,
                                    close: closeVisualizer)
                    }
                }
                .overlay(alignment: .topLeading) {
                    if floatingCurve.isSupported && !routed {
                        FloatingCurvePreview(player: player, curve: floatingCurve)
                            .frame(width: 2, height: 2)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
                .toolbar(.hidden, for: .navigationBar)
            }
        }
#if DEBUG
        .onAppear { loadDebugPlaybackFixtureIfRequested() }
#endif
        .tint(EqualizerEditor.accent)
        .onChange(of: needsMeter, initial: true) { _, enabled in route?.meters.monitor(enabled) }
        .onChange(of: routed) { _, isRouted in
            if isRouted && filePopOut { closeFileVisualizer() }
        }
        .onChange(of: floatingCurve.isActive) { wasActive, active in
            if wasActive && !active { filePopOut = false }
        }
        .sheet(isPresented: $showingPresets) {
            PresetLibraryView(library: session.presets, session: session)
                .tint(EqualizerEditor.accent)
        }
        .sheet(isPresented: $showingHeadphoneCatalog) {
            AutoEqCatalogView(session: session)
                .tint(EqualizerEditor.accent)
        }
        .sheet(isPresented: $showingCorrection) {
            OutputCorrectionView(session: session)
                .tint(EqualizerEditor.accent)
        }
        .sheet(isPresented: $showingProfile) {
            HeadphoneProfileView(session: session)
                .tint(EqualizerEditor.accent)
        }
        .sheet(isPresented: $showingGuide) {
            ListeningGuideView(hasRoute: route != nil)
                .tint(EqualizerEditor.accent)
        }
        .sheet(isPresented: $showingRouteHelp) {
            NavigationStack {
                List {
                    if routed, let route {
                        ReceiverOutputSection(route: route)
                    } else {
                        Section("Current output") {
                            Label(player.outputName ?? PlaybackDestination.current ?? "No output",
                                  systemImage: "speaker.wave.2")
                                .accessibilityIdentifier("currentPlaybackOutput")
                            Text("Choose your device in Control Center during file playback.")
                            Button("Pause file and start receiver") { player.yieldToRoute() }
                                .accessibilityIdentifier("switchToReceiver")
                        }
                    }
                    Section("Audio from another app") {
                        Label("Open Control Center and tap the audio output icon in Now Playing.", systemImage: "1.circle")
                        Label("Choose Sonance EQ, then resume playback in your music app.", systemImage: "2.circle")
                        Label("Check for Receiving audio and the output name in Sonance EQ.", systemImage: "3.circle")
                    }
                    Section("Unable to Connect") {
                        Text("Choose iPhone Speaker and pause playback. Keep the Sonance EQ editor open, wait for EQ ready, then select Sonance EQ in Control Center and press Play.")
                        Text("If iOS says the player is unsupported, use a different player or open a file from the More menu.")
                        if let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String {
                            Text("Sonance EQ build \(build) · Use the same build of Sonance EQ Route.")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                }
                .navigationTitle("Sonance EQ routing")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { showingRouteHelp = false } } }
            }
            .presentationDetents([.medium, .large])
        }
        .fileImporter(isPresented: $pickingFile, allowedContentTypes: [.audio]) { result in
            switch result {
            case .success(let url): player.select(url)
            case .failure: player.error = "The audio file couldn’t be opened."
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { notification in
            Task { @MainActor in player.handleInterruption(notification) }
        }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.routeChangeNotification)) { notification in
            Task { @MainActor in player.handleRouteChange(notification) }
        }
        .onReceive(NotificationCenter.default.publisher(for: .AVAudioEngineConfigurationChange)) { notification in
            Task { @MainActor in player.handleConfigurationChange(notification) }
        }
        .modifier(AudioSessionLifecycleObserver(player: player))
    }

#if DEBUG
    private func loadDebugPlaybackFixtureIfRequested() {
        guard !didCheckPlaybackFixture else { return }
        didCheckPlaybackFixture = true
        guard ProcessInfo.processInfo.arguments.contains("--sonance-ui-test-playback-fixture"),
              let fixture = Bundle.main.url(forResource: "SonanceBackgroundVerification", withExtension: "wav") else {
            return
        }
        player.select(fixture)
    }
#endif

    @ViewBuilder private var editor: some View {
        QuickPicks(session: session) { showingPresets = true }
        let preset = session.displayedPreset
        let isQuickPick = preset.builtIn && PlayerPreset.shortcuts.contains { $0.id == preset.name }
        EqualizerEditor(
            settings: Binding(get: { session.displayedSettings }, set: { updated in session.updateEQ { $0 = updated } }),
            selectedBand: Binding(get: { session.snapshot.selectedBand }, set: session.selectBand),
            sampleRate: player.sampleRate,
            onEditingChanged: session.editingChanged,
            playerTitle: preset.edited ? "\(preset.name) · Edited" : (isQuickPick ? "Drag a point to tune" : preset.name),
            canUndo: session.canUndo, canRedo: session.canRedo,
            onUndo: session.undo, onRedo: session.redo
        )
        if let message = session.storageMessage {
            Text(message).font(.footnote).foregroundStyle(.secondary)
        }
    }

    private func playerHeader(_ scroll: ScrollViewProxy) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "waveform")
                .font(.title3.weight(.semibold))
                .foregroundStyle(Color(red: 0.65, green: 0.78, blue: 1))
                .frame(width: 34, height: 34)
                .background(Color(red: 0.07, green: 0.10, blue: 0.19), in: RoundedRectangle(cornerRadius: 10))
                .accessibilityHidden(true)
            Text("Sonance EQ")
                .font(.title2.bold())
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            HStack(spacing: 0) {
                if route != nil {
                    // An embedded system picker joins the shared output context.
                    // The receiver must stay on the physical playback device.
                    HStack {
                        Button {
                            showingRouteHelp = true
                        } label: {
                            Label("AirPlay", systemImage: "airplayaudio")
                                .labelStyle(.iconOnly)
                                .frame(width: 44, height: 44)
                        }
                        .accessibilityHint("Change the speaker output or check your audio connection")
                    }
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("sonanceRoutePicker")
                } else {
                    RoutePickerButton().frame(width: 44, height: 44)
                }
                Divider().frame(height: 18)
                moreMenu(scroll)
            }
            .padding(.horizontal, 4)
            .background(.background, in: Capsule())
        }
    }

    private func retryPiP() {
        route?.showVisualizer(true)
    }

    private func closeFileVisualizer() {
        filePopOut = false
        if floatingCurve.isActive { floatingCurve.toggle() }
    }

    private func closeVisualizer() {
        if routed { route?.showVisualizer(false) }
        else { closeFileVisualizer() }
    }

    private func moreMenu(_ scroll: ScrollViewProxy) -> some View {
        Menu {
            Button(popOut ? "Close pop-out visualizer" : "Pop-out visualizer",
                   systemImage: popOut ? "pip.exit" : "pip.enter") {
                if popOut {
                    closeVisualizer()
                } else if routed {
                    route?.showVisualizer(true)
                } else {
                    filePopOut = true
                    if floatingCurve.isPossible {
                        floatingCurve.showSignal(true)
                        if !floatingCurve.isActive { floatingCurve.toggle() }
                    }
                }
            }
            .accessibilityIdentifier("popOutVisualizer")
            Button(showsPlayer ? "Hide audio player" : "Show audio player",
                   systemImage: showsPlayer ? "rectangle.compress.vertical" : "folder") {
                showsPlayer.toggle()
            }
            .accessibilityIdentifier("toggleAudioPlayer")
            if workspace == .equalizer {
                Button("Live levels", systemImage: "waveform") { workspace = .live }
                    .accessibilityIdentifier("liveLevels")
                Menu("Headphones", systemImage: "headphones") {
                    Button("Output Correction") { showingCorrection = true }
                        .accessibilityIdentifier("outputCorrection")
                    Button("Headphone Correction Library") { showingHeadphoneCatalog = true }
                    Button("Headphone Profile Assistant") { showingProfile = true }
                }
                Button("Advanced controls", systemImage: "slider.horizontal.3") {
                    withAnimation { scroll.scrollTo("advanced", anchor: .bottom) }
                }
            } else {
                Button("Equalizer", systemImage: "slider.horizontal.3") { workspace = .equalizer }
            }
            if player.state == .playing || player.state == .paused || floatingCurve.isActive {
                Menu("Playback options", systemImage: "play.circle") {
                    PlaybackOptions(player: player, curve: floatingCurve)
                }
            }
            Button("Getting Started", systemImage: "questionmark.circle") { showingGuide = true }
                .accessibilityIdentifier("gettingStarted")
            if showProUpgrade {
                Button("Sonance EQ Pro", systemImage: "sparkles", action: onUpgrade)
                    .accessibilityIdentifier("sonanceProUpgrade")
            }
            #if DEBUG
            if let effectDeckTestPresentation {
                Divider()
                Button("Effects · Pauses file playback") {
                    player.yieldToRoute()
                    effectDeckTestPresentation.wrappedValue = true
                }
                .accessibilityIdentifier("openEffects")
            }
            #endif
        } label: {
            Label("More", systemImage: "ellipsis").labelStyle(.iconOnly)
                .frame(width: 44, height: 44)
        }
        .accessibilityIdentifier("playerMore")
    }
}

private struct AudioSessionLifecycleObserver: ViewModifier {
    let player: PreviewPlayer

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 27.0, *) {
            content
                .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.didBecomeInactiveNotification)) { notification in
                    Task { @MainActor in player.handleSystemDeactivation(notification) }
                }
                .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.resumptionRecommendationNotification)) { notification in
                    Task { @MainActor in player.handleResumptionRecommendation(notification) }
                }
        } else {
            content
        }
    }
}

private struct ListeningGuideView: View {
    let hasRoute: Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("Play a file") {
                    Label("In More, choose Show audio player. Tap Open Audio and choose a mono or stereo file from Files.", systemImage: "1.circle")
                    Label("Tap Play, choose Flat, Bass Boost or Vocal, then drag a point to tune.", systemImage: "2.circle")
                    Label("EQ on means this file is being processed. Switch EQ off to compare. Choosing a preset turns it back on.", systemImage: "3.circle")
                }
                Section("See the sound") {
                    Text("Choose More → Pop-out visualizer to float the meters. If Picture in Picture is unavailable, drag the smaller window inside Sonance EQ. Live levels shows the spectrum, waveform and peaks.")
                    if hasRoute {
                        Text("Select Sonance EQ in Control Center and start playback in your music app. Once Sonance shows Receiving audio, open the pop-out and switch back to your music. Tap the Picture in Picture icon on the small window to retry if needed.")
                        Text("Live levels measure the signal after EQ, before system volume.")
                    }
                }
                Section("Listen to speech") {
                    Text("Open Presets to search everyday and speech curves. For headphone profiles, choose More → Headphones.")
                }
                Section("Use another audio app") {
                    Text("Add Sonance EQ as an effect in a compatible AUv3 host. Choose a speech curve from the host's Sonance Presets menu. The host controls its own effect settings.")
                    if hasRoute {
                        Text("For the experimental route, use the output picker in Control Center. Choose Sonance EQ and check the main screen for incoming audio. Availability depends on the source app and iOS.")
                    }
                }
                Section("Play through CarPlay or Bluetooth") {
                    Text("Connect CarPlay or Bluetooth, open an audio file in Sonance, and start playback. Sonance applies its EQ to that file and sends the processed audio to the active iPhone output route.")
                    Text("For audio from another app, check the selected output in Control Center. Source support varies. Selecting a different output can disconnect Sonance EQ.")
                        .foregroundStyle(.secondary)
                }
                Section("Keep your sound") {
                    Text("Tap Presets to load a sound. Pro lets you save your own, import Sonance JSON or AutoEq text files, and export a preset or your entire library.")
                }
                Section("Use Siri or Shortcuts") {
                    Text("Say “Enable EQ bypass in Sonance EQ” to hear the selected file without EQ, or “Disable EQ bypass in Sonance EQ” to restore your saved curve.")
                    Text("These actions change the standalone Sonance player. They do not control audio in another app.")
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Getting Started")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}


public struct SonancePlayerView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var session = EqualizerSession.shared
    private let showProUpgrade: Bool
    private let onUpgrade: () -> Void
    private let route: SonanceRouteSession?

    public init(showProUpgrade: Bool = false, onUpgrade: @escaping () -> Void = {},
                route: SonanceRouteSession? = nil) {
        self.route = route
        self.showProUpgrade = showProUpgrade
        self.onUpgrade = onUpgrade
        SonanceAppShortcuts.updateAppShortcutParameters()
    }

    public var body: some View {
        EqualizerView(session: session, showProUpgrade: showProUpgrade, onUpgrade: onUpgrade, route: route)
            .onChange(of: scenePhase) { _, phase in
                if phase == .background { session.checkpointForBackground() }
            }
    }
}
