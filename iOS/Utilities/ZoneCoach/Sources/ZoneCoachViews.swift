import SwiftUI
import HealthKit

struct ZoneCoachHomeView: View {
    @EnvironmentObject private var store: ZoneCoachStore
    @State private var selectedWorkout: ZoneWorkoutRecord?
    @State private var selectedManualSession: ManualZoneSession?
    @State private var showingManualLog = false

    private let accent = Color(red: 0.36, green: 0.84, blue: 0.69)

    var body: some View {
        NavigationStack {
            List {
                Section {
                    introCard
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }

                Section {
                    Picker("Zone type", selection: $store.selectedMetric) {
                        ForEach(ZoneMetric.allCases) { metric in
                            Label(metric.title, systemImage: metric.symbol).tag(metric)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: store.selectedMetric) { _, _ in
                        Task { await store.metricDidChange() }
                    }
                } header: {
                    Text("TRAINING METRIC")
                }

                healthSection
                preferredZonesSection
                healthWorkoutsSection
                manualSessionsSection

                Section {
                    Label {
                        Text("ZoneTrace is a personal training log, not medical advice. It displays HealthKit summaries or values you enter; it does not diagnose, prescribe intensity, or write health data.")
                    } icon: {
                        Image(systemName: "lock.shield.fill").foregroundStyle(accent)
                    }
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                } header: {
                    Text("PRIVACY & USE")
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("ZoneTrace")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Link(destination: URL(string: "https://github.com/IsaiahDupree/EqualizerForMac/blob/115137c/iOS/MarketMap/projects/zone-trace/STORE-PRIVACY.md")!) {
                        Label("Privacy Policy", systemImage: "hand.raised")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingManualLog = true } label: {
                        Label("Log workout", systemImage: "plus")
                    }
                    .disabled(!store.canModifyManualLog)
                }
            }
            .sheet(isPresented: $showingManualLog) {
                ManualZoneLogView()
                    .environmentObject(store)
            }
            .sheet(item: $selectedWorkout) { workout in
                HealthWorkoutDetailView(workout: workout, metric: store.selectedMetric)
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
            .sheet(item: $selectedManualSession) { session in
                ManualZoneDetailView(session: session) {
                    store.removeManualSession(session)
                    selectedManualSession = nil
                }
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
            .alert("ZoneTrace", isPresented: Binding(
                get: { store.errorMessage != nil },
                set: { if !$0 { store.errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { store.errorMessage = nil }
            } message: {
                Text(store.errorMessage ?? "")
            }
            .task {
                if store.didRequestAccess { await store.refreshHealthData() }
            }
        }
        .protectsZoneTraceContent()
    }

    private var introCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Image(systemName: "figure.outdoor.cycle")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(accent)
                    .frame(width: 48, height: 48)
                    .background(accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 15))
                VStack(alignment: .leading, spacing: 3) {
                    Text("See where your effort went")
                        .font(.headline)
                    Text("Heart-rate and cycling-power zones")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Text("Review zone summaries from your completed Health workouts, or keep a private manual log when a workout source does not provide zone data.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background, in: RoundedRectangle(cornerRadius: 18))
        .padding(.vertical, 6)
    }

    @ViewBuilder
    private var healthSection: some View {
        Section {
            if let message = store.healthStatusMessage {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if !store.didRequestAccess && HKHealthStore.isHealthDataAvailable() {
                Button {
                    Task { await store.requestHealthAccess() }
                } label: {
                    Label(store.isRequestingAccess ? "Connecting…" : "Connect Apple Health", systemImage: "heart.text.square")
                }
                .disabled(store.isRequestingAccess)
                Text("You choose whether to allow access. ZoneTrace requests read access to workouts, heart rate, and cycling power. It never writes to HealthKit.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else if store.didRequestAccess && HKHealthStore.isHealthDataAvailable() {
                Button {
                    Task { await store.refreshHealthData() }
                } label: {
                    Label(store.isRefreshing ? "Refreshing…" : "Refresh from Health", systemImage: "arrow.clockwise")
                }
                .disabled(store.isRefreshing)
            }
        } header: {
            Text("APPLE HEALTH")
        }
    }

    @ViewBuilder
    private var preferredZonesSection: some View {
        Section {
            if store.preferredZones.isEmpty {
                Text("Preferred zone thresholds will appear here when HealthKit provides them.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                if let source = store.preferredZoneSource {
                    Text(source).font(.caption).foregroundStyle(.secondary)
                }
                ForEach(store.preferredZones) { zone in
                    ZoneThresholdRow(zone: zone, metric: store.selectedMetric)
                }
            }
        } header: {
            Text("PREFERRED \(store.selectedMetric.title.uppercased()) ZONES")
        }
    }

    @ViewBuilder
    private var healthWorkoutsSection: some View {
        Section {
            if store.visibleWorkouts.isEmpty {
                ContentUnavailableView(
                    "No Health workouts loaded",
                    systemImage: "figure.run",
                    description: Text("Connect Apple Health or add a manual workout log.")
                )
                .listRowBackground(Color.clear)
            } else {
                ForEach(store.visibleWorkouts) { workout in
                    Button { selectedWorkout = workout } label: {
                        HealthWorkoutRow(workout: workout, metric: store.selectedMetric)
                    }
                    .buttonStyle(.plain)
                }
            }
        } header: {
            Text("RECENT HEALTH WORKOUTS")
        } footer: {
            Text("The app reads up to 100 most recent workouts. Zone summaries appear only when HealthKit includes them for the selected metric.")
        }
    }

    @ViewBuilder
    private var manualSessionsSection: some View {
        Section {
            if store.visibleManualSessions.isEmpty {
                Text("Manual logs are stored on this device and excluded from device backups.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(store.visibleManualSessions) { session in
                    Button { selectedManualSession = session } label: {
                        ManualSessionRow(session: session)
                    }
                    .buttonStyle(.plain)
                }
            }
            Button { showingManualLog = true } label: {
                Label("Add manual workout", systemImage: "plus.circle")
            }
            .disabled(!store.canModifyManualLog)
            if let warning = store.manualLogStorageMessage {
                Label("Manual log is read-only. \(warning)", systemImage: "lock.trianglebadge.exclamationmark")
                    .font(.footnote)
                    .foregroundStyle(.orange)
            }
        } header: {
            Text("MANUAL \(store.selectedMetric.title.uppercased()) LOGS")
        }
    }
}

private struct HealthWorkoutRow: View {
    let workout: ZoneWorkoutRecord
    let metric: ZoneMetric

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: metric.symbol)
                .foregroundStyle(.green)
                .frame(width: 38, height: 38)
                .background(.green.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 4) {
                Text(workout.activity).font(.headline).foregroundStyle(.primary)
                Text("\(workout.date.formatted(date: .abbreviated, time: .shortened)) · \(workout.duration.formattedDuration)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if workout.hasZoneData {
                    Text("\(workout.zones.count) zone records · \(workout.zoneScope)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                } else {
                    Text("No \(metric.title.lowercased()) zone summary")
                        .font(.caption2)
                        .foregroundStyle(.orange)
                }
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
        }
        .contentShape(Rectangle())
    }
}

private struct ManualSessionRow: View {
    let session: ManualZoneSession

    var body: some View {
        HStack {
            Image(systemName: session.metric.symbol)
                .foregroundStyle(.blue)
                .frame(width: 38, height: 38)
                .background(.blue.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 4) {
                Text(session.activity).font(.headline).foregroundStyle(.primary)
                Text("\(session.date.formatted(date: .abbreviated, time: .omitted)) · \(session.durationMinutes.formatted(.number.precision(.fractionLength(0...1)))) min")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Text(session.zoneTimeDescription)
                .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
    }
}

private struct ZoneThresholdRow: View {
    let zone: ZoneThreshold
    let metric: ZoneMetric

    var body: some View {
        HStack {
            Text("Zone \(zone.index + 1)").font(.subheadline.weight(.medium))
            Spacer()
            Text(rangeText).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    private var rangeText: String {
        let lower = zone.minimum.map(metric.format) ?? "<"
        let upper = zone.maximum.map(metric.format) ?? "∞"
        if zone.minimum == nil { return "< \(upper)" }
        if zone.maximum == nil { return "\(lower)+" }
        return "\(lower) – \(upper)"
    }
}

private struct HealthWorkoutDetailView: View {
    let workout: ZoneWorkoutRecord
    let metric: ZoneMetric

    private var zoneTotal: TimeInterval { workout.zones.reduce(0) { $0 + $1.seconds } }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent("Activity", value: workout.activity)
                    LabeledContent("Date", value: workout.date.formatted(date: .complete, time: .shortened))
                    LabeledContent("Workout time", value: workout.duration.formattedDuration)
                    LabeledContent("Zone scope", value: workout.zoneScope)
                    if !workout.sourceName.isEmpty {
                        LabeledContent("Recorded by", value: workout.sourceName)
                    }
                    if let source = workout.configurationSource {
                        LabeledContent("Threshold source", value: source)
                    }
                    LabeledContent("Time in zones", value: zoneTotal.formattedDuration)
                }
                if workout.zones.isEmpty {
                    Section {
                        ContentUnavailableView(
                            "No zone data in this workout",
                            systemImage: "chart.bar.xaxis",
                            description: Text("HealthKit did not provide a \(metric.title.lowercased()) zone group for this workout.")
                        )
                    }
                } else {
                    Section("TIME IN \(metric.title.uppercased()) ZONES") {
                        ForEach(workout.zones) { zone in
                            ZoneDurationRow(zone: zone, total: max(zoneTotal, 1), metric: metric)
                        }
                    }
                }
            }
            .navigationTitle(workout.activity)
            .navigationBarTitleDisplayMode(.inline)
        }
        .protectsZoneTraceContent()
    }
}

private struct ZoneDurationRow: View {
    let zone: WorkoutZoneSlice
    let total: TimeInterval
    let metric: ZoneMetric

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text("Zone \(zone.index + 1)").font(.subheadline.weight(.semibold))
                Spacer()
                Text(zone.seconds.formattedDuration).font(.subheadline.monospacedDigit())
            }
            ProgressView(value: min(zone.seconds / total, 1))
                .tint(Color(hue: Double(zone.index) / 6.0, saturation: 0.7, brightness: 0.82))
            HStack {
                Text("Range")
                Spacer()
                Text(thresholdText).monospacedDigit()
            }
            .font(.caption).foregroundStyle(.secondary)
        }
        .padding(.vertical, 5)
        .accessibilityElement(children: .combine)
    }

    private var thresholdText: String {
        if zone.minimum == nil, let maximum = zone.maximum { return "Below \(metric.format(maximum))" }
        if let minimum = zone.minimum, zone.maximum == nil { return "\(metric.format(minimum)) and above" }
        if let minimum = zone.minimum, let maximum = zone.maximum { return "\(metric.format(minimum)) – \(metric.format(maximum))" }
        return "Full range"
    }
}

private struct ManualZoneLogView: View {
    @EnvironmentObject private var store: ZoneCoachStore
    @Environment(\.dismiss) private var dismiss
    @State private var activity = ""
    @State private var date = Date.now
    @State private var duration = ""
    @State private var zoneCount = 5
    @State private var zoneInputs = Array(repeating: "", count: 5)
    @State private var note = ""
    @State private var validationMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("WORKOUT") {
                    TextField("Activity (for example, cycling)", text: $activity)
                    DatePicker("Date", selection: $date, displayedComponents: [.date, .hourAndMinute])
                    TextField("Duration in minutes", text: $duration)
                        .keyboardType(.decimalPad)
                    Picker("Number of zones", selection: $zoneCount) {
                        ForEach(1...10, id: \.self) { count in
                            Text("\(count)").tag(count)
                        }
                    }
                    .onChange(of: zoneCount) { _, count in
                        if count < zoneInputs.count {
                            zoneInputs = Array(zoneInputs.prefix(count))
                        } else if count > zoneInputs.count {
                            zoneInputs.append(contentsOf: Array(repeating: "", count: count - zoneInputs.count))
                        }
                    }
                }
                Section("MINUTES IN EACH \(store.selectedMetric.title.uppercased()) ZONE") {
                    ForEach(zoneInputs.indices, id: \.self) { index in
                        HStack {
                            Text("Zone \(index + 1)")
                            Spacer()
                            TextField("Optional", text: $zoneInputs[index])
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 100)
                        }
                    }
                    Text("Use the zone definitions from your workout source. Leave a value blank when it is unknown.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section("NOTE") {
                    TextField("Optional training note", text: $note, axis: .vertical)
                        .lineLimit(2...5)
                }
                if let validationMessage {
                    Section { Text(validationMessage).foregroundStyle(.red).font(.footnote) }
                }
            }
            .navigationTitle("Manual workout")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(!store.canModifyManualLog)
                }
            }
        }
        .protectsZoneTraceContent()
    }

    private func save() {
        guard let durationValue = Double(duration.replacingOccurrences(of: ",", with: ".")) else {
            validationMessage = "Enter the total workout duration in minutes."
            return
        }
        var values: [Double?] = []
        for (index, text) in zoneInputs.enumerated() {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                values.append(nil)
            } else if let value = Double(trimmed.replacingOccurrences(of: ",", with: ".")) {
                values.append(value)
            } else {
                validationMessage = "Enter a number for Zone \(index + 1), or leave it blank."
                return
            }
        }
        do {
            try store.addManualSession(
                activity: activity,
                date: date,
                durationMinutes: durationValue,
                zoneMinutes: values,
                note: note
            )
            dismiss()
        } catch {
            validationMessage = error.localizedDescription
        }
    }
}

