import AVFoundation
import Combine
import Foundation
import UniformTypeIdentifiers

#if compiler(>=6.4) && canImport(MusicUnderstanding)
import MusicUnderstanding
#endif

struct DiscoveryTrack: Codable, Identifiable, Hashable {
    var id: UUID
    var title: String
    var storedFilename: String
    var importedAt: Date
    var duration: TimeInterval
    var isFavorite: Bool
    var analysis: DiscoveryAnalysis?

    var searchableText: String {
        var fields = [title, isFavorite ? "favorite saved" : ""]
        guard let analysis else {
            fields.append("not analyzed")
            return fields.joined(separator: "\n")
        }
        fields.append(contentsOf: analysis.keySpans.map(\.key))
        fields.append(contentsOf: analysis.instrumentSpans.map(\.instrument))
        fields.append(contentsOf: analysis.paceSpans.map { String(format: "%.0f events per minute", $0.pace) })
        if let tempoBPM = analysis.tempoBPM { fields.append("\(tempoBPM) BPM") }
        if let loudness = analysis.integratedLoudnessLUFS { fields.append(String(format: "%.1f LUFS", loudness)) }
        if let peak = analysis.peakDecibels { fields.append(String(format: "%.1f dB peak", peak)) }
        fields.append("\(analysis.sectionSpans.count) sections analyzed")
        return fields.joined(separator: "\n")
    }
}

struct DiscoveryLibraryDocument: Codable {
    var schemaVersion: Int
    var tracks: [DiscoveryTrack]

    init(tracks: [DiscoveryTrack]) {
        schemaVersion = 1
        self.tracks = tracks
    }
}

struct DiscoveryAnalysis: Codable, Hashable, Sendable {
    var tempoBPM: Int?
    var keySpans: [DiscoveryKeySpan]
    var sectionSpans: [DiscoveryTimeSpan]
    var paceSpans: [DiscoveryPaceSpan]
    var instrumentSpans: [DiscoveryInstrumentSpan]
    var integratedLoudnessLUFS: Double?
    var peakDecibels: Double?

    var averagePace: Double? {
        guard !paceSpans.isEmpty else { return nil }
        let totalDuration = paceSpans.reduce(0) { $0 + max(0, $1.durationSeconds) }
        guard totalDuration > 0 else {
            return paceSpans.map(\.pace).reduce(0, +) / Double(paceSpans.count)
        }
        return paceSpans.reduce(0) { $0 + $1.pace * max(0, $1.durationSeconds) } / totalDuration
    }

    var uniqueKeys: [String] {
        Array(Set(keySpans.map(\.key))).sorted()
    }

    var uniqueInstruments: [String] {
        Array(Set(instrumentSpans.map(\.instrument))).sorted()
    }
}

struct DiscoveryKeySpan: Codable, Hashable, Sendable, Identifiable {
    var id: String { "\(key)-\(startSeconds)" }
    var key: String
    var startSeconds: TimeInterval
    var durationSeconds: TimeInterval
}

struct DiscoveryTimeSpan: Codable, Hashable, Sendable, Identifiable {
    var id: String { "\(startSeconds)-\(durationSeconds)" }
    var startSeconds: TimeInterval
    var durationSeconds: TimeInterval
}

struct DiscoveryPaceSpan: Codable, Hashable, Sendable, Identifiable {
    var id: String { "\(startSeconds)-\(pace)" }
    var startSeconds: TimeInterval
    var durationSeconds: TimeInterval
    var pace: Double
}

struct DiscoveryInstrumentSpan: Codable, Hashable, Sendable, Identifiable {
    var id: String { "\(instrument)-\(startSeconds)-\(durationSeconds)" }
    var instrument: String
    var startSeconds: TimeInterval
    var durationSeconds: TimeInterval
}

enum DiscoveryError: LocalizedError {
    case unreadableAudio
    case missingAudio
    case unsupportedLibraryVersion
    case damagedLibrary
    case currentSDKRequired
    case ios27Required

