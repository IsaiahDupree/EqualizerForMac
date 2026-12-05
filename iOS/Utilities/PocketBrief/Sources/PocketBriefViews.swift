import SwiftUI
import UniformTypeIdentifiers

struct PocketBriefHomeView: View {
    @EnvironmentObject private var store: PocketBriefStore
    @State private var searchText = ""
    @State private var isImporting = false
    @State private var navigationPath: [UUID] = []

    private var visibleDocuments: [BriefDocument] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return store.documents }
        return store.documents.filter { $0.searchableText.localizedStandardContains(query) }
    }

    private var importTypes: [UTType] {
        [.pdf, .plainText, UTType(filenameExtension: "md") ?? .plainText]
    }

    var body: some View {
        NavigationStack(path: $navigationPath) {
            Group {
                if store.documents.isEmpty {
                    ContentUnavailableView {
                        Label("Your document shelf is empty", systemImage: "doc.text.magnifyingglass")
                    } description: {
                        Text("Import a selectable-text PDF, plain-text file, or Markdown file. Source files and briefs stay in Pocket Brief's private storage.")
                    } actions: {
                        Button {
                            isImporting = true
                        } label: {
                            Label("Import a document", systemImage: "plus")
                        }
                        .buttonStyle(.borderedProminent)
                    }
                } else if visibleDocuments.isEmpty {
                    ContentUnavailableView.search(text: searchText)
                } else {
                    List {
                        Section {
                            ForEach(visibleDocuments) { document in
                                NavigationLink(value: document.id) {
                                    BriefDocumentRow(document: document)
                                }
                            }
                        } header: {
                            Text("Private library")
                        } footer: {
                            Text("Documents are processed on this device. No account or cloud service is used.")
                        }
                    }
                    .listStyle(.insetGrouped)
                    .searchable(text: $searchText, prompt: "Title or brief text")
                }
            }
            .navigationTitle("Pocket Brief")
            .navigationDestination(for: UUID.self) { id in
                PocketBriefDetailView(documentID: id)
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Toggle(
                            "Index titles in Spotlight",
                            isOn: Binding(
                                get: { store.spotlightEnabled },
                                set: { store.setSpotlightEnabled($0) }
                            )
                        )
                    } label: {
                        Label("Discovery settings", systemImage: "sparkle.magnifyingglass")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isImporting = true
                    } label: {
                        Label("Import", systemImage: "plus")
                    }
                    .accessibilityHint("Choose a PDF, text, or Markdown file to add")
                }
            }
            .fileImporter(
                isPresented: $isImporting,
                allowedContentTypes: importTypes,
                allowsMultipleSelection: true
            ) { result in
                switch result {
                case .success(let urls):
                    Task { await store.importDocuments(from: urls) }
                case .failure(let error):
                    store.errorMessage = "Import cancelled or failed: \(error.localizedDescription)"
                }
            }
            .alert(
                "Pocket Brief",
                isPresented: Binding(
                    get: { store.errorMessage != nil },
                    set: { if !$0 { store.errorMessage = nil } }
                )
            ) {
                Button("OK", role: .cancel) { store.errorMessage = nil }
            } message: {
                Text(store.errorMessage ?? "")
            }
            .onChange(of: store.requestedDocumentID) { _, id in
                guard let id else { return }
                navigationPath = [id]
                store.clearNavigationRequest()
            }
            .onOpenURL { url in
                guard url.scheme == "pocketbrief" else { return }
                switch url.host {
                case "import":
                    isImporting = true
                case "latest":
                    if let latest = store.documents.first {
                        store.open(latest)
                    } else {
                        isImporting = true
                    }
                default:
                    break
                }
            }
        }
    }
}

