import AppIntents
import CoreSpotlight
import Foundation

enum VideoStudySpotlightIndex {
    static let name = "com.isaiahdupree.videostudy.saved-videos"
}

struct StudyVideoEntity: IndexedEntity {
    let id: String
    let title: String

    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "Study video")
    static var defaultQuery = StudyVideoEntityQuery()

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(title)")
    }

    init(video: StudyVideo) {
        id = video.id.uuidString
        title = video.title
    }
}

struct StudyVideoEntityQuery: EntityStringQuery, EnumerableEntityQuery, IndexedEntityQuery {
    typealias Entity = StudyVideoEntity

    func entities(for identifiers: [String]) async throws -> [StudyVideoEntity] {
        let requested = Set(identifiers.compactMap(UUID.init(uuidString:)))
        return await MainActor.run {
            VideoStudyStore.shared.videos
                .filter { requested.contains($0.id) }
                .map(StudyVideoEntity.init(video:))
        }
    }

    func entities(matching string: String) async throws -> [StudyVideoEntity] {
        let query = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return [] }
        return await MainActor.run {
            VideoStudyStore.shared.videos
                .filter { $0.title.localizedCaseInsensitiveContains(query) }
                .map(StudyVideoEntity.init(video:))
        }
    }

    func allEntities() async throws -> [StudyVideoEntity] {
        await MainActor.run {
            VideoStudyStore.shared.videos.map(StudyVideoEntity.init(video:))
        }
    }

    func reindexEntities(
        for identifiers: [String],
        indexDescription: CSSearchableIndexDescription
    ) async throws {
        let index = CSSearchableIndex(name: VideoStudySpotlightIndex.name)
        let isEnabled = await MainActor.run { VideoStudyStore.shared.spotlightEnabled }
        guard isEnabled else {
            try await index.deleteAppEntities(ofType: StudyVideoEntity.self)
            return
        }
        let entities = try await entities(for: identifiers)
        try await index.indexAppEntities(entities, priority: 0)
    }

    func reindexAllEntities(indexDescription: CSSearchableIndexDescription) async throws {
        let index = CSSearchableIndex(name: VideoStudySpotlightIndex.name)
        try await index.deleteAppEntities(ofType: StudyVideoEntity.self)
        let isEnabled = await MainActor.run { VideoStudyStore.shared.spotlightEnabled }
        guard isEnabled else { return }
        let entities = try await allEntities()
        try await index.indexAppEntities(entities, priority: 0)
    }
}

struct OpenStudyVideoIntent: OpenIntent {
    static var title: LocalizedStringResource = "Open Study Video"

    @Parameter(title: "Video", requestValueDialog: "Which study video?")
    var target: StudyVideoEntity

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let id = UUID(uuidString: target.id),
              let video = VideoStudyStore.shared.videos.first(where: { $0.id == id }) else {
            return .result(dialog: "That video is no longer in Video Study. Choose another saved video.")
        }
        VideoStudyStore.shared.open(video)
        return .result(dialog: "Opening \(video.title).")
    }
}

struct ResumeLatestStudyVideoIntent: AppIntent {
    static var title: LocalizedStringResource = "Resume Latest Study Video"
    static var description = IntentDescription("Open and resume the most recently imported video in Video Study.")
    static var openAppWhenRun: Bool { true }

    #if compiler(>=6.4)
    @available(iOS 26.0, *)
    static var supportedModes: IntentModes { .foreground(.immediate) }
    #endif

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let video = VideoStudyStore.shared.videos.first else {
            return .result(dialog: "Import a video in Video Study before asking to resume one.")
        }
        VideoStudyStore.shared.open(video)
        return .result(dialog: "Resuming \(video.title).")
    }
}

struct VideoStudyAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: OpenStudyVideoIntent(),
            phrases: [
                "Open \(\.$target) in \(.applicationName)",
                "Play \(\.$target) in \(.applicationName)"
            ],
            shortTitle: "Open Study Video",
            systemImageName: "play.rectangle"
        )
        AppShortcut(
            intent: ResumeLatestStudyVideoIntent(),
            phrases: [
                "Resume my latest video in \(.applicationName)",
                "Continue studying in \(.applicationName)"
            ],
            shortTitle: "Resume Latest Video",
            systemImageName: "play.circle"
        )
    }
}