    var errorDescription: String? {
        switch self {
        case .unreadableAudio:
            return "This file does not contain a readable audio track."
        case .missingAudio:
            return "The saved audio file is missing. Import the track again to continue."
        case .unsupportedLibraryVersion:
            return "This library was saved by a newer app version. Update Music File Discovery before changing it."
        case .damagedLibrary:
            return "The saved library index could not be read. Music File Discovery kept the original and will not overwrite it."
        case .currentSDKRequired:
            return "Music Understanding analysis requires an iOS 27 SDK. File import and library search remain available."
        case .ios27Required:
            return "Music Understanding analysis requires iOS 27 or later."
        }
    }
}

protocol DiscoveryAnalysisOperation: Sendable {
    func analyze() async throws -> DiscoveryAnalysis
    func cancel() async
}

enum MusicUnderstandingAnalyzer {
    static var isAvailable: Bool {
        #if compiler(>=6.4) && canImport(MusicUnderstanding)
        if #available(iOS 27.0, *) { return true }
        #endif
        return false
    }

    static func makeOperation(fileURL: URL) async throws -> any DiscoveryAnalysisOperation {
        #if compiler(>=6.4) && canImport(MusicUnderstanding)
        guard #available(iOS 27.0, *) else { throw DiscoveryError.ios27Required }
        let asset = AVURLAsset(url: fileURL, options: [AVURLAssetPreferPreciseDurationAndTimingKey: true])
        let session = try await MusicUnderstandingSession(asset: asset)
        return DiscoveryMusicAnalysisOperation(session: session)
        #else
        throw DiscoveryError.currentSDKRequired
        #endif
    }
}

#if compiler(>=6.4) && canImport(MusicUnderstanding)
@available(iOS 27.0, *)
private actor DiscoveryMusicAnalysisOperation: DiscoveryAnalysisOperation {
    private let session: MusicUnderstandingSession

    init(session: MusicUnderstandingSession) {
        self.session = session
    }

    func analyze() async throws -> DiscoveryAnalysis {
        let result = try await session.analyze(for: [
            .rhythm, .key, .structure, .pace, .instrumentActivity, .loudness
        ])
        let keys = (result.key?.ranges ?? []).map { value in
            let rawTonic = value.value.tonic.rawValue
            let accidental = String(rawTonic.dropFirst())
                .replacingOccurrences(of: "Flat", with: "♭")
                .replacingOccurrences(of: "Sharp", with: "♯")
            let tonic = String(rawTonic.prefix(1)).uppercased() + accidental
            return DiscoveryKeySpan(
                key: "\(tonic) \(value.value.mode.rawValue.capitalized)",
                startSeconds: value.range.start.seconds,
                durationSeconds: value.range.duration.seconds
            )
        }.sorted { $0.startSeconds < $1.startSeconds }
        let sections = (result.structure?.sections ?? []).map { range in
            DiscoveryTimeSpan(startSeconds: range.start.seconds, durationSeconds: range.duration.seconds)
        }.sorted { $0.startSeconds < $1.startSeconds }
        let pace = (result.pace?.ranges ?? []).map { value in
            DiscoveryPaceSpan(
                startSeconds: value.range.start.seconds,
                durationSeconds: value.range.duration.seconds,
                pace: value.value
            )
        }.sorted { $0.startSeconds < $1.startSeconds }
        let instruments = (result.instrumentActivity?.ranges ?? [:])
            .flatMap { instrument, ranges in
                ranges.map { range in
                    DiscoveryInstrumentSpan(
                        instrument: instrument.rawValue,
                        startSeconds: range.start.seconds,
                        durationSeconds: range.duration.seconds
                    )
                }
            }
            .sorted {
                if $0.startSeconds == $1.startSeconds { return $0.instrument < $1.instrument }
                return $0.startSeconds < $1.startSeconds
            }
        return DiscoveryAnalysis(
            tempoBPM: result.rhythm?.beatsPerMinute.map { Int($0.rounded()) },
            keySpans: keys,
            sectionSpans: sections,
            paceSpans: pace,
            instrumentSpans: instruments,
            integratedLoudnessLUFS: result.loudness.map { Double($0.integrated.value) },
            peakDecibels: result.loudness.map { Double($0.peak.value) }
        )
    }

    func cancel() async {
        await session.cancel()
    }
}
#endif

