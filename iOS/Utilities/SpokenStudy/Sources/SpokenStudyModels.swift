import AVFAudio
import AVFoundation
import Foundation
import Observation
import UniformTypeIdentifiers
import NowPlaying

private let maximumSpokenAudioBytes = 1_024 * 1_024 * 1_024
private let maximumTranscriptBytes = 10 * 1_024 * 1_024
private let maximumTranscriptCharacters = 500_000

private func coordinatedCopyAudio(from source: URL, to destination: URL) throws {
    var result: Result<Void, Error>?
    var coordinationError: NSError?
    let coordinator = NSFileCoordinator(filePresenter: nil)
    coordinator.coordinate(readingItemAt: source, options: [], error: &coordinationError) { coordinatedURL in
        do {
            if let size = try coordinatedURL.resourceValues(forKeys: [.fileSizeKey]).fileSize,
               size > maximumSpokenAudioBytes {
                throw SpokenStudyError.audioTooLarge
            }
            try FileManager.default.copyItem(at: coordinatedURL, to: destination)
            if let size = try destination.resourceValues(forKeys: [.fileSizeKey]).fileSize,
               size > maximumSpokenAudioBytes {
                throw SpokenStudyError.audioTooLarge
            }
            result = .success(())
        } catch {
            try? FileManager.default.removeItem(at: destination)
            result = .failure(error)
        }
    }
    if let coordinationError { throw coordinationError }
    guard let result else { throw SpokenStudyError.invalidAudio }
    try result.get()
}

private func coordinatedReadTranscript(from source: URL) throws -> Data {
    var result: Result<Data, Error>?
    var coordinationError: NSError?
    let coordinator = NSFileCoordinator(filePresenter: nil)
    coordinator.coordinate(readingItemAt: source, options: [], error: &coordinationError) { coordinatedURL in
        do {
            if let size = try coordinatedURL.resourceValues(forKeys: [.fileSizeKey]).fileSize,
               size > maximumTranscriptBytes {
                throw SpokenStudyError.transcriptTooLarge
            }
            let data = try Data(contentsOf: coordinatedURL, options: .mappedIfSafe)
            guard data.count <= maximumTranscriptBytes else { throw SpokenStudyError.transcriptTooLarge }
            result = .success(data)
        } catch {
            result = .failure(error)
        }
    }
    if let coordinationError { throw coordinationError }
    guard let result else { throw SpokenStudyError.transcriptTooLarge }
    return try result.get()
}

struct SpokenTranscriptCue: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var startSeconds: TimeInterval
    var endSeconds: TimeInterval
    var text: String
}

struct ListeningBookmark: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String
    var seconds: TimeInterval
}

struct SpokenTrack: Identifiable, Codable, Hashable {
    var id: UUID
    var title: String
    var source: String
    var storedFilename: String
    var importedAt: Date
    var duration: TimeInterval
    var lastPosition: TimeInterval
    var transcriptText: String
    var transcriptCues: [SpokenTranscriptCue]
    var notes: String
    var bookmarks: [ListeningBookmark]
    var studyBrief: String? = nil
    var isFavorite = false

    var searchableText: String {
        ([title, source, transcriptText, notes, studyBrief ?? ""] + bookmarks.map(\.title))
            .joined(separator: "\n")
    }
}

struct SpokenLibraryDocument: Codable {
    var schemaVersion: Int
    var tracks: [SpokenTrack]

    init(tracks: [SpokenTrack]) {
        schemaVersion = 1
        self.tracks = tracks
    }
}

enum SpokenStudyError: LocalizedError {
    case invalidAudio
    case missingAudio
    case unsupportedLibrary
    case damagedLibrary
    case storageUnavailable
    case audioTooLarge
    case playbackUnavailable
    case transcriptNotUTF8
    case transcriptTooLarge

