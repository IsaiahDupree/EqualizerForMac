import Foundation
import CoreSpotlight
import WidgetKit

enum PocketBriefSpotlight {
    static let indexName = "com.isaiahdupree.pocketbrief.documents"
}

struct PocketBriefImportProgress: Equatable {
    let current: Int
    let total: Int
    let filename: String
}

private enum PocketBriefStorageError: LocalizedError {
    case protection(String)
    case rollback(write: String, restore: String)

    var errorDescription: String? {
        switch self {
        case .protection(let reason):
            "Complete file protection or backup exclusion could not be confirmed. \(reason)"
        case .rollback(let write, let restore):
            "The library write failed (\(write)) and the previous index could not be restored (\(restore))."
        }
    }
}

private func coordinatedCopyDocument(from source: URL, to destination: URL) throws {
    var result: Result<Void, Error>?
    var coordinationError: NSError?
    let coordinator = NSFileCoordinator(filePresenter: nil)
    coordinator.coordinate(readingItemAt: source, options: [], error: &coordinationError) { coordinatedURL in
        do {
            let fileSize = try coordinatedURL.resourceValues(forKeys: [.fileSizeKey]).fileSize
            if let fileSize, fileSize > 64 * 1_024 * 1_024 { throw PocketBriefError.fileTooLarge }
            try Task.checkCancellation()
            try FileManager.default.copyItem(at: coordinatedURL, to: destination)
            let copiedSize = try destination.resourceValues(forKeys: [.fileSizeKey]).fileSize
            if let copiedSize, copiedSize > 64 * 1_024 * 1_024 {
                try? FileManager.default.removeItem(at: destination)
                throw PocketBriefError.fileTooLarge
            }
            try Task.checkCancellation()
            result = .success(())
        } catch {
            result = .failure(error)
        }
    }
    if let coordinationError { throw coordinationError }
    guard let result else { throw PocketBriefError.unreadableDocument }
    try result.get()
}

@MainActor
final class PocketBriefStore: ObservableObject {
    static let shared = PocketBriefStore()
    private static let spotlightPreferenceKey = "PocketBrief.spotlightTitlesEnabled"

