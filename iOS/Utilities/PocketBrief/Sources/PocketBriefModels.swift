import Foundation
import PDFKit

struct BriefDocument: Identifiable, Codable, Hashable {
    let id: UUID
    var title: String
    let sourceFilename: String
    let storedFilename: String
    let extractedTextFilename: String
    let importedAt: Date
    let pageCount: Int?
    let extractedCharacterCount: Int
    var summary: String

    var searchableText: String {
        [title, sourceFilename, summary].joined(separator: "\n")
    }
}

struct PocketBriefLibrary: Codable {
    var schemaVersion: Int
    var documents: [BriefDocument]

    init(documents: [BriefDocument]) {
        schemaVersion = 1
        self.documents = documents
    }
}

enum PocketBriefError: LocalizedError {
    case unsupportedFile
    case fileTooLarge
    case unreadableDocument
    case scannedPDF
    case documentTooLong
    case emptyDocument
    case missingFile
    case storageUnavailable
    case unsupportedLibrary

    var errorDescription: String? {
        switch self {
        case .unsupportedFile:
            return "Choose a PDF, plain-text, or Markdown file."
        case .fileTooLarge:
            return "This document is over the 64 MB import limit. Choose a smaller file."
        case .unreadableDocument:
            return "Pocket Brief could not read this file as a text document."
        case .scannedPDF:
            return "This PDF has no selectable text. Scanned-page OCR is not supported yet."
        case .documentTooLong:
            return "This document contains over 60,000 extracted characters. Split it into smaller files to create a brief."
        case .emptyDocument:
            return "No readable text was found in this document."
        case .missingFile:
            return "Pocket Brief's private document copy is missing. Import the original again to continue."
        case .storageUnavailable:
            return "Pocket Brief could not prepare private storage. Check available device storage and try again."
        case .unsupportedLibrary:
            return "This library was saved by a newer Pocket Brief version. Update the app before changing it."
        }
    }
}

enum PocketBriefTextExtractor {
    static let supportedExtensions: Set<String> = ["pdf", "txt", "text", "md", "markdown"]
    static let maximumCharacters = 60_000

    static func extract(from url: URL) throws -> (text: String, pageCount: Int?) {
        let fileExtension = url.pathExtension.lowercased()
        guard supportedExtensions.contains(fileExtension) else {
            throw PocketBriefError.unsupportedFile
        }

        let result: (String, Int?)
        if fileExtension == "pdf" {
            guard let pdf = PDFDocument(url: url), pdf.pageCount > 0 else {
                throw PocketBriefError.unreadableDocument
            }
            let pages = (0..<pdf.pageCount).compactMap { index -> String? in
                guard let text = pdf.page(at: index)?.string?.trimmingCharacters(in: .whitespacesAndNewlines),
                      !text.isEmpty else { return nil }
                return "[Page \(index + 1)]\n\(text)"
            }
            let text = pages.joined(separator: "\n\n")
            guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw PocketBriefError.scannedPDF
            }
            result = (text, pdf.pageCount)
        } else {
            let data = try Data(contentsOf: url, options: .mappedIfSafe)
            guard let decoded = String(data: data, encoding: .utf8)
                    ?? String(data: data, encoding: .utf16) else {
                throw PocketBriefError.unreadableDocument
            }
            result = (decoded, nil)
        }

        let text = result.0.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw PocketBriefError.emptyDocument }
        guard text.count <= maximumCharacters else { throw PocketBriefError.documentTooLong }
        return (text, result.1)
    }
}
