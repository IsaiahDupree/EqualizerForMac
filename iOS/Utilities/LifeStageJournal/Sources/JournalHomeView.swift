import SwiftUI

struct JournalHomeView: View {
    @EnvironmentObject private var store: LifeStageJournalStore
    @State private var isAddingEntry = false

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

                Section("Your journal") {
                    if store.sortedEntries.isEmpty {
                        ContentUnavailableView("No entries yet", systemImage: "book.closed", description: Text("Add a note whenever you want to keep a personal record."))
                    } else {
                        ForEach(store.sortedEntries) { entry in
                            JournalEntryRow(entry: entry)
                                .swipeActions {
                                    Button("Delete", systemImage: "trash", role: .destructive) {
                                        store.deleteEntry(entry)
                                    }
                                }
                        }
                    }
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
            .navigationTitle("LifeStage Journal")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isAddingEntry = true
                    } label: {
                        Label("New entry", systemImage: "square.and.pencil")
                    }
                }
            }
            .sheet(isPresented: $isAddingEntry) {
                JournalEntryForm()
            }
            .alert("Journal error", isPresented: errorPresented) {
                Button("OK", role: .cancel) { store.errorMessage = nil }
            } message: {
                Text(store.errorMessage ?? "")
            }
        }
    }

    private var errorPresented: Binding<Bool> {
        Binding(
            get: { store.errorMessage != nil },
            set: { if !$0 { store.errorMessage = nil } }
        )
    }
}

private struct JournalEntryRow: View {
    let entry: JournalEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(entry.date.formatted(date: .long, time: .omitted))
                .font(.headline)
            if !entry.topics.isEmpty {
                Text(entry.topics.joined(separator: " · "))
                    .font(.subheadline)
                    .foregroundStyle(.tint)
            }
            if !entry.note.isEmpty {
                Text(entry.note)
                    .font(.body)
                    .textSelection(.enabled)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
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
    @State private var date = Date()
    @State private var selectedTopics: Set<JournalTopic> = []
    @State private var note = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("When") {
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                }
                Section("Topics (optional)") {
                    ForEach(JournalTopic.allCases) { topic in
                        Toggle(topic.rawValue, isOn: topicBinding(for: topic))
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
            .navigationTitle("New entry")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(selectedTopics.isEmpty && note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private func topicBinding(for topic: JournalTopic) -> Binding<Bool> {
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
            try store.addEntry(date: date, topics: selectedTopics.map(\.rawValue), note: note)
            dismiss()
        } catch {
            store.errorMessage = "The entry could not be saved locally: \(error.localizedDescription)"
        }
    }
}