    @Published private(set) var documents: [BriefDocument] = []
    @Published private(set) var canModifyLibrary = true
    @Published private(set) var storageWarning: String?
    @Published private(set) var missingFileCount = 0
    @Published private(set) var importProgress: PocketBriefImportProgress?
    @Published private(set) var widgetStatusWarning: String?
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
            refreshMissingFileCount()
        } catch {
            canModifyLibrary = false
            storageWarning = error.localizedDescription
            errorMessage = error.localizedDescription
        }
        if spotlightEnabled {
            Task { await rebuildSpotlightIndex() }
        }
        publishWidgetSnapshot()
    }

    func importDocuments(from urls: [URL]) async {
        guard canModifyLibrary else {
            errorMessage = PocketBriefError.storageUnavailable.localizedDescription
            return
        }
        guard !urls.isEmpty else { return }
        importProgress = PocketBriefImportProgress(current: 0, total: urls.count, filename: "")
        defer { importProgress = nil }

        for (offset, sourceURL) in urls.enumerated() {
            if Task.isCancelled { break }
            importProgress = PocketBriefImportProgress(
                current: offset + 1,
                total: urls.count,
                filename: sourceURL.lastPathComponent
            )
            let didStartAccess = sourceURL.startAccessingSecurityScopedResource()
            defer { if didStartAccess { sourceURL.stopAccessingSecurityScopedResource() } }
            var importedSourceURL: URL?
            var importedTextURL: URL?
            do {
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
                let copyTask = Task.detached(priority: .utility) {
                    try coordinatedCopyDocument(from: sourceURL, to: copiedURL)
                }
                try await withTaskCancellationHandler {
                    try await copyTask.value
                } onCancel: {
                    copyTask.cancel()
                }
                try applyPrivateStorage(to: copiedURL)

                let extractionTask = Task.detached(priority: .utility) {
                    try PocketBriefTextExtractor.extract(from: copiedURL)
                }
                let extraction = try await withTaskCancellationHandler {
                    try await extractionTask.value
                } onCancel: {
                    extractionTask.cancel()
                }
                try Task.checkCancellation()
                try Data(extraction.text.utf8).write(to: extractedURL, options: [.atomic, .completeFileProtection])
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
                try Task.checkCancellation()
                try writeLibrary(updated)
                documents = updated
                refreshMissingFileCount()
                publishWidgetSnapshot()
                if spotlightEnabled { await rebuildSpotlightIndex() }
            } catch is CancellationError {
                if let importedSourceURL { try? fileManager.removeItem(at: importedSourceURL) }
                if let importedTextURL { try? fileManager.removeItem(at: importedTextURL) }
                break
            } catch {
                if let importedSourceURL { try? fileManager.removeItem(at: importedSourceURL) }
                if let importedTextURL { try? fileManager.removeItem(at: importedTextURL) }
                errorMessage = "Could not import \(sourceURL.lastPathComponent): \(error.localizedDescription)"
                if error is PocketBriefStorageError {
                    disableLibraryWrites(error.localizedDescription)
                    break
                }
            }
        }
    }

    func text(for document: BriefDocument) -> String? {
        guard let url = privateFileURL(document.extractedTextFilename, in: textDirectory, allowedExtensions: ["txt"]) else {
            return nil
        }
        return try? String(contentsOf: url, encoding: .utf8)
    }

    func sourceIsAvailable(for document: BriefDocument) -> Bool {
        guard let url = privateFileURL(
            document.storedFilename,
            in: sourceDirectory,
            allowedExtensions: PocketBriefTextExtractor.supportedExtensions
        ) else { return false }
        return fileManager.fileExists(atPath: url.path)
    }

    func generateBrief(for id: UUID) async -> String? {
        guard canModifyLibrary else {
            errorMessage = PocketBriefError.storageUnavailable.localizedDescription
            return nil
        }
        guard !summarizingIDs.contains(id) else { return nil }
        guard let document = documents.first(where: { $0.id == id }),
              let source = text(for: document) else {
            errorMessage = PocketBriefError.missingFile.localizedDescription
            return nil
        }
        summarizingIDs.insert(id)
        defer { summarizingIDs.remove(id) }
        do {
            let summary = try await PocketBriefSummarizer.summarize(source)
            try Task.checkCancellation()
            return summary
        } catch is CancellationError {
            return nil
        } catch {
            errorMessage = "Brief generation failed: \(error.localizedDescription)"
            return nil
        }
    }

    @discardableResult
    func saveBrief(_ summary: String, for id: UUID) -> Bool {
        guard canModifyLibrary else {
            errorMessage = PocketBriefError.storageUnavailable.localizedDescription
            return false
        }
        guard let index = documents.firstIndex(where: { $0.id == id }) else { return false }
        var updated = documents
        updated[index].summary = summary
        do {
            try writeLibrary(updated)
            documents = updated
            refreshMissingFileCount()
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
        guard canModifyLibrary else {
            errorMessage = PocketBriefError.storageUnavailable.localizedDescription
            return
        }
        let updated = documents.filter { $0.id != document.id }
        do {
            try writeLibrary(updated)
            documents = updated
            refreshMissingFileCount()
            publishWidgetSnapshot()
            let sourceURL = privateFileURL(
                document.storedFilename,
                in: sourceDirectory,
                allowedExtensions: PocketBriefTextExtractor.supportedExtensions
            )
            let textURL = privateFileURL(document.extractedTextFilename, in: textDirectory, allowedExtensions: ["txt"])
            do {
                if let sourceURL, fileManager.fileExists(atPath: sourceURL.path) { try fileManager.removeItem(at: sourceURL) }
                if let textURL, fileManager.fileExists(atPath: textURL.path) { try fileManager.removeItem(at: textURL) }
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
        try applyPrivateStorage(to: libraryURL)
        let data = try Data(contentsOf: libraryURL)
        let library: PocketBriefLibrary
        do {
            library = try decoder.decode(PocketBriefLibrary.self, from: data)
        } catch {
            throw PocketBriefError.damagedLibrary
        }
        guard library.schemaVersion == 1 else { throw PocketBriefError.unsupportedLibrary }
        documents = library.documents.sorted { $0.importedAt > $1.importedAt }
        refreshMissingFileCount()
    }

    private func writeLibrary(_ documents: [BriefDocument]) throws {
        guard canModifyLibrary else { throw PocketBriefError.storageUnavailable }
        let data = try encoder.encode(PocketBriefLibrary(documents: documents))
        let previousData = fileManager.fileExists(atPath: libraryURL.path)
            ? try Data(contentsOf: libraryURL)
            : nil
        do {
            try applyPrivateStorage(to: directory)
            try data.write(to: libraryURL, options: [.atomic, .completeFileProtection])
            try applyPrivateStorage(to: libraryURL)
        } catch {
            let writeError = error
            do {
                if let previousData {
                    try previousData.write(to: libraryURL, options: [.atomic, .completeFileProtection])
                    try applyPrivateStorage(to: libraryURL)
                } else if fileManager.fileExists(atPath: libraryURL.path) {
                    try fileManager.removeItem(at: libraryURL)
                }
            } catch {
                disableLibraryWrites(
                    PocketBriefStorageError.rollback(write: writeError.localizedDescription, restore: error.localizedDescription).localizedDescription
                )
                throw PocketBriefStorageError.rollback(write: writeError.localizedDescription, restore: error.localizedDescription)
            }
            if writeError is PocketBriefStorageError {
                disableLibraryWrites(writeError.localizedDescription)
            }
            throw writeError
        }
    }

    private func publishWidgetSnapshot() {
        let latest = documents.first
        let didWrite = PocketBriefWidgetBridge.write(
            PocketBriefWidgetSnapshot(
                hasDocument: latest != nil,
                hasBrief: !(latest?.summary.isEmpty ?? true)
            )
        )
        widgetStatusWarning = didWrite ? nil : "The optional widget status isn't available. Your documents remain in BriefStack."
        if didWrite { WidgetCenter.shared.reloadTimelines(ofKind: PocketBriefWidgetBridge.kind) }
    }

    private func applyPrivateStorage(to url: URL) throws {
        do {
            try fileManager.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: url.path)
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            var mutableURL = url
            try mutableURL.setResourceValues(values)
        } catch {
            throw PocketBriefStorageError.protection(error.localizedDescription)
        }
    }

    private func privateFileURL(_ filename: String, in directory: URL, allowedExtensions: Set<String>) -> URL? {
        guard !filename.isEmpty,
              URL(fileURLWithPath: filename).lastPathComponent == filename,
              !filename.contains("/"),
              !filename.contains("\\"),
              allowedExtensions.contains(URL(fileURLWithPath: filename).pathExtension.lowercased()) else {
            return nil
        }
        return directory.appending(path: filename)
    }

    private func refreshMissingFileCount() {
        missingFileCount = documents.reduce(into: 0) { count, document in
            let source = privateFileURL(
                document.storedFilename,
                in: sourceDirectory,
                allowedExtensions: PocketBriefTextExtractor.supportedExtensions
            )
            let extracted = privateFileURL(document.extractedTextFilename, in: textDirectory, allowedExtensions: ["txt"])
            let sourceMissing = source.map({ !fileManager.fileExists(atPath: $0.path) }) ?? true
            let extractedMissing = extracted.map({ !fileManager.fileExists(atPath: $0.path) }) ?? true
            if sourceMissing || extractedMissing {
                count += 1
            }
        }
    }

    private func disableLibraryWrites(_ reason: String) {
        canModifyLibrary = false
        storageWarning = "BriefStack preserved its existing library but can't safely change it. \(reason)"
        errorMessage = storageWarning
    }
}
