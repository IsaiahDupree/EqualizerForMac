import PhotosUI
import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct ReceiptLibraryView: View {
    @EnvironmentObject private var store: ReceiptVaultStore
    @State private var query = ""
    @State private var isCapturing = false
    @State private var showingCSVPreview = false

    private var visibleEntries: [ReceiptEntry] {
        let terms = query.split(whereSeparator: \.isWhitespace).map(String.init)
        return store.entries.filter { entry in
            terms.allSatisfy { entry.searchableText.localizedStandardContains($0) }
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if store.storageWarning != nil && store.entries.isEmpty {
                    ContentUnavailableView {
                        Label("Library unavailable", systemImage: "lock.trianglebadge.exclamationmark")
                    } description: {
                        Text(store.storageWarning ?? "Gear Archive couldn't read the saved library. It won't overwrite the existing file.")
                    }
                } else if store.entries.isEmpty {
                    ContentUnavailableView {
                        Label("Your receipt vault is empty", systemImage: "receipt")
                    } description: {
                        Text("Add a receipt photo or PDF to keep gear details and warranty dates together on this device.")
                    } actions: {
                        Button {
                            isCapturing = true
                        } label: {
                            Label("Add a receipt", systemImage: "plus")
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(!store.canModifyLibrary)
                    }
                } else if visibleEntries.isEmpty {
                    ContentUnavailableView.search(text: query)
                } else {
                    List(visibleEntries) { entry in
                        NavigationLink(value: entry.id) {
                            ReceiptRow(entry: entry)
                        }
                    }
                    .listStyle(.insetGrouped)
                    .searchable(text: $query, prompt: "Gear item, serial, merchant, or warranty")
                    .overlay(alignment: .bottom) {
                        if !query.isEmpty {
                            Text("\(visibleEntries.count) matching receipts")
                                .font(.caption)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(.regularMaterial, in: Capsule())
                                .padding(.bottom, 10)
                        }
                    }
                }
            }
            .navigationTitle("Gear Archive")
            .navigationDestination(for: UUID.self) { id in
                ReceiptDetailView(entryID: id)
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Link(destination: URL(string: "https://github.com/IsaiahDupree/EqualizerForMac/blob/115137c/iOS/MarketMap/projects/gear-archive/STORE-PRIVACY.md")!) {
                        Label("Privacy Policy", systemImage: "hand.raised")
                    }
                }
                ToolbarItem(placement: .topBarLeading) {
                    if !store.entries.isEmpty {
                        Button {
                            showingCSVPreview = true
                        } label: {
                            Label("Export CSV", systemImage: "square.and.arrow.up")
                        }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isCapturing = true
                    } label: {
                        Label("Add receipt", systemImage: "plus")
                    }
                    .disabled(!store.canModifyLibrary)
                }
            }
            .sheet(isPresented: $isCapturing) {
                ReceiptCaptureView {
                    isCapturing = false
                }
                .environmentObject(store)
            }
            .sheet(isPresented: $showingCSVPreview) {
                ReceiptCSVPreviewView(text: store.csvExport())
            }
            .alert(
                "Gear Archive",
                isPresented: Binding(
                    get: { store.errorMessage != nil },
                    set: { if !$0 { store.errorMessage = nil } }
                )
            ) {
                Button("OK", role: .cancel) { store.errorMessage = nil }
            } message: {
                Text(store.errorMessage ?? "")
            }
            .onAppear(perform: applyPendingSearch)
            .onChange(of: store.pendingSearchQuery) { _, _ in applyPendingSearch() }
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
                if store.missingAttachmentCount > 0 {
                    Label("\(store.missingAttachmentCount) saved attachment(s) are unavailable. Receipt details remain in the library.", systemImage: "doc.questionmark")
                        .font(.footnote)
                        .foregroundStyle(.orange)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(11)
                        .background(.orange.opacity(0.1))
                }
            }
        }
        .protectsGearArchiveContent()
    }

    private func applyPendingSearch() {
        guard let pending = store.pendingSearchQuery else { return }
        query = pending
        store.clearPendingSearch()
    }
}

