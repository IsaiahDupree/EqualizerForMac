import Combine
import Foundation
import HealthKit

private enum ZoneCoachStorageError: LocalizedError {
    case protection(String)
    case rollback(write: String, restore: String)

    var errorDescription: String? {
        switch self {
        case .protection(let reason):
            "Complete file protection and backup exclusion could not be confirmed. \(reason)"
        case .rollback(let write, let restore):
            "The training-log write failed (\(write)) and the previous log could not be restored (\(restore))."
        }
    }
}

@MainActor
final class ZoneCoachStore: ObservableObject {
    @Published var selectedMetric: ZoneMetric = .heartRate
    @Published private(set) var workouts: [ZoneWorkoutRecord] = []
    @Published private(set) var preferredZones: [ZoneThreshold] = []
    @Published private(set) var preferredZoneSource: String?
    @Published private(set) var manualSessions: [ManualZoneSession] = []
    @Published private(set) var isRequestingAccess = false
    @Published private(set) var isRefreshing = false
    @Published private(set) var didRequestAccess = false
    @Published private(set) var canModifyManualLog = true
    @Published private(set) var manualLogStorageMessage: String?
    @Published var errorMessage: String?
    @Published private(set) var healthStatusMessage: String?

    private let healthStore = HKHealthStore()
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    private let indexURL: URL
    private let fileManager = FileManager.default

    private static let didRequestKey = "zone-coach.did-request-health-access.v1"

    init() {
        didRequestAccess = UserDefaults.standard.bool(forKey: Self.didRequestKey)
        let directory = URL.applicationSupportDirectory.appending(path: "ZoneCoach", directoryHint: .isDirectory)
        indexURL = directory.appending(path: "manual-sessions.json")
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601

        do {
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
            try applyPrivateStorage(to: directory)
            if fileManager.fileExists(atPath: indexURL.path) {
                try applyPrivateStorage(to: indexURL)
            }
            try loadManualSessions()
        } catch {
            disableManualLogWrites("ZoneTrace could not safely open the local training log. The existing file was preserved. \(error.localizedDescription)")
        }

        if !HKHealthStore.isHealthDataAvailable() {
            healthStatusMessage = "HealthKit is not available in this environment. You can still keep a manual training log."
        }
    }

    var visibleWorkouts: [ZoneWorkoutRecord] {
        workouts.sorted { $0.date > $1.date }
    }

    var visibleManualSessions: [ManualZoneSession] {
        manualSessions.filter { $0.metric == selectedMetric }.sorted { $0.date > $1.date }
    }

    func requestHealthAccess() async {
        guard HKHealthStore.isHealthDataAvailable(), !isRequestingAccess else { return }
        isRequestingAccess = true
        defer { isRequestingAccess = false }

        guard let heartRate = HKQuantityType.quantityType(forIdentifier: .heartRate),
              let cyclingPower = HKQuantityType.quantityType(forIdentifier: .cyclingPower) else {
            healthStatusMessage = "This iOS runtime does not expose the required workout quantity types."
            return
        }

        let readTypes: Set<HKObjectType> = [HKObjectType.workoutType(), heartRate, cyclingPower]
        do {
            try await healthStore.requestAuthorization(toShare: [], read: readTypes)
            didRequestAccess = true
            UserDefaults.standard.set(true, forKey: Self.didRequestKey)
            healthStatusMessage = "HealthKit was asked for read access. Its privacy model does not reveal whether read access was declined, so an empty result can also mean no matching workouts are available."
            await refreshHealthData()
        } catch {
            errorMessage = "Health access could not be requested: \(error.localizedDescription)"
        }
    }

