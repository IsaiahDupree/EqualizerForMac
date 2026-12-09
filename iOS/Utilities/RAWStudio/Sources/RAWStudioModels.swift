import CoreImage
import Foundation
import UniformTypeIdentifiers

let maximumRAWStudioFileBytes: Int64 = 512 * 1_024 * 1_024

struct RAWAdjustmentValues: Codable, Equatable, Sendable {
    var exposure: Float
    var boostShadowAmount: Float
    var contrastAmount: Float
    var luminanceNoiseReductionAmount: Float
    var sharpnessAmount: Float
}

struct RAWAdjustmentCapabilities: Codable, Sendable {
    var contrast: Bool
    var luminanceNoiseReduction: Bool
    var sharpness: Bool
}

struct RAWPhotoRecord: Codable, Identifiable, Sendable {
    var id: UUID
    var title: String
    var sourceFilename: String
    var storedFilename: String
    var importedAt: Date
    var byteCount: Int64
    var pixelWidth: Int
    var pixelHeight: Int
    var usesRAW9: Bool
    var capabilities: RAWAdjustmentCapabilities
    var originalAdjustments: RAWAdjustmentValues
    var adjustments: RAWAdjustmentValues
}

struct RAWPhotoInspection: Sendable {
    var pixelWidth: Int
    var pixelHeight: Int
    var usesRAW9: Bool
    var capabilities: RAWAdjustmentCapabilities
    var defaultAdjustments: RAWAdjustmentValues
    var previewJPEG: Data
}

enum RAWStudioError: LocalizedError {
    case unsupportedFile
    case cannotDecode
    case cannotRender
    case missingPhoto
    case damagedLibrary
    case libraryReadOnly
    case cannotExport
    case fileTooLarge
    case importCleanupFailed

    var errorDescription: String? {
        switch self {
        case .unsupportedFile:
            return "Choose a RAW photo, such as a supported DNG or camera RAW file."
        case .cannotDecode:
            return "Core Image could not decode this RAW file. It may use an unsupported camera format or require a system decoder resource that is not available yet."
        case .cannotRender:
            return "DNG Desk could not render this image. The original private copy is still in your library."
        case .missingPhoto:
            return "This RAW photo is no longer in the DNG Desk library."
        case .damagedLibrary:
            return "The DNG Desk library index could not be read. The app kept the source files and will not replace the damaged index."
        case .libraryReadOnly:
            return "DNG Desk's private library is read-only. Existing files were preserved."
        case .cannotExport:
            return "DNG Desk could not create a JPEG export. Your RAW source remains unchanged."
        case .fileTooLarge:
            return "This RAW file is larger than DNG Desk's 512 MiB per-file import limit."
        case .importCleanupFailed:
            return "DNG Desk could not remove an incomplete private copy. No catalog entry was saved, and library changes are disabled."
        }
    }
}

enum RAWFileCopier {
    static func copy(from source: URL, to destination: URL) throws {
        let coordinator = NSFileCoordinator(filePresenter: nil)
        var coordinationError: NSError?
        var copyError: Error?
        coordinator.coordinate(readingItemAt: source, options: [], error: &coordinationError) { coordinatedURL in
            do {
                guard FileManager.default.createFile(
                    atPath: destination.path,
                    contents: nil,
                    attributes: [.protectionKey: FileProtectionType.complete]
                ) else {
                    throw CocoaError(.fileWriteUnknown)
                }
                let input = try FileHandle(forReadingFrom: coordinatedURL)
                defer { try? input.close() }
                let output = try FileHandle(forWritingTo: destination)
                defer { try? output.close() }

                var copiedBytes: Int64 = 0
                while let data = try input.read(upToCount: 1_048_576), !data.isEmpty {
                    copiedBytes += Int64(data.count)
                    guard copiedBytes <= maximumRAWStudioFileBytes else {
                        throw RAWStudioError.fileTooLarge
                    }
                    try output.write(contentsOf: data)
                }
                guard copiedBytes > 0 else { throw RAWStudioError.cannotDecode }
            } catch {
                copyError = error
            }
        }
        if let coordinationError { throw coordinationError }
        if let copyError { throw copyError }
        guard FileManager.default.fileExists(atPath: destination.path) else { throw RAWStudioError.cannotDecode }
    }
}