private struct ReceiptCSVDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.commaSeparatedText] }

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

private struct ReceiptTextDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.plainText] }
    let text: String

    init(text: String) { self.text = text }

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

private struct ReceiptPDFDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.pdf] }
    let data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        guard let contents = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        data = contents
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

private struct ReceiptCSVPreviewView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var showingExporter = false
    @State private var errorMessage: String?

    let text: String

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("REVIEW CSV CONTENT")
                        .font(.caption.weight(.bold))
                        .tracking(1.2)
                        .foregroundStyle(.tint)
                    Text("Includes merchant, gear item, serial number, purchase date, amount, currency, purchased items, warranty date, and notes. OCR text, receipt images, original PDFs, and private file paths are excluded. Formula-like values are prefixed for safer spreadsheet opening.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(text)
                        .font(.system(.caption, design: .monospaced))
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
            .navigationTitle("Preview CSV")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save CSV") { showingExporter = true }
                        .fontWeight(.semibold)
                }
            }
            .fileExporter(
                isPresented: $showingExporter,
                document: ReceiptCSVDocument(text: text),
                contentType: .commaSeparatedText,
                defaultFilename: "Gear-Archive-export"
            ) { result in
                if case let .failure(error) = result {
                    errorMessage = "CSV export failed: \(error.localizedDescription)"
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
        .protectsGearArchiveContent()
    }
}

private struct ReceiptTextPreviewView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var showingExporter = false
    @State private var errorMessage: String?

    let text: String

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("REVIEW RECEIPT DETAILS")
                        .font(.caption.weight(.bold))
                        .tracking(1.2)
                        .foregroundStyle(.tint)
                    Text("This text includes the item, merchant, purchase and warranty details, plus notes. It excludes OCR source text, images, and the original PDF.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(text.isEmpty ? "No receipt details are available to export." : text)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
                    if !text.isEmpty {
                        ShareLink(item: text) {
                            Label("Continue to Share", systemImage: "square.and.arrow.up")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .padding()
            }
            .navigationTitle("Preview details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save text") { showingExporter = true }
                        .disabled(text.isEmpty)
                }
            }
            .fileExporter(
                isPresented: $showingExporter,
                document: ReceiptTextDocument(text: text),
                contentType: .plainText,
                defaultFilename: "Gear-Archive-receipt"
            ) { result in
                if case let .failure(error) = result {
                    errorMessage = "Text export failed: \(error.localizedDescription)"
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
        .protectsGearArchiveContent()
    }
}

private func readCoordinatedPDFData(from url: URL) throws -> Data {
    var result: Result<Data, Error>?
    var coordinationError: NSError?
    let coordinator = NSFileCoordinator(filePresenter: nil)
    coordinator.coordinate(readingItemAt: url, options: [], error: &coordinationError) { coordinatedURL in
        do {
            let fileSize = try coordinatedURL.resourceValues(forKeys: [.fileSizeKey]).fileSize
            if let fileSize, fileSize > 40 * 1_024 * 1_024 {
                throw ReceiptVaultError.documentTooLarge
            }
            let data = try Data(contentsOf: coordinatedURL, options: .mappedIfSafe)
            guard data.count <= 40 * 1_024 * 1_024 else {
                throw ReceiptVaultError.documentTooLarge
            }
            result = .success(data)
        } catch {
            result = .failure(error)
        }
    }
    if let coordinationError { throw coordinationError }
    guard let result else { throw ReceiptVaultError.invalidPDF }
    return try result.get()
}

