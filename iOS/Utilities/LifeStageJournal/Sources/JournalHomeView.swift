import SwiftUI

struct JournalHomeView: View {
    @EnvironmentObject private var store: LifeStageJournalStore
    @State private var presentedForm: JournalFormContext?
    @State private var isPreparingAppointmentNote = false
    @State private var entryPendingDeletion: JournalEntry?
    @State private var showingDeleteConfirmation = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Label {
                        Text("A private place for your own notes. This app does not diagnose or recommend treatment.")
                    } icon: {
                        Image(systemName: "lock.shield")
                    }
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .listRowBackground(Color.clear)
                }

                if let storageMessage = store.storageMessage {
                    Section("Journal unavailable") {
                        Text(storageMessage)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("Your journal") {
                    if store.sortedEntries.isEmpty {
                        ContentUnavailableView("No entries yet", systemImage: "book.closed", description: Text("Add a note whenever you want to keep a personal record."))
                    } else {
                        ForEach(store.sortedEntries) { entry in
                            Button {
                                presentedForm = JournalFormContext(entry: entry)
                            } label: {
                                JournalEntryRow(entry: entry)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .swipeActions {
                                Button("Delete", systemImage: "trash", role: .destructive) {
                                    entryPendingDeletion = entry
                                    showingDeleteConfirmation = true
                                }
                            }
                        }
                    }
                }

                Section {
                    JournalTrendView(entries: store.sortedEntries)
                } header: {
                    Text("Patterns in your notes")
                } footer: {
                    Text("These are counts of notes and tags you entered. They do not measure symptoms or indicate a health condition.")
                }

                Section {
                    Button {
                        isPreparingAppointmentNote = true
                    } label: {
                        Label("Prepare appointment note", systemImage: "doc.text")
                    }
                    .disabled(store.sortedEntries.isEmpty || !store.storageAvailable)
                    Text("Review and edit the note before choosing to share or save it.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } header: {
                    Text("Appointment")
                }

                Section {
                    Button {
                        Task { await store.requestAndRefreshHealthRecords() }
                    } label: {
                        Label(store.isRefreshingHealth ? "Reading Health records…" : "Check Health records", systemImage: "heart.text.square")
                    }
                    .disabled(store.isRefreshingHealth || !store.healthKitAvailable)

                    if let message = store.healthMessage {
                        Text(message)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } else if !store.healthKitAvailable {
                        Text("HealthKit is not available on this device. You can continue using your manual journal.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Optional, read-only: you choose whether to let HealthKit share menopausal-state and bleeding-after-menopause records.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                    ForEach(store.healthRecords) { record in
                        HealthRecordRow(record: record)
                    }
                } header: {
                    Text("Health records")
                } footer: {
                    Text("HealthKit does not tell apps whether read access was declined. Empty results do not prove that you have no records.")
                }

                Section {
                    Text("Journal notes stay in this app on this device. They are protected while the device is locked and excluded from device backups. Deleting the app removes its local journal. HealthKit records are displayed from Health and are not copied or changed.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } header: {
                    Text("Privacy")
                }
            }
            .navigationTitle("Meno Notes")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Link(destination: URL(string: "https://github.com/IsaiahDupree/EqualizerForMac/blob/115137c/iOS/MarketMap/projects/meno-notes/STORE-PRIVACY.md")!) {
                        Label("Privacy Policy", systemImage: "hand.raised")
                    }
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        isPreparingAppointmentNote = true
                    } label: {
                        Label("Appointment note", systemImage: "doc.text")
                    }
                    .disabled(store.sortedEntries.isEmpty || !store.storageAvailable)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        presentedForm = JournalFormContext(entry: nil)
                    } label: {
                        Label("New entry", systemImage: "square.and.pencil")
                    }
                    .disabled(!store.storageAvailable)
                }
            }
            .sheet(item: $presentedForm) { context in
                JournalEntryForm(entry: context.entry)
            }
            .sheet(isPresented: $isPreparingAppointmentNote) {
                AppointmentNoteView(entries: store.sortedEntries)
            }
            .confirmationDialog(
                "Delete this journal entry?",
                isPresented: $showingDeleteConfirmation,
                titleVisibility: .visible,
                presenting: entryPendingDeletion
            ) { entry in
                Button("Delete entry", role: .destructive) {
                    store.deleteEntry(entry)
                    entryPendingDeletion = nil
                }
                Button("Cancel", role: .cancel) {
                    entryPendingDeletion = nil
                }
            } message: { _ in
                Text("This permanently removes the entry from this device. Health records are not affected.")
            }
            .alert("Journal error", isPresented: errorPresented) {
                Button("OK", role: .cancel) { store.errorMessage = nil }
            } message: {
                Text(store.errorMessage ?? "")
            }
            .protectsPrivateJournalContent()
        }
    }

    private var errorPresented: Binding<Bool> {
        Binding(
            get: { store.errorMessage != nil },
            set: { if !$0 { store.errorMessage = nil } }
        )
    }
}

private struct JournalFormContext: Identifiable {
    let id = UUID()
    let entry: JournalEntry?
}

private struct JournalEntryRow: View {
    let entry: JournalEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(entry.date.formatted(date: .long, time: .omitted))
                    .font(.headline)
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            if !entry.topics.isEmpty {
                Text(entry.topics.joined(separator: " · "))
                    .font(.subheadline)
                    .foregroundStyle(.tint)
            }
            if !entry.note.isEmpty {
                Text(entry.note)
                    .font(.body)
                    .lineLimit(4)
                    .textSelection(.enabled)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens this entry for editing")
    }
}

private struct HealthRecordRow: View {
    let record: HealthRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(record.title).font(.headline)
                Spacer()
                Text(record.date.formatted(date: .abbreviated, time: .omitted))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Text(record.value)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct JournalEntryForm: View {
    @EnvironmentObject private var store: LifeStageJournalStore
    @Environment(\.dismiss) private var dismiss
    private let entry: JournalEntry?
    @State private var date: Date
    @State private var selectedTopics: Set<String>
    @State private var note: String

    init(entry: JournalEntry?) {
        self.entry = entry
        _date = State(initialValue: entry?.date ?? .now)
        _selectedTopics = State(initialValue: Set(entry?.topics ?? []))
        _note = State(initialValue: entry?.note ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("When") {
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                }
                Section("Topics (optional)") {
                    ForEach(JournalTopic.allCases) { topic in
                        Toggle(topic.rawValue, isOn: topicBinding(for: topic.rawValue))
                    }
                }
                Section("Your note (optional)") {
                    TextEditor(text: $note)
                        .frame(minHeight: 150)
                        .accessibilityLabel("Personal journal note")
                }
                Section {
                    Text("Entries record what you choose to write. The app does not interpret them or give medical advice.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle(entry == nil ? "New entry" : "Edit entry")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(!hasContent || !store.storageAvailable)
                }
            }
            .protectsPrivateJournalContent()
        }
    }

    private var hasContent: Bool {
        !selectedTopics.isEmpty || !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func topicBinding(for topic: String) -> Binding<Bool> {
        Binding(
            get: { selectedTopics.contains(topic) },
            set: { isSelected in
                if isSelected { selectedTopics.insert(topic) }
                else { selectedTopics.remove(topic) }
            }
        )
    }

    private func save() {
        do {
            if let entry {
                try store.updateEntry(JournalEntry(id: entry.id, date: date, topics: Array(selectedTopics), note: note))
            } else {
                try store.addEntry(date: date, topics: Array(selectedTopics), note: note)
            }
            dismiss()
        } catch {
            store.errorMessage = "The entry could not be saved locally: \(error.localizedDescription)"
        }
    }
}
