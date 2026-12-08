import AppIntents
import AVFoundation
import CoreSpotlight
import Foundation
import Observation

@MainActor
@Observable
final class VideoStudyStore {
    static let shared = VideoStudyStore()

    private(set) var videos: [StudyVideo] = []
    private(set) var currentVideoID: UUID?
    private(set) var currentTime: TimeInterval = 0
    private(set) var isImporting = false
    private(set) var isCancellingImport = false
    private(set) var importStatusMessage: String?
    private(set) var spotlightEnabled = false
    private(set) var storageWarning: String?
    var errorMessage: String?

    var canModifyLibrary: Bool { canWriteLibrary }

    var currentVideo: StudyVideo? {
        guard let currentVideoID else { return nil }
        return videos.first { $0.id == currentVideoID }
    }

    @ObservationIgnored let player = AVPlayer()
    @ObservationIgnored private let fileManager = FileManager.default
    @ObservationIgnored private let directory: URL
    @ObservationIgnored private let videoDirectory: URL
    @ObservationIgnored private let indexURL: URL
    @ObservationIgnored private let encoder = JSONEncoder()
    @ObservationIgnored private let decoder = JSONDecoder()
    @ObservationIgnored private var canWriteLibrary = true
    @ObservationIgnored private var progressObserver: Any?
    @ObservationIgnored private var lastProgressWrite = Date.distantPast
    @ObservationIgnored private var activeImportID: UUID?