private struct ReceiptRow: View {
    let entry: ReceiptEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline) {
                Text(entry.itemName.isEmpty ? (entry.merchant.isEmpty ? "Receipt" : entry.merchant) : entry.itemName)
                    .font(.headline)
                    .lineLimit(1)
                Spacer()
                if !entry.totalText.isEmpty {
                    Text([entry.currencyCode, entry.totalText].filter { !$0.isEmpty }.joined(separator: " "))
                        .font(.subheadline.monospacedDigit())
                }
            }
            HStack {
                if !entry.itemName.isEmpty && !entry.merchant.isEmpty {
                    Text(entry.merchant)
                    Text("·")
                }
                Text(entry.purchaseDateText.isEmpty ? "Date not entered" : entry.purchaseDateText)
                if let warranty = entry.warrantyStatus() {
                    Text("·")
                    Text(warranty)
                    .foregroundStyle(warranty == "Warranty expired" ? Color.orange : Color.secondary)
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct ReceiptCaptureView: View {
    @EnvironmentObject private var store: ReceiptVaultStore
    @Environment(\.dismiss) private var dismiss
    let onSaved: () -> Void

    @State private var selectedPhoto: PhotosPickerItem?
    @State private var receiptImageData: Data?
    @State private var receiptDocumentData: Data?
    @State private var sourceLabel = "Receipt image"
    @State private var recognizedText = ""
    @State private var isReadingImage = false
    @State private var isCameraPresented = false
    @State private var isImportingPDF = false
    @State private var isReviewPresented = false
    @State private var errorMessage: String?
    @State private var activeImportID = UUID()
    @State private var importTask: Task<Void, Never>?

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                if isReadingImage {
                    VStack(spacing: 18) {
                        ProgressView("Preparing file and reading text on this device…")
                        Button("Cancel processing", role: .cancel, action: cancelImport)
                            .buttonStyle(.bordered)
                    }
                    .padding(.top, 40)
                } else if let receiptImageData, let image = UIImage(data: receiptImageData) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 300)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .padding(.horizontal)
                    Text("\(sourceLabel). \(recognizedText.isEmpty ? "No text was recognized; enter details manually." : "Text is ready to review.")")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Button("Review details") {
                        isReviewPresented = true
                    }
                    .buttonStyle(.borderedProminent)
                    Button("Choose a different file") { clearSelection() }
                        .buttonStyle(.bordered)
                } else {
                    ContentUnavailableView(
                        "Choose a receipt or manual",
                        systemImage: "doc.text.viewfinder",
                        description: Text("Select a photo, take a receipt photo, or choose a PDF. Gear Archive reads printed text on this device and keeps its own private copy.")
                    )
                    PhotosPicker(selection: $selectedPhoto, matching: .images) {
                        Label("Choose an image", systemImage: "photo")
                    }
                    .buttonStyle(.borderedProminent)
                    Button {
                        isImportingPDF = true
                    } label: {
                        Label("Choose a PDF", systemImage: "doc.text")
                    }
                    .buttonStyle(.bordered)
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        Button {
                            isCameraPresented = true
                        } label: {
                            Label("Take a photo", systemImage: "camera")
                        }
                        .buttonStyle(.bordered)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.top, 16)
            .navigationTitle("Add receipt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .onChange(of: selectedPhoto) { _, item in
                guard let item else { return }
                let importID = UUID()
                activeImportID = importID
                importTask = Task { await loadPhoto(item, importID: importID) }
            }
            .fileImporter(isPresented: $isImportingPDF, allowedContentTypes: [.pdf], allowsMultipleSelection: false) { result in
                switch result {
                case .success(let urls):
                    guard let url = urls.first else { return }
                    let importID = UUID()
                    activeImportID = importID
                    importTask = Task { await loadPDF(url, importID: importID) }
                case .failure(let error):
                    if (error as NSError).code != NSUserCancelledError {
                        errorMessage = error.localizedDescription
                    }
                }
            }
            .sheet(isPresented: $isCameraPresented) {
                ReceiptCameraPicker { imageData in
                    isCameraPresented = false
                    guard let imageData else { return }
                    let importID = UUID()
                    activeImportID = importID
                    importTask = Task { await prepareImage(imageData, label: "Camera photo", importID: importID) }
                }
                .ignoresSafeArea()
            }
            .sheet(isPresented: $isReviewPresented) {
                NavigationStack {
                    ReceiptEditorView(
                        initialDraft: ReceiptDraft(recognizedText: recognizedText),
                        imageData: receiptImageData,
                        documentData: receiptDocumentData,
                        onSaved: {
                            isReviewPresented = false
                            onSaved()
                        }
                    )
                    .environmentObject(store)
                }
                .presentationDetents([.large])
            }
            .alert("File could not be read", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
            .onDisappear {
                cancelImport()
            }
        }
        .protectsGearArchiveContent()
    }

    private func loadPhoto(_ item: PhotosPickerItem, importID: UUID) async {
        isReadingImage = true
        defer {
            if activeImportID == importID { isReadingImage = false }
        }
        do {
            guard let data = try await item.loadTransferable(type: Data.self) else {
                throw ReceiptVaultError.invalidImage
            }
            guard activeImportID == importID else { return }
            await prepareImage(data, label: "Photo library image", importID: importID)
        } catch is CancellationError {
            return
        } catch {
            guard activeImportID == importID else { return }
            errorMessage = error.localizedDescription
        }
    }

    private func loadPDF(_ url: URL, importID: UUID) async {
        isReadingImage = true
        defer {
            if activeImportID == importID { isReadingImage = false }
        }
        let didStartAccessing = url.startAccessingSecurityScopedResource()
        defer {
            if didStartAccessing { url.stopAccessingSecurityScopedResource() }
        }
        do {
            let coordinatedRead = Task.detached(priority: .userInitiated) {
                try readCoordinatedPDFData(from: url)
            }
            let data = try await withTaskCancellationHandler {
                try await coordinatedRead.value
            } onCancel: {
                coordinatedRead.cancel()
            }
            guard activeImportID == importID else { return }
            let prepared = try await ReceiptImageProcessor.prepareAndRecognizePDF(data)
            guard activeImportID == importID else { return }
            receiptImageData = prepared.previewJPEG
            receiptDocumentData = prepared.originalPDF
            recognizedText = prepared.recognizedText
            sourceLabel = "PDF document"
            selectedPhoto = nil
        } catch is CancellationError {
            return
        } catch {
            guard activeImportID == importID else { return }
            errorMessage = error.localizedDescription
        }
    }

    private func prepareImage(_ data: Data, label: String, importID: UUID) async {
        isReadingImage = true
        defer {
            if activeImportID == importID { isReadingImage = false }
        }
        do {
            let prepared = try await ReceiptImageProcessor.prepareAndRecognize(data)
            guard activeImportID == importID else { return }
            receiptImageData = prepared.jpegData
            receiptDocumentData = nil
            recognizedText = prepared.recognizedText
            sourceLabel = label
        } catch is CancellationError {
            return
        } catch {
            guard activeImportID == importID else { return }
            errorMessage = error.localizedDescription
        }
    }

    private func cancelImport() {
        importTask?.cancel()
        importTask = nil
        activeImportID = UUID()
        isReadingImage = false
    }

    private func clearSelection() {
        cancelImport()
        receiptImageData = nil
        receiptDocumentData = nil
        recognizedText = ""
        sourceLabel = "Receipt image"
        selectedPhoto = nil
    }
}

