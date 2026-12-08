import CoreTransferable
import SwiftUI
import UniformTypeIdentifiers

struct InventoryExportReviewView: View {
    @EnvironmentObject private var store: InventoryStore
    @Environment(\.dismiss) private var dismiss
    @State private var isExporting = false
    @State private var exportError: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Export scope") {
                    Text("The CSV contains \(store.items.count) saved items, sorted by most recently updated.")
                    Text("Included fields: name, category, brand, model, serial number, location, notes, and date added.")
                    Text("Photos, recognized label text, and local file paths are not included.")
                        .foregroundStyle(.secondary)
                    Text("Fields beginning with spreadsheet formula characters receive a leading apostrophe in the CSV.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Preview · first 3 items") {
                    if store.items.isEmpty {
                        Text("There are no saved items to export.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(Array(store.items.prefix(3))) { item in
                            exportPreview(item)
                        }
                        if store.items.count > 3 {
                            Text("And \(store.items.count - 3) more item(s) with the same fields.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section("Choose an action") {
                    ShareLink(
                        item: ShareableInventoryCSV(data: Data(store.csvExport().utf8)),
                        subject: Text("Item Cabinet inventory CSV"),
                        preview: SharePreview("Item Cabinet inventory.csv")
                    ) {
                        Label("Share CSV file", systemImage: "square.and.arrow.up")
                    }
                    .disabled(store.items.isEmpty)

                    Button {
                        isExporting = true
                    } label: {
                        Label("Save CSV to Files", systemImage: "folder")
                    }
                    .disabled(store.items.isEmpty)

                    Text("Your serial numbers, locations, and notes are included. The chosen app or destination controls any copy you share or save.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Review CSV export")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .fileExporter(
                isPresented: $isExporting,
                document: InventoryCSVDocument(text: store.csvExport()),
                contentType: .commaSeparatedText,
                defaultFilename: "item-cabinet-inventory"
            ) { result in
                if case .failure(let error) = result {
                    exportError = "The inventory CSV could not be saved: \(error.localizedDescription)"
                }
            }
            .alert("Export failed", isPresented: errorPresented) {
                Button("OK", role: .cancel) { exportError = nil }
            } message: {
                Text(exportError ?? "")
            }
            .protectsPrivateInventoryContent()
        }
    }

    @ViewBuilder
    private func exportPreview(_ item: InventoryItem) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(item.name)
                .font(.headline)
            LabeledContent("Category", value: shown(item.category))
            LabeledContent("Brand", value: shown(item.brand))
            LabeledContent("Model", value: shown(item.model))
            LabeledContent("Serial number", value: shown(item.serialNumber))
            LabeledContent("Location", value: shown(item.location))
            Text("Notes")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(shown(item.notes))
                .font(.body)
                .textSelection(.enabled)
            LabeledContent("Added", value: ISO8601DateFormatter().string(from: item.createdAt))
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .contain)
    }

    private func shown(_ value: String) -> String {
        value.isEmpty ? "—" : value
    }

    private var errorPresented: Binding<Bool> {
        Binding(
            get: { exportError != nil },
            set: { if !$0 { exportError = nil } }
        )
    }
}

private struct InventoryCSVDocument: FileDocument {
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

private struct ShareableInventoryCSV: Transferable {
    let data: Data

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { csv in
            csv.data
        }
    }
}
