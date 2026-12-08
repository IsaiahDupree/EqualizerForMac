import Combine
import Foundation
import HealthKit

private enum HealthRecordKind {
    case menopausalState
    case bleedingAfterMenopause
}

@MainActor
final class LifeStageJournalStore: ObservableObject {
    @Published private(set) var entries: [JournalEntry] = []
    @Published private(set) var healthRecords: [HealthRecord] = []
    @Published private(set) var isRefreshingHealth = false
    @Published private(set) var storageAvailable = false
    @Published private(set) var storageMessage: String?
    @Published var healthMessage: String?
    @Published var errorMessage: String?

    private let healthStore = HKHealthStore()
    private let fileManager = FileManager.default
    private let fileURL: URL
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init() {
        let directory = URL.applicationSupportDirectory.appending(path: "LifeStageJournal", directoryHint: .isDirectory)
        fileURL = directory.appending(path: "journal.json")
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601

        do {
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
            try protectFromBackup(directory)
            if fileManager.fileExists(atPath: fileURL.path) {
                try protectFromBackup(fileURL)
                try fileManager.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: fileURL.path)
                entries = try decoder.decode([JournalEntry].self, from: Data(contentsOf: fileURL))
            }
            storageAvailable = true
        } catch {
            storageMessage = "The private journal could not be opened. Existing journal data has not been replaced. \(error.localizedDescription)"
        }
    }

    var sortedEntries: [JournalEntry] {
        entries.sorted { $0.date > $1.date }
    }

    var healthKitAvailable: Bool {
        HKHealthStore.isHealthDataAvailable()
    }

    func addEntry(date: Date, topics: [String], note: String) throws {
        try requireAvailableStorage()
        let cleanNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanTopics = Array(Set(topics)).sorted()
        guard !cleanTopics.isEmpty || !cleanNote.isEmpty else { return }

        let previous = entries
        entries.append(JournalEntry(date: date, topics: cleanTopics, note: cleanNote))
        do {
            try saveEntries()
        } catch {
            entries = previous
            throw error
        }
    }

    func updateEntry(_ entry: JournalEntry) throws {
        try requireAvailableStorage()
        let cleanNote = entry.note.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanTopics = Array(Set(entry.topics)).sorted()
        guard !cleanTopics.isEmpty || !cleanNote.isEmpty else {
            throw JournalStorageError.emptyEntry
        }

        let previous = entries
        guard let index = entries.firstIndex(where: { $0.id == entry.id }) else { return }
        entries[index] = JournalEntry(id: entry.id, date: entry.date, topics: cleanTopics, note: cleanNote)
        do {
            try saveEntries()
        } catch {
            entries = previous
            throw error
        }
    }

    func deleteEntry(_ entry: JournalEntry) {
        guard storageAvailable else { return }
        let previous = entries
        entries.removeAll { $0.id == entry.id }
        do {
            try saveEntries()
            errorMessage = nil
        } catch {
            entries = previous
            errorMessage = "The entry could not be removed from local storage: \(error.localizedDescription)"
        }
    }

    func requestAndRefreshHealthRecords() async {
        guard !isRefreshingHealth else { return }
        guard healthKitAvailable else {
            healthMessage = "HealthKit is not available here. Your private journal remains available."
            return
        }
        guard let stateType = HKObjectType.categoryType(forIdentifier: .menopausalState),
              let bleedingType = HKObjectType.categoryType(forIdentifier: .bleedingAfterMenopause) else {
            healthMessage = "This iOS version does not provide the selected HealthKit categories."
            return
        }

        isRefreshingHealth = true
        defer { isRefreshingHealth = false }

        do {
            try await healthStore.requestAuthorization(toShare: [], read: [stateType, bleedingType])
            let stateRecords = try await readRecords(of: stateType, kind: .menopausalState)
            let bleedingRecords = try await readRecords(of: bleedingType, kind: .bleedingAfterMenopause)
            healthRecords = (stateRecords + bleedingRecords).sorted { $0.date > $1.date }
            if healthRecords.isEmpty {
                healthMessage = "No matching records were returned. This can mean there are no records, or that HealthKit has no readable records to share. Apple does not tell apps whether read access was declined."
            } else {
                healthMessage = "Showing \(healthRecords.count) records returned by HealthKit. They are read-only and are not copied into the journal."
            }
        } catch {
            healthMessage = "HealthKit could not return records: \(error.localizedDescription)"
        }
    }

    private func readRecords(of type: HKCategoryType, kind: HealthRecordKind) async throws -> [HealthRecord] {
        try await withCheckedThrowingContinuation { continuation in
            let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)
            let query = HKSampleQuery(sampleType: type, predicate: nil, limit: HKObjectQueryNoLimit, sortDescriptors: [sort]) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                let records = (samples as? [HKCategorySample] ?? []).map { Self.healthRecord(from: $0, kind: kind) }
                continuation.resume(returning: records)
            }
            healthStore.execute(query)
        }
    }

    nonisolated private static func healthRecord(from sample: HKCategorySample, kind: HealthRecordKind) -> HealthRecord {
        let title: String
        let value: String

        switch kind {
        case .menopausalState:
            title = "Menopausal state"
            switch sample.value {
            case HKCategoryValueMenopausalState.menopause.rawValue: value = "Menopause"
            case HKCategoryValueMenopausalState.perimenopause.rawValue: value = "Perimenopause"
            case HKCategoryValueMenopausalState.none.rawValue: value = "None recorded"
            default: value = "Unrecognized HealthKit value"
            }
        case .bleedingAfterMenopause:
            title = "Bleeding after menopause"
            switch sample.value {
            case HKCategoryValueVaginalBleeding.unspecified.rawValue: value = "Unspecified"
            case HKCategoryValueVaginalBleeding.light.rawValue: value = "Light"
            case HKCategoryValueVaginalBleeding.medium.rawValue: value = "Medium"
            case HKCategoryValueVaginalBleeding.heavy.rawValue: value = "Heavy"
            case HKCategoryValueVaginalBleeding.none.rawValue: value = "None recorded"
            default: value = "Unrecognized HealthKit value"
            }
        }

        return HealthRecord(id: sample.uuid, date: sample.startDate, title: title, value: value)
    }

    private func saveEntries() throws {
        try requireAvailableStorage()
        let data = try encoder.encode(entries)
        try data.write(to: fileURL, options: [.atomic, .completeFileProtection])
        try protectFromBackup(fileURL)
        try fileManager.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: fileURL.path)
    }

    private func protectFromBackup(_ url: URL) throws {
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var mutableURL = url
        try mutableURL.setResourceValues(values)
    }

    private func requireAvailableStorage() throws {
        guard storageAvailable else {
            throw JournalStorageError.unavailable
        }
    }
}

private enum JournalStorageError: LocalizedError {
    case unavailable
    case emptyEntry

    var errorDescription: String? {
        switch self {
        case .unavailable:
            "The private journal is unavailable. Existing data was not changed."
        case .emptyEntry:
            "Add a tag or note before saving this entry."
        }
    }
}