private struct ManualZoneDetailView: View {
    @EnvironmentObject private var store: ZoneCoachStore
    let session: ManualZoneSession
    let onDelete: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var confirmDelete = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent("Activity", value: session.activity)
                    LabeledContent("Date", value: session.date.formatted(date: .complete, time: .shortened))
                    LabeledContent("Workout time", value: "\(session.durationMinutes.formatted(.number.precision(.fractionLength(0...1)))) min")
                    LabeledContent("Metric", value: session.metric.title)
                }
                Section("MANUALLY ENTERED TIME") {
                    ForEach(Array(session.minutesByZone.enumerated()), id: \.offset) { index, minutes in
                        HStack {
                            Text("Zone \(index + 1)")
                            Spacer()
                            Text(minutes.map { "\($0.formatted(.number.precision(.fractionLength(0...1)))) min" } ?? "Not entered")
                                .monospacedDigit().foregroundStyle(.secondary)
                        }
                    }
                }
                if !session.note.isEmpty {
                    Section("NOTE") { Text(session.note) }
                }
                Section {
                    Button("Delete manual log", role: .destructive) { confirmDelete = true }
                        .disabled(!store.canModifyManualLog)
                }
            }
            .navigationTitle(session.activity)
            .navigationBarTitleDisplayMode(.inline)
            .confirmationDialog("Delete this manual workout log?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete log", role: .destructive) {
                    onDelete()
                    dismiss()
                }
            }
        }
        .protectsZoneTraceContent()
    }
}

private extension TimeInterval {
    var formattedDuration: String {
        let total = max(0, Int(self.rounded()))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        if hours > 0 { return "\(hours)h \(minutes)m" }
        if minutes > 0 { return "\(minutes)m \(seconds)s" }
        return "\(seconds)s"
    }
}