    var errorDescription: String? {
        switch self {
        case .invalidAudio:
            return "This file does not contain readable audio. Choose another file to add it."
        case .missingAudio:
            return "The private audio copy is missing. Import the source file again to continue."
        case .unsupportedLibrary:
            return "This library was saved by a newer Spoken Study version. Update the app before changing it."
        case .damagedLibrary:
            return "The library index could not be read. Spoken Study kept the original file and will not overwrite the index."
        case .storageUnavailable:
            return "Spoken Study cannot confirm private local storage. Existing files were preserved and library changes are disabled."
        case .audioTooLarge:
            return "This audio file is over the 1 GB import limit. Choose a smaller file."
        case .playbackUnavailable:
            return "Spoken Study could not start audio playback. Try importing the file again."
        case .transcriptNotUTF8:
            return "The selected transcript is not readable UTF-8 text."
        case .transcriptTooLarge:
            return "This transcript is over the 10 MB or 500,000 character limit. Split it into smaller files."
        }
    }
}

@MainActor
@Observable
final class SpokenStudyStore {
    static let shared = SpokenStudyStore()

    private(set) var tracks: [SpokenTrack] = []
    private(set) var isImporting = false
    private(set) var isCancellingImport = false
    private(set) var importStatus: String?
    private(set) var canWriteLibrary = true
    private(set) var libraryStorageMessage: String?
    var errorMessage: String?

    let player = SpokenPlayer()

    @ObservationIgnored private let fileManager = FileManager.default
    @ObservationIgnored private let directory: URL
    @ObservationIgnored private let audioDirectory: URL
    @ObservationIgnored private let indexURL: URL
    @ObservationIgnored private let encoder = JSONEncoder()
    @ObservationIgnored private let decoder = JSONDecoder()
    @ObservationIgnored private var cancelImportRequested = false
    @ObservationIgnored private var lastPositionWrite = Date.distantPast

    init() {
        directory = URL.applicationSupportDirectory.appending(path: "SpokenStudy", directoryHint: .isDirectory)
        audioDirectory = directory.appending(path: "Audio", directoryHint: .isDirectory)
        indexURL = directory.appending(path: "library.json")
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601

        do {
            try fileManager.createDirectory(at: audioDirectory, withIntermediateDirectories: true)
            try applyPrivateStorage(directory)
            try applyPrivateStorage(audioDirectory)
            loadLibrary()
        } catch {
            disableLibraryWrites("Spoken Study could not safely open its local library. Existing files were preserved. \(error.localizedDescription)")
        }

        player.onPositionUpdate = { [weak self] trackID, position in
            self?.recordPosition(trackID: trackID, position: position, forceWrite: false)
        }
    }

    func track(id: UUID) -> SpokenTrack? {
        tracks.first { $0.id == id }
    }

    func audioURL(for track: SpokenTrack) -> URL? {
        guard !track.storedFilename.isEmpty,
              URL(fileURLWithPath: track.storedFilename).lastPathComponent == track.storedFilename else {
            return nil
        }
        let url = audioDirectory.appending(path: track.storedFilename)
        return fileManager.fileExists(atPath: url.path) ? url : nil
    }

    func importAudio(from pickedURLs: [URL]) async {
        guard canWriteLibrary else {
            errorMessage = libraryStorageMessage ?? SpokenStudyError.storageUnavailable.localizedDescription
            return
        }
        guard !pickedURLs.isEmpty, !isImporting else { return }
        isImporting = true
        isCancellingImport = false
        cancelImportRequested = false
        errorMessage = nil
        var importedCount = 0
        var failures: [String] = []
        defer {
            isImporting = false
            isCancellingImport = false
            cancelImportRequested = false
        }

        for (index, sourceURL) in pickedURLs.enumerated() {
            guard !cancelImportRequested, canWriteLibrary else { break }
            importStatus = "Importing \(index + 1) of \(pickedURLs.count)…"
            do {
                try await importOneAudioFile(sourceURL)
                importedCount += 1
            } catch is CancellationError {
                break
            } catch {
                failures.append("\(sourceURL.lastPathComponent): \(error.localizedDescription)")
            }
        }

        importStatus = cancelImportRequested
            ? "\(importedCount) added · stopped after the current file."
            : "\(importedCount) of \(pickedURLs.count) audio files added."
        if !failures.isEmpty {
            errorMessage = "Some audio files could not be imported: " + failures.prefix(3).joined(separator: " · ")
        }
    }

    func cancelImport() {
        guard isImporting, !isCancellingImport else { return }
        cancelImportRequested = true
        isCancellingImport = true
    }

