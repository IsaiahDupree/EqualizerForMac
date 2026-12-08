import SwiftUI
import UniformTypeIdentifiers

struct VideoStudyExportReviewView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var isSaving = false
    @State private var exportError: String?

    let videoTitle: String
    let noteCount: Int
    let text: String

    var body: some View {
        NavigationStack {
            List {
                Section("Export scope") {
                    Text("This plain-text Markdown file contains the video title, source filename, and \(noteCount) timestamped study note(s).")
                    Text("The video, playback position, and subtitle transcript are not included.")
                        .foregroundStyle(.secondary)
                }

                Section("Preview") {
                    Text(text)
                        .font(.system(.body, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                Section("Choose an action") {
                    ShareLink(
                        item: text,
                        subject: Text("Video Study notes: \(videoTitle)")
                    ) {
                        Label("Share notes text", systemImage: "square.and.arrow.up")
                    }

                    Button {
                        isSaving = true
                    } label: {
                        Label("Save notes text to Files", systemImage: "folder")
                    }

                    Text("The selected app or destination controls any copy you share or save.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Review study notes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .fileExporter(
                isPresented: $isSaving,
                document: VideoStudyNotesDocument(text: text),
                contentType: .plainText,
                defaultFilename: "video-study-notes"
            ) { result in
                if case .failure(let error) = result {
                    exportError = "Study notes could not be saved: \(error.localizedDescription)"
                }
            }
            .alert("Export failed", isPresented: errorPresented) {
                Button("OK", role: .cancel) { exportError = nil }
            } message: {
                Text(exportError ?? "")
            }
            .protectsVideoStudyContent()
        }
    }

    private var errorPresented: Binding<Bool> {
        Binding(
            get: { exportError != nil },
            set: { if !$0 { exportError = nil } }
        )
    }
}

private struct VideoStudyNotesDocument: FileDocument {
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
