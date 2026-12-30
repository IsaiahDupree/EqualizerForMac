import Foundation
import Observation
import SwiftUI
import UniformTypeIdentifiers

@MainActor
@Observable
final class RAWStudioStore {
    static let shared = RAWStudioStore()

    private(set) var photos: [RAWPhotoRecord] = []
    private(set) var selectedPhotoID: UUID?
    private(set) var selectedPreviewJPEG: Data?
    private(set) var isImporting = false
    private(set) var isCancellingImport = false
    private(set) var importStatus: String?
    private(set) var isRenderingPreview = false
    private(set) var previewMessage: String?
    private(set) var canModifyLibrary = true
    private(set) var storageMessage: String?
    var errorMessage: String?

    @ObservationIgnored private let fileManager = FileManager.default
    @ObservationIgnored private let directory: URL
    @ObservationIgnored private let originalsDirectory: URL
    @ObservationIgnored private let indexURL: URL
    @ObservationIgnored private let encoder = JSONEncoder()
    @ObservationIgnored private let decoder = JSONDecoder()
    @ObservationIgnored private var importCancelRequested = false
    @ObservationIgnored private var previewTask: Task<Void, Never>?
    @ObservationIgnored private var previewRequestID = UUID()

    var selectedPhoto: RAWPhotoRecord? {
        guard let selectedPhotoID else { return nil }
        return photo(id: selectedPhotoID)
    }

    init() {
        directory = URL.applicationSupportDirectory.appending(path: "RAWStudio", directoryHint: .isDirectory)
        originalsDirectory = directory.appending(path: "Originals", directoryHint: .isDirectory)
        indexURL = directory.appending(path: "library.json")
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601

        do {
            try fileManager.createDirectory(at: originalsDirectory, withIntermediateDirectories: true)
        } catch {
            disableLibraryChanges("DNG Desk could not prepare private storage. Existing files were preserved and changes are disabled. \(error.localizedDescription)")
        }
        do { try loadLibrary() }
        catch { disableLibraryChanges(error.localizedDescription) }
        do {
            try protectManagedStorage()
        } catch {
            disableLibraryChanges("DNG Desk could not confirm protection for its local files. Existing files were preserved and changes are disabled. \(error.localizedDescription)")
        }
    }

    func photo(id: UUID) -> RAWPhotoRecord? {
        photos.first { $0.id == id }
    }

    func localURL(for photo: RAWPhotoRecord) -> URL? {
        guard isSafeStoredFilename(photo.storedFilename) else {
            return nil
        }
        let rootPath = originalsDirectory.standardizedFileURL.resolvingSymlinksInPath().path + "/"
        let localURL = originalsDirectory.appending(path: photo.storedFilename).standardizedFileURL
        let resolvedURL = localURL.resolvingSymlinksInPath()
        guard resolvedURL.path.hasPrefix(rootPath),
              fileManager.fileExists(atPath: localURL.path),
              let attributes = try? fileManager.attributesOfItem(atPath: localURL.path),
              let type = attributes[.type] as? FileAttributeType,
              type == .typeRegular else { return nil }
        return localURL
    }

    func previewJPEG(for id: UUID) -> Data? {
        selectedPhotoID == id ? selectedPreviewJPEG : nil
    }

    func select(_ id: UUID) {
        guard photo(id: id) != nil else { return }
        if selectedPhotoID != id {
            previewRequestID = UUID()
            previewTask?.cancel()
            isRenderingPreview = false
            selectedPreviewJPEG = nil
        }
        selectedPhotoID = id
        if let photo = photo(id: id), localURL(for: photo) == nil {
            isRenderingPreview = false
            previewMessage = "The private RAW copy is missing or unavailable. Reimport the source file to continue editing."
            return
        }
        if selectedPreviewJPEG == nil {
            renderPreview(for: id)
        }
    }

    func cancelImport() {
        guard isImporting, !isCancellingImport else { return }
        importCancelRequested = true
        isCancellingImport = true
        importStatus = "Stopping after the current RAW decode…"
    }

