import SwiftUI

/// Immediate in-app window while the native presentation starts. The overlay
/// owns no audio session and leaves the rest of the editor interactive.
struct MeterWindow: View {
    let active: Bool
    let read: () -> AudioAnalysisFrame?
    let retryPiP: (() -> Void)?
    let close: () -> Void
    @State private var position: CGPoint?
    @GestureState private var drag = CGSize.zero
    @State private var signal: AudioAnalysisFrame?
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let width = max(1, min(size.width - 24, 318))
            let origin = position ?? CGPoint(x: size.width - width / 2 - 12, y: size.height - 86)
            VStack(spacing: 0) {
                HStack(spacing: 6) {
                    Image(systemName: "waveform")
                    Text("Visualizer").fontWeight(.semibold)
                    Spacer(minLength: 0)
                    Text(reading).font(.caption.monospacedDigit()).foregroundStyle(.cyan)
                        .lineLimit(1).minimumScaleFactor(0.75)
                        .accessibilityIdentifier("meterReading")
                    if let retryPiP {
                        Button(action: retryPiP) {
                            Image(systemName: "pip.enter").frame(width: 44, height: 44)
                        }
                        .accessibilityLabel("Open in Picture in Picture")
                        .accessibilityIdentifier("retryPictureInPicture")
                    }
                    Button(action: close) {
                        Image(systemName: "xmark.circle.fill").font(.title3).frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Close visualizer")
                    .accessibilityIdentifier("closeVisualizer")
                }
                .font(.subheadline)
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                .padding(.leading, 12)
                AudioSpectrumView(frame: signal, compact: true).frame(height: 57)
                AudioWaveformView(frame: signal).frame(height: 42)
            }
            .frame(width: width)
            .foregroundStyle(.white)
            .background(analyzerBackground, in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(.white.opacity(0.22)))
            .shadow(color: .black.opacity(0.24), radius: 12, y: 4)
            .contentShape(Rectangle())
            .gesture(DragGesture(coordinateSpace: .global)
                .updating($drag) { value, delta, _ in delta = value.translation }
                .onEnded { position = bounded(origin, $0.translation, size, width) })
            .position(bounded(origin, drag, size, width))
        }
        .task(id: phase == .active && active) {
            signal = nil
            guard phase == .active && active else { return }
            while !Task.isCancelled {
                signal = read()
                do { try await Task.sleep(for: .milliseconds(reduceMotion ? 250 : 60)) }
                catch { return }
            }
        }
    }

    private var reading: String {
        guard let signal else { return active ? "Listening…" : "Waiting for audio" }
        guard let peak = signal.dominantFrequency else { return "Quiet" }
        return "\(Int(peak.rounded())) Hz peak"
    }

    private func bounded(_ point: CGPoint, _ delta: CGSize, _ size: CGSize, _ width: CGFloat) -> CGPoint {
        CGPoint(x: max(width / 2 + 8, min(size.width - width / 2 - 8, point.x + delta.width)),
                y: max(79, min(size.height - 79, point.y + delta.height)))
    }
}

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
