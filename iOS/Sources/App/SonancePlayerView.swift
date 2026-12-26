import AVFAudio
import SwiftUI
import UniformTypeIdentifiers

private struct EqualizerView: View {
    let session: EqualizerSession
    let showProUpgrade: Bool
    let onUpgrade: () -> Void
    let openEffects: (() -> Void)?
    @State private var showingComparison = false
    @State private var pickingFile = false
    @State private var showingPresets = false
    @State private var showingHeadphoneCatalog = false
    @State private var showingCorrection = false
    @State private var showingProfile = false
    @State private var showingGuide = false
    @State private var workspace = AudioWorkspace.equalizer
    @State private var floatingCurve = FloatingCurve()
    @AppStorage("player.visualizer.enabled") private var showsVisualizer = false
    @AppStorage("player.visualizer.style") private var visualizerStyle = PlayerVisualizerStyle.spectrum
#if DEBUG
    @State private var didCheckPlaybackFixture = false
#endif

    private var player: PreviewPlayer { session.player }

    var body: some View {
        NavigationStack {
            ScrollViewReader { scroll in
                VStack(spacing: 0) {
                    playerHeader(scroll)
                        .frame(maxWidth: 600)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 4)
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            PlayerEQStatus(session: session).id("playerTop")
                            if workspace == .live {
                                Button("Back to equalizer", systemImage: "chevron.left") { workspace = .equalizer }
                                    .frame(minHeight: 44)
                                    .accessibilityIdentifier("backToEQ")
                                LiveAudioView(active: player.state == .playing,
                                              waitingMessage: player.fileName.map { "\($0) is selected. Tap Play below to view its output." } ?? "Open audio, then tap Play to view its output.",
                                              read: player.readAnalysis, readMetrics: player.readRenderMetrics,
                                              onChooseAudio: { pickingFile = true })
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
                    FloatingPlayer(player: player, curve: floatingCurve) { pickingFile = true }
                        .frame(maxWidth: 600)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 6)
                }
                .background(Color(uiColor: .systemGroupedBackground))
                .toolbar(.hidden, for: .navigationBar)
            }
        }
#if DEBUG
        .onAppear { loadDebugPlaybackFixtureIfRequested() }
#endif
        .tint(EqualizerEditor.accent)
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
            ListeningGuideView()
                .tint(EqualizerEditor.accent)
        }
        .onChange(of: workspace) { _, current in floatingCurve.showSignal(current == .live) }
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
        if showsVisualizer {
            PlayerVisualizer(style: visualizerStyle, player: player)
        }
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
                RoutePickerButton().frame(width: 44, height: 44)
                Divider().frame(height: 18)
                moreMenu(scroll)
            }
            .padding(.horizontal, 4)
            .background(.background, in: Capsule())
        }
    }

    private func moreMenu(_ scroll: ScrollViewProxy) -> some View {
        Menu {
            if workspace == .equalizer {
                Menu {
                    Toggle("Show visualizer", isOn: Binding(get: { showsVisualizer }, set: { enabled in
                        showsVisualizer = enabled
                        if enabled { scroll.scrollTo("playerTop", anchor: .top) }
                    }))
                    Divider()
                    ForEach(PlayerVisualizerStyle.allCases, id: \.self) { choice in
                        Button {
                            visualizerStyle = choice
                            showsVisualizer = true
                            scroll.scrollTo("playerTop", anchor: .top)
                        } label: {
                            if showsVisualizer && visualizerStyle == choice {
                                Label(choice.title, systemImage: "checkmark")
                            } else {
                                Text(choice.title)
                            }
                        }
                        .accessibilityAddTraits(showsVisualizer && visualizerStyle == choice ? .isSelected : [])
                    }
                } label: {
                    Label("Visualizers", systemImage: "chart.bar.xaxis")
                    Text(showsVisualizer ? visualizerStyle.title : "Off")
                }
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
            if let openEffects {
                Divider()
                Button("Effects · Pauses file playback", systemImage: "point.3.connected.trianglepath.dotted", action: openEffects)
                    .accessibilityIdentifier("openEffects")
            }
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
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("Play a file") {
                    Label("Tap Open Audio and choose a mono or stereo file from Files.", systemImage: "1.circle")
                    Label("Tap Play, choose Flat, Bass Boost or Vocal, then drag a point to tune.", systemImage: "2.circle")
                    Label("EQ on means this file is being processed. Switch EQ off to compare. Choosing a preset turns it back on.", systemImage: "3.circle")
                }
                Section("See the sound") {
                    Text("In More → Visualizers, pick Spectrum, Waveform or Output levels. Show visualizer hides or restores the last choice. More → Live levels opens all three with render timing.")
                }
                Section("Listen to speech") {
                    Text("Open Presets to search everyday and speech curves. For headphone profiles, choose More → Headphones.")
                }
                Section("Use another audio app") {
                    Text("Add Sonance EQ as an effect in a compatible AUv3 host. Choose a speech curve from the host's Sonance Presets menu. The host controls its own effect settings.")
                    Text("The Sonance player does not receive other apps' audio directly. A separate compatible AUv3 host is needed. If an app says it can’t play through EffectDeck Audio, that app hasn’t supplied audio to the effect, so Sonance can’t process it.")
                        .foregroundStyle(.secondary)
                }
                Section("Play through CarPlay or Bluetooth") {
                    Text("Connect CarPlay or Bluetooth, open an audio file in Sonance, and start playback. Sonance applies its EQ to that file and sends the processed audio to the active iPhone output route.")
                    Text("This does not apply Sonance EQ to SoundCloud, Apple Music, or other apps playing their own audio. iOS doesn’t give Sonance a general-purpose system-wide audio tap or a supported way to chain another app’s audio through Sonance and then back out to CarPlay.")
                        .foregroundStyle(.secondary)
                }
                Section("Keep your sound") {
                    Text("Open Presets to save a sound. Use the ••• menu there to import or export. More → Headphones → Output Correction can apply a saved preset to a recognized output during Sonance file playback.")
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
    private let openEffects: (() -> Void)?

    @MainActor public static func pauseForEffects() {
        let player = EqualizerSession.shared.player
        if player.state == .playing { player.pause() }
        else if player.state == .starting { player.stop() }
    }

    public init(showProUpgrade: Bool = false, onUpgrade: @escaping () -> Void = {},
                openEffects: (() -> Void)? = nil) {
        self.showProUpgrade = showProUpgrade
        self.onUpgrade = onUpgrade
        self.openEffects = openEffects
        SonanceAppShortcuts.updateAppShortcutParameters()
    }

    public var body: some View {
        EqualizerView(session: session, showProUpgrade: showProUpgrade, onUpgrade: onUpgrade, openEffects: openEffects)
            .onChange(of: scenePhase) { _, phase in
                if phase == .background { session.checkpointForBackground() }
            }
    }
}