    init() {
        directory = URL.applicationSupportDirectory.appending(path: "VideoStudy", directoryHint: .isDirectory)
        videoDirectory = directory.appending(path: "Videos", directoryHint: .isDirectory)
        indexURL = directory.appending(path: "library.json")
        spotlightEnabled = UserDefaults.standard.bool(forKey: Self.spotlightPreferenceKey)
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601

        do {
            try fileManager.createDirectory(at: videoDirectory, withIntermediateDirectories: true)
            try loadLibrary()
        } catch {
            canWriteLibrary = false
            errorMessage = error.localizedDescription
        }

        do {
            try applyPrivateStorage(to: directory)
            try applyPrivateStorage(to: videoDirectory)
            if fileManager.fileExists(atPath: indexURL.path) {
                try applyPrivateStorage(to: indexURL)
            }
            for url in try fileManager.contentsOfDirectory(at: videoDirectory, includingPropertiesForKeys: nil) {
                try applyPrivateStorage(to: url)
            }
        } catch {
            canWriteLibrary = false
            storageWarning = "Video Study could not confirm private file protection. Existing videos remain available for playback, but changes are disabled. \(error.localizedDescription)"
        }

        if spotlightEnabled {
            Task { await rebuildSpotlightIndex() }
        }

        progressObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 1, preferredTimescale: 600),
            queue: .main
        ) { [weak self] time in
            guard time.seconds.isFinite else { return }
            Task { @MainActor [weak self] in
                self?.recordPlaybackPosition(time.seconds)
            }
        }
    }

    deinit {
        if let progressObserver {
            player.removeTimeObserver(progressObserver)
        }
    }

    func localURL(for video: StudyVideo) -> URL? {
        guard !video.storedFilename.isEmpty,
              URL(fileURLWithPath: video.storedFilename).lastPathComponent == video.storedFilename else {
            return nil
        }
        let url = videoDirectory.appending(path: video.storedFilename)
        return fileManager.fileExists(atPath: url.path) ? url : nil
    }

    func importVideo(from sourceURL: URL) async {
        guard canWriteLibrary, !isImporting else { return }
        let requestID = UUID()
        activeImportID = requestID
        isImporting = true
        isCancellingImport = false
        importStatusMessage = nil
        errorMessage = nil
        defer {
            if activeImportID == requestID { activeImportID = nil }
            isImporting = false
            isCancellingImport = false
        }
        let id = UUID()
        let ext = sourceURL.pathExtension.isEmpty ? "mov" : sourceURL.pathExtension
        let destination = videoDirectory.appending(path: "\(id.uuidString).\(ext)")
        var copiedURL: URL?
        let didStartAccess = sourceURL.startAccessingSecurityScopedResource()
        defer { if didStartAccess { sourceURL.stopAccessingSecurityScopedResource() } }

        do {
            importStatusMessage = "Copying the selected video into Video Study…"
            copiedURL = destination
            try await Task.detached(priority: .utility) {
                try FileManager.default.copyItem(at: sourceURL, to: destination)
            }.value
            guard activeImportID == requestID else { throw CancellationError() }
            try applyPrivateStorage(to: destination)

            let asset = AVURLAsset(url: destination)
            importStatusMessage = "Checking video playback support…"
            let isPlayable = try await asset.load(.isPlayable)
            guard activeImportID == requestID else { throw CancellationError() }
            let tracks = try await asset.load(.tracks)
            guard isPlayable, tracks.contains(where: { $0.mediaType == .video }) else {
                throw VideoStudyError.invalidVideo
            }
            let loadedDuration = try await asset.load(.duration).seconds
            guard activeImportID == requestID else { throw CancellationError() }
            let duration = loadedDuration.isFinite && loadedDuration > 0 ? loadedDuration : nil

            let video = StudyVideo(
                id: id,
                title: sourceURL.deletingPathExtension().lastPathComponent,
                sourceFilename: sourceURL.lastPathComponent,
                storedFilename: destination.lastPathComponent,
                importedAt: .now,
                duration: duration,
                lastPosition: 0,
                notes: []
            )
            let updated = (videos + [video]).sorted { $0.importedAt > $1.importedAt }
            guard activeImportID == requestID else { throw CancellationError() }
            try writeLibrary(updated)
            videos = updated
            activeImportID = nil
            importStatusMessage = "Video added to your local library."
            if spotlightEnabled { Task { await rebuildSpotlightIndex() } }
            open(video)
        } catch is CancellationError {
            if let copiedURL { try? fileManager.removeItem(at: copiedURL) }
            importStatusMessage = "Import canceled. No video was added."
        } catch {
            if let copiedURL { try? fileManager.removeItem(at: copiedURL) }
            if activeImportID != requestID {
                importStatusMessage = "Import canceled. No video was added."
            } else {
                importStatusMessage = nil
                errorMessage = error.localizedDescription
            }
        }
    }

    func cancelImport() {
        guard isImporting, activeImportID != nil, !isCancellingImport else { return }
        activeImportID = nil
        isCancellingImport = true
        importStatusMessage = "Stopping after the current import step…"
    }

    func open(_ video: StudyVideo) {
        guard let url = localURL(for: video) else {
            errorMessage = VideoStudyError.missingVideo.localizedDescription
            return
        }
        player.pause()
        currentVideoID = video.id
        currentTime = video.lastPosition
        player.replaceCurrentItem(with: AVPlayerItem(url: url))

        let resumeAt = max(0, min(video.lastPosition, video.duration ?? video.lastPosition))
        guard resumeAt > 0 else {
            player.play()
            return
        }
        player.seek(to: CMTime(seconds: resumeAt, preferredTimescale: 600)) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard self?.currentVideoID == video.id else { return }
                self?.player.play()
            }
        }
    }

    func seek(to seconds: TimeInterval) {
        guard seconds.isFinite else { return }
        let limit = currentVideo?.duration ?? max(0, seconds)
        let position = max(0, min(seconds, limit))
        player.seek(to: CMTime(seconds: position, preferredTimescale: 600))
        currentTime = position
        recordPlaybackPosition(position, forceWrite: true)
    }

    func togglePlayback() {
        if player.timeControlStatus == .playing {
            player.pause()
            saveProgress()
        } else if currentVideo != nil {
            player.play()
        }
    }

    @discardableResult
    func addNote(_ text: String) -> Bool {
        guard let currentVideoID, canWriteLibrary else { return false }
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty,
              let index = videos.firstIndex(where: { $0.id == currentVideoID }) else { return false }

        var updated = videos
        updated[index].notes.append(StudyVideoNote(seconds: max(0, currentTime), text: cleaned))
        updated[index].notes.sort { $0.seconds < $1.seconds }
        do {
            try writeLibrary(updated)
            videos = updated
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func deleteNote(_ note: StudyVideoNote, from videoID: UUID) {
        guard canWriteLibrary, let index = videos.firstIndex(where: { $0.id == videoID }) else { return }
        var updated = videos
        updated[index].notes.removeAll { $0.id == note.id }
        do {
            try writeLibrary(updated)
            videos = updated
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func deleteVideoCopy(_ video: StudyVideo) {
        guard canWriteLibrary else { return }
        let previousVideos = videos
        let updated = videos.filter { $0.id != video.id }
        let wasCurrent = currentVideoID == video.id
        let savedPosition = currentTime
        do {
            try writeLibrary(updated)
            videos = updated
            if wasCurrent {
                player.pause()
                player.replaceCurrentItem(with: nil)
                currentVideoID = nil
                currentTime = 0
            }
            if let url = localURL(for: video) {
                do {
                    try fileManager.removeItem(at: url)
                } catch {
                    do {
                        try writeLibrary(previousVideos)
                        videos = previousVideos
                        if wasCurrent {
                            currentVideoID = video.id
                            if let restoredURL = localURL(for: video) {
                                player.replaceCurrentItem(with: AVPlayerItem(url: restoredURL))
                                seek(to: savedPosition)
                                player.pause()
                            }
                        }
                    } catch let restorationError {
                        videos = previousVideos
                        if wasCurrent {
                            currentVideoID = video.id
                            if let restoredURL = localURL(for: video) {
                                player.replaceCurrentItem(with: AVPlayerItem(url: restoredURL))
                                seek(to: savedPosition)
                                player.pause()
                            }
                        }
                        canWriteLibrary = false
                        storageWarning = "The video copy remains and its record is restored in this session, but the library index could not be restored on disk. Further changes are disabled; the saved library may need recovery before the next launch. \(restorationError.localizedDescription)"
                        errorMessage = storageWarning
                        return
                    }
                    errorMessage = "The private video copy could not be deleted. Its library record and notes were restored. \(error.localizedDescription)"
                    return
                }
            }
            if spotlightEnabled {
                Task { await rebuildSpotlightIndex() }
            }
        } catch {
            errorMessage = "Video Study could not remove that video: \(error.localizedDescription)"
        }
    }

    func setSpotlightEnabled(_ enabled: Bool) {
        guard spotlightEnabled != enabled else { return }
        spotlightEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: Self.spotlightPreferenceKey)
        Task { await rebuildSpotlightIndex() }
    }

    func rebuildSpotlightIndex() async {
        let index = CSSearchableIndex(name: VideoStudySpotlightIndex.name)
        do {
            try await index.deleteAppEntities(ofType: StudyVideoEntity.self)
            guard spotlightEnabled else { return }
            let entities = videos.map(StudyVideoEntity.init(video:))
            guard !entities.isEmpty else { return }
            try await index.indexAppEntities(entities, priority: 0)
        } catch {
            errorMessage = "Spotlight could not update the saved video titles: \(error.localizedDescription)"
        }
    }

    func saveProgress() {
        recordPlaybackPosition(player.currentTime().seconds, forceWrite: true)
    }

    func markdownExport(for video: StudyVideo) -> String {
        let noteLines = video.notes
            .sorted { $0.seconds < $1.seconds }
            .map { "- **\(VideoStudyFormatting.timestamp($0.seconds))** — \($0.text)" }
        let body = noteLines.isEmpty ? "No notes saved." : noteLines.joined(separator: "\n")
        return "# \(video.title)\n\nSource file: \(video.sourceFilename)\n\n## Study notes\n\n\(body)\n"
    }

    private func recordPlaybackPosition(_ seconds: TimeInterval, forceWrite: Bool = false) {
        guard seconds.isFinite,
              canWriteLibrary,
              let currentVideoID,
              let index = videos.firstIndex(where: { $0.id == currentVideoID }) else { return }
        currentTime = max(0, seconds)
        guard forceWrite || Date.now.timeIntervalSince(lastProgressWrite) >= 10 else { return }

        var updated = videos
        updated[index].lastPosition = currentTime
        do {
            try writeLibrary(updated)
            videos = updated
            lastProgressWrite = .now
        } catch {
            lastProgressWrite = .now
            errorMessage = error.localizedDescription
        }
    }

    private func loadLibrary() throws {
        guard fileManager.fileExists(atPath: indexURL.path) else { return }
        let data = try Data(contentsOf: indexURL)
        let library = try decoder.decode(VideoStudyLibrary.self, from: data)
        guard library.schemaVersion == 1 else { throw VideoStudyError.unsupportedLibrary }
        videos = library.videos.sorted { $0.importedAt > $1.importedAt }
    }

    private func writeLibrary(_ entries: [StudyVideo]) throws {
        guard canWriteLibrary else { throw VideoStudyError.storageUnavailable }
        let data = try encoder.encode(VideoStudyLibrary(videos: entries))
        let previousData: Data?
        if fileManager.fileExists(atPath: indexURL.path) {
            previousData = try Data(contentsOf: indexURL)
        } else {
            previousData = nil
        }
        try data.write(to: indexURL, options: [.atomic, .completeFileProtection])
        do {
            try applyPrivateStorage(to: indexURL)
        } catch let protectionError {
            var recoveryFailure: String?
            if let previousData {
                do {
                    try previousData.write(to: indexURL, options: [.atomic, .completeFileProtection])
                    try applyPrivateStorage(to: indexURL)
                } catch {
                    recoveryFailure = error.localizedDescription
                }
            } else {
                do {
                    try fileManager.removeItem(at: indexURL)
                } catch {
                    recoveryFailure = error.localizedDescription
                }
            }
            canWriteLibrary = false
            if let recoveryFailure {
                storageWarning = "Video Study could not confirm private storage and could not fully restore the previous index. Further changes are disabled. \(recoveryFailure)"
            } else {
                storageWarning = "Video Study could not confirm private storage. The previous library was restored and further changes are disabled. \(protectionError.localizedDescription)"
            }
            throw protectionError
        }
    }

    private func applyPrivateStorage(to url: URL) throws {
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var mutableURL = url
        try mutableURL.setResourceValues(values)
        try fileManager.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: url.path)
    }

    private static let spotlightPreferenceKey = "videoStudy.spotlightEnabled"
}
