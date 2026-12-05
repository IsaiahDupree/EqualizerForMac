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
    private(set) var spotlightEnabled = false
    var errorMessage: String?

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
            try applyPrivateStorage(to: directory)
            try applyPrivateStorage(to: videoDirectory)
            try loadLibrary()
        } catch {
            canWriteLibrary = false
            errorMessage = error.localizedDescription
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
        isImporting = true
        errorMessage = nil
        defer { isImporting = false }

        let id = UUID()
        let ext = sourceURL.pathExtension.isEmpty ? "mov" : sourceURL.pathExtension
        let destination = videoDirectory.appending(path: "\(id.uuidString).\(ext)")
        let didStartAccess = sourceURL.startAccessingSecurityScopedResource()
        defer { if didStartAccess { sourceURL.stopAccessingSecurityScopedResource() } }

        do {
            try await Task.detached(priority: .utility) {
                try FileManager.default.copyItem(at: sourceURL, to: destination)
            }.value
            try applyPrivateStorage(to: destination)

            let asset = AVURLAsset(url: destination)
            let isPlayable = try await asset.load(.isPlayable)
            let tracks = try await asset.load(.tracks)
            guard isPlayable, tracks.contains(where: { $0.mediaType == .video }) else {
                throw VideoStudyError.invalidVideo
            }
            let loadedDuration = try await asset.load(.duration).seconds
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
            try writeLibrary(updated)
            videos = updated
            if spotlightEnabled { await rebuildSpotlightIndex() }
            open(video)
        } catch {
            try? fileManager.removeItem(at: destination)
            errorMessage = error.localizedDescription
        }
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

    func addNote(_ text: String) {
        guard let currentVideoID, canWriteLibrary else { return }
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty,
              let index = videos.firstIndex(where: { $0.id == currentVideoID }) else { return }

        var updated = videos
        updated[index].notes.append(StudyVideoNote(seconds: max(0, currentTime), text: cleaned))
        updated[index].notes.sort { $0.seconds < $1.seconds }
        do {
            try writeLibrary(updated)
            videos = updated
        } catch {
            errorMessage = error.localizedDescription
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
        let updated = videos.filter { $0.id != video.id }
        do {
            try writeLibrary(updated)
            videos = updated
            if currentVideoID == video.id {
                player.pause()
                player.replaceCurrentItem(with: nil)
                currentVideoID = nil
                currentTime = 0
            }
            if let url = localURL(for: video) {
                try fileManager.removeItem(at: url)
            }
            if spotlightEnabled {
                Task { await rebuildSpotlightIndex() }
            }
        } catch {
            errorMessage = error.localizedDescription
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
        let data = try encoder.encode(VideoStudyLibrary(videos: entries))
        try data.write(to: indexURL, options: .atomic)
        try applyPrivateStorage(to: indexURL)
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
