import SwiftUI

enum PlayerVisualizerStyle: String, CaseIterable {
    case spectrum, waveform, levels

    var title: String {
        switch self {
        case .spectrum: "Spectrum"
        case .waveform: "Waveform"
        case .levels: "Output levels"
        }
    }

    var symbol: String {
        switch self {
        case .spectrum: "chart.bar.fill"
        case .waveform: "waveform"
        case .levels: "gauge.with.dots.needle.50percent"
        }
    }
}

/// A single, read-only view of the existing output tap. A preset change or
/// visualizer selection never needs to stop playback or create a new tap.
struct PlayerVisualizer: View {
    let style: PlayerVisualizerStyle
    let player: PreviewPlayer
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var frame: AudioAnalysisFrame?

    private var active: Bool { scenePhase == .active && player.state == .playing }

    private var reading: String {
        switch player.state {
        case .idle: return player.fileName == nil ? "Open audio" : "Ready"
        case .paused: return "Paused"
        case .starting: return "Starting…"
        case .playing: break
        }
        guard active, let frame else { return "Waiting for audio" }
        if style == .spectrum {
            guard let peak = frame.dominantFrequency else { return "No peak" }
            return "\(peak.formatted(.number.precision(.fractionLength(0)))) Hz peak"
        }
        if style == .levels { return "Peak dBFS" }
        let peak = max(frame.left.peak, frame.right?.peak ?? frame.left.peak)
        return "\(peak.formatted(.number.precision(.fractionLength(1)))) dBFS"
    }

    var body: some View {
        let signal = active ? frame : nil
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Label(style.title, systemImage: style.symbol)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .accessibilityIdentifier("visualizerStyle")
                Spacer(minLength: 4)
                Text(reading)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(Color(red: 0.56, green: 0.86, blue: 1))
                    .accessibilityIdentifier("visualizerReading")
            }
            .padding(.top, 10)
            .padding(.horizontal, 14)
            switch style {
            case .spectrum:
                AudioSpectrumView(frame: signal, compact: true).frame(height: 65)
            case .waveform:
                AudioWaveformView(frame: signal).frame(height: 65)
            case .levels:
                OutputLevelMeters(frame: signal)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 65)
            }
        }
        .background(analyzerBackground, in: RoundedRectangle(cornerRadius: 16))
        .environment(\.colorScheme, .dark)
        .task(id: active) {
            frame = nil
            guard active else { return }
            while !Task.isCancelled {
                frame = player.readAnalysis()
                do { try await Task.sleep(for: .milliseconds(reduceMotion ? 250 : 70)) }
                catch { return }
            }
        }
    }
}
