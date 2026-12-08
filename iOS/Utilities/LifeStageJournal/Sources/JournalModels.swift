import Foundation

struct JournalEntry: Identifiable, Codable, Hashable {
    let id: UUID
    var date: Date
    var topics: [String]
    var note: String

    init(id: UUID = UUID(), date: Date, topics: [String], note: String) {
        self.id = id
        self.date = date
        self.topics = topics
        self.note = note
    }
}

struct HealthRecord: Identifiable, Hashable {
    let id: UUID
    let date: Date
    let title: String
    let value: String
}

enum JournalTopic: String, CaseIterable, Identifiable {
    case sleep = "Sleep"
    case energy = "Energy"
    case mood = "Mood"
    case temperatureChanges = "Temperature changes"
    case bleeding = "Bleeding"
    case painOrDiscomfort = "Pain or discomfort"
    case dailyContext = "Daily context"
    case personalNote = "Personal note"

    var id: String { rawValue }
}