    private func importOneAudioFile(_ sourceURL: URL) async throws {
        let didStartAccess = sourceURL.startAccessingSecurityScopedResource()
        defer { if didStartAccess { sourceURL.stopAccessingSecurityScopedResource() } }

        let id = UUID()
        let candidateSuffix = sourceURL.pathExtension.lowercased()
        let suffix = !candidateSuffix.isEmpty && candidateSuffix.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) })
            ? candidateSuffix
            : "audio"
        let destination = audioDirectory.appending(path: "\(id.uuidString).\(suffix)")
        do {
            try await Task.detached(priority: .utility) {
                try coordinatedCopyAudio(from: sourceURL, to: destination)
            }.value
            try applyPrivateStorage(destination)
            let asset = AVURLAsset(url: destination, options: [AVURLAssetPreferPreciseDurationAndTimingKey: true])
            let duration = try await asset.load(.duration).seconds
            let mediaTracks = try await asset.load(.tracks)
            guard duration.isFinite, duration > 0,
                  mediaTracks.contains(where: { $0.mediaType == .audio }) else {
                throw SpokenStudyError.invalidAudio
            }

            let track = SpokenTrack(
                id: id,
                title: sourceURL.deletingPathExtension().lastPathComponent,
                source: "",
                storedFilename: destination.lastPathComponent,
                importedAt: .now,
                duration: duration,
                lastPosition: 0,
                transcriptText: "",
                transcriptCues: [],
                notes: "",
                bookmarks: []
            )
            try saveLibrary(tracks + [track])
        } catch {
            try? fileManager.removeItem(at: destination)
            throw error
        }
    }

    func startPlayback(trackID: UUID) async {
        guard let selected = track(id: trackID) else { return }
        persistCurrentPosition()
        guard let url = audioURL(for: selected) else {
            errorMessage = SpokenStudyError.missingAudio.localizedDescription
            return
        }
        player.load(selected, from: url)
        await player.play()
        if let playbackError = player.errorMessage { errorMessage = playbackError }
    }

    func togglePlayback(trackID: UUID) async {
        if player.currentTrack?.id == trackID {
            if player.isPlaying {
                player.pause()
                persistCurrentPosition()
            } else {
                await player.play()
            }
        } else {
            await startPlayback(trackID: trackID)
        }
    }

    func persistCurrentPosition() {
        guard let id = player.currentTrack?.id else { return }
        recordPosition(trackID: id, position: player.currentTime, forceWrite: true)
    }

    func saveNotes(trackID: UUID, notes: String) {
        guard var item = track(id: trackID) else { return }
        item.notes = String(notes.prefix(100_000))
        update(item)
    }

    func generateStudyBrief(trackID: UUID) async throws -> String {
        guard let item = track(id: trackID), !item.transcriptText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw SpokenStudyBriefError.transcriptRequired
        }
        return try await SpokenStudySummarizer.summarize(item.transcriptText)
    }

    @discardableResult
    func saveStudyBrief(trackID: UUID, brief: String) -> Bool {
        guard var item = track(id: trackID) else { return false }
        let cleanBrief = brief.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleanBrief.count <= 30_000 else {
            errorMessage = "This study guide is over 30,000 characters. Shorten it before saving."
            return false
        }
        item.studyBrief = cleanBrief.isEmpty ? nil : cleanBrief
        return update(item)
    }

    func saveSource(trackID: UUID, source: String) {
        guard var item = track(id: trackID) else { return }
        item.source = source.trimmingCharacters(in: .whitespacesAndNewlines)
        update(item)
    }

    @discardableResult
    func saveTranscript(trackID: UUID, text: String) -> Bool {
        guard var item = track(id: trackID) else { return false }
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n")
        let cleanText = normalized.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleanText.count <= maximumTranscriptCharacters else {
            errorMessage = SpokenStudyError.transcriptTooLarge.localizedDescription
            return false
        }
        item.transcriptText = cleanText
        item.transcriptCues = Self.parseCues(item.transcriptText, duration: item.duration)
        return update(item)
    }

    func importTranscript(from sourceURL: URL, for trackID: UUID) async throws {
        let didStartAccess = sourceURL.startAccessingSecurityScopedResource()
        defer { if didStartAccess { sourceURL.stopAccessingSecurityScopedResource() } }
        let data = try await Task.detached(priority: .utility) {
            try coordinatedReadTranscript(from: sourceURL)
        }.value
        guard let text = String(data: data, encoding: .utf8) else { throw SpokenStudyError.transcriptNotUTF8 }
        guard saveTranscript(trackID: trackID, text: text) else {
            throw NSError(domain: "SpokenStudy", code: 31, userInfo: [
                NSLocalizedDescriptionKey: errorMessage ?? SpokenStudyError.storageUnavailable.localizedDescription
            ])
        }
    }

    func addBookmark(trackID: UUID, title: String) {
        guard var item = track(id: trackID) else { return }
        let seconds = player.currentTrack?.id == trackID ? player.currentTime : item.lastPosition
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let bookmark = ListeningBookmark(title: cleanTitle.isEmpty ? "Saved moment" : cleanTitle, seconds: max(0, seconds))
        item.bookmarks.append(bookmark)
        item.bookmarks.sort { $0.seconds < $1.seconds }
        update(item)
    }

    func removeBookmark(trackID: UUID, bookmarkID: UUID) {
        guard var item = track(id: trackID) else { return }
        item.bookmarks.removeAll { $0.id == bookmarkID }
        update(item)
    }

    func toggleFavorite(trackID: UUID) {
        guard var item = track(id: trackID) else { return }
        item.isFavorite.toggle()
        update(item)
    }

    func remove(_ item: SpokenTrack) throws {
        guard canWriteLibrary else { throw SpokenStudyError.storageUnavailable }
        if player.currentTrack?.id == item.id {
            persistCurrentPosition()
            player.stop()
        }
        try saveLibrary(tracks.filter { $0.id != item.id })
        guard let url = audioURL(for: item) else { return }
        do { try fileManager.removeItem(at: url) }
        catch { errorMessage = "The track left the catalog, but its private audio copy remains: \(error.localizedDescription)" }
    }

    func exportText(for track: SpokenTrack) -> String {
        var lines = ["Spoken Study", "", track.title]
        if !track.source.isEmpty { lines.append("Source: \(track.source)") }
        if let studyBrief = track.studyBrief, !studyBrief.isEmpty { lines += ["", "Study guide", studyBrief] }
        if !track.notes.isEmpty { lines += ["", "Listening notes", track.notes] }
        if !track.transcriptText.isEmpty { lines += ["", "Transcript", track.transcriptText] }
        if !track.bookmarks.isEmpty {
            lines += ["", "Bookmarks"]
            lines += track.bookmarks.map { "\(Self.timeString($0.seconds)) — \($0.title)" }
        }
        lines += ["", "Audio is not included in this text export."]
        return lines.joined(separator: "\n")
    }

    func matchingTracks(for query: String, favoritesOnly: Bool) -> [SpokenTrack] {
        let terms = query.trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: \.isWhitespace).map(String.init)
        return tracks
            .filter { !favoritesOnly || $0.isFavorite }
            .filter { item in
                terms.allSatisfy { item.searchableText.localizedStandardContains($0) }
            }
            .sorted { $0.importedAt > $1.importedAt }
    }

    private func recordPosition(trackID: UUID, position: TimeInterval, forceWrite: Bool) {
        guard canWriteLibrary, position.isFinite, var item = track(id: trackID) else { return }
        let bounded = min(max(position, 0), item.duration)
        item.lastPosition = bounded
        let shouldWrite = forceWrite || Date().timeIntervalSince(lastPositionWrite) >= 15 || bounded >= item.duration
        guard shouldWrite else { return }
        do {
            try saveLibrary(tracks.filter { $0.id != trackID } + [item])
            lastPositionWrite = .now
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @discardableResult
    private func update(_ item: SpokenTrack) -> Bool {
        do {
            try saveLibrary(tracks.filter { $0.id != item.id } + [item])
            errorMessage = nil
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    private func loadLibrary() {
        guard fileManager.fileExists(atPath: indexURL.path) else { return }
        do {
            try applyPrivateStorage(indexURL)
            let data = try Data(contentsOf: indexURL)
            let document: SpokenLibraryDocument
            do {
                document = try decoder.decode(SpokenLibraryDocument.self, from: data)
            } catch {
                throw SpokenStudyError.damagedLibrary
            }
            guard document.schemaVersion == 1 else { throw SpokenStudyError.unsupportedLibrary }
            tracks = document.tracks.sorted { $0.importedAt > $1.importedAt }
        } catch SpokenStudyError.unsupportedLibrary {
            disableLibraryWrites(SpokenStudyError.unsupportedLibrary.localizedDescription)
        } catch SpokenStudyError.damagedLibrary {
            disableLibraryWrites(SpokenStudyError.damagedLibrary.localizedDescription)
        } catch {
            disableLibraryWrites("The local library could not be read or protected. Its existing index was preserved. \(error.localizedDescription)")
        }
    }

    private func saveLibrary(_ newTracks: [SpokenTrack]) throws {
        guard canWriteLibrary else { throw SpokenStudyError.storageUnavailable }
        let sorted = newTracks.sorted { $0.importedAt > $1.importedAt }
        let data = try encoder.encode(SpokenLibraryDocument(tracks: sorted))
        let previousData: Data?
        do {
            previousData = fileManager.fileExists(atPath: indexURL.path) ? try Data(contentsOf: indexURL) : nil
        } catch {
            disableLibraryWrites("The existing library index could not be read for a safe update. It was preserved. \(error.localizedDescription)")
            throw error
        }
        do {
            try applyPrivateStorage(directory)
            try data.write(to: indexURL, options: [.atomic, .completeFileProtection])
            try applyPrivateStorage(indexURL)
        } catch {
            let writeError = error
            do {
                if let previousData {
                    try previousData.write(to: indexURL, options: [.atomic, .completeFileProtection])
                    try applyPrivateStorage(indexURL)
                } else if fileManager.fileExists(atPath: indexURL.path) {
                    try fileManager.removeItem(at: indexURL)
                }
            } catch {
                disableLibraryWrites("The index write failed (\(writeError.localizedDescription)) and rollback failed (\(error.localizedDescription)). The current index was retained for recovery.")
                throw SpokenStudyError.storageUnavailable
            }
            disableLibraryWrites("The index write failed and the previous file was restored. \(writeError.localizedDescription)")
            throw writeError
        }
        tracks = sorted
    }

    private func applyPrivateStorage(_ url: URL) throws {
        do {
            try fileManager.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: url.path)
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            var target = url
            try target.setResourceValues(values)
        } catch {
            throw SpokenStudyError.storageUnavailable
        }
    }

    private func disableLibraryWrites(_ message: String) {
        canWriteLibrary = false
        libraryStorageMessage = message
        errorMessage = message
    }

    private static func parseCues(_ rawText: String, duration: TimeInterval) -> [SpokenTranscriptCue] {
        let normalized = rawText.replacingOccurrences(of: "\r\n", with: "\n")
        let blocks = normalized.components(separatedBy: "\n\n")
        var cues: [SpokenTranscriptCue] = []
        for block in blocks {
            let lines = block.split(separator: "\n", omittingEmptySubsequences: true).map(String.init)
            guard let timingIndex = lines.firstIndex(where: { $0.contains("-->") }) else { continue }
            let timing = lines[timingIndex].components(separatedBy: "-->")
            guard timing.count == 2,
                  let start = parseTimestamp(timing[0]),
                  let end = parseTimestamp(timing[1].split(whereSeparator: \.isWhitespace).first.map(String.init) ?? "") else { continue }
            let cueText = lines.dropFirst(timingIndex + 1).joined(separator: " ")
            let cleaned = stripMarkup(cueText).trimmingCharacters(in: .whitespacesAndNewlines)
            cues.append(SpokenTranscriptCue(startSeconds: start, endSeconds: end, text: cleaned))
            if cues.count >= 10_000 { break }
        }
        if cues.isEmpty {
            let plainText = normalized.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !plainText.isEmpty else { return [] }
            return [SpokenTranscriptCue(startSeconds: 0, endSeconds: max(duration, 0), text: plainText)]
        }
        return cues
            .filter { $0.startSeconds >= 0 && $0.startSeconds < duration && $0.endSeconds > $0.startSeconds }
            .map { cue in
                SpokenTranscriptCue(
                    id: cue.id,
                    startSeconds: cue.startSeconds,
                    endSeconds: min(cue.endSeconds, duration),
                    text: cue.text
                )
            }
            .sorted { $0.startSeconds < $1.startSeconds }
    }

    private static func parseTimestamp(_ input: String) -> TimeInterval? {
        let time = input.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        let parts = time.split(separator: ":")
        guard let last = parts.last, let seconds = Double(last) else { return nil }
        if parts.count == 3, let hours = Double(parts[0]), let minutes = Double(parts[1]) {
            return hours * 3600 + minutes * 60 + seconds
        }
        if parts.count == 2, let minutes = Double(parts[0]) {
            return minutes * 60 + seconds
        }
        return nil
    }

    private static func stripMarkup(_ text: String) -> String {
        guard let expression = try? NSRegularExpression(pattern: "<[^>]+>") else { return text }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return expression.stringByReplacingMatches(in: text, range: range, withTemplate: "")
    }

    static func timeString(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded(.down)))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let remainder = total % 60
        return hours > 0
            ? String(format: "%d:%02d:%02d", hours, minutes, remainder)
            : String(format: "%d:%02d", minutes, remainder)
    }
}