private struct BriefDocumentRow: View {
    let document: BriefDocument

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(document.title)
                .font(.headline)
                .lineLimit(1)
            HStack(spacing: 8) {
                Text(document.pageCount.map { "\($0) pages" } ?? URL(fileURLWithPath: document.sourceFilename).pathExtension.uppercased())
                Text("·")
                Text(document.summary.isEmpty ? "No brief yet" : "Brief saved")
                Spacer()
                Text(document.importedAt, style: .date)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

struct PocketBriefDetailView: View {
    @EnvironmentObject private var store: PocketBriefStore
    @Environment(\.dismiss) private var dismiss
    let documentID: UUID

    @State private var draft = ""
    @State private var showingExport = false
    @State private var showingDeleteConfirmation = false
    @State private var exportDocument: BriefTextDocument?
    @State private var isDirty = false

    private var document: BriefDocument? {
        store.documents.first { $0.id == documentID }
    }

    private var extractedText: String {
        guard let document else { return "" }
        return store.text(for: document) ?? ""
    }

    var body: some View {
        Group {
            if let document {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        sourceCard(document)
                        briefEditor(document)
                        extractedTextSection
                    }
                    .padding()
                }
                .background(Color(uiColor: .systemGroupedBackground))
                .navigationTitle(document.title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        if !document.summary.isEmpty || !draft.isEmpty {
                            Button {
                                exportDocument = BriefTextDocument(text: draft)
                                showingExport = true
                            } label: {
                                Label("Export brief", systemImage: "square.and.arrow.up")
                            }
                        }
                        Menu {
                            Button(role: .destructive) {
                                showingDeleteConfirmation = true
                            } label: {
                                Label("Delete private copy", systemImage: "trash")
                            }
                        } label: {
                            Label("More", systemImage: "ellipsis.circle")
                        }
                    }
                }
                .confirmationDialog(
                    "Delete this document and its saved brief?",
                    isPresented: $showingDeleteConfirmation,
                    titleVisibility: .visible
                ) {
                    Button("Delete private copy", role: .destructive) {
                        store.delete(document)
                        dismiss()
                    }
                    Button("Cancel", role: .cancel) { }
                } message: {
                    Text("This removes Pocket Brief's imported source and extracted text. The original file you selected is unchanged.")
                }
                .fileExporter(
                    isPresented: $showingExport,
                    document: exportDocument,
                    contentType: .plainText,
                    defaultFilename: "\(document.title)-brief"
                ) { result in
                    if case .failure(let error) = result {
                        store.errorMessage = "Brief export failed: \(error.localizedDescription)"
                    }
                    exportDocument = nil
                }
                .onAppear { draft = document.summary }
                .onChange(of: document.summary) { _, newValue in
                    if !isDirty { draft = newValue }
                }
                .alert(
                    "Pocket Brief",
                    isPresented: Binding(
                        get: { store.errorMessage != nil },
                        set: { if !$0 { store.errorMessage = nil } }
                    )
                ) {
                    Button("OK", role: .cancel) { store.errorMessage = nil }
                } message: {
                    Text(store.errorMessage ?? "")
                }
            } else {
                ContentUnavailableView("Document unavailable", systemImage: "doc.questionmark")
            }
        }
    }

    private func sourceCard(_ document: BriefDocument) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Private source copy", systemImage: "lock.doc")
                .font(.headline)
            Text(document.sourceFilename)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            HStack {
                Text(document.pageCount.map { "\($0) pages" } ?? "Text file")
                Text("·")
                Text("\(document.extractedCharacterCount.formatted()) characters extracted")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            Text("Spotlight is optional. When enabled, only document titles are indexed; file text and briefs stay private to the app.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
    }

    private func briefEditor(_ document: BriefDocument) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("On-device brief", systemImage: "sparkles")
                    .font(.headline)
                Spacer()
                if store.summarizingIDs.contains(document.id) {
                    ProgressView()
                        .accessibilityLabel("Preparing brief on this device")
                }
            }
            Text("AI-generated draft. Check important details against the source before relying on it.")
                .font(.caption)
                .foregroundStyle(.secondary)
            TextEditor(text: $draft)
                .scrollContentBackground(.hidden)
                .frame(minHeight: 220)
                .padding(8)
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
                .onChange(of: draft) { _, _ in isDirty = true }

            if PocketBriefSummarizer.isAvailable {
                Button {
                    Task {
                        let didSave = await store.generateBrief(for: document.id)
                        if didSave, let updated = store.documents.first(where: { $0.id == document.id }) {
                            draft = updated.summary
                            isDirty = false
                        }
                    }
                } label: {
                    Label(document.summary.isEmpty ? "Create brief" : "Regenerate brief", systemImage: "sparkles")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(store.summarizingIDs.contains(document.id))
            } else {
                Text(PocketBriefSummarizer.availabilityMessage)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            if isDirty {
                Button("Save edited brief") {
                    if store.saveBrief(draft, for: document.id) {
                        isDirty = false
                    }
                }
                .buttonStyle(.bordered)
            }
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
    }

    private var extractedTextSection: some View {
        DisclosureGroup {
            Text(extractedText.isEmpty ? "Extracted text is unavailable. Reimport the source file." : extractedText)
                .font(.footnote.monospaced())
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 8)
        } label: {
            Label("Extracted source text", systemImage: "text.alignleft")
                .font(.headline)
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
    }
}

struct BriefTextDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.plainText] }
    let text: String

    init(text: String) {
        self.text = text
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        text = String(decoding: data, as: UTF8.self)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}