    func refreshHealthData() async {
        guard HKHealthStore.isHealthDataAvailable() else {
            healthStatusMessage = "HealthKit is unavailable here. Manual logs remain available."
            workouts = []
            preferredZones = []
            return
        }
        guard didRequestAccess else {
            healthStatusMessage = "Connect Apple Health to read workout summaries. ZoneTrace does not write health data."
            return
        }
        guard let quantityType = selectedMetric.quantityType else {
            healthStatusMessage = "The selected HealthKit quantity type is unavailable."
            return
        }

        workouts = []
        preferredZones = []
        preferredZoneSource = nil
        isRefreshing = true
        defer { isRefreshing = false }
        do {
            let healthWorkouts = try await queryWorkouts()
            workouts = healthWorkouts.map { makeRecord(from: $0, quantityType: quantityType) }
            let configuration = try await healthStore.preferredWorkoutZoneConfiguration(for: quantityType)
            preferredZones = configuration?.zones.map { zone in
                ZoneThreshold(
                    index: zone.index,
                    minimum: zone.minimum?.doubleValue(for: selectedMetric.quantityUnit),
                    maximum: zone.maximum?.doubleValue(for: selectedMetric.quantityUnit)
                )
            } ?? []
            preferredZoneSource = configuration.map { sourceDescription($0.source) }
            if workouts.isEmpty {
                healthStatusMessage = "No accessible workouts were returned for this metric. HealthKit may return an empty result when access is limited or no matching workouts exist."
            } else if workouts.allSatisfy({ !$0.hasZoneData }) {
                healthStatusMessage = "HealthKit returned workouts, but none include a \(selectedMetric.title.lowercased()) zone summary. Zone data depends on how the workout was recorded."
            } else {
                healthStatusMessage = nil
            }
        } catch {
            healthStatusMessage = "Could not refresh HealthKit workouts: \(error.localizedDescription)"
        }
    }

    func metricDidChange() async {
        guard didRequestAccess else {
            preferredZones = []
            return
        }
        await refreshHealthData()
    }

