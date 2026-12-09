import SwiftUI
import UniformTypeIdentifiers

struct PocketBriefHomeView: View {
    @EnvironmentObject private var store: PocketBriefStore
    @Environment(\.scenePhase) private var scenePhase
    @State private var searchText = ""
    @State private var isImporting = false
    @State private var navigationPath: [UUID] = []
    @State private var importTask: Task<Void, Never>?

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
                if store.storageWarning != nil && store.documents.isEmpty {
                    ContentUnavailableView {
                        Label("Library unavailable", systemImage: "lock.trianglebadge.exclamationmark")
                    } description: {
                        Text(store.storageWarning ?? PocketBriefError.damagedLibrary.localizedDescription)
                    }
                } else if store.documents.isEmpty {
                    ContentUnavailableView {
                        Label("Your document shelf is empty", systemImage: "doc.text.magnifyingglass")
                    } description: {
                        Text("Import a selectable-text PDF, plain-text file, or Markdown file. Source files and briefs stay in BriefStack's private storage.")
                    } actions: {
                        Button {
                            isImporting = true
                        } label: {
                            Label("Import a document", systemImage: "plus")
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(!store.canModifyLibrary)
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
            .navigationTitle("BriefStack")
            .navigationDestination(for: UUID.self) { id in
                PocketBriefDetailView(documentID: id)
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Link(destination: URL(string: "https://github.com/IsaiahDupree/EqualizerForMac/blob/115137c/iOS/MarketMap/projects/brief-stack/STORE-PRIVACY.md")!) {
                        Label("Privacy Policy", systemImage: "hand.raised")
                    }
                }
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Toggle(
                            "Index titles in Spotlight",
                            isOn: Binding(
                                get: { store.spotlightEnabled },
                                set: { store.setSpotlightEnabled($0) }
                            )
                        )
                        .disabled(!store.canModifyLibrary)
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
                    .disabled(!store.canModifyLibrary || store.importProgress != nil)
                }
            }
            .fileImporter(
                isPresented: $isImporting,
                allowedContentTypes: importTypes,
                allowsMultipleSelection: true
            ) { result in
                switch result {
                case .success(let urls):
                    importTask = Task {
                        await store.importDocuments(from: urls)
                        importTask = nil
                    }
                case .failure(let error):
                    if (error as NSError).code != NSUserCancelledError {
                        store.errorMessage = "Import failed: \(error.localizedDescription)"
                    }
                }
            }
            .alert(
                "BriefStack",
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
                case "library":
                    break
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
        .safeAreaInset(edge: .top, spacing: 0) {
            VStack(spacing: 6) {
                if let warning = store.storageWarning {
                    Label(warning, systemImage: "lock.trianglebadge.exclamationmark")
                        .font(.footnote)
                        .foregroundStyle(.orange)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(11)
                        .background(.orange.opacity(0.1))
                }
                if store.missingFileCount > 0 {
                    Label("\(store.missingFileCount) source or extracted-text file(s) are unavailable. Existing library entries were preserved.", systemImage: "doc.questionmark")
                        .font(.footnote)
                        .foregroundStyle(.orange)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(11)
                        .background(.orange.opacity(0.1))
                }
                if let warning = store.widgetStatusWarning {
                    Label(warning, systemImage: "rectangle.on.rectangle")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(11)
                        .background(.secondary.opacity(0.08))
                }
                if let progress = store.importProgress {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Importing \(progress.current) of \(progress.total): \(progress.filename)")
                            .font(.footnote)
                            .lineLimit(1)
                        ProgressView(value: Double(progress.current), total: Double(max(progress.total, 1)))
                        Button("Cancel import", role: .cancel) { importTask?.cancel() }
                            .font(.footnote)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(11)
                    .background(.regularMaterial)
                }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { importTask?.cancel() }
        }
        .protectsBriefStackContent()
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
    @Environment(\.scenePhase) private var scenePhase
    let documentID: UUID

    @State private var draft = ""
    @State private var showingExportPreview = false
    @State private var showingDeleteConfirmation = false
    @State private var showingDiscardConfirmation = false
    @State private var hasLoadedDraft = false
    @State private var generationTask: Task<Void, Never>?

    private var document: BriefDocument? {
        store.documents.first { $0.id == documentID }
    }

    private var extractedText: String {
        guard let document else { return "" }
        return store.text(for: document) ?? ""
    }

    private var isDirty: Bool {
        guard let document else { return false }
        return draft != document.summary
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
                .navigationBarBackButtonHidden(isDirty)
                .toolbar {
                    if isDirty {
                        ToolbarItem(placement: .topBarLeading) {
                            Button("Back") { showingDiscardConfirmation = true }
                        }
                    }
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        if !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Button {
                                showingExportPreview = true
                            } label: {
                                Label("Preview brief export", systemImage: "square.and.arrow.up")
                            }
                        }
                        Menu {
                            Button(role: .destructive) {
                                showingDeleteConfirmation = true
                            } label: {
                                Label("Delete private copy", systemImage: "trash")
                            }
                            .disabled(!store.canModifyLibrary)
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
                    Text("This removes BriefStack's imported source and extracted text. The original file you selected is unchanged.")
                }
                .confirmationDialog(
                    "Discard this unsaved brief?",
                    isPresented: $showingDiscardConfirmation,
                    titleVisibility: .visible
                ) {
                    Button("Discard changes", role: .destructive) { dismiss() }
                    Button("Keep editing", role: .cancel) { }
                } message: {
                    Text("The generated or edited draft has not been saved to your BriefStack library.")
                }
                .sheet(isPresented: $showingExportPreview) {
                    BriefExportPreviewView(title: document.title, text: draft)
                }
                .onAppear {
                    if !hasLoadedDraft {
                        draft = document.summary
                        hasLoadedDraft = true
                    }
                }
                .onChange(of: document.summary) { oldValue, newValue in
                    if draft == oldValue { draft = newValue }
                }
                .alert(
                    "BriefStack",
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
        .onDisappear { generationTask?.cancel() }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { generationTask?.cancel() }
        }
        .protectsBriefStackContent()
    }

    private func sourceCard(_ document: BriefDocument) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Private source copy", systemImage: "lock.doc")
                .font(.headline)
            Text(document.sourceFilename)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if !store.sourceIsAvailable(for: document) {
                Label("The original private copy is unavailable; saved extracted text may still be usable.", systemImage: "doc.questionmark")
                    .font(.footnote)
                    .foregroundStyle(.orange)
            }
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

            if PocketBriefSummarizer.isAvailable {
                if store.summarizingIDs.contains(document.id) {
                    Button("Cancel brief generation", role: .cancel) {
                        generationTask?.cancel()
                    }
                } else {
                    Button {
                        generationTask = Task {
                            if let generatedDraft = await store.generateBrief(for: document.id) {
                                draft = generatedDraft
                            }
                            generationTask = nil
                        }
                    } label: {
                        Label(document.summary.isEmpty ? "Create brief" : "Regenerate brief", systemImage: "sparkles")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isDirty || !store.canModifyLibrary || extractedText.isEmpty)
                }
                if isDirty && !store.summarizingIDs.contains(document.id) {
                    Text("Save or discard your edits before generating a new draft.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            } else {
                Text(PocketBriefSummarizer.availabilityMessage)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            if isDirty {
                Button(document.summary.isEmpty ? "Save brief" : "Save edited brief") {
                    _ = store.saveBrief(draft, for: document.id)
                }
                .buttonStyle(.bordered)
                .disabled(!store.canModifyLibrary)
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

private struct BriefExportPreviewView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var isSaving = false
    @State private var errorMessage: String?

    let title: String
    let text: String

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("REVIEW THIS BRIEF")
                        .font(.caption.weight(.bold))
                        .tracking(1.2)
                        .foregroundStyle(.tint)
                    Text(title)
                        .font(.headline)
                    Text("Only the text shown below will be shared or saved. The original PDF, extracted source text, and other library records are excluded. Compare this draft with its source before relying on it.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(text)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
                    ShareLink(item: text) {
                        Label("Continue to Share", systemImage: "square.and.arrow.up")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
                .padding()
            }
            .navigationTitle("Preview export")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save text") { isSaving = true }
                }
            }
            .fileExporter(
                isPresented: $isSaving,
                document: BriefTextDocument(text: text),
                contentType: .plainText,
                defaultFilename: "BriefStack-brief"
            ) { result in
                if case let .failure(error) = result {
                    errorMessage = "Brief export failed: \(error.localizedDescription)"
                }
            }
            .alert("Export failed", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .protectsBriefStackContent()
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
