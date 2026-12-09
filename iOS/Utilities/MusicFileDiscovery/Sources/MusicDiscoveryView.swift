import SwiftUI
import UniformTypeIdentifiers

private enum DiscoverySort: String, CaseIterable, Identifiable {
    case recent = "Recent"
    case title = "Title"
    case key = "Key"
    case tempo = "Tempo"
    case pace = "Pace"

    var id: String { rawValue }
}

private struct DiscoveryMetric: Identifiable {
    var id: String
    var value: String
    var symbol: String
}

struct MusicDiscoveryLibraryView: View {
    @EnvironmentObject private var store: MusicDiscoveryStore
    @State private var showingImporter = false
    @State private var showingExporter = false
    @State private var showingExportPreview = false
    @State private var startExportAfterPreview = false
    @State private var exportText = ""
    @State private var exportRecordCount = 0
    @State private var selectedTrackID: UUID?
    @State private var trackToRemove: DiscoveryTrack?
    @State private var query = ""
    @State private var favoritesOnly = false
    @State private var analyzedOnly = false
    @State private var sort: DiscoverySort = .recent

    private let ink = Color(red: 0.06, green: 0.075, blue: 0.12)
    private let panel = Color(red: 0.105, green: 0.125, blue: 0.18)
    private let accent = Color(red: 0.96, green: 0.69, blue: 0.37)

