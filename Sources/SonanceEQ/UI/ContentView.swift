import SwiftUI

struct ContentView: View {
    @Bindable var app: AppState
    @Environment(\.scenePhase) private var scenePhase
    @State private var defaultOutputName: String?
    @State private var showingListeningPreview = false
    @State private var showingBrowser = false
    @State private var showingPaywall = false
    @State private var showingMixer = false
    @State private var showingRecorder = false
    @State private var showingAnalytics = false

    /// Present the paywall and record the impression (top of the conversion funnel).
    private func presentPaywall() {
        app.license.paywallShown()
        showingPaywall = true
    }

    /// Run `action` if the feature is unlocked, otherwise present the paywall.
    private func requirePro(_ feature: ProFeature, _ action: () -> Void) {
        if app.license.shouldShowPaywall(for: feature) { presentPaywall() } else { action() }
    }

    var body: some View {
        VStack(spacing: 14) {
            header
            if app.permission.status == .denied || app.permissionRecoverySuggested { permissionBanner }
            listeningRow
            targetRow
            presetRow
            stereoRow
            ResponseCurveView(app: app)
            preampRow
            phaseRow
            if let message = app.errorMessage {
                ErrorBanner(message: message)
            }
            Divider()
            footer
        }
        .padding(22)
        .frame(minWidth: 560, idealWidth: 680, maxWidth: 760)
        .sheet(isPresented: $showingListeningPreview) { ListeningPreviewView() }
        .sheet(isPresented: $showingBrowser) { PresetBrowserView(app: app) }
        .sheet(isPresented: $showingPaywall) { ProPaywallSheet(app: app) }
        .sheet(isPresented: $showingMixer) { MixerView(app: app) }
        .sheet(isPresented: $showingRecorder) { RecorderView(app: app) }
        .sheet(isPresented: $app.showingAbout) { AboutView(updates: app.updates, journey: app.journey) }
        .sheet(isPresented: $showingAnalytics) { PurchaseAnalyticsView(app: app) }
        .onAppear(perform: openLaunchArgPanel)
        .task { await app.updates.check() }
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            app.permission.refresh()
            let output = await Task.detached(priority: .utility) { AudioDevices.defaultOutput()?.name }.value
            if !Task.isCancelled { defaultOutputName = output }
        }
    }

    /// Auto-present a panel from a launch argument (`--screen mixer|recorder`) for demos/screenshots.
    /// Routed through the same `requirePro` gate as the Mixer/Record buttons so this can't be used
    /// to open Pro-only panels without an entitlement (shows the paywall instead, same as a tap would).
    private func openLaunchArgPanel() {
        let args = CommandLine.arguments
        guard let i = args.firstIndex(of: "--screen"), i + 1 < args.count else { return }
        switch args[i + 1] {
        case "mixer": requirePro(.perAppEQ) { showingMixer = true }
        case "recorder": requirePro(.audioRecorder) { showingRecorder = true }
        default: break
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Sonance EQ").font(.title2.bold())
                Text(headerSubtitle)
                    .font(.caption)
                    .foregroundStyle(app.isAudioFlowing ? .green : .secondary)
                    .lineLimit(1)
            }
            Spacer()
            if app.license.isPro {
                Text("PRO").font(.caption2.bold())
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(.tint.opacity(0.2), in: Capsule())
            } else {
                Button { presentPaywall() } label: {
                    Label("Unlock Pro", systemImage: "lock.fill")
                }
                .controlSize(.small)
            }
            Toggle("Bypass", isOn: Binding(
                get: { app.bypassed },
                set: { app.bypassed = $0; app.pushSettings() }
            ))
            .toggleStyle(.switch)
            .disabled(!app.isRunning)
            .help("Pass audio through unprocessed for an A/B comparison")
            Button(LocalizedStringKey(app.isRunning ? "Stop" : "Start EQ")) { app.toggle() }
                .keyboardShortcut(.defaultAction)
                .controlSize(.large)
                .disabled(!app.isRunning && app.audioRouteFinishing)
        }
    }

    private var headerSubtitle: String {
        if app.isRunning && app.permissionRequestInFlight {
            return EQText.string("Waiting for Audio Capture permission…")
        }
        if app.isRunning {
            guard app.isAudioFlowing else { return EQText.string("Routing audio…") }
            if let preset = app.activePresetName { return EQText.format("Active · %@", preset) }
            return EQText.format("Active · %@", app.outputDeviceName)
        }
        if app.audioRouteFinishing { return EQText.string("Finishing audio routing…") }
        return app.activePresetName ?? EQText.string("Stopped")
    }

    private var listeningRow: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                if let output = app.isAudioFlowing ? app.outputDeviceName : defaultOutputName {
                    Label {
                        Text(EQText.format("Output: %@", output))
                    } icon: {
                        Image(systemName: "speaker.wave.2")
                    }
                    .lineLimit(1)
                    .help(output)
                }
                if !app.isRunning && app.audioRouteFinishing {
                    // The App Store build cannot preflight the system prompt. Core Audio
                    // may still own an in-flight request even after the user presses Stop.
                    Text("If macOS asks about Audio Capture, respond to the prompt. Wait for Start EQ to become available before retrying.")
                        .fixedSize(horizontal: false, vertical: true)
                        .task {
                            do { try await Task.sleep(for: .seconds(3)) } catch { return }
                            guard !Task.isCancelled, !app.isRunning, app.audioRouteFinishing else { return }
                            app.journey.observeStep(.stopStillPending)
                            await app.journey.flush()
                        }
                } else if !app.isRunning && app.permission.status != .denied && !app.permissionRecoverySuggested {
                    Text("macOS may ask for Audio Capture permission when you start EQ.")
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            Spacer()
            if app.canManageOutputPreset {
                Menu {
                    Button("Save EQ for this output") { requirePro(.outputPresets) { app.saveOutputPreset() } }
                    if app.hasSavedOutputPreset {
                        Button("Forget saved EQ") { app.forgetOutputPreset() }
                    }
                } label: {
                    Label("Output preset", systemImage: app.hasSavedOutputPreset ? "bookmark.fill" : "bookmark")
                }
                .controlSize(.small)
            }
            Button { showingListeningPreview = true } label: {
                Label("Preview EQ", systemImage: "play.circle")
            }
            .controlSize(.small)
        }
    }

    private var permissionBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.yellow)
            Text("Audio Capture permission is required to equalize system audio.")
                .font(.caption).fixedSize(horizontal: false, vertical: true)
            Spacer()
            Button("Open Settings") { app.openPrivacySettings() }
        }
        .padding(10)
        .background(.yellow.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
    }

    // MARK: Per-app target

    private var targetRow: some View {
        HStack(spacing: 8) {
            Image(systemName: "app.badge").foregroundStyle(.secondary)
            Text("Equalize").font(.caption).foregroundStyle(.secondary)
            if app.license.canUse(.perAppEQ) {
                Menu {
                    Button { app.setAllApps() } label: {
                        Label("All Apps", systemImage: app.eqTarget.isAllApps ? "checkmark" : "")
                    }
                    if !app.availableApps.isEmpty { Divider() }
                    ForEach(app.availableApps) { audioApp in
                        Button { app.toggleApp(audioApp.bundleID) } label: {
                            Label {
                                HStack(spacing: 4) {
                                    AudioAppIconView(audioApp: audioApp, size: 14)
                                    Text(audioApp.name)
                                }
                            } icon: {
                                if app.isAppSelected(audioApp.bundleID) { Image(systemName: "checkmark") }
                            }
                        }
                    }
                    Divider()
                    Button("Refresh list") { app.refreshApps() }
                } label: {
                    Text(app.targetLabel)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .onAppear { app.refreshApps() }
            } else {
                Button { presentPaywall() } label: {
                    Label("All Apps · per-app EQ is Pro", systemImage: "lock.fill")
                }
                .controlSize(.small)
            }
            Spacer()
            Button {
                requirePro(.perAppEQ) { showingMixer = true }
            } label: {
                Label("Mixer", systemImage: app.license.canUse(.perAppEQ) ? "slider.vertical.3" : "lock.fill")
            }
            .controlSize(.small)
            .help("Independent volume and output device per app")
            Button {
                requirePro(.audioRecorder) { showingRecorder = true }
            } label: {
                Label("Record", systemImage: app.license.canUse(.audioRecorder) ? "record.circle" : "lock.fill")
            }
            .controlSize(.small)
            .help("Record system or per-app audio to a file")
        }
    }

    // MARK: Presets

    private var presetRow: some View {
        HStack(spacing: 8) {
            ForEach(Presets.all) { preset in
                Button(LocalizedStringKey(preset.name)) {
                    app.apply(preset.bands)
                    if app.isAudioFlowing && !app.bypassed { app.journey.observeStep(.presetDuringFlow) }
                }
                    .controlSize(.small)
            }
            Spacer()
            Button {
                showingBrowser = true
            } label: {
                Label("Headphones", systemImage: "headphones")
            }
            .controlSize(.small)
        }
    }

    // MARK: Preamp

    private var preampRow: some View {
        HStack(spacing: 12) {
            Text("Preamp").font(.caption).frame(minWidth: 56, idealWidth: 100, alignment: .leading)
            Slider(
                value: Binding(get: { app.preampDb }, set: { app.preampDb = $0; app.pushSettings() }),
                in: -12...12
            )
            Text(String(format: "%+.1f dB", locale: Locale.current, app.preampDb))
                .font(.system(size: 11, design: .monospaced))
                .frame(width: 64, alignment: .trailing)
        }
    }

    // MARK: Stereo / Mid-Side

    private var stereoRow: some View {
        HStack(spacing: 8) {
            if app.midSideEnabled {
                Picker("", selection: Binding(get: { app.editTarget },
                                              set: { app.editTarget = $0 })) {
                    Text("Mid").tag(AppState.ChannelTarget.mid)
                    Text("Side").tag(AppState.ChannelTarget.side)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 130)
                Text(app.editTarget == .side ? EQText.string("Editing the Side (stereo width) channel") : EQText.string("Editing the Mid (center) channel"))
                    .font(.caption2).foregroundStyle(.secondary)
            }
            Spacer()
            Toggle(isOn: Binding(get: { app.midSideEnabled },
                                 set: { if app.license.canUse(.parametricEQ) { app.setMidSide($0) } else { presentPaywall() } })) {
                proLabel("Mid-Side", feature: .parametricEQ)
            }
            .toggleStyle(.switch)
            .controlSize(.small)
            .help("EQ the mono center and the stereo width with separate curves")
        }
    }

    /// A control label that shows a lock when its feature is gated.
    private func proLabel(_ title: String, feature: ProFeature) -> some View {
        HStack(spacing: 4) {
            Text(LocalizedStringKey(title))
            if !app.license.canUse(feature) {
                Image(systemName: "lock.fill").font(.caption2).foregroundStyle(.secondary)
            }
        }
    }

    // MARK: Phase mode

    private var phaseRow: some View {
        HStack(spacing: 8) {
            Toggle(isOn: Binding(get: { app.linearPhase },
                                 set: { if app.license.canUse(.parametricEQ) { app.setLinearPhase($0) } else { presentPaywall() } })) {
                proLabel("Linear Phase", feature: .parametricEQ)
            }
            .toggleStyle(.switch)
            .controlSize(.small)
            .help("Same EQ curve with zero phase distortion · adds a little latency")

            if app.linearPhase {
                Text(EQText.format("+%.0f ms latency", app.latencyMs))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text("System-wide · driverless")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
    }

    // MARK: Footer

    private var footer: some View {
        HStack {
            Button("Reset") { app.resetFlat() }
                .controlSize(.small)
            Button("Import…") { requirePro(.importExport) { app.importPreset() } }
                .controlSize(.small)
            Button("Export…") { requirePro(.importExport) { app.exportCurrentPreset() } }
                .controlSize(.small)
            Spacer()
            Button { showingAnalytics = true } label: { Image(systemName: "chart.bar.xaxis") }
                .buttonStyle(.borderless)
                .help("Purchase & diagnostics log — useful when reporting a problem")
            if let version = app.updates.availableVersion {
                Button { app.updates.openAppStore() } label: {
                    Label("Update", systemImage: "arrow.down.circle.fill")
                        .font(.caption2.bold())
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
                .help(EQText.format("Sonance EQ %@ is available in the Mac App Store", version))
                .accessibilityLabel(EQText.format("Update Sonance EQ to version %@", version))
            }
            SonanceSuiteMenu(current: .eq)
                .controlSize(.small)
            Button { app.showingAbout = true } label: { Image(systemName: "info.circle") }
                .buttonStyle(.borderless)
                .help("About Sonance EQ")
        }
    }
}