@MainActor
final class MusicDiscoveryStore: ObservableObject {
    static let shared = MusicDiscoveryStore()

    @Published private(set) var tracks: [DiscoveryTrack] = []
    @Published private(set) var isImporting = false
    @Published private(set) var isCancellingImport = false
    @Published private(set) var importStatus: String?
    @Published private(set) var isAnalyzing = false
    @Published private(set) var isCancellingAnalysis = false
    @Published private(set) var analysisStatus: String?
    @Published var errorMessage: String?

    private let fileManager = FileManager.default
    private let directory: URL
    private let audioDirectory: URL
    private let indexURL: URL
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    private var canWriteLibrary = true
    private var importCancelRequested = false
    private var analysisCancelRequested = false
    private var activeOperation: (any DiscoveryAnalysisOperation)?
    private var activeAnalysisTrackID: UUID?

    init() {
        directory = URL.applicationSupportDirectory.appending(path: "MusicFileDiscovery", directoryHint: .isDirectory)
        audioDirectory = directory.appending(path: "Audio", directoryHint: .isDirectory)
        indexURL = directory.appending(path: "library.json")
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601
        do {
            try fileManager.createDirectory(at: audioDirectory, withIntermediateDirectories: true)
            try loadLibrary()
        } catch {
            canWriteLibrary = false
            errorMessage = error.localizedDescription
        }
        do {
            try markExcludedFromBackup(directory)
            try markExcludedFromBackup(audioDirectory)
            if fileManager.fileExists(atPath: indexURL.path) { try markExcludedFromBackup(indexURL) }
        } catch {
            errorMessage = "The library is available, but iOS could not exclude its files from device backup: \(error.localizedDescription)"
        }
    }

    func track(id: UUID) -> DiscoveryTrack? {
        tracks.first { $0.id == id }
    }

    var canSearchWithIntent: Bool { canWriteLibrary }

    func findIntentMatches(for query: String, limit: Int = 5) -> [String] {
        let terms = query.lowercased().split(whereSeparator: \.isWhitespace).map(String.init)
        guard !terms.isEmpty else { return [] }
        return tracks
            .filter { track in
                let searchable = track.searchableText.lowercased()
                return terms.allSatisfy(searchable.contains)
            }
            .prefix(max(0, limit))
            .map(\.title)
    }

    func audioURL(for track: DiscoveryTrack) -> URL? {
        guard !track.storedFilename.isEmpty,
              URL(fileURLWithPath: track.storedFilename).lastPathComponent == track.storedFilename else {
            return nil
        }
        let url = audioDirectory.appending(path: track.storedFilename)
        return fileManager.fileExists(atPath: url.path) ? url : nil
    }

    func importTracks(from pickedURLs: [URL]) async {
        guard canWriteLibrary, !pickedURLs.isEmpty, !isImporting else { return }
        isImporting = true
        isCancellingImport = false
        importCancelRequested = false
        errorMessage = nil
        var failures: [String] = []
        var importedCount = 0
        defer {
            isImporting = false
            isCancellingImport = false
            importCancelRequested = false
        }

        for (index, pickedURL) in pickedURLs.enumerated() {
            guard !importCancelRequested else { break }
            importStatus = "Importing file \(index + 1) of \(pickedURLs.count)…"
            do {
                try await importFile(from: pickedURL)
                importedCount += 1
            } catch is CancellationError {
                break
            } catch {
                failures.append("\(pickedURL.lastPathComponent): \(error.localizedDescription)")
            }
        }

        let stopped = importCancelRequested
        importStatus = stopped
            ? "\(importedCount) added · stopped after the current file."
            : "\(importedCount) of \(pickedURLs.count) audio files added."
        if !failures.isEmpty {
            errorMessage = "Some files could not be imported: " + failures.prefix(3).joined(separator: " · ")
        }
    }

