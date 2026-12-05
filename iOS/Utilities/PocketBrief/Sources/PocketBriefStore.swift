import Foundation
import CoreSpotlight
import WidgetKit

enum PocketBriefSpotlight {
    static let indexName = "com.isaiahdupree.pocketbrief.documents"
}

@MainActor
final class PocketBriefStore: ObservableObject {
    static let shared = PocketBriefStore()
    private static let spotlightPreferenceKey = "PocketBrief.spotlightTitlesEnabled"

    @Published private(set) var documents: [BriefDocument] = []
    @Published private(set) var summarizingIDs: Set<UUID> = []
    @Published private(set) var spotlightEnabled = false
    @Published private(set) var requestedDocumentID: UUID?
    @Published var errorMessage: String?

    private let fileManager = FileManager.default
    private let directory: URL
    private let sourceDirectory: URL
    private let textDirectory: URL
    private let libraryURL: URL
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init() {
        directory = URL.applicationSupportDirectory.appending(path: "PocketBrief", directoryHint: .isDirectory)
        sourceDirectory = directory.appending(path: "Sources", directoryHint: .isDirectory)
        textDirectory = directory.appending(path: "ExtractedText", directoryHint: .isDirectory)
        libraryURL = directory.appending(path: "library.json")
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601
        spotlightEnabled = UserDefaults.standard.bool(forKey: Self.spotlightPreferenceKey)
        do {
            try fileManager.createDirectory(at: sourceDirectory, withIntermediateDirectories: true)
            try fileManager.createDirectory(at: textDirectory, withIntermediateDirectories: true)
            try applyPrivateStorage(to: directory)
            try applyPrivateStorage(to: sourceDirectory)
            try applyPrivateStorage(to: textDirectory)
            try loadLibrary()
        } catch {
            errorMessage = "Private storage could not be opened: \(error.localizedDescription)"
        }
        if spotlightEnabled {
            Task { await rebuildSpotlightIndex() }
        }
        publishWidgetSnapshot()
    }

    func importDocuments(from urls: [URL]) async {
        for sourceURL in urls {
            let didStartAccess = sourceURL.startAccessingSecurityScopedResource()
            defer { if didStartAccess { sourceURL.stopAccessingSecurityScopedResource() } }
            var importedSourceURL: URL?
            var importedTextURL: URL?
            do {
                let attributes = try fileManager.attributesOfItem(atPath: sourceURL.path)
                let byteCount = (attributes[.size] as? NSNumber)?.int64Value ?? 0
                guard byteCount <= 64 * 1_024 * 1_024 else { throw PocketBriefError.fileTooLarge }
                guard PocketBriefTextExtractor.supportedExtensions.contains(sourceURL.pathExtension.lowercased()) else {
                    throw PocketBriefError.unsupportedFile
                }

                let id = UUID()
                let fileExtension = sourceURL.pathExtension.lowercased()
                let sourceName = "\(id.uuidString).\(fileExtension)"
                let textName = "\(id.uuidString).txt"
                let copiedURL = sourceDirectory.appending(path: sourceName)
                let extractedURL = textDirectory.appending(path: textName)
                importedSourceURL = copiedURL
                importedTextURL = extractedURL
                try await Task.detached(priority: .utility) {
                    try FileManager.default.copyItem(at: sourceURL, to: copiedURL)
                }.value
                try applyPrivateStorage(to: copiedURL)

                let extraction = try await Task.detached(priority: .utility) {
                    try PocketBriefTextExtractor.extract(from: copiedURL)
                }.value
                try Data(extraction.text.utf8).write(to: extractedURL, options: .atomic)
                try applyPrivateStorage(to: extractedURL)

                let document = BriefDocument(
                    id: id,
                    title: sourceURL.deletingPathExtension().lastPathComponent,
                    sourceFilename: sourceURL.lastPathComponent,
                    storedFilename: sourceName,
                    extractedTextFilename: textName,
                    importedAt: .now,
                    pageCount: extraction.pageCount,
                    extractedCharacterCount: extraction.text.count,
                    summary: ""
                )
                let updated = ([document] + documents).sorted { $0.importedAt > $1.importedAt }
                try writeLibrary(updated)
                documents = updated
                publishWidgetSnapshot()
                if spotlightEnabled { await rebuildSpotlightIndex() }
            } catch {
                if let importedSourceURL { try? fileManager.removeItem(at: importedSourceURL) }
                if let importedTextURL { try? fileManager.removeItem(at: importedTextURL) }
                errorMessage = "Could not import \(sourceURL.lastPathComponent): \(error.localizedDescription)"
            }
        }
    }

