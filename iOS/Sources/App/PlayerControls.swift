import SwiftUI

struct PlayerEQStatus: View {
    let session: EqualizerSession
    let route: SonanceRouteSession?
    private var player: PreviewPlayer { session.player }
    private var enabled: Bool { !session.displayedSettings.bypassed }
    @Environment(\.scenePhase) private var scenePhase
    @State private var activity = EQActivity.Status.checking

    private struct MonitorID: Equatable {
        let monitoring: Bool
        let output: PlaybackOutput?
    }

    private var monitor: MonitorID {
        MonitorID(monitoring: enabled && scenePhase == .active && player.state == .playing,
                  output: player.currentOutput)
    }

    private var status: (title: String, detail: String, color: Color) {
        if let state = route?.state, state != .file {
            if route?.waitingForOutput == true {
                return ("Output muted", "Reconnect your headphones or car to listen.", .orange)
            }
            if route?.waitingForSource == true {
                return (state == .interrupted ? "Audio stopped" : "Waiting for audio",
                        "Press Play in your music app", EqualizerEditor.accent)
            }
            switch state {
            case .starting: return ("Starting receiver", "Preparing Sonance EQ…", EqualizerEditor.accent)
            case .ready: return (enabled ? "EQ ready" : "EQ off", "Select Sonance EQ in Control Center", EqualizerEditor.accent)
            case .receiving: return (enabled ? "Receiving audio" : "EQ off", "Audio is arriving through Sonance EQ", enabled ? .green : .secondary)
            case .interrupted: return ("Audio stopped", "Check playback and the output in Control Center", .orange)
            case .unavailable: return ("Check audio route", "Tap AirPlay for routing help", .orange)
            case .file: break
            }
        }
        let correction = player.currentOutput.flatMap { session.correction(for: $0) }?.enabled == true
        guard enabled else {
            if player.state == .playing {
                return ("EQ off", correction ? "Output correction still on" : "Playing without the main EQ", .secondary)
            }
            return ("EQ off", "Turn on EQ or choose a preset", .secondary)
        }
        switch player.state {
        case .idle:
            return ("EQ ready", player.fileName == nil ? "Open audio to hear your EQ" : "Tap Play to hear your EQ", EqualizerEditor.accent)
        case .starting: return ("Starting EQ", "Preparing audio…", EqualizerEditor.accent)
        case .paused: return ("EQ paused", "Tap Play to resume", .secondary)
        case .playing:
            switch activity {
            case .checking: return ("Checking audio", "Waiting for the EQ signal…", EqualizerEditor.accent)
            case .stalled: return ("Check audio", "Pause and resume to retry", .orange)
            case .processing:
                let settings = session.displayedSettings
                let flat = settings.preamp == 0 && !settings.midSideEnabled &&
                    settings.bands.allSatisfy { !$0.enabled || ($0.type.usesGain && $0.gain == 0) }
                let detail = flat ? "Flat · No tone change" : "Processing this file"
                return ("EQ on", correction ? "Processing file + output correction" : detail, .green)
            }
        }
    }

    var body: some View {
        let label = status
        let warning = route?.levelWarning
        let output = route?.state == .receiving && route?.waitingForOutput != true
            ? route?.outputName : (activity == .processing || !enabled ? player.outputName : nil)
        Toggle(isOn: Binding(get: { enabled }, set: { session.setEQBypass(!$0) })) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Circle().fill(warning == nil ? label.color : Color.orange).frame(width: 10, height: 10)
                    Text(warning == nil ? label.title : "Check volume").font(.headline)
                }
                Text(warning ?? output.map { "Output · " + $0 } ?? label.detail)
                    .font(.subheadline).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityLabel([label.title, warning ?? label.detail, output.map { "Output " + $0 }]
            .compactMap { $0 }.joined(separator: ". "))
        .accessibilityIdentifier("enableEQ")
        .tint(.green)
        .padding(.horizontal, 16).padding(.vertical, 11)
        .background(.background, in: RoundedRectangle(cornerRadius: 18))
        .task(id: monitor) {
            activity = .checking
            guard monitor.monitoring else { return }
            var samples = EQActivity()
            while !Task.isCancelled {
                let next = samples.observe(player.activeEQBlocks)
                if activity != next { activity = next }
                do { try await Task.sleep(for: .milliseconds(400)) } catch { return }
            }
        }
    }
}

struct QuickPicks: View {
    let session: EqualizerSession
    let openPresets: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) { buttons }
                .frame(maxWidth: .infinity)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6),
                                     count: typeSize.isAccessibilitySize ? 1 : 2), spacing: 6) {
                buttons
            }
        }
        .font(.subheadline.weight(.semibold))
        .buttonStyle(.plain)
    }

    @ViewBuilder private var buttons: some View {
        ForEach(PlayerPreset.shortcuts) { item in
            let selected = session.displayedPreset.builtIn && session.displayedPreset.name == item.id
            Button { session.applyPreset(item) } label: {
                HStack(spacing: 4) {
                    if selected { Image(systemName: "checkmark").font(.caption.bold()) }
                    Text(item.id)
                }
                .fixedSize(horizontal: true, vertical: false)
                .frame(maxWidth: .infinity, minHeight: 44)
                .padding(.horizontal, 10)
                .foregroundStyle(selected ? Color.white : Color.primary)
                .background(selected ? Color(red: 0.12, green: 0.33, blue: 0.76)
                            : Color(uiColor: .secondarySystemGroupedBackground), in: Capsule())
                .contentShape(Capsule())
            }
            .accessibilityLabel(item.id)
            .accessibilityAddTraits(selected ? .isSelected : [])
            .accessibilityHint("Apply preset and turn on EQ")
            .accessibilityIdentifier("quick-\(item.id)")
        }
        Button(action: openPresets) {
            HStack(spacing: 5) {
                Text("Presets")
                Image(systemName: "square.stack").font(.caption.bold())
            }
            .foregroundStyle(EqualizerEditor.accent)
            .fixedSize(horizontal: true, vertical: false)
            .frame(maxWidth: .infinity, minHeight: 44)
            .padding(.horizontal, 10)
            .background(EqualizerEditor.accent.opacity(0.10), in: Capsule())
            .overlay(Capsule().stroke(EqualizerEditor.accent.opacity(0.24)))
            .contentShape(Capsule())
        }
        .accessibilityIdentifier("Presets")
    }
}