    func importRAW(from sourceURL: URL) async {
        guard canModifyLibrary else {
            errorMessage = storageMessage ?? RAWStudioError.libraryReadOnly.localizedDescription
            return
        }
        guard !isImporting else { return }
        guard let fileType = UTType(filenameExtension: sourceURL.pathExtension),
              fileType.conforms(to: .rawImage) else {
            errorMessage = RAWStudioError.unsupportedFile.localizedDescription
            return
        }

        isImporting = true
        isCancellingImport = false
        importCancelRequested = false
        errorMessage = nil
        defer {
            isImporting = false
            isCancellingImport = false
            importCancelRequested = false
        }

        let id = UUID()
        let candidateSuffix = sourceURL.pathExtension.lowercased()
        let suffix = !candidateSuffix.isEmpty
            && candidateSuffix.count <= 12
            && candidateSuffix.unicodeScalars.allSatisfy({ CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyz0123456789").contains($0) })
            ? candidateSuffix
            : "dng"
        let destination = originalsDirectory.appending(path: "\(id.uuidString).\(suffix)")
        let didStartAccess = sourceURL.startAccessingSecurityScopedResource()
        defer { if didStartAccess { sourceURL.stopAccessingSecurityScopedResource() } }

        do {
            let sourceAttributes = try fileManager.attributesOfItem(atPath: sourceURL.path)
            if let byteCount = (sourceAttributes[.size] as? NSNumber)?.int64Value,
               byteCount > maximumRAWStudioFileBytes {
                throw RAWStudioError.fileTooLarge
            }
            importStatus = "Copying the selected RAW file…"
            try await Task.detached(priority: .utility) {
                try RAWFileCopier.copy(from: sourceURL, to: destination)
            }.value
            try applyPrivateStorage(to: destination)
            guard !importCancelRequested else {
                try removeIncompleteImport(at: destination)
                importStatus = "Import stopped. No catalog entry was added."
                return
            }

            importStatus = "Rendering a review preview…"
            let inspection = try await Task.detached(priority: .userInitiated) {
                try RAWImageRenderer.inspect(url: destination)
            }.value
            guard !importCancelRequested else {
                try removeIncompleteImport(at: destination)
                importStatus = "Import stopped. No catalog entry was added."
                return
            }

            let copiedAttributes = try fileManager.attributesOfItem(atPath: destination.path)
            guard let copiedByteCount = (copiedAttributes[.size] as? NSNumber)?.int64Value else {
                throw RAWStudioError.cannotDecode
            }

            let photo = RAWPhotoRecord(
                id: id,
                title: sourceURL.deletingPathExtension().lastPathComponent,
                sourceFilename: sourceURL.lastPathComponent,
                storedFilename: destination.lastPathComponent,
                importedAt: .now,
                byteCount: copiedByteCount,
                pixelWidth: inspection.pixelWidth,
                pixelHeight: inspection.pixelHeight,
                usesRAW9: inspection.usesRAW9,
                decoderVersion: inspection.decoderVersion,
                capabilities: inspection.capabilities,
                originalAdjustments: inspection.defaultAdjustments,
                adjustments: inspection.defaultAdjustments
            )

            let updated = ([photo] + photos).sorted { $0.importedAt > $1.importedAt }
            try writeLibrary(updated)
            photos = updated
            importStatus = "RAW photo added to your private library."
            previewRequestID = UUID()
            previewTask?.cancel()
            isRenderingPreview = false
            selectedPhotoID = id
            selectedPreviewJPEG = inspection.previewJPEG
            previewMessage = nil
        } catch {
            errorMessage = error.localizedDescription
            importStatus = nil
            if fileManager.fileExists(atPath: destination.path) {
                do { try fileManager.removeItem(at: destination) }
                catch {
                    disableLibraryChanges("DNG Desk could not remove an incomplete private copy. Existing catalog data was preserved and changes are disabled. \(error.localizedDescription)")
                    errorMessage = RAWStudioError.importCleanupFailed.localizedDescription
                }
            }
        }
    }

    func setAdjustment(
        _ keyPath: WritableKeyPath<RAWAdjustmentValues, Float>,
        to value: Float,
        for id: UUID
    ) {
        guard canModifyLibrary, let index = photos.firstIndex(where: { $0.id == id }) else { return }
        var updated = photos
        updated[index].adjustments[keyPath: keyPath] = value
        do {
            try writeLibrary(updated)
            photos = updated
            renderPreview(for: id)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func resetAdjustments(for id: UUID) {
        guard canModifyLibrary, let index = photos.firstIndex(where: { $0.id == id }) else { return }
        var updated = photos
        updated[index].adjustments = updated[index].originalAdjustments
        do {
            try writeLibrary(updated)
            photos = updated
            renderPreview(for: id)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func renderFullResolutionJPEG(for id: UUID) async throws -> Data {
        guard let photo = photo(id: id), let url = localURL(for: photo) else {
            throw RAWStudioError.missingPhoto
        }
        let adjustments = photo.adjustments
        return try await Task.detached(priority: .userInitiated) {
            try Task.checkCancellation()
            return try RAWImageRenderer.renderExport(url: url, adjustments: adjustments, decoderVersion: photo.decoderVersion)
        }.value
    }

    func deletePhoto(_ photo: RAWPhotoRecord) {
        guard canModifyLibrary else { return }
        let updated = photos.filter { $0.id != photo.id }
        do {
            try writeLibrary(updated)
            photos = updated
            let sourceURL = localURL(for: photo)
            if selectedPhotoID == photo.id {
                selectedPhotoID = nil
                selectedPreviewJPEG = nil
                previewMessage = nil
                previewRequestID = UUID()
                previewTask?.cancel()
                isRenderingPreview = false
            }
            if let sourceURL {
                do { try fileManager.removeItem(at: sourceURL) }
                catch {
                    errorMessage = "The photo was removed from the catalog, but its private RAW copy could not be deleted. Check DNG Desk storage. \(error.localizedDescription)"
                }
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func clearError() {
        errorMessage = nil
    }

    private func renderPreview(for id: UUID) {
        guard let photo = photo(id: id) else { return }
        guard let url = localURL(for: photo) else {
            previewMessage = "The private RAW copy is missing or unavailable. Reimport the source file to continue editing."
            isRenderingPreview = false
            return
        }
        previewRequestID = UUID()
        let requestID = previewRequestID
        previewTask?.cancel()
        isRenderingPreview = true
        previewMessage = nil
        let adjustments = photo.adjustments

        previewTask = Task { [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(180))
                let data = try await Task.detached(priority: .userInitiated) {
                    try RAWImageRenderer.renderPreview(url: url, adjustments: adjustments, decoderVersion: photo.decoderVersion)
                }.value
                try Task.checkCancellation()
                guard let self,
                      self.previewRequestID == requestID,
                      self.selectedPhotoID == id else { return }
                self.selectedPreviewJPEG = data
                self.previewMessage = nil
                self.isRenderingPreview = false
            } catch is CancellationError {
                guard let self, self.previewRequestID == requestID else { return }
                self.isRenderingPreview = false
            } catch {
                guard let self, self.previewRequestID == requestID else { return }
                self.errorMessage = error.localizedDescription
                self.previewMessage = "DNG Desk could not prepare this preview. The private RAW copy remains available."
                self.isRenderingPreview = false
            }
        }
    }

    private func loadLibrary() throws {
        guard fileManager.fileExists(atPath: indexURL.path) else { return }
        do {
            let data = try Data(contentsOf: indexURL)
            photos = try decoder.decode([RAWPhotoRecord].self, from: data)
                .sorted { $0.importedAt > $1.importedAt }
            guard photos.allSatisfy({ isSafeStoredFilename($0.storedFilename) }) else {
                photos = []
                throw RAWStudioError.damagedLibrary
            }
        } catch {
            throw RAWStudioError.damagedLibrary
        }
    }

    private func writeLibrary(_ updated: [RAWPhotoRecord]) throws {
        let data = try encoder.encode(updated)
        try data.write(to: indexURL, options: [.atomic, .completeFileProtection])
        do { try excludeFromBackup(indexURL) }
        catch {
            disableLibraryChanges("The catalog was saved, but DNG Desk could not confirm its backup exclusion. Further library changes are disabled. \(error.localizedDescription)")
        }
    }

    private func applyPrivateStorage(to url: URL) throws {
        try fileManager.setAttributes(
            [.protectionKey: FileProtectionType.complete],
            ofItemAtPath: url.path
        )
        try excludeFromBackup(url)
    }

    private func excludeFromBackup(_ url: URL) throws {
        var protectedURL = url
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try protectedURL.setResourceValues(values)
    }

    private func protectManagedStorage() throws {
        try applyPrivateStorage(to: directory)
        try applyPrivateStorage(to: originalsDirectory)
        if fileManager.fileExists(atPath: indexURL.path) {
            try applyPrivateStorage(to: indexURL)
        }
        for photo in photos {
            let expectedURL = originalsDirectory.appending(path: photo.storedFilename)
            if fileManager.fileExists(atPath: expectedURL.path) {
                guard let url = localURL(for: photo) else { throw RAWStudioError.damagedLibrary }
                try applyPrivateStorage(to: url)
            }
        }
    }

    private func isSafeStoredFilename(_ filename: String) -> Bool {
        guard !filename.isEmpty,
              URL(fileURLWithPath: filename).lastPathComponent == filename,
              !filename.contains("/") else { return false }
        return true
    }

    private func removeIncompleteImport(at url: URL) throws {
        guard fileManager.fileExists(atPath: url.path) else { return }
        do { try fileManager.removeItem(at: url) }
        catch {
            disableLibraryChanges("DNG Desk could not remove an incomplete private copy. Existing catalog data was preserved and further changes are disabled. \(error.localizedDescription)")
            throw RAWStudioError.importCleanupFailed
        }
    }

    private func disableLibraryChanges(_ message: String) {
        canModifyLibrary = false
        if storageMessage == nil { storageMessage = message }
    }
}
