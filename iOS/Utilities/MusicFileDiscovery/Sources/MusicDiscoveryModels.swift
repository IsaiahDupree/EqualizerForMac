import AVFoundation
import Combine
import Foundation
import UniformTypeIdentifiers

let maximumTuneIndexAudioFileBytes = 500 * 1_024 * 1_024
let maximumTuneIndexBatchImportCount = 20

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
    case audioFileTooLarge
    case importCleanupFailed(importFailure: String, cleanupFailure: String)
    case missingAudio
    case unsupportedLibraryVersion
    case damagedLibrary
    case currentSDKRequired
    case ios27Required

    var errorDescription: String? {
        switch self {
        case .unreadableAudio:
            return "This file does not contain a readable audio track."
        case .audioFileTooLarge:
            return "This audio file is larger than TuneIndex's 500 MB per-file import limit."
        case .importCleanupFailed(let importFailure, let cleanupFailure):
            return "TuneIndex could not complete the import (\(importFailure)) or remove its partial private copy (\(cleanupFailure)). A partial private file may remain; no catalog entry was saved."
        case .missingAudio:
            return "The saved audio file is missing. Import the track again to continue."
        case .unsupportedLibraryVersion:
            return "This library was saved by a newer app version. Update TuneIndex before changing it."
        case .damagedLibrary:
            return "The saved library index could not be read. TuneIndex kept the original and will not overwrite it."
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

private enum TuneIndexAudioCopier {
    static func copy(from source: URL, to destination: URL) throws {
        let coordinator = NSFileCoordinator(filePresenter: nil)
        var coordinationError: NSError?
        var copyError: Error?
        coordinator.coordinate(readingItemAt: source, options: [], error: &coordinationError) { coordinatedURL in
            do {
                guard FileManager.default.createFile(
                    atPath: destination.path,
                    contents: nil,
                    attributes: [.protectionKey: FileProtectionType.complete]
                ) else {
                    throw CocoaError(.fileWriteUnknown)
                }
                let input = try FileHandle(forReadingFrom: coordinatedURL)
                defer { try? input.close() }
                let output = try FileHandle(forWritingTo: destination)
                defer { try? output.close() }

                var totalBytes = 0
                while let data = try input.read(upToCount: 1_048_576), !data.isEmpty {
                    totalBytes += data.count
                    guard totalBytes <= maximumTuneIndexAudioFileBytes else {
                        throw DiscoveryError.audioFileTooLarge
                    }
                    try output.write(contentsOf: data)
                }
            } catch {
                copyError = error
            }
        }
        if let coordinationError { throw coordinationError }
        if let copyError { throw copyError }
        guard FileManager.default.fileExists(atPath: destination.path) else {
            throw DiscoveryError.unreadableAudio
        }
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
    @Published private(set) var canModifyLibrary = true
    @Published private(set) var storageMessage: String?
    @Published private(set) var canSearchWithIntent = true
    @Published var errorMessage: String?

    private let fileManager = FileManager.default
    private let directory: URL
    private let audioDirectory: URL
    private let indexURL: URL
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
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
        } catch {
            disableLibraryChanges("TuneIndex could not prepare private local storage. Existing files were preserved and library changes are disabled. \(error.localizedDescription)")
        }
        do { try loadLibrary() }
        catch { disableLibraryChanges(error.localizedDescription, libraryIsReadable: false) }
        do { try protectManagedStorage() }
        catch { disableLibraryChanges("TuneIndex could not confirm file protection and backup settings. Existing tracks remain available, but library changes are disabled. \(error.localizedDescription)") }
    }

    func track(id: UUID) -> DiscoveryTrack? {
        tracks.first { $0.id == id }
    }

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
        guard isSafeStoredFilename(track.storedFilename) else {
            return nil
        }
        let rootPath = audioDirectory.standardizedFileURL.resolvingSymlinksInPath().path + "/"
        let localURL = audioDirectory.appending(path: track.storedFilename).standardizedFileURL
        let resolvedURL = localURL.resolvingSymlinksInPath()
        guard resolvedURL.path.hasPrefix(rootPath),
              fileManager.fileExists(atPath: localURL.path),
              let attributes = try? fileManager.attributesOfItem(atPath: localURL.path),
              let type = attributes[.type] as? FileAttributeType,
              type != .typeSymbolicLink else { return nil }
        return localURL
    }

    func importTracks(from pickedURLs: [URL]) async {
        guard canModifyLibrary, !pickedURLs.isEmpty, !isImporting else { return }
        guard pickedURLs.count <= maximumTuneIndexBatchImportCount else {
            errorMessage = "Choose no more than \(maximumTuneIndexBatchImportCount) audio files per import."
            return
        }
        let selectedURLs = pickedURLs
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

        for (index, pickedURL) in selectedURLs.enumerated() {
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
            : "\(importedCount) of \(selectedURLs.count) audio files added."
        if !failures.isEmpty {
            let details = "Some files could not be imported: " + failures.prefix(3).joined(separator: " · ")
            errorMessage = errorMessage.map { $0 + " " + details } ?? details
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

        let sourceValues = try pickedURL.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
        guard sourceValues.isRegularFile != false else { throw DiscoveryError.unreadableAudio }
        if let size = sourceValues.fileSize, size > maximumTuneIndexAudioFileBytes {
            throw DiscoveryError.audioFileTooLarge
        }

        let id = UUID()
        let candidateSuffix = pickedURL.pathExtension.lowercased()
        let suffix = !candidateSuffix.isEmpty
            && candidateSuffix.count <= 12
            && candidateSuffix.unicodeScalars.allSatisfy({ CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyz0123456789").contains($0) })
            ? candidateSuffix
            : "audio"
        let destination = audioDirectory.appending(path: "\(id.uuidString).\(suffix)")
        do {
            try await Task.detached(priority: .utility) {
                try TuneIndexAudioCopier.copy(from: pickedURL, to: destination)
            }.value
        } catch let importFailure {
            if fileManager.fileExists(atPath: destination.path) {
                do { try fileManager.removeItem(at: destination) }
                catch {
                    disableLibraryChanges("TuneIndex could not remove a partial private import. Existing catalog data was preserved and library changes are disabled. \(error.localizedDescription)")
                    throw DiscoveryError.importCleanupFailed(
                        importFailure: importFailure.localizedDescription,
                        cleanupFailure: error.localizedDescription
                    )
                }
            }
            throw importFailure
        }

        do {
            let copiedSize = try destination.resourceValues(forKeys: [.fileSizeKey]).fileSize
            if let copiedSize, copiedSize > maximumTuneIndexAudioFileBytes { throw DiscoveryError.audioFileTooLarge }
            try applyStorageAttributes(to: destination)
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
        } catch let importFailure {
            if fileManager.fileExists(atPath: destination.path) {
                do { try fileManager.removeItem(at: destination) }
                catch {
                    disableLibraryChanges("TuneIndex could not remove a partial private import. Existing catalog data was preserved and library changes are disabled. \(error.localizedDescription)")
                    throw DiscoveryError.importCleanupFailed(
                        importFailure: importFailure.localizedDescription,
                        cleanupFailure: error.localizedDescription
                    )
                }
            }
            throw importFailure
        }
    }

    func toggleFavorite(id: UUID) {
        guard canModifyLibrary else {
            errorMessage = storageMessage ?? "The TuneIndex library is read-only. Existing files were preserved."
            return
        }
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
        guard canModifyLibrary, MusicUnderstandingAnalyzer.isAvailable, !isAnalyzing else { return }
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

    func remove(_ track: DiscoveryTrack) async throws {
        guard canModifyLibrary else { throw DiscoveryError.damagedLibrary }
        if activeAnalysisTrackID == track.id {
            analysisCancelRequested = true
            isCancellingAnalysis = true
            await activeOperation?.cancel()
        }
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
        return [Self.spreadsheetSafeText(track.title), durationText, favoriteText, tempoText, keysText, sectionText, paceText, instrumentsText, loudnessText, peakText]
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
            canSearchWithIntent = false
            throw DiscoveryError.unsupportedLibraryVersion
        } catch {
            canSearchWithIntent = false
            throw DiscoveryError.damagedLibrary
        }
    }

    private func saveLibrary(_ newTracks: [DiscoveryTrack]) throws {
        guard canModifyLibrary else { throw DiscoveryError.damagedLibrary }
        let data = try encoder.encode(DiscoveryLibraryDocument(tracks: newTracks))
        try data.write(to: indexURL, options: [.atomic, .completeFileProtection])
        tracks = newTracks.sorted { $0.importedAt > $1.importedAt }
        do { try applyStorageAttributes(to: indexURL) }
        catch {
            disableLibraryChanges("TuneIndex saved the latest catalog, but could not confirm its file protection and backup settings. Changes are now disabled. \(error.localizedDescription)")
        }
    }

    private func protectManagedStorage() throws {
        try fileManager.createDirectory(at: audioDirectory, withIntermediateDirectories: true)
        try applyStorageAttributes(to: directory)
        try applyStorageAttributes(to: audioDirectory)
        if fileManager.fileExists(atPath: indexURL.path) { try applyStorageAttributes(to: indexURL) }
        for track in tracks {
            if let url = audioURL(for: track) { try applyStorageAttributes(to: url) }
        }
    }

    private func applyStorageAttributes(to url: URL) throws {
        try fileManager.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: url.path)
        var mutableURL = url
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try mutableURL.setResourceValues(values)
    }

    private func isSafeStoredFilename(_ filename: String) -> Bool {
        guard !filename.isEmpty, filename != ".", filename != "..", !filename.contains("\0"),
              URL(fileURLWithPath: filename).lastPathComponent == filename else { return false }
        return true
    }

    private func disableLibraryChanges(_ message: String, libraryIsReadable: Bool = true) {
        canModifyLibrary = false
        storageMessage = message
        errorMessage = message
        if !libraryIsReadable { canSearchWithIntent = false }
    }

    private static func spreadsheetSafeText(_ value: String) -> String {
        let significant = value.drop(while: { $0.isWhitespace || $0 == "\u{FEFF}" })
        guard let first = significant.first, "=+-@\t\r".contains(first) else { return value }
        return "'" + value
    }

    private static func csvEscape(_ value: String) -> String {
        "\"\(value.replacingOccurrences(of: "\"", with: "\"\""))\""
    }
}