    func cancelImport() {
        guard isImporting, !isCancellingImport else { return }
        importCancelRequested = true
        isCancellingImport = true
    }

    private func importFile(from pickedURL: URL) async throws {
        let didStartAccess = pickedURL.startAccessingSecurityScopedResource()
        defer { if didStartAccess { pickedURL.stopAccessingSecurityScopedResource() } }

        let id = UUID()
        let suffix = pickedURL.pathExtension.isEmpty ? "audio" : pickedURL.pathExtension
        let destination = audioDirectory.appending(path: "\(id.uuidString).\(suffix)")
        try await Task.detached(priority: .utility) {
            try FileManager.default.copyItem(at: pickedURL, to: destination)
        }.value

        do {
            try markExcludedFromBackup(destination)
            let asset = AVURLAsset(url: destination)
            let duration = try await asset.load(.duration).seconds
            let mediaTracks = try await asset.load(.tracks)
            guard duration.isFinite, duration > 0,
                  mediaTracks.contains(where: { $0.mediaType == .audio }) else {
                throw DiscoveryError.unreadableAudio
            }
            let imported = DiscoveryTrack(
                id: id,
                title: pickedURL.deletingPathExtension().lastPathComponent,
                storedFilename: destination.lastPathComponent,
                importedAt: .now,
                duration: duration,
                isFavorite: false,
                analysis: nil
            )
            var replacement = tracks
            replacement.insert(imported, at: 0)
            try saveLibrary(replacement)
        } catch {
            try? fileManager.removeItem(at: destination)
            throw error
        }
    }