    func text(for document: BriefDocument) -> String? {
        let url = textDirectory.appending(path: document.extractedTextFilename)
        return try? String(contentsOf: url, encoding: .utf8)
    }

    func generateBrief(for id: UUID) async -> Bool {
        guard !summarizingIDs.contains(id) else { return false }
        guard let document = documents.first(where: { $0.id == id }),
              let source = text(for: document) else {
            errorMessage = PocketBriefError.missingFile.localizedDescription
            return false
        }
        summarizingIDs.insert(id)
        defer { summarizingIDs.remove(id) }
        do {
            let summary = try await PocketBriefSummarizer.summarize(source)
            return saveBrief(summary, for: id)
        } catch {
            errorMessage = "Brief generation failed: \(error.localizedDescription)"
            return false
        }
    }

    @discardableResult
    func saveBrief(_ summary: String, for id: UUID) -> Bool {
        guard let index = documents.firstIndex(where: { $0.id == id }) else { return false }
        var updated = documents
        updated[index].summary = summary
        do {
            try writeLibrary(updated)
            documents = updated
            publishWidgetSnapshot()
            return true
        } catch {
            errorMessage = "Could not save the brief: \(error.localizedDescription)"
            return false
        }
    }

    func open(_ document: BriefDocument) {
        guard documents.contains(where: { $0.id == document.id }) else { return }
        requestedDocumentID = document.id
    }

    func clearNavigationRequest() {
        requestedDocumentID = nil
    }

    func setSpotlightEnabled(_ enabled: Bool) {
        guard spotlightEnabled != enabled else { return }
        spotlightEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: Self.spotlightPreferenceKey)
        Task { await rebuildSpotlightIndex() }
    }

    func rebuildSpotlightIndex() async {
        let index = CSSearchableIndex(name: PocketBriefSpotlight.indexName)
        do {
            try await index.deleteAppEntities(ofType: PocketBriefDocumentEntity.self)
            guard spotlightEnabled else { return }
            let entities = documents.map(PocketBriefDocumentEntity.init(document:))
            guard !entities.isEmpty else { return }
            try await index.indexAppEntities(entities, priority: 0)
        } catch {
            errorMessage = "Spotlight index update failed: \(error.localizedDescription)"
        }
    }

    func delete(_ document: BriefDocument) {
        let updated = documents.filter { $0.id != document.id }
        do {
            try writeLibrary(updated)
            documents = updated
            publishWidgetSnapshot()
            let sourceURL = sourceDirectory.appending(path: URL(fileURLWithPath: document.storedFilename).lastPathComponent)
            let textURL = textDirectory.appending(path: URL(fileURLWithPath: document.extractedTextFilename).lastPathComponent)
            do {
                if fileManager.fileExists(atPath: sourceURL.path) { try fileManager.removeItem(at: sourceURL) }
                if fileManager.fileExists(atPath: textURL.path) { try fileManager.removeItem(at: textURL) }
            } catch {
                errorMessage = "The library entry was removed, but a private file could not be deleted: \(error.localizedDescription)"
            }
            if spotlightEnabled { Task { await rebuildSpotlightIndex() } }
        } catch {
            errorMessage = "Could not remove this document: \(error.localizedDescription)"
        }
    }

    private func loadLibrary() throws {
        guard fileManager.fileExists(atPath: libraryURL.path) else { return }
        let library = try decoder.decode(PocketBriefLibrary.self, from: Data(contentsOf: libraryURL))
        guard library.schemaVersion == 1 else { throw PocketBriefError.unsupportedLibrary }
        documents = library.documents.sorted { $0.importedAt > $1.importedAt }
    }

    private func writeLibrary(_ documents: [BriefDocument]) throws {
        let data = try encoder.encode(PocketBriefLibrary(documents: documents))
        try data.write(to: libraryURL, options: .atomic)
        try applyPrivateStorage(to: libraryURL)
    }

    private func publishWidgetSnapshot() {
        let latest = documents.first
        PocketBriefWidgetBridge.write(
            PocketBriefWidgetSnapshot(
                hasDocument: latest != nil,
                hasBrief: !(latest?.summary.isEmpty ?? true)
            )
        )
        WidgetCenter.shared.reloadTimelines(ofKind: PocketBriefWidgetBridge.kind)
    }

    private func applyPrivateStorage(to url: URL) throws {
        try fileManager.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: url.path)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var mutableURL = url
        try mutableURL.setResourceValues(values)
    }
}