private struct ReceiptEditorView: View {
    @EnvironmentObject private var store: ReceiptVaultStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft: ReceiptDraft
    @State private var isChoosingWarrantyDate = false
    @State private var proposedWarrantyDate = Date.now
    @State private var isSuggesting = false
    @State private var errorMessage: String?
    @State private var suggestionRequestID = UUID()
    @State private var suggestionTask: Task<Void, Never>?

    private let entryID: UUID?
    private let imageData: Data?
    private let documentData: Data?
    private let onSaved: (() -> Void)?

    init(
        entry: ReceiptEntry? = nil,
        initialDraft: ReceiptDraft? = nil,
        imageData: Data? = nil,
        documentData: Data? = nil,
        onSaved: (() -> Void)? = nil
    ) {
        let draft = entry.map { ReceiptDraft(entry: $0) } ?? initialDraft ?? ReceiptDraft()
        entryID = entry?.id
        self.imageData = imageData
        self.documentData = documentData
        self.onSaved = onSaved
        _draft = State(initialValue: draft)
    }

    var body: some View {
        Form {
            if let previewData = imageData ?? entryID.flatMap({ id in
                store.entry(id: id).flatMap(store.imageData(for:))
            }), let image = UIImage(data: previewData) {
                Section(documentData != nil || entryID.flatMap(store.entry(id:))?.documentFilename != nil ? "PDF first page" : "Receipt image") {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 220)
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel("Selected receipt image")
                }
            }

            if documentData != nil || entryID.flatMap(store.entry(id:))?.documentFilename != nil {
                Section("Original document") {
                    Label("Original PDF is saved privately with all pages.", systemImage: "doc.text")
                    Text("Only the first page is shown above. OCR checks up to 50 pages locally.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Purchase details") {
                TextField("Merchant", text: $draft.merchant)
                    .textInputAutocapitalization(.words)
                TextField("Gear item", text: $draft.itemName)
                    .textInputAutocapitalization(.words)
                TextField("Serial number", text: $draft.serialNumber)
                    .textInputAutocapitalization(.characters)
                TextField("Purchase date", text: $draft.purchaseDateText)
                    .textInputAutocapitalization(.never)
                HStack {
                    TextField("Total", text: $draft.totalText)
                        .keyboardType(.decimalPad)
                    TextField("Currency", text: $draft.currencyCode)
                        .textInputAutocapitalization(.characters)
                        .frame(maxWidth: 90)
                }
                TextField("Other purchased items", text: $draft.itemsText, axis: .vertical)
                    .lineLimit(2...5)
            }

            if !store.canModifyLibrary, let warning = store.storageWarning {
                Section("Read only") {
                    Label(warning, systemImage: "lock.trianglebadge.exclamationmark")
                        .foregroundStyle(.orange)
                }
            }

            Section("Warranty") {
                if draft.warrantyEndDate != nil {
                    DatePicker(
                        "Coverage ends",
                        selection: warrantyDateBinding,
                        displayedComponents: .date
                    )
                    Button("Remove warranty date", role: .destructive) {
                        draft.warrantyEndDate = nil
                    }
                } else if isChoosingWarrantyDate {
                    DatePicker("Choose end date", selection: $proposedWarrantyDate, displayedComponents: .date)
                    HStack {
                        Button("Save warranty date") {
                            draft.warrantyEndDate = proposedWarrantyDate
                            isChoosingWarrantyDate = false
                        }
                        .buttonStyle(.borderedProminent)
                        Button("Cancel", role: .cancel) { isChoosingWarrantyDate = false }
                    }
                } else {
                    Button("Choose warranty end date") {
                        proposedWarrantyDate = .now
                        isChoosingWarrantyDate = true
                    }
                }
                Text("A saved date is your record only. Gear Archive does not determine warranty eligibility or coverage.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("Notes") {
                TextField("Serial number, return window, or other notes", text: $draft.notes, axis: .vertical)
                    .lineLimit(2...6)
            }

            if !draft.recognizedText.isEmpty {
                Section {
                    Button {
                        suggestionTask = Task { await suggestFields() }
                    } label: {
                        if isSuggesting {
                            Label("Reading fields…", systemImage: "sparkles")
                        } else {
                            Label("Suggest fields on device", systemImage: "sparkles")
                        }
                    }
                    .disabled(isSuggesting || !ReceiptFieldSuggester.isAvailable)
                    if isSuggesting {
                        Button("Cancel suggestions", role: .cancel, action: cancelSuggestion)
                    }
                    if !ReceiptFieldSuggester.isAvailable {
                        Text("Suggestions need iOS 27 and an available on-device model. You can enter or correct every field manually.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    DisclosureGroup("Recognized receipt text") {
                        TextEditor(text: $draft.recognizedText)
                            .frame(minHeight: 160)
                    }
                } header: {
                    Text("Text review")
                } footer: {
                    Text("OCR and optional field suggestions run on this device. Confirm every suggested value before saving. Serial numbers are only suggested when clearly printed.")
                }
            }
        }
        .navigationTitle(entryID == nil ? "Review receipt" : "Edit receipt")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: draft) { _, _ in
            if isSuggesting { cancelSuggestion() }
        }
        .onDisappear {
            cancelSuggestion()
        }
        .disabled(!store.canModifyLibrary)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    do {
                        try store.save(
                            draft: draft,
                            replacing: entryID,
                            imageData: imageData,
                            documentData: documentData
                        )
                        onSaved?()
                        dismiss()
                    } catch {
                        errorMessage = error.localizedDescription
                    }
                }
                .fontWeight(.semibold)
                .disabled(!store.canModifyLibrary)
            }
        }
        .alert("Receipt could not be saved", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
        .protectsGearArchiveContent()
    }