enum RAWImageRenderer {
    private static let previewContext = CIContext(options: [.cacheIntermediates: true])
    private static let exportContext = CIContext(options: [.cacheIntermediates: false])
    private static let outputColorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

    static func inspect(url: URL) throws -> RAWPhotoInspection {
        guard let filter = CIRAWFilter(imageURL: url) else {
            throw RAWStudioError.cannotDecode
        }

        let usesRAW9 = enableRAW9IfSupported(on: filter)
        let dimensions = filter.nativeSize
        let defaults = RAWAdjustmentValues(
            exposure: filter.exposure,
            boostShadowAmount: filter.boostShadowAmount,
            contrastAmount: filter.contrastAmount,
            luminanceNoiseReductionAmount: filter.luminanceNoiseReductionAmount,
            sharpnessAmount: filter.sharpnessAmount
        )
        let capabilities = RAWAdjustmentCapabilities(
            contrast: filter.isContrastSupported,
            luminanceNoiseReduction: filter.isLuminanceNoiseReductionSupported,
            sharpness: filter.isSharpnessSupported
        )
        filter.scaleFactor = 0.36
        guard let image = filter.outputImage,
              let previewJPEG = previewContext.jpegRepresentation(
                of: image,
                colorSpace: outputColorSpace,
                options: [:]
              ),
              !previewJPEG.isEmpty else {
            throw RAWStudioError.cannotRender
        }

        return RAWPhotoInspection(
            pixelWidth: max(1, Int(dimensions.width.rounded())),
            pixelHeight: max(1, Int(dimensions.height.rounded())),
            usesRAW9: usesRAW9,
            capabilities: capabilities,
            defaultAdjustments: defaults,
            previewJPEG: previewJPEG
        )
    }

    static func renderPreview(url: URL, adjustments: RAWAdjustmentValues) throws -> Data {
        try renderJPEG(url: url, adjustments: adjustments, scaleFactor: 0.36, context: previewContext)
    }

    static func renderExport(url: URL, adjustments: RAWAdjustmentValues) throws -> Data {
        try renderJPEG(url: url, adjustments: adjustments, scaleFactor: 1, context: exportContext)
    }

    private static func renderJPEG(
        url: URL,
        adjustments: RAWAdjustmentValues,
        scaleFactor: Float,
        context: CIContext
    ) throws -> Data {
        guard let filter = CIRAWFilter(imageURL: url) else {
            throw RAWStudioError.cannotDecode
        }

        _ = enableRAW9IfSupported(on: filter)
        filter.exposure = adjustments.exposure
        filter.boostShadowAmount = adjustments.boostShadowAmount
        if filter.isContrastSupported {
            filter.contrastAmount = adjustments.contrastAmount
        }
        if filter.isLuminanceNoiseReductionSupported {
            filter.luminanceNoiseReductionAmount = adjustments.luminanceNoiseReductionAmount
        }
        if filter.isSharpnessSupported {
            filter.sharpnessAmount = adjustments.sharpnessAmount
        }
        filter.scaleFactor = scaleFactor

        guard let image = filter.outputImage,
              let data = context.jpegRepresentation(
                of: image,
                colorSpace: outputColorSpace,
                options: [:]
              ),
              !data.isEmpty else {
            throw RAWStudioError.cannotRender
        }
        return data
    }

    private static func enableRAW9IfSupported(on filter: CIRAWFilter) -> Bool {
        let versions = filter.supportedDecoderVersions
        if versions.contains(CIRAWDecoderVersion.version9DNG) {
            filter.decoderVersion = .version9DNG
            return true
        }
        if versions.contains(CIRAWDecoderVersion.version9) {
            filter.decoderVersion = .version9
            return true
        }
        return false
    }
}
