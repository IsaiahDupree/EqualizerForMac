import AppIntents
import CoreSpotlight
import Foundation

struct PocketBriefDocumentEntity: IndexedEntity {
    let id: String
    let title: String

    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "Pocket Brief document")
    static var defaultQuery = PocketBriefDocumentQuery()

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(title)")
    }

    init(document: BriefDocument) {
        id = document.id.uuidString
        title = document.title
    }
}

struct PocketBriefDocumentQuery: EntityStringQuery, EnumerableEntityQuery, IndexedEntityQuery {
    typealias Entity = PocketBriefDocumentEntity

    func entities(for identifiers: [String]) async throws -> [PocketBriefDocumentEntity] {
        let requested = Set(identifiers.compactMap(UUID.init(uuidString:)))
        return await MainActor.run {
            guard PocketBriefStore.shared.spotlightEnabled else { return [] }
            return PocketBriefStore.shared.documents
                .filter { requested.contains($0.id) }
                .map(PocketBriefDocumentEntity.init(document:))
        }
    }

    func entities(matching string: String) async throws -> [PocketBriefDocumentEntity] {
        let query = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return [] }
        return await MainActor.run {
            guard PocketBriefStore.shared.spotlightEnabled else { return [] }
            return PocketBriefStore.shared.documents
                .filter { $0.title.localizedCaseInsensitiveContains(query) }
                .map(PocketBriefDocumentEntity.init(document:))
        }
    }

    func allEntities() async throws -> [PocketBriefDocumentEntity] {
        await MainActor.run {
            guard PocketBriefStore.shared.spotlightEnabled else { return [] }
            return PocketBriefStore.shared.documents.map(PocketBriefDocumentEntity.init(document:))
        }
    }

    func reindexEntities(
        for identifiers: [String],
        indexDescription: CSSearchableIndexDescription
    ) async throws {
        let index = CSSearchableIndex(name: PocketBriefSpotlight.indexName)
        let isEnabled = await MainActor.run { PocketBriefStore.shared.spotlightEnabled }
        guard isEnabled else {
            try await index.deleteAppEntities(ofType: PocketBriefDocumentEntity.self)
            return
        }
        let entities = try await entities(for: identifiers)
        try await index.indexAppEntities(entities, priority: 0)
    }

    func reindexAllEntities(indexDescription: CSSearchableIndexDescription) async throws {
        let index = CSSearchableIndex(name: PocketBriefSpotlight.indexName)
        try await index.deleteAppEntities(ofType: PocketBriefDocumentEntity.self)
        let isEnabled = await MainActor.run { PocketBriefStore.shared.spotlightEnabled }
        guard isEnabled else { return }
        let entities = try await allEntities()
        guard !entities.isEmpty else { return }
        try await index.indexAppEntities(entities, priority: 0)
    }
}

struct OpenPocketBriefDocumentIntent: OpenIntent {
    static var title: LocalizedStringResource = "Open Pocket Brief Document"

    @Parameter(title: "Document", requestValueDialog: "Which document?")
    var target: PocketBriefDocumentEntity

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let id = UUID(uuidString: target.id),
              let document = PocketBriefStore.shared.documents.first(where: { $0.id == id }) else {
            return .result(dialog: "That document is no longer in Pocket Brief. Choose another saved document.")
        }
        PocketBriefStore.shared.open(document)
        return .result(dialog: "Opening \(document.title).")
    }
}

struct OpenLatestPocketBriefIntent: AppIntent {
    static var title: LocalizedStringResource = "Open Latest Pocket Brief Document"
    static var description = IntentDescription("Open the most recently imported document in Pocket Brief.")
    static var openAppWhenRun: Bool { true }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let document = PocketBriefStore.shared.documents.first else {
            return .result(dialog: "Import a document in Pocket Brief before opening your latest one.")
        }
        PocketBriefStore.shared.open(document)
        return .result(dialog: "Opening your latest document in Pocket Brief.")
    }
}

struct PocketBriefAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: OpenPocketBriefDocumentIntent(),
            phrases: ["Open \(\.$target) in \(.applicationName)"],
            shortTitle: "Open Brief Document",
            systemImageName: "doc.text.magnifyingglass"
        )
        AppShortcut(
            intent: OpenLatestPocketBriefIntent(),
            phrases: [
                "Open my latest document in \(.applicationName)",
                "Continue reading in \(.applicationName)"
            ],
            shortTitle: "Open Latest Document",
            systemImageName: "doc.text"
        )
    }
}
