import Foundation

struct MeetingSession: Identifiable, Codable, Hashable {
    var id: UUID
    var title: String
    var createdAt: Date
    var duration: TimeInterval
    var audioFileName: String
    var transcript: String
    var aiSummary: String?
    var summarySourceDigest: String?
    var bookmarks: [MeetingBookmark]? = nil
}

struct MeetingBookmark: Identifiable, Codable, Hashable {
    var id: UUID
    var title: String
    var time: TimeInterval

    init(id: UUID = UUID(), title: String, time: TimeInterval) {
        self.id = id
        self.title = title
        self.time = time
    }
}

struct MeetingBookmarkDraft: Identifiable {
    let id: UUID
    let sessionID: UUID
    let time: TimeInterval
    let suggestedTitle: String

    init(sessionID: UUID, time: TimeInterval, suggestedTitle: String) {
        self.id = UUID()
        self.sessionID = sessionID
        self.time = time
        self.suggestedTitle = suggestedTitle
    }
}

struct MeetingSummaryDraft: Identifiable, Equatable {
    let sessionID: UUID
    let sessionTitle: String
    let transcriptSnapshot: String
    let summary: String

    var id: UUID { sessionID }
}

enum MeetingNotesError: LocalizedError {
    case consentRequired
    case microphoneDenied
    case speechDenied
    case onDeviceRecognitionUnavailable
    case speechServiceUnavailable
    case recordingCouldNotStart
    case recordingNotFound
    case playbackCouldNotStart
    case summaryAlreadyInProgress
    case summaryReviewAlreadyOpen
    case summaryTranscriptChanged
    case summaryRequiresTranscript

    var errorDescription: String? {
        switch self {
        case .consentRequired:
            "Confirm that everyone present has agreed before recording."
        case .microphoneDenied:
            "Microphone access is off. Allow it in Settings, then return to ConsentTape to record."
        case .speechDenied:
            "Speech Recognition access is off. Allow it in Settings, then choose on-device transcription again."
        case .onDeviceRecognitionUnavailable:
            "On-device recognition is unavailable for this language on this device. The recording is saved; no audio was sent for transcription."
        case .speechServiceUnavailable:
            "On-device speech recognition is temporarily unavailable. The recording is saved; try transcribing it again later."
        case .recordingCouldNotStart:
            "The recording could not start. Check microphone access and try again."
        case .recordingNotFound:
            "This saved recording could not be found."
        case .playbackCouldNotStart:
            "The saved recording could not be played. Try sharing the audio file to check that it is available."
        case .summaryAlreadyInProgress:
            "A summary draft is already being prepared. Wait for it to finish before starting another."
        case .summaryReviewAlreadyOpen:
            "Review or discard the current summary draft before preparing another one."
        case .summaryTranscriptChanged:
            "The transcript changed while the summary was being prepared. Generate a fresh draft."
        case .summaryRequiresTranscript:
            "Transcribe the saved recording before creating a summary."
        }
    }
}