    func addManualSession(
        activity: String,
        date: Date,
        durationMinutes: Double,
        zoneMinutes: [Double?],
        note: String
    ) throws {
        let cleanActivity = activity.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanActivity.isEmpty, durationMinutes.isFinite, durationMinutes > 0,
              cleanActivity.count <= 100,
              note.count <= 5_000,
              (1...10).contains(zoneMinutes.count),
              zoneMinutes.compactMap({ $0 }).allSatisfy({ $0.isFinite && $0 >= 0 }) else {
            throw ZoneCoachError.invalidManualEntry
        }
        guard canModifyManualLog else { throw ZoneCoachError.storageUnavailable }
        guard zoneMinutes.compactMap({ $0 }).reduce(0, +) <= durationMinutes + 0.001 else {
            throw ZoneCoachError.zoneTimeExceedsDuration
        }

        let session = ManualZoneSession(
            id: UUID(),
            activity: cleanActivity,
            date: date,
            durationMinutes: durationMinutes,
            metric: selectedMetric,
            minutesByZone: zoneMinutes,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        let previous = manualSessions
        manualSessions.insert(session, at: 0)
        do { try saveManualSessions() }
        catch {
            manualSessions = previous
            throw error
        }
    }

    func removeManualSession(_ session: ManualZoneSession) {
        guard canModifyManualLog else {
            errorMessage = ZoneCoachError.storageUnavailable.localizedDescription
            return
        }
        let previous = manualSessions
        manualSessions.removeAll { $0.id == session.id }
        do { try saveManualSessions() }
        catch {
            manualSessions = previous
            errorMessage = "The local training log could not be updated: \(error.localizedDescription)"
        }
    }

    private func queryWorkouts() async throws -> [HKWorkout] {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<[HKWorkout], Error>) in
            let sort = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
            let query = HKSampleQuery(
                sampleType: HKObjectType.workoutType(),
                predicate: nil,
                limit: 100,
                sortDescriptors: [sort]
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                continuation.resume(returning: samples as? [HKWorkout] ?? [])
            }
            healthStore.execute(query)
        }
    }

    private func makeRecord(from workout: HKWorkout, quantityType: HKQuantityType) -> ZoneWorkoutRecord {
        var group = workout.zoneGroup(for: quantityType)
        var scope = "Workout total"
        if group == nil, let activityGroup = workout.workoutActivities.first(where: { $0.zoneGroup(for: quantityType) != nil }) {
            group = activityGroup.zoneGroup(for: quantityType)
            scope = activityName(activityGroup.workoutConfiguration.activityType)
        }
        let zoneValues = group?.zoneDurations.map { value -> WorkoutZoneSlice in
            let bounds = group?.configuration.zones.first(where: { $0.index == value.zone.index })
            return WorkoutZoneSlice(
                index: value.zone.index,
                seconds: value.duration,
                minimum: bounds?.minimum?.doubleValue(for: selectedMetric.quantityUnit),
                maximum: bounds?.maximum?.doubleValue(for: selectedMetric.quantityUnit)
            )
        }.sorted { $0.index < $1.index } ?? []

        return ZoneWorkoutRecord(
            id: workout.uuid.uuidString,
            activity: activityName(workout.workoutActivityType),
            sourceName: workout.sourceRevision.source.name,
            date: workout.endDate,
            duration: workout.duration,
            zoneScope: scope,
            configurationSource: group.map { sourceDescription($0.configuration.source) },
            zones: zoneValues
        )
    }

    private func activityName(_ type: HKWorkoutActivityType) -> String {
        switch type {
        case .running: "Run"
        case .cycling: "Ride"
        case .walking: "Walk"
        case .hiking: "Hike"
        case .swimming: "Swim"
        case .rowing: "Row"
        case .elliptical: "Elliptical"
        case .traditionalStrengthTraining, .functionalStrengthTraining: "Strength"
        case .highIntensityIntervalTraining: "Intervals"
        case .yoga: "Yoga"
        default: "Workout"
        }
    }

    private func sourceDescription(_ source: HKWorkoutZoneConfiguration.Source) -> String {
        switch source {
        case .system: "System-calculated"
        case .user: "Set in Health settings"
        case .app: "Set by a workout app"
        @unknown default: "HealthKit"
        }
    }

    private func loadManualSessions() throws {
        guard fileManager.fileExists(atPath: indexURL.path) else { return }
        do {
            manualSessions = try decoder.decode([ManualZoneSession].self, from: Data(contentsOf: indexURL))
        } catch {
            throw ZoneCoachError.damagedManualLog
        }
    }

    private func saveManualSessions() throws {
        guard canModifyManualLog else { throw ZoneCoachError.storageUnavailable }
        let data = try encoder.encode(manualSessions)
        let previousData: Data?
        do {
            previousData = fileManager.fileExists(atPath: indexURL.path)
                ? try Data(contentsOf: indexURL)
                : nil
        } catch {
            disableManualLogWrites("The existing manual log could not be read for a safe update. Its file was preserved. \(error.localizedDescription)")
            throw error
        }
        do {
            try applyPrivateStorage(to: indexURL.deletingLastPathComponent())
            try data.write(to: indexURL, options: [.atomic, .completeFileProtection])
            try applyPrivateStorage(to: indexURL)
        } catch {
            let writeError = error
            do {
                if let previousData {
                    try previousData.write(to: indexURL, options: [.atomic, .completeFileProtection])
                    try applyPrivateStorage(to: indexURL)
                } else if fileManager.fileExists(atPath: indexURL.path) {
                    try fileManager.removeItem(at: indexURL)
                }
            } catch {
                let failure = ZoneCoachStorageError.rollback(
                    write: writeError.localizedDescription,
                    restore: error.localizedDescription
                )
                disableManualLogWrites(failure.localizedDescription)
                throw failure
            }
            disableManualLogWrites(writeError.localizedDescription)
            throw writeError
        }
    }

    private func applyPrivateStorage(to url: URL) throws {
        do {
            try fileManager.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: url.path)
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            var mutableURL = url
            try mutableURL.setResourceValues(values)
        } catch {
            throw ZoneCoachStorageError.protection(error.localizedDescription)
        }
    }

    private func disableManualLogWrites(_ message: String) {
        canModifyManualLog = false
        manualLogStorageMessage = message
        errorMessage = message
    }
}

enum ZoneCoachError: LocalizedError {
    case invalidManualEntry
    case zoneTimeExceedsDuration
    case damagedManualLog
    case storageUnavailable

    var errorDescription: String? {
        switch self {
        case .invalidManualEntry:
            "Enter an activity name (up to 100 characters), a positive workout duration, and non-negative values for one to ten zones. Notes can be up to 5,000 characters."
        case .zoneTimeExceedsDuration:
            "Time assigned to zones cannot exceed the total workout duration."
        case .damagedManualLog:
            "The saved manual training log could not be read. ZoneTrace did not overwrite it."
        case .storageUnavailable:
            "The manual training log is read-only because its saved data could not be protected or recovered."
        }
    }
}
