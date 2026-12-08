import SwiftUI
import UniformTypeIdentifiers

struct AppointmentNoteView: View {
    @Environment(\.dismiss) private var dismiss
    private let entries: [JournalEntry]
    @State private var startDate: Date
    @State private var endDate: Date
    @State private var draftText: String
    @State private var didReview = false
    @State private var isShowingRebuildConfirmation = false
    @State private var isExporting = false
    @State private var exportError: String?

    init(entries: [JournalEntry]) {
        self.entries = entries.sorted { $0.date < $1.date }
        let end = Date.now
        let start = Calendar.current.date(byAdding: .day, value: -90, to: end) ?? .distantPast
        let startOfDay = Calendar.current.startOfDay(for: start)
        let endOfDay = Calendar.current.startOfDay(for: end)
        _startDate = State(initialValue: startOfDay)
        _endDate = State(initialValue: endOfDay)
        _draftText = State(initialValue: Self.makeDraft(from: entries, startDate: startOfDay, endDate: endOfDay))
    }

    private var canReview: Bool {
        !draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Date range") {
                    DatePicker("From", selection: $startDate, in: ...endDate, displayedComponents: .date)
                    DatePicker("Through", selection: $endDate, in: startDate..., displayedComponents: .date)
                    Button("Rebuild from journal entries") {
                        isShowingRebuildConfirmation = true
                    }
                }

                Section("Review appointment note") {
                    Text("This draft is compiled only from your Meno Notes entries. Health records are not included. Review and edit it before you share or save it.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    TextEditor(text: $draftText)
                        .frame(minHeight: 280)
                        .accessibilityLabel("Review and edit appointment note")
                    Toggle("I reviewed this note and want to share or save it", isOn: $didReview)
                        .disabled(!canReview)
                }

                Section("Share or save") {
                    ShareLink(
                        item: draftText,
                        subject: Text("Meno Notes appointment note"),
                        preview: SharePreview("Appointment note")
                    ) {
                        Label("Share reviewed note", systemImage: "square.and.arrow.up")
                    }
                    .disabled(!didReview || !canReview)

                    Button {
                        isExporting = true
                    } label: {
                        Label("Save reviewed note to Files", systemImage: "folder")
                    }
                    .disabled(!didReview || !canReview)

                    Text("Sharing or saving happens only after you choose one of these actions. The text is plain text that you can edit or delete after export.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Appointment note")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .confirmationDialog(
                "Replace your current draft?",
                isPresented: $isShowingRebuildConfirmation,
                titleVisibility: .visible
            ) {
                Button("Replace with journal entries", role: .destructive) {
                    draftText = Self.makeDraft(from: entries, startDate: startDate, endDate: endDate)
                    didReview = false
                }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("Your edits to the current appointment note will be replaced.")
            }
            .fileExporter(
                isPresented: $isExporting,
                document: PlainTextDocument(text: draftText),
                contentType: .plainText,
                defaultFilename: "meno-notes-appointment-note"
            ) { result in
                if case .failure(let error) = result {
                    exportError = "The note could not be saved: \(error.localizedDescription)"
                }
            }
            .alert("Export error", isPresented: exportErrorPresented) {
                Button("OK", role: .cancel) { exportError = nil }
            } message: {
                Text(exportError ?? "")
            }
            .onChange(of: draftText) { _, _ in
                didReview = false
            }
            .onChange(of: startDate) { _, _ in
                didReview = false
            }
            .onChange(of: endDate) { _, _ in
                didReview = false
            }
            .protectsPrivateJournalContent()
        }
    }

    private var exportErrorPresented: Binding<Bool> {
        Binding(
            get: { exportError != nil },
            set: { if !$0 { exportError = nil } }
        )
    }

    private static func makeDraft(from entries: [JournalEntry], startDate: Date, endDate: Date) -> String {
        var calendar = Calendar.current
        calendar.timeZone = .current
        let upperBound = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: endDate)) ?? endDate
        let selected = entries
            .filter { $0.date >= calendar.startOfDay(for: startDate) && $0.date < upperBound }
            .sorted { $0.date < $1.date }

        let range = "\(startDate.formatted(date: .long, time: .omitted)) – \(endDate.formatted(date: .long, time: .omitted))"
        var lines = [
            "Meno Notes — Appointment note",
            "Date range: \(range)",
            "Prepared from entries I recorded. This is a personal note, not a diagnosis or medical recommendation.",
            ""
        ]

        if selected.isEmpty {
            lines.append("No journal entries were recorded in this date range.")
        } else {
            for entry in selected {
                lines.append(entry.date.formatted(date: .long, time: .omitted))
                if !entry.topics.isEmpty {
                    lines.append("Tags: \(entry.topics.joined(separator: ", "))")
                }
                if !entry.note.isEmpty {
                    lines.append(entry.note)
                }
                lines.append("")
            }
        }

        return lines.joined(separator: "\n")
    }
}

private struct PlainTextDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.plainText] }
    private let text: String

    init(text: String) {
        self.text = text
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents,
              let content = String(data: data, encoding: .utf8) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        text = content
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}
