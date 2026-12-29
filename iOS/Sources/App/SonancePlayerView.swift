import AVFAudio
import SwiftUI
import UniformTypeIdentifiers

#if DEBUG
// Only the host's opt-in parity tests present the original EffectDeck editor.
extension EnvironmentValues {
    @Entry public var effectDeckTestPresentation: Binding<Bool>?
}
#endif

private struct EqualizerView: View {
    let session: EqualizerSession
    let showProUpgrade: Bool
    let onUpgrade: () -> Void
    let route: SonanceRouteSession?
    @State private var showingRouteHelp = false
    @State private var showingComparison = false
    @State private var pickingFile = false
    @State private var showingPresets = false
    @State private var showingHeadphoneCatalog = false
    @State private var showingCorrection = false
    @State private var showingProfile = false
    @State private var showingGuide = false
    @State private var workspace = AudioWorkspace.equalizer
    @State private var floatingCurve = FloatingCurve()
    @State private var popOut = false
    @State private var systemWindow = false
    @Environment(\.scenePhase) private var phase
    @AppStorage("player.controls.visible") private var showsPlayer = false
#if DEBUG
    @Environment(\.effectDeckTestPresentation) private var effectDeckTestPresentation
    @State private var didCheckPlaybackFixture = false
#endif

    private var player: PreviewPlayer { session.player }
    private var routed: Bool { route != nil && route?.state != .file }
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
                            if workspace == .live {
                                Button("Back to equalizer", systemImage: "chevron.left") { workspace = .equalizer }
                                    .frame(minHeight: 44)
                                    .accessibilityIdentifier("backToEQ")
                                LiveAudioView(active: receiving,
                                              waitingMessage: routed ? "Choose Sonance EQ in Control Center and play audio in your source app." : "Play a file in the audio player to see its levels.",
                                              read: readSignal, readMetrics: { routed ? nil : player.readRenderMetrics() },
                                              sourceLabel: routed ? (route?.meters.inputSelected == true ? "Route input" : "Before EQ") : "Post EQ",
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
                        MeterWindow(active: receiving, read: readSignal, close: closeVisualizer)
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
        .onChange(of: routed) { _, _ in
            if popOut { closeVisualizer() }
        }
        .task(id: popOut) {
            guard popOut else { return }
            // Show the draggable panel immediately. Only hide it once the
            // system has really presented PiP, including on the first tap.
            let deadline = ContinuousClock.now + .seconds(2)
            while !Task.isCancelled {
                let visible = routed ? route?.meters.visible == true : floatingCurve.isActive
                if visible {
                    if !systemWindow { systemWindow = true }
                } else if systemWindow {
                    closeVisualizer()
                    return
                } else if ContinuousClock.now >= deadline {
                    if routed { route?.meters.show(false) }
                    return
                }
                do { try await Task.sleep(for: .milliseconds(120)) } catch { return }
            }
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
        .sheet(isPresented: $showingComparison) {
            EqualizerComparison(hasReference: session.reference != nil,
                                listeningToReference: session.playingReference,
                                capture: session.captureReference, audition: session.auditionReference)
                .padding()
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showingGuide) {
            ListeningGuideView(hasRoute: route != nil)
                .tint(EqualizerEditor.accent)
        }
        .sheet(isPresented: $showingRouteHelp) {
            NavigationStack {
                List {
                    Section {
                        Label("Leave Sonance EQ open and swipe down from the top right to open Control Center.", systemImage: "1.circle")
                        Label("Tap the audio output icon in Now Playing and choose Sonance EQ.", systemImage: "2.circle")
                        Label("Resume playback in the source app. Return here to check for incoming audio.", systemImage: "3.circle")
                    }
                    Section("If playback returns to iPhone Speaker") {
                        Text("Some sessions, including SoundCloud playback, may reject Sonance EQ Audio. If iOS reports an unsupported source, use a different player or play a file from the More menu.")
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
        if session.playingReference {
            Button("Listening to A · Return to edits", systemImage: "arrow.uturn.backward") {
                session.auditionReference(false)
            }
            .frame(minHeight: 44)
            .accessibilityIdentifier("returnToEdits")
        }
        let preset = session.displayedPreset
        let isQuickPick = preset.builtIn && PlayerPreset.shortcuts.contains { $0.id == preset.name }
        EqualizerEditor(
            settings: Binding(get: { session.displayedSettings }, set: { updated in session.updateEQ { $0 = updated } }),
            selectedBand: Binding(get: { session.snapshot.selectedBand }, set: session.selectBand),
            sampleRate: player.sampleRate,
            onEditingChanged: session.editingChanged,
            playerTitle: preset.edited ? "\(preset.name) · Edited" : (isQuickPick ? "Drag a point to tune" : preset.name),
            listeningToReference: session.playingReference,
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
                            player.yieldToRoute()
                            showingRouteHelp = true
                        } label: {
                            Label("AirPlay", systemImage: "airplayaudio")
                                .labelStyle(.iconOnly)
                                .frame(width: 44, height: 44)
                        }
                        .accessibilityHint("Pauses file playback and shows how to select Sonance EQ in Control Center")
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

    private func closeVisualizer() {
        popOut = false
        systemWindow = false
        route?.meters.show(false)
        if floatingCurve.isActive { floatingCurve.toggle() }
    }

    private func moreMenu(_ scroll: ScrollViewProxy) -> some View {
        Menu {
            Button(popOut ? "Close pop-out visualizer" : "Pop-out visualizer",
                   systemImage: popOut ? "pip.exit" : "pip.enter") {
                if popOut {
                    closeVisualizer()
                } else {
                    popOut = true
                    if routed {
                        route?.meters.show(true)
                    } else if floatingCurve.isPossible {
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
                Button("A/B Compare", systemImage: "circle.lefthalf.filled") { showingComparison = true }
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
                        Text("Live levels show routed audio before the main EQ and file playback after EQ.")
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
