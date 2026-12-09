import Foundation
import HealthKit

enum ZoneMetric: String, CaseIterable, Identifiable, Codable {
    case heartRate
    case cyclingPower

    var id: String { rawValue }
    var title: String { self == .heartRate ? "Heart rate" : "Cycling power" }
    var symbol: String { self == .heartRate ? "heart.fill" : "bolt.fill" }
    var unitName: String { self == .heartRate ? "bpm" : "W" }

    var quantityType: HKQuantityType? {
        let identifier: HKQuantityTypeIdentifier = self == .heartRate ? .heartRate : .cyclingPower
        return HKQuantityType.quantityType(forIdentifier: identifier)
    }

    var quantityUnit: HKUnit {
        self == .heartRate
            ? HKUnit.count().unitDivided(by: .minute())
            : .watt()
    }

    func format(_ value: Double) -> String {
        "\(Int(value.rounded())) \(unitName)"
    }
}

struct ZoneThreshold: Identifiable {
    let index: Int
    let minimum: Double?
    let maximum: Double?

    var id: Int { index }
}

struct WorkoutZoneSlice: Identifiable {
    let index: Int
    let seconds: TimeInterval
    let minimum: Double?
    let maximum: Double?

    var id: Int { index }
}

struct ZoneWorkoutRecord: Identifiable {
    let id: String
    let activity: String
    let sourceName: String
    let date: Date
    let duration: TimeInterval
    let zoneScope: String
    let configurationSource: String?
    let zones: [WorkoutZoneSlice]

    var hasZoneData: Bool { !zones.isEmpty }
}

struct ManualZoneSession: Identifiable, Codable, Hashable {
    var id: UUID
    var activity: String
    var date: Date
    var durationMinutes: Double
    var metric: ZoneMetric
    var minutesByZone: [Double?]
    var note: String

    var totalZoneMinutes: Double { minutesByZone.compactMap { $0 }.reduce(0, +) }
    var missingZoneCount: Int { minutesByZone.filter { $0 == nil }.count }

    var zoneTimeDescription: String {
        let total = totalZoneMinutes.formatted(.number.precision(.fractionLength(0...1)))
        if minutesByZone.allSatisfy({ $0 == nil }) { return "Zone times not entered" }
        if missingZoneCount > 0 { return "\(total) min entered · \(missingZoneCount) unknown" }
        return "\(total) min in zones"
    }
}