@MainActor
@Observable
final class SpokenPlayer {
    private(set) var currentTrack: SpokenTrack?
    private(set) var currentTime: TimeInterval = 0
    private(set) var duration: TimeInterval = 0
    private(set) var isPlaying = false
    private(set) var playbackRate: Float = 1
    var errorMessage: String?
    var onPositionUpdate: ((UUID, TimeInterval) -> Void)?

    @ObservationIgnored private let audioPlayer = AVPlayer()
    @ObservationIgnored private var periodicObserver: Any?
    @ObservationIgnored private var interruptionObserver: NSObjectProtocol?
    @ObservationIgnored private var endObserver: NSObjectProtocol?
    @ObservationIgnored private var systemNowPlayingCoordinator: (any SystemNowPlayingCoordinator)?
    private static let playbackRateKey = "spoken-study.playback-rate.v1"
    static let supportedRates: [Float] = [0.75, 1, 1.25, 1.5, 1.75, 2]

    init() {
        let savedRate = UserDefaults.standard.float(forKey: Self.playbackRateKey)
        playbackRate = Self.supportedRates.first(where: { abs($0 - savedRate) < 0.001 }) ?? 1
        audioPlayer.defaultRate = playbackRate
        periodicObserver = audioPlayer.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.5, preferredTimescale: 600),
            queue: .main
        ) { [weak self] time in
            guard time.seconds.isFinite else { return }
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.currentTime = time.seconds
                self.isPlaying = self.audioPlayer.timeControlStatus == .playing
                if let id = self.currentTrack?.id { self.onPositionUpdate?(id, time.seconds) }
                if time.seconds >= self.duration, self.duration > 0 {
                    self.isPlaying = false
                }
            }
        }
        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.didBecomeInactiveNotification,
            object: AVAudioSession.sharedInstance(),
            queue: .main
        ) { [weak self] notification in
            guard let context = notification.userInfo?[AVAudioSession.deactivationContextKey]
                as? AVAudioSession.DeactivationContext else { return }
            guard case .system = context.source else { return }
            Task { @MainActor [weak self] in self?.pause() }
        }
    }

    func load(_ track: SpokenTrack, from url: URL) {
        audioPlayer.pause()
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        currentTrack = track
        duration = track.duration
        currentTime = min(max(track.lastPosition, 0), track.duration)
        isPlaying = false
        errorMessage = nil

        let item = AVPlayerItem(url: url)
        item.audioTimePitchAlgorithm = .spectral
        audioPlayer.replaceCurrentItem(with: item)
        audioPlayer.defaultRate = playbackRate
        audioPlayer.seek(
            to: CMTime(seconds: currentTime, preferredTimescale: 600),
            toleranceBefore: .zero,
            toleranceAfter: .zero
        ) { _ in }
        endObserver = NotificationCenter.default.addObserver(
            forName: AVPlayerItem.didPlayToEndTimeNotification,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isPlaying = false
                self.currentTime = self.duration
                if let id = self.currentTrack?.id { self.onPositionUpdate?(id, self.duration) }
            }
        }
    }

    func play() async {
        guard currentTrack != nil, audioPlayer.currentItem != nil else {
            errorMessage = SpokenStudyError.playbackUnavailable.localizedDescription
            return
        }
        errorMessage = nil
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio)
            try session.setActive(true)
            await requestSystemNowPlayingPrimary()
            if currentTime >= duration { seek(to: 0) }
            audioPlayer.playImmediately(atRate: playbackRate)
            isPlaying = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func pause() {
        audioPlayer.pause()
        isPlaying = false
        if let id = currentTrack?.id { onPositionUpdate?(id, currentTime) }
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func stop() {
        pause()
        audioPlayer.replaceCurrentItem(with: nil)
        currentTrack = nil
        currentTime = 0
        duration = 0
    }

    func seek(to target: TimeInterval) {
        guard duration.isFinite, duration > 0 else { return }
        let bounded = min(max(target, 0), duration)
        audioPlayer.seek(
            to: CMTime(seconds: bounded, preferredTimescale: 600),
            toleranceBefore: .zero,
            toleranceAfter: .zero
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.currentTime = bounded
                if let id = self.currentTrack?.id { self.onPositionUpdate?(id, bounded) }
            }
        }
    }

    func skip(by seconds: TimeInterval) {
        seek(to: currentTime + seconds)
    }

    func setPlaybackRate(_ rate: Float) {
        guard Self.supportedRates.contains(where: { abs($0 - rate) < 0.001 }) else { return }
        playbackRate = rate
        audioPlayer.defaultRate = rate
        if isPlaying { audioPlayer.rate = rate }
        UserDefaults.standard.set(rate, forKey: Self.playbackRateKey)
    }

    private func requestSystemNowPlayingPrimary() async {
        guard let currentTrack else { return }
        if systemNowPlayingCoordinator == nil {
            systemNowPlayingCoordinator = SpokenNowPlayingCoordinator(player: self)
        }
        do {
            try await systemNowPlayingCoordinator?.requestPrimary()
        } catch {
            errorMessage = "Playback is active, but system playback controls could not be enabled: \(error.localizedDescription)"
        }
        self.currentTrack = currentTrack
    }
}