    private var warrantyDateBinding: Binding<Date> {
        Binding(
            get: { draft.warrantyEndDate ?? .now },
            set: { draft.warrantyEndDate = $0 }
        )
    }

    private func suggestFields() async {
        let requestID = UUID()
        suggestionRequestID = requestID
        isSuggesting = true
        do {
            let suggestion = try await ReceiptFieldSuggester.suggest(from: draft.recognizedText)
            try Task.checkCancellation()
            guard suggestionRequestID == requestID else { return }
            isSuggesting = false
            draft.apply(suggestion)
        } catch is CancellationError {
            guard suggestionRequestID == requestID else { return }
            isSuggesting = false
        } catch {
            guard suggestionRequestID == requestID else { return }
            isSuggesting = false
            errorMessage = error.localizedDescription
        }
    }

    private func cancelSuggestion() {
        suggestionTask?.cancel()
        suggestionTask = nil
        suggestionRequestID = UUID()
        isSuggesting = false
    }
}

private struct ReceiptDetailView: View {
    @EnvironmentObject private var store: ReceiptVaultStore
    @State private var isEditing = false
    @State private var confirmDelete = false
    @State private var showingTextPreview = false
    @State private var showingPDFExporter = false
    @State private var documentToExport: Data?
    @Environment(\.dismiss) private var dismiss