    func toggleFavorite(id: UUID) {
        guard var track = track(id: id) else { return }
        track.isFavorite.toggle()
        do {
            try update(track)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func analyzeLibrary() async {
        guard canWriteLibrary, MusicUnderstandingAnalyzer.isAvailable, !isAnalyzing else { return }
        let pendingTracks = tracks.filter { $0.analysis == nil }
        guard !pendingTracks.isEmpty else {
            analysisStatus = "Every imported track already has analysis."
            return
        }

        isAnalyzing = true
        isCancellingAnalysis = false
        analysisCancelRequested = false
        errorMessage = nil
        var analyzedCount = 0
        var failures: [String] = []
        defer {
            activeOperation = nil
            activeAnalysisTrackID = nil
            isAnalyzing = false
            isCancellingAnalysis = false
            analysisCancelRequested = false
        }

        for (index, sourceTrack) in pendingTracks.enumerated() {
            guard !analysisCancelRequested else { break }
            analysisStatus = "Analyzing \(index + 1) of \(pendingTracks.count): \(sourceTrack.title)"
            guard let url = audioURL(for: sourceTrack) else {
                failures.append("\(sourceTrack.title): audio copy is missing")
                continue
            }
            activeAnalysisTrackID = sourceTrack.id
            do {
                let operation = try await MusicUnderstandingAnalyzer.makeOperation(fileURL: url)
                guard activeAnalysisTrackID == sourceTrack.id, !analysisCancelRequested else {
                    await operation.cancel()
                    break
                }
                activeOperation = operation
                let analysis = try await operation.analyze()
                guard !analysisCancelRequested else { break }
                guard let current = track(id: sourceTrack.id) else { continue }
                var updated = current
                updated.analysis = analysis
                try update(updated)
                analyzedCount += 1
            } catch is CancellationError {
                break
            } catch {
                guard !analysisCancelRequested else { break }
                failures.append("\(sourceTrack.title): \(error.localizedDescription)")
            }
            if activeAnalysisTrackID == sourceTrack.id {
                activeAnalysisTrackID = nil
                activeOperation = nil
            }
        }

        let stopped = analysisCancelRequested
        analysisStatus = stopped
            ? "\(analyzedCount) analyzed · stopped after the current file."
            : "\(analyzedCount) of \(pendingTracks.count) files analyzed."
        if !failures.isEmpty {
            errorMessage = "Some files could not be analyzed: " + failures.prefix(3).joined(separator: " · ")
        }
    }

    func cancelAnalysis() {
        guard isAnalyzing, !isCancellingAnalysis else { return }
        analysisCancelRequested = true
        isCancellingAnalysis = true
        guard let activeOperation else { return }
        Task { await activeOperation.cancel() }
    }

    func remove(_ track: DiscoveryTrack) throws {
        guard canWriteLibrary else { throw DiscoveryError.damagedLibrary }
        if activeAnalysisTrackID == track.id { cancelAnalysis() }
        try saveLibrary(tracks.filter { $0.id != track.id })
        guard let url = audioURL(for: track) else { return }
        do {
            try fileManager.removeItem(at: url)
            errorMessage = nil
        } catch {
            errorMessage = "The track left the library, but its private audio copy remains: \(error.localizedDescription)"
        }
    }

    func csvExport(_ exportedTracks: [DiscoveryTrack]) -> String {
        let headers = ["Title", "Duration seconds", "Favorite", "Tempo BPM", "Keys", "Sections", "Average pace events/min", "Instruments", "Integrated loudness LUFS", "Peak dB"]
        let rows: [[String]] = exportedTracks.map { csvRow(for: $0) }
        return ([headers] + rows)
            .map { $0.map(Self.csvEscape).joined(separator: ",") }
            .joined(separator: "\n")
    }

    private func csvRow(for track: DiscoveryTrack) -> [String] {
        let durationText = String(format: "%.2f", track.duration)
        let favoriteText = track.isFavorite ? "Yes" : "No"
        let tempoText = track.analysis?.tempoBPM.map { String($0) } ?? ""
        let keysText = track.analysis?.uniqueKeys.joined(separator: "; ") ?? ""
        let sectionText = track.analysis.map { String($0.sectionSpans.count) } ?? ""
        let paceText = track.analysis?.averagePace.map { String(format: "%.1f", $0) } ?? ""
        let instrumentsText = track.analysis?.uniqueInstruments.joined(separator: "; ") ?? ""
        let loudnessText = track.analysis?.integratedLoudnessLUFS.map { String(format: "%.1f", $0) } ?? ""
        let peakText = track.analysis?.peakDecibels.map { String(format: "%.1f", $0) } ?? ""
        return [track.title, durationText, favoriteText, tempoText, keysText, sectionText, paceText, instrumentsText, loudnessText, peakText]
    }

    private func update(_ track: DiscoveryTrack) throws {
        var replacement = tracks.filter { $0.id != track.id }
        replacement.append(track)
        try saveLibrary(replacement)
    }

    private func loadLibrary() throws {
        guard fileManager.fileExists(atPath: indexURL.path) else { return }
        do {
            let document = try decoder.decode(DiscoveryLibraryDocument.self, from: Data(contentsOf: indexURL))
            guard document.schemaVersion == 1 else { throw DiscoveryError.unsupportedLibraryVersion }
            tracks = document.tracks.sorted { $0.importedAt > $1.importedAt }
        } catch DiscoveryError.unsupportedLibraryVersion {
            canWriteLibrary = false
            throw DiscoveryError.unsupportedLibraryVersion
        } catch {
            canWriteLibrary = false
            throw DiscoveryError.damagedLibrary
        }
    }

    private func saveLibrary(_ newTracks: [DiscoveryTrack]) throws {
        guard canWriteLibrary else { throw DiscoveryError.damagedLibrary }
        let data = try encoder.encode(DiscoveryLibraryDocument(tracks: newTracks))
        try data.write(to: indexURL, options: .atomic)
        tracks = newTracks.sorted { $0.importedAt > $1.importedAt }
    }

    private func markExcludedFromBackup(_ url: URL) throws {
        var mutableURL = url
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try mutableURL.setResourceValues(values)
    }

    private static func csvEscape(_ value: String) -> String {
        "\"\(value.replacingOccurrences(of: "\"", with: "\"\""))\""
    }
}