enum SpokenStudyBriefError: LocalizedError {
    case transcriptRequired

    var errorDescription: String? {
        switch self {
        case .transcriptRequired:
            return "Add a transcript before generating a study guide. Spoken Study does not transcribe audio automatically."
        }
    }
}

@MainActor
private protocol SystemNowPlayingCoordinator: AnyObject {
    func requestPrimary() async throws
}

@MainActor
@Observable
private final class SpokenNowPlayingModel: MediaSessionRepresentable {
    let id = "com.isaiahdupree.spokenstudy.local-session"
    weak var player: SpokenPlayer?

    init(player: SpokenPlayer) { self.player = player }

    var content: (any MediaContentRepresentable)? {
        guard let track = player?.currentTrack else { return nil }
        return GenericContent(
            id: track.id.uuidString,
            title: track.title,
            subtitle: track.source.isEmpty ? "Spoken Study" : track.source,
            type: .audio,
            duration: .finite(track.duration),
            artwork: nil
        )
    }

    var playbackSnapshot: MediaPlaybackSnapshot? {
        guard let player else { return nil }
        if player.isPlaying {
            return MediaPlaybackSnapshot(
                state: .playing(rate: player.playbackRate),
                elapsedTime: player.currentTime,
                timestamp: .now
            )
        }
        return MediaPlaybackSnapshot(state: .paused, elapsedTime: player.currentTime, timestamp: .now)
    }

    var commands: [MediaCommand] {
        [
            .play { [weak player] in
                guard let player else { return }
                await player.play()
            },
            .pause { [weak player] in player?.pause() },
            .skipBackward(preferredIntervals: [15]) { [weak player] interval in player?.skip(by: -interval) },
            .skipForward(preferredIntervals: [30]) { [weak player] interval in player?.skip(by: interval) },
            .seekToPosition { [weak player] position in player?.seek(to: position) },
            .changePlaybackRate(supported: SpokenPlayer.supportedRates) { [weak player] rate in player?.setPlaybackRate(rate) }
        ]
    }
}

@MainActor
@available(iOS 27.0, *)
private final class SpokenNowPlayingCoordinator: SystemNowPlayingCoordinator {
    private let model: SpokenNowPlayingModel
    private let session: MediaSession<SpokenNowPlayingModel>

    init(player: SpokenPlayer) {
        model = SpokenNowPlayingModel(player: player)
        session = MediaSession(model)
    }

    func requestPrimary() async throws {
        try await session.requestToBecomeSystemPrimary()
    }
}