    let entryID: UUID

    var body: some View {
        Group {
            if let entry = store.entry(id: entryID) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        if let data = store.imageData(for: entry), let image = UIImage(data: data) {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFit()
                                .clipShape(RoundedRectangle(cornerRadius: 18))
                        }
                        VStack(alignment: .leading, spacing: 8) {
                            Text(entry.itemName.isEmpty ? (entry.merchant.isEmpty ? "Receipt" : entry.merchant) : entry.itemName)
                                .font(.largeTitle.bold())
                            if !entry.itemName.isEmpty && !entry.merchant.isEmpty {
                                Label(entry.merchant, systemImage: "storefront")
                            }
                            if !entry.serialNumber.isEmpty {
                                Label("Serial: \(entry.serialNumber)", systemImage: "number")
                                    .textSelection(.enabled)
                            }
                            if !entry.purchaseDateText.isEmpty {
                                Label(entry.purchaseDateText, systemImage: "calendar")
                            }
                            if !entry.totalText.isEmpty {
                                Label(
                                    [entry.currencyCode, entry.totalText].filter { !$0.isEmpty }.joined(separator: " "),
                                    systemImage: "creditcard"
                                )
                            }
                            if let warranty = entry.warrantyStatus() {
                                Label(warranty, systemImage: "checkmark.shield")
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        if !entry.itemsText.isEmpty {
                            detailSection("Other purchased items", text: entry.itemsText)
                        }
                        if !entry.notes.isEmpty {
                            detailSection("Notes", text: entry.notes)
                        }
                        if !entry.recognizedText.isEmpty {
                            detailSection("Recognized source text", text: entry.recognizedText)
                        }
                        Button {
                            showingTextPreview = true
                        } label: {
                            Label("Review and export details", systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(.bordered)
                        if store.documentURL(for: entry) != nil {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Original receipt or manual").font(.headline)
                                Text("Only the first page is shown above. Saving the original copies the full selected PDF, including every imported page.")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                                Button {
                                    guard let pdfData = store.documentData(for: entry) else {
                                        store.errorMessage = "The saved PDF couldn't be read. Its receipt details remain in the library."
                                        return
                                    }
                                    documentToExport = pdfData
                                    showingPDFExporter = true
                                } label: {
                                    Label("Save original PDF", systemImage: "doc.text")
                                }
                                .buttonStyle(.bordered)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        } else if entry.documentFilename != nil {
                            Label("The saved PDF is unavailable. The receipt details remain in the library.", systemImage: "doc.questionmark")
                                .foregroundStyle(.orange)
                        }
                    }
                    .padding()
                }
                .navigationTitle("Receipt")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            Button("Edit details", systemImage: "pencil") { isEditing = true }
                                .disabled(!store.canModifyLibrary)
                            Button("Delete receipt", systemImage: "trash", role: .destructive) {
                                confirmDelete = true
                            }
                            .disabled(!store.canModifyLibrary)
                        } label: {
                            Label("Receipt actions", systemImage: "ellipsis.circle")
                        }
                    }
                }
                .sheet(isPresented: $isEditing) {
                    NavigationStack {
                        ReceiptEditorView(entry: entry)
                            .environmentObject(store)
                    }
                    .presentationDetents([.large])
                }
                .sheet(isPresented: $showingTextPreview) {
                    ReceiptTextPreviewView(text: ReceiptTextExport.text(for: entry))
                }
                .fileExporter(
                    isPresented: $showingPDFExporter,
                    document: ReceiptPDFDocument(data: documentToExport ?? Data()),
                    contentType: .pdf,
                    defaultFilename: "Gear-Archive-original-document"
                ) { result in
                    if case let .failure(error) = result {
                        store.errorMessage = "PDF export failed: \(error.localizedDescription)"
                    }
                }
                .confirmationDialog(
                    "Delete this receipt?",
                    isPresented: $confirmDelete,
                    titleVisibility: .visible
                ) {
                    Button("Delete receipt", role: .destructive) {
                        do {
                            try store.remove(entry)
                            dismiss()
                        } catch {
                            store.errorMessage = error.localizedDescription
                        }
                    }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("This removes the saved details and Gear Archive's private image and imported PDF copies.")
                }
            } else {
                ContentUnavailableView("Receipt not found", systemImage: "receipt")
            }
        }
        .protectsGearArchiveContent()
    }

    private func detailSection(_ title: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title).font(.headline)
            Text(text).textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private enum ReceiptTextExport {
    static func text(for entry: ReceiptEntry) -> String {
        [
            entry.itemName.isEmpty ? nil : "Gear item: \(entry.itemName)",
            entry.serialNumber.isEmpty ? nil : "Serial number: \(entry.serialNumber)",
            entry.merchant.isEmpty ? nil : "Merchant: \(entry.merchant)",
            entry.purchaseDateText.isEmpty ? nil : "Purchase date: \(entry.purchaseDateText)",
            entry.totalText.isEmpty ? nil : "Total: \([entry.currencyCode, entry.totalText].filter { !$0.isEmpty }.joined(separator: " "))",
            entry.totalText.isEmpty && !entry.currencyCode.isEmpty ? "Currency: \(entry.currencyCode)" : nil,
            entry.itemsText.isEmpty ? nil : "Other purchased items:\n\(entry.itemsText)",
            entry.warrantyEndDate.map { "Warranty ends: \(ISO8601DateFormatter().string(from: $0))" },
            entry.notes.isEmpty ? nil : "Notes: \(entry.notes)"
        ]
        .compactMap { $0 }
        .joined(separator: "\n")
    }
}

private struct ReceiptCameraPicker: UIViewControllerRepresentable {
    let onImage: (Data?) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onImage: onImage)
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        picker.cameraCaptureMode = .photo
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let onImage: (Data?) -> Void

        init(onImage: @escaping (Data?) -> Void) {
            self.onImage = onImage
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            let data = (info[.originalImage] as? UIImage)?.jpegData(compressionQuality: 0.92)
            onImage(data)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onImage(nil)
        }
    }
}
