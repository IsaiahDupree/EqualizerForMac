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
    private(set) var previewJPEGByID: [UUID: Data] = [:]
    private(set) var isImporting = false
    private(set) var isRenderingPreview = false
    var errorMessage: String?

    @ObservationIgnored private let fileManager = FileManager.default
    @ObservationIgnored private let directory: URL
    @ObservationIgnored private let originalsDirectory: URL
    @ObservationIgnored private let indexURL: URL
    @ObservationIgnored private let encoder = JSONEncoder()
    @ObservationIgnored private let decoder = JSONDecoder()
    @ObservationIgnored private var canWriteLibrary = true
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
            try applyPrivateStorage(to: directory)
            try applyPrivateStorage(to: originalsDirectory)
            try loadLibrary()
        } catch {
            canWriteLibrary = false
            errorMessage = error.localizedDescription
        }
    }

    func photo(id: UUID) -> RAWPhotoRecord? {
        photos.first { $0.id == id }
    }

    func localURL(for photo: RAWPhotoRecord) -> URL? {
        guard !photo.storedFilename.isEmpty,
              URL(fileURLWithPath: photo.storedFilename).lastPathComponent == photo.storedFilename else {
            return nil
        }
        let url = originalsDirectory.appending(path: photo.storedFilename)
        return fileManager.fileExists(atPath: url.path) ? url : nil
    }

    func previewJPEG(for id: UUID) -> Data? {
        previewJPEGByID[id]
    }

    func select(_ id: UUID) {
        guard photo(id: id) != nil else { return }
        if selectedPhotoID != id {
            previewRequestID = UUID()
            previewTask?.cancel()
            isRenderingPreview = false
        }
        selectedPhotoID = id
        if previewJPEGByID[id] == nil {
            renderPreview(for: id)
        }
    }

    func importRAW(from sourceURL: URL) async {
        guard canWriteLibrary, !isImporting else { return }
        guard let fileType = UTType(filenameExtension: sourceURL.pathExtension),
              fileType.conforms(to: .rawImage) else {
            errorMessage = RAWStudioError.unsupportedFile.localizedDescription
            return
        }

        isImporting = true
        errorMessage = nil
        defer { isImporting = false }

        let id = UUID()
        let suffix = sourceURL.pathExtension.isEmpty ? "dng" : sourceURL.pathExtension
        let destination = originalsDirectory.appending(path: "\(id.uuidString).\(suffix)")
        let didStartAccess = sourceURL.startAccessingSecurityScopedResource()
        defer { if didStartAccess { sourceURL.stopAccessingSecurityScopedResource() } }

        do {
            let sourceAttributes = try fileManager.attributesOfItem(atPath: sourceURL.path)
            let byteCount = (sourceAttributes[.size] as? NSNumber)?.int64Value ?? 0
            guard byteCount <= Self.maximumRAWFileBytes else {
                throw RAWStudioError.fileTooLarge
            }
            let inspection = try await Task.detached(priority: .userInitiated) {
                try Task.checkCancellation()
                try FileManager.default.copyItem(at: sourceURL, to: destination)
                do {
                    var values = URLResourceValues()
                    values.isExcludedFromBackup = true
                    var protectedURL = destination
                    try protectedURL.setResourceValues(values)
                    try FileManager.default.setAttributes(
                        [.protectionKey: FileProtectionType.complete],
                        ofItemAtPath: destination.path
                    )
                    return try RAWImageRenderer.inspect(url: destination)
                } catch {
                    try? FileManager.default.removeItem(at: destination)
                    throw error
                }
            }.value

            let photo = RAWPhotoRecord(
                id: id,
                title: sourceURL.deletingPathExtension().lastPathComponent,
                sourceFilename: sourceURL.lastPathComponent,
                storedFilename: destination.lastPathComponent,
                importedAt: .now,
                byteCount: (try? fileManager.attributesOfItem(atPath: destination.path)[.size] as? NSNumber)?.int64Value ?? 0,
                pixelWidth: inspection.pixelWidth,
                pixelHeight: inspection.pixelHeight,
                usesRAW9: inspection.usesRAW9,
                capabilities: inspection.capabilities,
                originalAdjustments: inspection.defaultAdjustments,
                adjustments: inspection.defaultAdjustments
            )

            let updated = ([photo] + photos).sorted { $0.importedAt > $1.importedAt }
            do {
                try writeLibrary(updated)
            } catch {
                try? fileManager.removeItem(at: destination)
                throw error
            }
            photos = updated
            previewRequestID = UUID()
            previewTask?.cancel()
            isRenderingPreview = false
            selectedPhotoID = id
            previewJPEGByID[id] = inspection.previewJPEG
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func setAdjustment(
        _ keyPath: WritableKeyPath<RAWAdjustmentValues, Float>,
        to value: Float,
        for id: UUID
    ) {
        guard canWriteLibrary, let index = photos.firstIndex(where: { $0.id == id }) else { return }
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
        guard canWriteLibrary, let index = photos.firstIndex(where: { $0.id == id }) else { return }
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
            return try RAWImageRenderer.renderExport(url: url, adjustments: adjustments)
        }.value
    }

    func deletePhoto(_ photo: RAWPhotoRecord) {
        guard canWriteLibrary else { return }
        let updated = photos.filter { $0.id != photo.id }
        do {
            try writeLibrary(updated)
            photos = updated
            previewJPEGByID.removeValue(forKey: photo.id)
            if selectedPhotoID == photo.id {
                selectedPhotoID = nil
                previewRequestID = UUID()
                previewTask?.cancel()
                isRenderingPreview = false
            }
            if let url = localURL(for: photo) {
                try fileManager.removeItem(at: url)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func clearError() {
        errorMessage = nil
    }

    private func renderPreview(for id: UUID) {
        guard let photo = photo(id: id), let url = localURL(for: photo) else { return }
        previewRequestID = UUID()
        let requestID = previewRequestID
        previewTask?.cancel()
        isRenderingPreview = true
        let adjustments = photo.adjustments

        previewTask = Task { [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(180))
                let data = try await Task.detached(priority: .userInitiated) {
                    try RAWImageRenderer.renderPreview(url: url, adjustments: adjustments)
                }.value
                try Task.checkCancellation()
                guard let self,
                      self.previewRequestID == requestID,
                      self.selectedPhotoID == id else { return }
                self.previewJPEGByID[id] = data
                self.isRenderingPreview = false
            } catch is CancellationError {
                guard let self, self.previewRequestID == requestID else { return }
                self.isRenderingPreview = false
            } catch {
                guard let self, self.previewRequestID == requestID else { return }
                self.errorMessage = error.localizedDescription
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
        } catch {
            canWriteLibrary = false
            throw RAWStudioError.damagedLibrary
        }
    }

    private func writeLibrary(_ updated: [RAWPhotoRecord]) throws {
        let data = try encoder.encode(updated)
        try data.write(to: indexURL, options: .atomic)
        var protectedURL = indexURL
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try protectedURL.setResourceValues(values)
        try fileManager.setAttributes(
            [.protectionKey: FileProtectionType.complete],
            ofItemAtPath: indexURL.path
        )
    }

    private func applyPrivateStorage(to url: URL) throws {
        var protectedURL = url
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try protectedURL.setResourceValues(values)
        try fileManager.setAttributes(
            [.protectionKey: FileProtectionType.complete],
            ofItemAtPath: url.path
        )
    }

    private static let maximumRAWFileBytes: Int64 = 512 * 1_024 * 1_024
}
