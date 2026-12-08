import SwiftUI
import UniformTypeIdentifiers

struct PracticePlanReviewView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var isSaving = false
    @State private var exportError: String?

    let text: String

    var body: some View {
        NavigationStack {
            List {
                Section("Included in this text") {
                    Text("Track title, duration, import date, saved marker names and times, A/B loop names and ranges, and available on-device tempo, first key, and section count.")
                    Text("The source audio file is never included.")
                        .foregroundStyle(.secondary)
                }

                Section("Preview") {
                    Text(text)
                        .font(.system(.body, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                Section("Choose an action") {
                    ShareLink(item: text) {
                        Label("Share practice plan text", systemImage: "square.and.arrow.up")
                    }

                    Button {
                        isSaving = true
                    } label: {
                        Label("Save text file to Files", systemImage: "folder")
                    }

                    Text("The selected app or destination controls any copy you share or save.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Review practice plan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .fileExporter(
                isPresented: $isSaving,
                document: PracticePlanDocument(text: text),
                contentType: .plainText,
                defaultFilename: "track-study-practice-plan"
            ) { result in
                if case .failure(let error) = result {
                    exportError = "The practice plan could not be saved: \(error.localizedDescription)"
                }
            }
            .alert("Export failed", isPresented: errorPresented) {
                Button("OK", role: .cancel) { exportError = nil }
            } message: {
                Text(exportError ?? "")
            }
            .protectsTrackStudyContent()
        }
    }

    private var errorPresented: Binding<Bool> {
        Binding(
            get: { exportError != nil },
            set: { if !$0 { exportError = nil } }
        )
    }
}

private struct PracticePlanDocument: FileDocument {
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
