import Foundation

struct StudyVideoNote: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var seconds: TimeInterval
    var text: String
    var createdAt: Date = .now
}

struct StudyVideo: Identifiable, Codable, Hashable {
    var id: UUID
    var title: String
    var sourceFilename: String
    var storedFilename: String
    var importedAt: Date
    var duration: TimeInterval?
    var lastPosition: TimeInterval
    var notes: [StudyVideoNote]

    var searchableText: String {
        ([title, sourceFilename] + notes.map(\.text)).joined(separator: "\n")
    }
}

struct VideoStudyLibrary: Codable {
    var schemaVersion: Int
    var videos: [StudyVideo]

    init(videos: [StudyVideo]) {
        schemaVersion = 1
        self.videos = videos
    }
}

enum VideoStudyError: LocalizedError {
    case unsupportedLibrary
    case invalidVideo
    case missingVideo
    case storageUnavailable

    var errorDescription: String? {
        switch self {
        case .unsupportedLibrary:
            return "This library was saved by a newer Video Study version. Update the app before changing it."
        case .invalidVideo:
            return "This file is not a playable video. Choose a different file to add it."
        case .missingVideo:
            return "The app's private video copy is missing. Import the original file again to continue."
        case .storageUnavailable:
            return "Video Study could not prepare private storage. Check available device storage and try again."
        }
    }
}

enum VideoStudyFormatting {
    static func timestamp(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.isFinite ? seconds.rounded(.down) : 0))
        let hours = total / 3_600
        let minutes = (total % 3_600) / 60
        let remainder = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, remainder)
        }
        return String(format: "%02d:%02d", minutes, remainder)
    }

    static func duration(_ seconds: TimeInterval?) -> String {
        guard let seconds, seconds.isFinite, seconds > 0 else { return "Duration unavailable" }
        return timestamp(seconds)
    }
}