    private var visibleTracks: [DiscoveryTrack] {
        let terms = query.lowercased().split(whereSeparator: \.isWhitespace).map(String.init)
        return store.tracks
            .filter { !favoritesOnly || $0.isFavorite }
            .filter { !analyzedOnly || $0.analysis != nil }
            .filter { track in
                let haystack = track.searchableText.lowercased()
                return terms.allSatisfy { haystack.contains($0) }
            }
            .sorted(by: compareTracks)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ink.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        hero
                        if let storageMessage = store.storageMessage {
                            storageWarningBanner(storageMessage)
                        }
                        importPanel
                        analysisPanel
                        searchPanel
                        libraryPanel
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 12)
                    .padding(.bottom, 36)
                }
            }
            .navigationTitle("TuneIndex")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Link(destination: URL(string: "https://github.com/IsaiahDupree/EqualizerForMac/blob/115137c/iOS/MarketMap/projects/tune-index/STORE-PRIVACY.md")!) {
                        Label("Privacy Policy", systemImage: "hand.raised")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        exportText = store.csvExport(visibleTracks)
                        exportRecordCount = visibleTracks.count
                        showingExportPreview = true
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .disabled(visibleTracks.isEmpty)
                    .accessibilityLabel("Export visible track catalog as CSV")
                }
            }
            .fileImporter(
                isPresented: $showingImporter,
                allowedContentTypes: [.audio],
                allowsMultipleSelection: true
            ) { result in
                switch result {
                case .success(let urls):
                    Task { await store.importTracks(from: urls) }
                case .failure(let error):
                    store.errorMessage = error.localizedDescription
                }
            }
            .sheet(isPresented: $showingExportPreview, onDismiss: {
                if startExportAfterPreview {
                    startExportAfterPreview = false
                    showingExporter = true
                }
            }) {
                MusicDiscoveryExportPreview(text: exportText, recordCount: exportRecordCount) {
                    startExportAfterPreview = true
                    showingExportPreview = false
                }
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
            .fileExporter(
                isPresented: $showingExporter,
                document: MusicDiscoveryCSVDocument(text: exportText),
                contentType: .commaSeparatedText,
                defaultFilename: "tuneindex-library"
            ) { result in
                if case .failure(let error) = result { store.errorMessage = error.localizedDescription }
            }
            .sheet(item: selectedTrackBinding) { track in
                DiscoveryTrackDetail(trackID: track.id)
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
            .confirmationDialog(
                "Remove \(trackToRemove?.title ?? "track") from this library?",
                isPresented: Binding(
                    get: { trackToRemove != nil },
                    set: { if !$0 { trackToRemove = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("Remove local copy", role: .destructive) {
                    guard let target = trackToRemove else { return }
                    trackToRemove = nil
                    Task {
                        do { try await store.remove(target) }
                        catch { store.errorMessage = error.localizedDescription }
                    }
                }
                Button("Cancel", role: .cancel) { trackToRemove = nil }
            } message: {
                Text("This deletes only the private copy inside TuneIndex. The original file you selected stays where it is.")
            }
            .alert(
                "TuneIndex",
                isPresented: Binding(
                    get: { store.errorMessage != nil },
                    set: { if !$0 { store.errorMessage = nil } }
                )
            ) {
                Button("OK", role: .cancel) { store.errorMessage = nil }
            } message: {
                Text(store.errorMessage ?? "")
            }
            .preferredColorScheme(.dark)
            .protectsTuneIndexContent()
        }
    }

    private var selectedTrackBinding: Binding<DiscoveryTrack?> {
        Binding(
            get: { selectedTrackID.flatMap(store.track(id:)) },
            set: { selectedTrackID = $0?.id }
        )
    }

    private func storageWarningBanner(_ message: String) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 4) {
                Text("Library changes are disabled")
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                Text(message)
                    .font(.system(.caption, design: .rounded))
                    .fixedSize(horizontal: false, vertical: true)
            }
        } icon: {
            Image(systemName: "lock.trianglebadge.exclamationmark")
        }
        .foregroundStyle(.white)
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.orange.opacity(0.18), in: RoundedRectangle(cornerRadius: 14))
        .accessibilityElement(children: .combine)
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("TUNEINDEX · LOCAL MUSIC CATALOG")
                        .font(.system(.caption2, design: .rounded, weight: .bold))
                        .tracking(2.2)
                        .foregroundStyle(accent)
                    Text("Find the right\nsound, faster.")
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                        .tracking(-0.7)
                        .foregroundStyle(.white)
                }
                Spacer()
                Image(systemName: "waveform.path")
                    .font(.system(size: 27, weight: .medium))
                    .foregroundStyle(accent)
                    .frame(width: 62, height: 62)
                    .background(accent.opacity(0.13), in: RoundedRectangle(cornerRadius: 20))
            }
            Text("Build a private catalog of audio you choose, then find tracks by key, tempo, musical sections, pace, instrument activity, and loudness.")
                .font(.system(.subheadline, design: .rounded, weight: .regular))
                .foregroundStyle(.white.opacity(0.68))
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                descriptorChip("KEY", symbol: "music.note")
                descriptorChip("RHYTHM", symbol: "metronome")
                descriptorChip("STRUCTURE", symbol: "chart.bar.xaxis")
            }
            HStack(spacing: 8) {
                descriptorChip("PACE", symbol: "speedometer")
                descriptorChip("INSTRUMENTS", symbol: "pianokeys")
                descriptorChip("LOUDNESS", symbol: "speaker.wave.2")
            }
        }
        .padding(.vertical, 4)
    }

    private func descriptorChip(_ title: String, symbol: String) -> some View {
        Label(title, systemImage: symbol)
            .font(.system(.caption2, design: .rounded, weight: .bold))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .foregroundStyle(accent.opacity(0.95))
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
            .background(accent.opacity(0.09), in: Capsule())
    }

    private var importPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Your selected audio stays private", systemImage: "lock.shield")
                .font(.system(.body, design: .rounded, weight: .semibold))
                .foregroundStyle(.white)
            Text("Choose audio files you own or have permission to use. TuneIndex analyzes those files on this device and does not connect to streaming catalogs or read audio from other apps. Each file can be up to 500 MB; choose up to 20 at a time.")
                .font(.system(.caption, design: .rounded, weight: .regular))
                .foregroundStyle(.white.opacity(0.67))
                .fixedSize(horizontal: false, vertical: true)
            Button {
                showingImporter = true
            } label: {
                Label(store.isImporting ? "Importing files…" : "Choose audio files", systemImage: "folder.badge.plus")
                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .foregroundStyle(ink)
                    .background(accent, in: RoundedRectangle(cornerRadius: 14))
            }
            .disabled(!store.canModifyLibrary || store.isImporting)
            if store.isImporting {
                HStack {
                    Text(store.importStatus ?? "Importing selected files…")
                    Spacer()
                    Button("Stop") { store.cancelImport() }
                        .disabled(store.isCancellingImport)
                }
                .font(.system(.caption, design: .rounded, weight: .medium))
                .foregroundStyle(.white.opacity(0.72))
            } else if let importStatus = store.importStatus {
                Text(importStatus)
                    .font(.system(.caption, design: .rounded, weight: .regular))
                    .foregroundStyle(.white.opacity(0.63))
            }
        }
        .padding(16)
        .background(panel, in: RoundedRectangle(cornerRadius: 19))
    }

    private var analysisPanel: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("On-device music analysis")
                        .font(.system(.body, design: .rounded, weight: .semibold))
                        .foregroundStyle(.white)
                    Text(analysisAvailabilityMessage)
                        .font(.system(.caption, design: .rounded, weight: .regular))
                        .foregroundStyle(.white.opacity(0.62))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 6)
                if store.isAnalyzing {
                    Button("Stop") { store.cancelAnalysis() }
                        .font(.system(.caption, design: .rounded, weight: .semibold))
                        .disabled(store.isCancellingAnalysis)
                } else {
                    Button {
                        Task { await store.analyzeLibrary() }
                    } label: {
                        Text("Analyze")
                            .font(.system(.caption, design: .rounded, weight: .bold))
                            .padding(.horizontal, 13)
                            .padding(.vertical, 9)
                            .background(accent.opacity(0.17), in: Capsule())
                    }
                    .disabled(!store.canModifyLibrary || store.tracks.allSatisfy { $0.analysis != nil } || !MusicUnderstandingAnalyzer.isAvailable)
                }
            }
            if store.isAnalyzing, let status = store.analysisStatus {
                ProgressView(value: analysisProgress)
                    .tint(accent)
                Text(status)
                    .font(.system(.caption, design: .rounded, weight: .regular))
                    .foregroundStyle(.white.opacity(0.63))
            } else if let status = store.analysisStatus {
                Text(status)
                    .font(.system(.caption, design: .rounded, weight: .regular))
                    .foregroundStyle(.white.opacity(0.63))
            }
        }
        .padding(16)
        .background(panel, in: RoundedRectangle(cornerRadius: 19))
    }

    private var analysisAvailabilityMessage: String {
        if MusicUnderstandingAnalyzer.isAvailable {
            return "Analyze imported files on device by key, rhythm, structure, pace, instruments, and loudness."
        }
        return "Analysis requires iOS 27 and an iOS 27 SDK build. Import, search, favorites, and export remain available."
    }

    private var analysisProgress: Double {
        guard let status = store.analysisStatus else { return 0 }
        let parts = status.split(separator: " ")
        guard parts.count > 2, let current = Double(parts[1]), let total = Double(parts[3].trimmingCharacters(in: CharacterSet(charactersIn: ":"))) else { return 0.1 }
        return min(1, current / max(total, 1))
    }

    private var searchPanel: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 9) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(accent)
                TextField("Search key, tempo, instrument, pace…", text: $query)
                    .font(.system(.subheadline, design: .rounded, weight: .regular))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .accessibilityLabel("Search local tracks by title, key, tempo, structure, pace, instrument, or loudness")
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.white.opacity(0.5))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear search")
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))

            HStack(spacing: 8) {
                filterToggle("Favorites", symbol: "star.fill", isOn: $favoritesOnly)
                filterToggle("Analyzed", symbol: "waveform", isOn: $analyzedOnly)
                Spacer(minLength: 0)
            }
            Picker("Sort music library", selection: $sort) {
                ForEach(DiscoverySort.allCases) { option in
                    Text(option.rawValue).tag(option)
                }
            }
            .pickerStyle(.segmented)
            .tint(accent)
        }
        .padding(14)
        .background(panel.opacity(0.75), in: RoundedRectangle(cornerRadius: 17))
    }

    private func filterToggle(_ title: String, symbol: String, isOn: Binding<Bool>) -> some View {
        Button { isOn.wrappedValue.toggle() } label: {
            Label(title, systemImage: symbol)
                .font(.system(.caption2, design: .rounded, weight: .semibold))
                .foregroundStyle(isOn.wrappedValue ? ink : .white.opacity(0.78))
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(isOn.wrappedValue ? accent : .white.opacity(0.07), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private var libraryPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("YOUR LIBRARY")
                    .font(.system(.caption2, design: .rounded, weight: .bold))
                    .tracking(1.8)
                    .foregroundStyle(accent)
                Spacer()
                Text(query.isEmpty && !favoritesOnly && !analyzedOnly ? "\(store.tracks.count) tracks" : "\(visibleTracks.count) of \(store.tracks.count)")
                    .font(.system(.caption, design: .rounded, weight: .medium))
                    .foregroundStyle(.white.opacity(0.55))
            }
            if visibleTracks.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: store.tracks.isEmpty ? "music.note.list" : "line.3.horizontal.decrease.circle")
                        .font(.system(size: 25))
                        .foregroundStyle(accent.opacity(0.8))
                    Text(store.tracks.isEmpty ? "Your music catalog starts here" : "No tracks match these filters")
                        .font(.system(.subheadline, design: .rounded, weight: .semibold))
                        .foregroundStyle(.white)
                    Text(store.tracks.isEmpty ? "Choose audio files above to build a searchable, on-device catalog." : "Try another key, instrument, tempo, or search term.")
                        .font(.system(.caption, design: .rounded, weight: .regular))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.white.opacity(0.58))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 28)
            } else {
                ForEach(visibleTracks) { track in
                    trackRow(track)
                    if track.id != visibleTracks.last?.id { Divider().overlay(.white.opacity(0.08)) }
                }
            }
        }
        .padding(15)
        .background(panel, in: RoundedRectangle(cornerRadius: 19))
    }

    private func trackRow(_ track: DiscoveryTrack) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Button { selectedTrackID = track.id } label: {
                HStack(alignment: .center, spacing: 12) {
                    Image(systemName: track.analysis == nil ? "waveform" : "waveform.path")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(accent)
                        .frame(width: 39, height: 39)
                        .background(accent.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
                    VStack(alignment: .leading, spacing: 5) {
                        Text(track.title)
                            .font(.system(.subheadline, design: .rounded, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text(rowSummary(track))
                            .font(.system(.caption2, design: .rounded, weight: .regular))
                            .foregroundStyle(.white.opacity(0.58))
                            .lineLimit(1)
                        if let descriptors = descriptorSummary(track) {
                            Text(descriptors)
                                .font(.system(.caption2, design: .rounded, weight: .medium))
                                .foregroundStyle(accent.opacity(0.88))
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: 3)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(track.title), \(rowSummary(track))\(track.isFavorite ? ", favorite" : "")")
            .accessibilityHint("Shows the track’s analysis details")

            Menu {
                Button {
                    store.toggleFavorite(id: track.id)
                } label: {
                    Label(track.isFavorite ? "Remove favorite" : "Add favorite", systemImage: track.isFavorite ? "star.slash" : "star")
                }
                Button(role: .destructive) { trackToRemove = track } label: {
                    Label("Remove local copy", systemImage: "trash")
                }
            } label: {
                Image(systemName: track.isFavorite ? "star.fill" : "ellipsis")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(track.isFavorite ? accent : .white.opacity(0.62))
                    .frame(width: 36, height: 40)
                    .contentShape(Rectangle())
            }
            .disabled(!store.canModifyLibrary)
            .accessibilityLabel(track.isFavorite ? "Favorite track actions" : "Track actions")
        }
        .padding(.vertical, 5)
    }

    private func rowSummary(_ track: DiscoveryTrack) -> String {
        guard store.audioURL(for: track) != nil else { return "Audio file missing" }
        var values = [durationString(track.duration)]
        if let bpm = track.analysis?.tempoBPM { values.append("\(bpm) BPM") }
        else { values.append(track.analysis == nil ? "Not analyzed" : "Tempo unavailable") }
        if let firstKey = track.analysis?.uniqueKeys.first { values.append(firstKey) }
        return values.joined(separator: " · ")
    }

    private func descriptorSummary(_ track: DiscoveryTrack) -> String? {
        guard let analysis = track.analysis else { return nil }
        var values: [String] = []
        if let instrument = analysis.uniqueInstruments.first { values.append(instrument) }
        if let pace = analysis.averagePace { values.append(String(format: "pace %.0f", pace)) }
        if !analysis.sectionSpans.isEmpty { values.append("\(analysis.sectionSpans.count) sections") }
        return values.isEmpty ? "Analysis complete" : values.joined(separator: " · ")
    }

    private func compareTracks(_ lhs: DiscoveryTrack, _ rhs: DiscoveryTrack) -> Bool {
        switch sort {
        case .recent: return lhs.importedAt > rhs.importedAt
        case .title: return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
        case .key:
            return (lhs.analysis?.uniqueKeys.first ?? "") < (rhs.analysis?.uniqueKeys.first ?? "")
        case .tempo:
            return (lhs.analysis?.tempoBPM ?? Int.max) < (rhs.analysis?.tempoBPM ?? Int.max)
        case .pace:
            return (lhs.analysis?.averagePace ?? .infinity) < (rhs.analysis?.averagePace ?? .infinity)
        }
    }

    private func durationString(_ seconds: TimeInterval) -> String {
        let whole = max(0, Int(seconds.rounded()))
        return "\(whole / 60):\(String(format: "%02d", whole % 60))"
    }
}

private struct DiscoveryTrackDetail: View {
    @EnvironmentObject private var store: MusicDiscoveryStore
    let trackID: UUID

    private var track: DiscoveryTrack? { store.track(id: trackID) }

    var body: some View {
        ZStack {
            Color(red: 0.06, green: 0.075, blue: 0.12).ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let track {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("TRACK PROFILE")
                                    .font(.system(.caption2, design: .rounded, weight: .bold))
                                    .tracking(2)
                                    .foregroundStyle(Color(red: 0.96, green: 0.69, blue: 0.37))
                                Text(track.title)
                                    .font(.system(.title2, design: .rounded, weight: .bold))
                                    .foregroundStyle(.white)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text("\(durationString(track.duration)) · added \(track.importedAt.formatted(date: .abbreviated, time: .omitted))")
                                    .font(.system(.caption, design: .rounded, weight: .regular))
                                    .foregroundStyle(.white.opacity(0.56))
                            }
                            Spacer(minLength: 8)
                            Button { store.toggleFavorite(id: track.id) } label: {
                                Image(systemName: track.isFavorite ? "star.fill" : "star")
                                    .font(.system(size: 17, weight: .semibold))
                                    .foregroundStyle(Color(red: 0.96, green: 0.69, blue: 0.37))
                                    .padding(11)
                                    .background(.white.opacity(0.08), in: Circle())
                            }
                            .accessibilityLabel(track.isFavorite ? "Remove favorite" : "Add favorite")
                            .disabled(!store.canModifyLibrary)
                        }
                        if store.audioURL(for: track) == nil {
                            Label("Audio copy unavailable", systemImage: "exclamationmark.triangle")
                                .font(.system(.subheadline, design: .rounded, weight: .semibold))
                                .foregroundStyle(.orange)
                            Text("This track’s saved audio file is missing or outside TuneIndex storage. Use the track menu to remove the stale entry, then choose the original file again.")
                                .font(.system(.footnote, design: .rounded))
                                .foregroundStyle(.white.opacity(0.7))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if let analysis = track.analysis {
                            metricGrid(analysis)
                            descriptorSection(title: "KEYS", symbol: "music.note", values: analysis.keySpans.map { "\($0.key) · \(timeString($0.startSeconds))" })
                            descriptorSection(title: "SECTIONS", symbol: "chart.bar.xaxis", values: analysis.sectionSpans.enumerated().map { "Section \($0.offset + 1) · \(timeString($0.element.startSeconds))–\(timeString($0.element.startSeconds + $0.element.durationSeconds))" })
                            descriptorSection(title: "INSTRUMENT ACTIVITY", symbol: "pianokeys", values: analysis.uniqueInstruments)
                            descriptorSection(title: "PACE", symbol: "speedometer", values: analysis.paceSpans.prefix(18).map { "\(String(format: "%.0f", $0.pace)) events/min · \(timeString($0.startSeconds))" })
                            Text("Descriptors are suggestions produced by on-device analysis. Results may vary by recording and are not a substitute for listening.")
                                .font(.system(.caption2, design: .rounded, weight: .regular))
                                .foregroundStyle(.white.opacity(0.5))
                        } else {
                            ContentUnavailableView("No analysis yet", systemImage: "waveform", description: Text("Run Analyze from the library to add musical descriptors for this file."))
                                .foregroundStyle(.white)
                        }
                    } else {
                        ContentUnavailableView("Track removed", systemImage: "music.note.list", description: Text("This item is no longer in your catalog."))
                            .foregroundStyle(.white)
                    }
                }
                .padding(20)
            }
        }
        .preferredColorScheme(.dark)
        .protectsTuneIndexContent()
    }

    private func metricGrid(_ analysis: DiscoveryAnalysis) -> some View {
        let metrics: [DiscoveryMetric] = [
            DiscoveryMetric(id: "TEMPO", value: analysis.tempoBPM.map { "\($0) BPM" } ?? "—", symbol: "metronome"),
            DiscoveryMetric(id: "KEY", value: analysis.uniqueKeys.first ?? "—", symbol: "music.note"),
            DiscoveryMetric(id: "SECTIONS", value: "\(analysis.sectionSpans.count)", symbol: "chart.bar.xaxis"),
            DiscoveryMetric(id: "PACE", value: analysis.averagePace.map { String(format: "%.0f / min", $0) } ?? "—", symbol: "speedometer"),
            DiscoveryMetric(id: "LOUDNESS", value: analysis.integratedLoudnessLUFS.map { String(format: "%.1f LUFS", $0) } ?? "—", symbol: "speaker.wave.2"),
            DiscoveryMetric(id: "PEAK", value: analysis.peakDecibels.map { String(format: "%.1f dB", $0) } ?? "—", symbol: "waveform")
        ]
        return LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 9) {
            ForEach(metrics) { item in
                VStack(alignment: .leading, spacing: 8) {
                    Label(item.id, systemImage: item.symbol)
                        .font(.system(.caption2, design: .rounded, weight: .bold))
                        .tracking(0.7)
                        .foregroundStyle(Color(red: 0.96, green: 0.69, blue: 0.37))
                    Text(item.value)
                        .font(.system(.body, design: .rounded, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(.white.opacity(0.065), in: RoundedRectangle(cornerRadius: 14))
            }
        }
    }

    private func descriptorSection(title: String, symbol: String, values: [String]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: symbol)
                .font(.system(.caption2, design: .rounded, weight: .bold))
                .tracking(1.2)
                .foregroundStyle(Color(red: 0.96, green: 0.69, blue: 0.37))
            if values.isEmpty {
                Text("No descriptors available")
                    .font(.system(.caption, design: .rounded, weight: .regular))
                    .foregroundStyle(.white.opacity(0.55))
            } else {
                Text(values.joined(separator: "  ·  "))
                    .font(.system(.caption, design: .rounded, weight: .regular))
                    .foregroundStyle(.white.opacity(0.8))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(13)
        .background(.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 13))
    }

    private func timeString(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded()))
        return "\(total / 60):\(String(format: "%02d", total % 60))"
    }

    private func durationString(_ seconds: TimeInterval) -> String { timeString(seconds) }
}

private struct MusicDiscoveryCSVDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.commaSeparatedText] }
    var text: String

    init(text: String) { self.text = text }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents,
              let decoded = String(data: data, encoding: .utf8) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        text = decoded
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}

private struct MusicDiscoveryExportPreview: View {
    @Environment(\.dismiss) private var dismiss
    let text: String
    let recordCount: Int
    let onSave: () -> Void

    private let previewLimit = 16_000

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                Text("CSV contains only the \(recordCount) tracks currently visible in TuneIndex. It includes title, duration, favorite status, and any saved musical descriptors. Audio files and file paths are never included.")
                    .font(.system(.subheadline, design: .rounded))
                    .fixedSize(horizontal: false, vertical: true)
                if text.count > previewLimit {
                    Text("Preview shows the first \(previewLimit.formatted()) characters; Save includes every visible track.")
                        .font(.system(.caption, design: .rounded, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                ScrollView([.horizontal, .vertical]) {
                    Text(String(text.prefix(previewLimit)))
                        .font(.system(.caption, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                }
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
                HStack {
                    Button("Cancel", role: .cancel) { dismiss() }
                    Spacer()
                    Button("Save CSV", action: onSave)
                        .buttonStyle(.borderedProminent)
                }
            }
            .padding()
            .navigationTitle("Review CSV export")
            .navigationBarTitleDisplayMode(.inline)
        }
        .protectsTuneIndexContent()
    }
}
