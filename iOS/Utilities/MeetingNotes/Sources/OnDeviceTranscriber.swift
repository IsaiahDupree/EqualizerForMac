import Foundation
import Speech

enum OnDeviceTranscriber {
    static let onDeviceLocales: [Locale] = SFSpeechRecognizer.supportedLocales()
        .filter { locale in
            SFSpeechRecognizer(locale: locale)?.supportsOnDeviceRecognition == true
        }
        .sorted {
            let left = Locale.current.localizedString(forIdentifier: $0.identifier) ?? $0.identifier
            let right = Locale.current.localizedString(forIdentifier: $1.identifier) ?? $1.identifier
            return left.localizedStandardCompare(right) == .orderedAscending
        }

    static func supportsOnDeviceRecognition(for locale: Locale) -> Bool {
        SFSpeechRecognizer(locale: locale)?.supportsOnDeviceRecognition == true
    }

    static func authorization() async -> SFSpeechRecognizerAuthorizationStatus {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }
    }

    static func transcribe(fileURL: URL, locale: Locale = Locale(identifier: "en-US")) async throws -> String {
        guard let recognizer = SFSpeechRecognizer(locale: locale),
              recognizer.supportsOnDeviceRecognition else {
            throw MeetingNotesError.onDeviceRecognitionUnavailable
        }
        guard recognizer.isAvailable else { throw MeetingNotesError.speechServiceUnavailable }

        let request = SFSpeechURLRecognitionRequest(url: fileURL)
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = false

        let operation = SpeechRecognitionOperation()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                operation.install(continuation)
                let task = recognizer.recognitionTask(with: request) { result, error in
                    if let error {
                        operation.finish(.failure(error))
                    } else if let result, result.isFinal {
                        operation.finish(.success(result.bestTranscription.formattedString))
                    }
                }
                operation.install(task)
            }
        } onCancel: {
            operation.cancel()
        }
    }
}

private final class SpeechRecognitionOperation: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<String, Error>?
    private var task: SFSpeechRecognitionTask?
    private var isCancelled = false
    private var isFinished = false

    func install(_ continuation: CheckedContinuation<String, Error>) {
        lock.lock()
        let shouldCancel = isCancelled || isFinished
        if !shouldCancel { self.continuation = continuation }
        lock.unlock()
        if shouldCancel { continuation.resume(throwing: CancellationError()) }
    }

    func install(_ task: SFSpeechRecognitionTask) {
        lock.lock()
        let shouldCancel = isCancelled || isFinished
        if !shouldCancel { self.task = task }
        lock.unlock()
        if shouldCancel { task.cancel() }
    }

    func cancel() {
        lock.lock()
        guard !isFinished else {
            lock.unlock()
            return
        }
        isCancelled = true
        isFinished = true
        let pendingContinuation = continuation
        let pendingTask = task
        continuation = nil
        task = nil
        lock.unlock()

        pendingTask?.cancel()
        pendingContinuation?.resume(throwing: CancellationError())
    }

    func finish(_ result: Result<String, Error>) {
        lock.lock()
        guard !isFinished else {
            lock.unlock()
            return
        }
        isFinished = true
        let pendingContinuation = continuation
        continuation = nil
        task = nil
        lock.unlock()
        pendingContinuation?.resume(with: result)
    }
}
