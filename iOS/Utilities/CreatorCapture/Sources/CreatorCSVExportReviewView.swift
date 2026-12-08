import CoreTransferable
import SwiftUI
import UniformTypeIdentifiers

struct CreatorCSVExportReviewView: View {
    @EnvironmentObject private var store: CreatorCaptureStore
    @Environment(\.dismiss) private var dismiss
    let projectID: UUID
    @State private var isExporting = false
    @State private var exportError: String?

    private var project: CaptureProject? { store.project(id: projectID) }
    private var csvText: String { store.csvExport(projectID: projectID) ?? "" }
    private var previewShots: [OrderedCreatorShot] {
        guard let project else { return [] }
        return project.shots.prefix(3).enumerated().map {
            OrderedCreatorShot(order: $0.offset + 1, shot: $0.element)
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                if let project {
                    Section("Export scope") {
                        Text("This CSV includes the project name and \(project.shots.count) ordered shot record(s).")
                        Text("Fields: project, order, shot title, notes, media count, media types, and date created.")
                        Text("Photos, videos, RAW files, their names and paths, and their contents are not included.")
                            .foregroundStyle(.secondary)
                        Text("Formula-like text fields receive a leading apostrophe in the CSV.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                    Section("Preview · first 3 shots") {
                        if project.shots.isEmpty {
                            Text("This export contains the CSV header row and no shot records.")
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(previewShots) { preview in
                                shotPreview(preview.shot, order: preview.order)
                            }
                            if project.shots.count > 3 {
                                Text("And \(project.shots.count - 3) more ordered shot record(s) with the same fields.")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    Section("Choose an action") {
                        ShareLink(
                            item: ShareableCreatorCSV(data: Data(csvText.utf8)),
                            subject: Text("\(project.name) shot list CSV"),
                            preview: SharePreview("\(project.name) shot list.csv")
                        ) {
                            Label("Share CSV file", systemImage: "square.and.arrow.up")
                        }

                        Button {
                            isExporting = true
                        } label: {
                            Label("Save CSV to Files", systemImage: "folder")
                        }

                        Text("The selected app or destination controls any copy you share or save.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    ContentUnavailableView("Project unavailable", systemImage: "folder.badge.questionmark")
                }
            }
            .navigationTitle("Review shot list CSV")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .fileExporter(
                isPresented: $isExporting,
                document: CreatorCSVDocument(text: csvText),
                contentType: .commaSeparatedText,
                defaultFilename: "creator-capture-shot-list"
            ) { result in
                if case .failure(let error) = result {
                    exportError = "The shot list CSV could not be saved: \(error.localizedDescription)"
                }
            }
            .alert("Export failed", isPresented: errorPresented) {
                Button("OK", role: .cancel) { exportError = nil }
            } message: {
                Text(exportError ?? "")
            }
            .protectsPrivateCreatorContent()
        }
    }

    private func shotPreview(_ shot: CaptureShot, order: Int) -> some View {
        let mediaTypes = Array(Set(shot.mediaAssets.map(\.kind.rawValue))).sorted().joined(separator: "; ")
        return VStack(alignment: .leading, spacing: 6) {
            Text(shot.title)
                .font(.headline)
            LabeledContent("Order", value: "\(order)")
            Text(shot.notes.isEmpty ? "No notes" : shot.notes)
                .font(.body)
                .textSelection(.enabled)
            LabeledContent("Media count", value: "\(shot.mediaAssets.count)")
            LabeledContent("Media types", value: mediaTypes.isEmpty ? "—" : mediaTypes)
            LabeledContent("Created", value: ISO8601DateFormatter().string(from: shot.createdAt))
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .contain)
    }

    private var errorPresented: Binding<Bool> {
        Binding(
            get: { exportError != nil },
            set: { if !$0 { exportError = nil } }
        )
    }
}

private struct OrderedCreatorShot: Identifiable {
    let order: Int
    let shot: CaptureShot

    var id: UUID { shot.id }
}

private struct CreatorCSVDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.commaSeparatedText] }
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

private struct ShareableCreatorCSV: Transferable {
    let data: Data

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { csv in
            csv.data
        }
    }
}
