import AVFoundation
import Combine
import Foundation
import WidgetKit

@MainActor
final class TrackStudyStore: ObservableObject {
    static let shared = TrackStudyStore()

    @Published private(set) var tracks: [PracticeTrack] = []
    @Published private(set) var selectedTrackID: UUID?
    @Published private(set) var currentTime: TimeInterval = 0
    @Published private(set) var isPlaying = false
    @Published private(set) var playbackRate: Float
    @Published private(set) var isImporting = false
    @Published private(set) var isCancellingImport = false
    @Published private(set) var importStatusMessage: String?
    @Published private(set) var isAnalyzing = false
    @Published private(set) var activeLoopID: UUID?
    @Published private(set) var isStorageProtected = true
    @Published private(set) var canReadLibrary = true
    @Published private(set) var storageWarning: String?
    @Published var errorMessage: String?

    private let player = AVPlayer()
    private static let playbackRateKey = "track-study.playback-rate.v1"
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    private var periodicTimeObserver: Any?
    private var playbackRequested = false
    private var isWrappingLoop = false
    private var importCancelRequested = false
    private var activeAnalysisID: UUID?
    private var activeAnalysisOperation: (any MusicAnalysisOperation)?

    init() {
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let savedRate = Float(UserDefaults.standard.double(forKey: Self.playbackRateKey))
        playbackRate = PracticePlaybackRate.allCases
            .first(where: { abs($0.rawValue - savedRate) < 0.001 })?.rawValue ?? PracticePlaybackRate.normal.rawValue
        player.defaultRate = playbackRate
        loadSavedTrack()
        do {
            try applyBackupExclusions()
        } catch {
            isStorageProtected = false
            storageWarning = "Some Track Study files could not be marked private. Existing tracks can play, but changes are disabled. \(error.localizedDescription)"
            errorMessage = storageWarning
        }
        publishWidgetSnapshot()
        periodicTimeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.2, preferredTimescale: 600),
            queue: .main
        ) { [weak self] time in
            guard time.seconds.isFinite else { return }
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.currentTime = time.seconds
                self.isPlaying = self.player.timeControlStatus == .playing
                self.wrapPlaybackLoopIfNeeded(at: time.seconds)
                if time.seconds >= self.duration, self.activeLoopID == nil {
                    self.playbackRequested = false
                    self.isPlaying = false
                }
            }
        }
    }

    var track: PracticeTrack? {
        guard let selectedTrackID else { return nil }
        return tracks.first { $0.id == selectedTrackID }
    }

    var duration: TimeInterval { track?.duration ?? 0 }
    var canModifyLibrary: Bool { isStorageProtected && canReadLibrary }

    func importTracks(from pickedURLs: [URL]) async {
        guard !pickedURLs.isEmpty, !isImporting else { return }
        guard canModifyLibrary else {
            if canReadLibrary {
                errorMessage = TrackStudyError.storageUnavailable.localizedDescription
            }
            return
        }
        isImporting = true
        importCancelRequested = false
        isCancellingImport = false
        errorMessage = nil
        importStatusMessage = nil
        defer {
            isImporting = false
            isCancellingImport = false
            importCancelRequested = false
        }

        var importedCount = 0
        var failures: [String] = []
        for (index, pickedURL) in pickedURLs.enumerated() {
            guard !importCancelRequested else { break }
            importStatusMessage = "Importing file \(index + 1) of \(pickedURLs.count)…"
            do {
                try await importTrackFile(from: pickedURL)
                importedCount += 1
            } catch is CancellationError {
                break
            } catch {
                failures.append("\(pickedURL.lastPathComponent): \(error.localizedDescription)")
            }
        }

        let stopped = importCancelRequested
        importStatusMessage = stopped
            ? "\(importedCount) added · stopped after the current file."
            : "\(importedCount) of \(pickedURLs.count) audio file\(pickedURLs.count == 1 ? "" : "s") added."
        if !failures.isEmpty {
            let displayedFailures = failures.prefix(3).joined(separator: " · ")
            let remainingCount = failures.count - min(failures.count, 3)
            let remaining = remainingCount > 0 ? " · \(remainingCount) more failed" : ""
            errorMessage = "Some files could not be imported: \(displayedFailures)\(remaining)"
        }
    }

    func cancelImport() {
        guard isImporting, !isCancellingImport else { return }
        importCancelRequested = true
        isCancellingImport = true
    }

    private func importTrackFile(from pickedURL: URL) async throws {
        let didStartAccess = pickedURL.startAccessingSecurityScopedResource()
        defer {
            if didStartAccess { pickedURL.stopAccessingSecurityScopedResource() }
        }

        let previousTracks = tracks
        let previousSelectedTrackID = selectedTrackID
        var copiedURL: URL?
        do {
            let identifier = UUID()
            let fileExtension = pickedURL.pathExtension.isEmpty ? "audio" : pickedURL.pathExtension
            let destination = try tracksDirectory().appendingPathComponent("\(identifier.uuidString).\(fileExtension)")
            copiedURL = destination
            try await Task.detached(priority: .utility) {
                try FileManager.default.copyItem(at: pickedURL, to: destination)
            }.value
            try markPrivateStorage(at: destination)

            let asset = AVURLAsset(url: destination)
            let duration = try await asset.load(.duration).seconds
            let mediaTracks = try await asset.load(.tracks)
            guard duration.isFinite, duration > 0,
                  mediaTracks.contains(where: { $0.mediaType == .audio }) else {
                throw TrackStudyError.invalidAudioFile
            }

            let imported = PracticeTrack(
                id: identifier,
                title: pickedURL.deletingPathExtension().lastPathComponent,
                storedFilename: destination.lastPathComponent,
                importedAt: .now,
                duration: duration,
                markers: [],
                analysis: nil
            )
            tracks.insert(imported, at: 0)
            selectedTrackID = imported.id
            try saveLibrary()
            cancelAnalysis()
            player.pause()
            playbackRequested = false
            isPlaying = false
            activeLoopID = nil
            player.replaceCurrentItem(with: makePlayerItem(url: destination))
            player.seek(to: .zero, toleranceBefore: .zero, toleranceAfter: .zero) { _ in }
            currentTime = 0
            isPlaying = false
        } catch {
            if let copiedURL { try? FileManager.default.removeItem(at: copiedURL) }
            tracks = previousTracks
            selectedTrackID = previousSelectedTrackID
            throw error
        }
    }

    func selectTrack(_ identifier: UUID) {
        guard identifier != selectedTrackID,
              tracks.contains(where: { $0.id == identifier }) else { return }
        let previousSelectedTrackID = selectedTrackID
        selectedTrackID = identifier
        do {
            try saveLibrary()
        } catch {
            selectedTrackID = previousSelectedTrackID
            errorMessage = error.localizedDescription
            return
        }
        cancelAnalysis()
        player.pause()
        playbackRequested = false
        isPlaying = false
        activeLoopID = nil
        currentTime = 0
        loadSelectedTrackIntoPlayer()
        player.seek(to: .zero, toleranceBefore: .zero, toleranceAfter: .zero) { _ in }
    }

    func togglePlayback() {
        guard track != nil, player.currentItem != nil else { return }
        if playbackRequested {
            playbackRequested = false
            player.pause()
            isPlaying = false
        } else {
            if duration > 0, currentTime >= duration { seek(to: activeLoopStart ?? 0) }
            playbackRequested = true
            player.play()
            isPlaying = true
        }
    }

    func setPlaybackRate(_ requestedRate: Float) {
        guard let rate = PracticePlaybackRate.allCases
            .first(where: { abs($0.rawValue - requestedRate) < 0.001 })?.rawValue else { return }
        playbackRate = rate
        player.defaultRate = rate
        player.currentItem?.audioTimePitchAlgorithm = .spectral
        UserDefaults.standard.set(Double(rate), forKey: Self.playbackRateKey)
        if playbackRequested { player.rate = rate }
    }

    func seek(to seconds: TimeInterval) {
        guard duration > 0 else { return }
        var clamped = min(max(seconds, 0), duration)
        if let activeLoop,
           activeLoop.endSeconds > activeLoop.startSeconds {
            clamped = min(max(clamped, activeLoop.startSeconds), activeLoop.endSeconds - 0.05)
        }
        player.seek(
            to: CMTime(seconds: clamped, preferredTimescale: 600),
            toleranceBefore: .zero,
            toleranceAfter: .zero
        ) { _ in }
        currentTime = clamped
    }

    @discardableResult
    func addMarker(title: String, at position: TimeInterval? = nil) -> Bool {
        guard canReadLibrary else { return false }
        guard isStorageProtected else {
            errorMessage = TrackStudyError.storageUnavailable.localizedDescription
            return false
        }
        guard var track else { return false }
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let position = position ?? currentTime
        let marker = PracticeMarker(
            title: trimmed.isEmpty ? "Practice \(track.markers.count + 1)" : trimmed,
            seconds: min(max(position, 0), track.duration)
        )
        track.markers.append(marker)
        track.markers.sort { $0.seconds < $1.seconds }
        return replaceSelectedTrack(with: track)
    }

    func removeMarker(_ marker: PracticeMarker) {
        guard var track else { return }
        track.markers.removeAll { $0.id == marker.id }
        replaceSelectedTrack(with: track)
    }

    func jumpToMarker(_ marker: PracticeMarker) {
        seek(to: marker.seconds)
    }

    func saveLoop(title: String, startSeconds: TimeInterval, endSeconds: TimeInterval) {
        errorMessage = nil
        guard var track else { return }
        guard startSeconds.isFinite, endSeconds.isFinite,
              startSeconds >= 0, endSeconds <= track.duration,
              endSeconds - startSeconds >= 0.5 else {
            errorMessage = "Set A and B at least half a second apart, with B after A."
            return
        }
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let loop = PracticeLoop(
            title: trimmed.isEmpty ? "Loop \(track.loops.count + 1)" : trimmed,
            startSeconds: startSeconds,
            endSeconds: endSeconds
        )
        track.loops.append(loop)
        track.loops.sort { $0.startSeconds < $1.startSeconds }
        replaceSelectedTrack(with: track)
    }

    func toggleLoopPlayback(_ loop: PracticeLoop) {
        guard track?.loops.contains(where: { $0.id == loop.id }) == true else { return }
        if activeLoopID == loop.id {
            activeLoopID = nil
        } else {
            activeLoopID = loop.id
            seek(to: loop.startSeconds)
        }
    }

    func removeLoop(_ loop: PracticeLoop) {
        guard var track else { return }
        track.loops.removeAll { $0.id == loop.id }
        if activeLoopID == loop.id { activeLoopID = nil }
        replaceSelectedTrack(with: track)
    }

    func analyzeTrack() async {
        guard canModifyLibrary, let sourceTrack = track, !isAnalyzing else { return }
        let analysisID = UUID()
        activeAnalysisID = analysisID
        isAnalyzing = true
        errorMessage = nil
        defer {
            if activeAnalysisID == analysisID {
                activeAnalysisID = nil
                activeAnalysisOperation = nil
                isAnalyzing = false
            }
        }

        do {
            let operation = try await MusicUnderstandingAnalyzer.makeOperation(fileURL: fileURL(for: sourceTrack))
            guard activeAnalysisID == analysisID, track?.id == sourceTrack.id else {
                await operation.cancel()
                return
            }
            activeAnalysisOperation = operation

            let result = try await operation.analyze()
            try Task.checkCancellation()
            guard activeAnalysisID == analysisID, track?.id == sourceTrack.id else { return }

            var updatedTrack = sourceTrack
            updatedTrack.analysis = result
            replaceSelectedTrack(with: updatedTrack)
        } catch {
            guard activeAnalysisID == analysisID else { return }
            if error is CancellationError { return }
            errorMessage = error.localizedDescription
        }
    }

    func cancelAnalysis() {
        guard activeAnalysisID != nil else { return }
        let operation = activeAnalysisOperation
        activeAnalysisID = nil
        activeAnalysisOperation = nil
        isAnalyzing = false
        guard let operation else { return }
        Task { await operation.cancel() }
    }

    func removeTrack() {
        guard let removedTrack = track else { return }
        cancelAnalysis()
        player.pause()
        playbackRequested = false
        player.replaceCurrentItem(with: nil)
        isPlaying = false
        currentTime = 0
        activeLoopID = nil
        tracks.removeAll { $0.id == removedTrack.id }
        selectedTrackID = tracks.first?.id
        do {
            try saveLibrary()
        } catch {
            tracks.append(removedTrack)
            tracks.sort { $0.importedAt > $1.importedAt }
            selectedTrackID = removedTrack.id
            loadSelectedTrackIntoPlayer()
            errorMessage = error.localizedDescription
            return
        }

        var audioCleanupWarning: String?
        do {
            let audioURL = try fileURL(for: removedTrack)
            if FileManager.default.fileExists(atPath: audioURL.path) {
                try FileManager.default.removeItem(at: audioURL)
            }
        } catch {
            audioCleanupWarning = "Track removed from the library, but its private audio copy could not be deleted: \(error.localizedDescription)"
        }
        loadSelectedTrackIntoPlayer()
        if let audioCleanupWarning { errorMessage = audioCleanupWarning }
    }

    private func loadSavedTrack() {
        var libraryUpgradeWarning: String?
        do {
            let index = try indexURL()
            let data: Data
            do {
                data = try Data(contentsOf: index)
            } catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
                // No index exists until the first import. All other read errors must protect the library.
                return
            }
            if let savedLibrary = try? decoder.decode(PracticeLibraryDocument.self, from: data) {
                guard savedLibrary.schemaVersion == 1 else {
                    throw TrackStudyError.unsupportedLibraryVersion
                }
                tracks = savedLibrary.tracks
                selectedTrackID = savedLibrary.selectedTrackID.flatMap { id in
                    tracks.contains(where: { $0.id == id }) ? id : nil
                } ?? tracks.first?.id
            } else {
                let legacyTrack = try decoder.decode(PracticeTrack.self, from: data)
                tracks = [legacyTrack]
                selectedTrackID = legacyTrack.id
                do {
                    try saveLibrary()
                } catch {
                    libraryUpgradeWarning = "Track loaded, but the library format could not be upgraded: \(error.localizedDescription)"
                }
            }
            loadSelectedTrackIntoPlayer()
            if let libraryUpgradeWarning {
                let playerWarning = errorMessage
                errorMessage = [libraryUpgradeWarning, playerWarning]
                    .compactMap { $0 }
                    .joined(separator: " ")
            }
        } catch {
            canReadLibrary = false
            errorMessage = "The saved track library could not be read: \(error.localizedDescription)"
        }
    }

    private func loadSelectedTrackIntoPlayer() {
        guard let track else {
            player.replaceCurrentItem(with: nil)
            errorMessage = nil
            return
        }
        guard let audioURL = try? fileURL(for: track),
              FileManager.default.fileExists(atPath: audioURL.path) else {
            player.replaceCurrentItem(with: nil)
            errorMessage = TrackStudyError.audioFileMissing.localizedDescription
            return
        }
        player.replaceCurrentItem(with: makePlayerItem(url: audioURL))
        errorMessage = nil
    }

    private func wrapPlaybackLoopIfNeeded(at seconds: TimeInterval) {
        guard playbackRequested,
              !isWrappingLoop,
              let activeLoopID,
              let loop = track?.loops.first(where: { $0.id == activeLoopID }),
              seconds >= loop.endSeconds else { return }

        isWrappingLoop = true
        player.seek(
            to: CMTime(seconds: loop.startSeconds, preferredTimescale: 600),
            toleranceBefore: .zero,
            toleranceAfter: .zero
        ) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isWrappingLoop = false
                guard self.playbackRequested, self.activeLoopID == loop.id else { return }
                self.player.play()
                self.isPlaying = true
            }
        }
        currentTime = loop.startSeconds
    }

    private var activeLoop: PracticeLoop? {
        guard let activeLoopID else { return nil }
        return track?.loops.first(where: { $0.id == activeLoopID })
    }

    private var activeLoopStart: TimeInterval? {
        activeLoop?.startSeconds
    }

    private func saveLibrary() throws {
        guard canReadLibrary else { throw TrackStudyError.unsupportedLibraryVersion }
        guard isStorageProtected else { throw TrackStudyError.storageUnavailable }
        let document = PracticeLibraryDocument(tracks: tracks, selectedTrackID: selectedTrackID)
        let data = try encoder.encode(document)
        let destination = try indexURL()
        let previousData: Data?
        if FileManager.default.fileExists(atPath: destination.path) {
            previousData = try Data(contentsOf: destination)
        } else {
            previousData = nil
        }
        try data.write(to: destination, options: [.atomic, .completeFileProtection])
        do {
            try markPrivateStorage(at: destination)
        } catch {
            if let previousData {
                try? previousData.write(to: destination, options: [.atomic, .completeFileProtection])
                try? markPrivateStorage(at: destination)
            } else {
                try? FileManager.default.removeItem(at: destination)
            }
            throw error
        }
        publishWidgetSnapshot()
    }

    @discardableResult
    private func replaceSelectedTrack(with updatedTrack: PracticeTrack) -> Bool {
        guard let index = tracks.firstIndex(where: { $0.id == updatedTrack.id }) else { return false }
        let previousTrack = tracks[index]
        tracks[index] = updatedTrack
        do {
            try saveLibrary()
            errorMessage = nil
            return true
        } catch {
            tracks[index] = previousTrack
            errorMessage = error.localizedDescription
            return false
        }
    }

    private func publishWidgetSnapshot() {
        let selectedTrack = track
        TrackStudyWidgetBridge.write(
            TrackStudyWidgetSnapshot(
                hasTrack: selectedTrack != nil,
                markerCount: selectedTrack?.markers.count ?? 0,
                loopCount: selectedTrack?.loops.count ?? 0,
                hasAnalysis: selectedTrack?.analysis != nil,
                isAvailable: canReadLibrary
            )
        )
        WidgetCenter.shared.reloadTimelines(ofKind: TrackStudyWidgetBridge.kind)
    }

    private func makePlayerItem(url: URL) -> AVPlayerItem {
        let item = AVPlayerItem(url: url)
        item.audioTimePitchAlgorithm = .spectral
        return item
    }

    private func baseDirectory() throws -> URL {
        let support = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let directory = support.appendingPathComponent("TrackStudy", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try markPrivateStorage(at: directory)
        return directory
    }

    private func tracksDirectory() throws -> URL {
        let directory = try baseDirectory().appendingPathComponent("Tracks", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try markPrivateStorage(at: directory)
        return directory
    }

    private func applyBackupExclusions() throws {
        _ = try baseDirectory()
        _ = try tracksDirectory()
        for track in tracks {
            let audioURL = try fileURL(for: track)
            if FileManager.default.fileExists(atPath: audioURL.path) {
                try markPrivateStorage(at: audioURL)
            }
        }
        let index = try indexURL()
        if FileManager.default.fileExists(atPath: index.path) {
            try markPrivateStorage(at: index)
        }
    }

    private func markPrivateStorage(at url: URL) throws {
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var localURL = url
        try localURL.setResourceValues(values)
        try FileManager.default.setAttributes(
            [.protectionKey: FileProtectionType.complete],
            ofItemAtPath: url.path
        )
    }

    private func indexURL() throws -> URL {
        try baseDirectory().appendingPathComponent("track.json")
    }

    private func fileURL(for track: PracticeTrack) throws -> URL {
        try tracksDirectory().appendingPathComponent(track.storedFilename)
    }
}
