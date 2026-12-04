import PhotosUI
import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct ReceiptLibraryView: View {
    @EnvironmentObject private var store: ReceiptVaultStore
    @State private var query = ""
    @State private var isCapturing = false
    @State private var showingExport = false
    @State private var exportDocument: ReceiptCSVDocument?

    private var visibleEntries: [ReceiptEntry] {
        let terms = query.split(whereSeparator: \.isWhitespace).map(String.init)
        return store.entries.filter { entry in
            terms.allSatisfy { entry.searchableText.localizedStandardContains($0) }
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if store.entries.isEmpty {
                    ContentUnavailableView {
                        Label("Your receipt vault is empty", systemImage: "receipt")
                    } description: {
                        Text("Add a receipt photo to keep its details and warranty date together on this device.")
                    } actions: {
                        Button {
                            isCapturing = true
                        } label: {
                            Label("Add a receipt", systemImage: "plus")
                        }
                        .buttonStyle(.borderedProminent)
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
                    .searchable(text: $query, prompt: "Merchant, item, warranty, or notes")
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
            .navigationTitle("Receipt Vault")
            .navigationDestination(for: UUID.self) { id in
                ReceiptDetailView(entryID: id)
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if !store.entries.isEmpty {
                        Button {
                            exportDocument = ReceiptCSVDocument(text: store.csvExport())
                            showingExport = true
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
                }
            }
            .sheet(isPresented: $isCapturing) {
                ReceiptCaptureView {
                    isCapturing = false
                }
                .environmentObject(store)
            }
            .alert(
                "Receipt Vault",
                isPresented: Binding(
                    get: { store.errorMessage != nil },
                    set: { if !$0 { store.errorMessage = nil } }
                )
            ) {
                Button("OK", role: .cancel) { store.errorMessage = nil }
            } message: {
                Text(store.errorMessage ?? "")
            }
            .fileExporter(
                isPresented: $showingExport,
                document: exportDocument,
                contentType: .commaSeparatedText,
                defaultFilename: "ReceiptVault-export"
            ) { result in
                if case let .failure(error) = result {
                    store.errorMessage = "CSV export failed: \(error.localizedDescription)"
                }
                exportDocument = nil
            }
        }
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

private struct ReceiptRow: View {
    let entry: ReceiptEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline) {
                Text(entry.merchant.isEmpty ? "Receipt" : entry.merchant)
                    .font(.headline)
                    .lineLimit(1)
                Spacer()
                if !entry.totalText.isEmpty {
                    Text([entry.currencyCode, entry.totalText].filter { !$0.isEmpty }.joined(separator: " "))
                        .font(.subheadline.monospacedDigit())
                }
            }
            HStack {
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
    @State private var recognizedText = ""
    @State private var isReadingImage = false
    @State private var isCameraPresented = false
    @State private var isReviewPresented = false
    @State private var errorMessage: String?
    @State private var activeImportID = UUID()

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                if isReadingImage {
                    ProgressView("Preparing receipt image and reading text locally…")
                        .padding(.top, 40)
                } else if let receiptImageData, let image = UIImage(data: receiptImageData) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 300)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .padding(.horizontal)
                    if isReadingImage {
                        ProgressView("Reading receipt text on this device…")
                    } else {
                        Text(recognizedText.isEmpty
                             ? "No text was recognized. You can still enter the details manually."
                             : "Text recognized. Review it before saving.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Button("Review details") {
                        isReviewPresented = true
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isReadingImage)
                } else {
                    ContentUnavailableView(
                        "Choose a receipt image",
                        systemImage: "doc.text.viewfinder",
                        description: Text("Receipt Vault keeps a private copy and reads printed text locally.")
                    )
                    PhotosPicker(selection: $selectedPhoto, matching: .images) {
                        Label("Choose from Photos", systemImage: "photo")
                    }
                    .buttonStyle(.borderedProminent)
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
                Task { await loadPhoto(item, importID: importID) }
            }
            .sheet(isPresented: $isCameraPresented) {
                ReceiptCameraPicker { imageData in
                    isCameraPresented = false
                    guard let imageData else { return }
                    let importID = UUID()
                    activeImportID = importID
                    Task { await prepare(imageData, importID: importID) }
                }
                .ignoresSafeArea()
            }
            .sheet(isPresented: $isReviewPresented) {
                NavigationStack {
                    ReceiptEditorView(
                        initialDraft: ReceiptDraft(recognizedText: recognizedText),
                        imageData: receiptImageData,
                        onSaved: {
                            isReviewPresented = false
                            onSaved()
                        }
                    )
                    .environmentObject(store)
                }
                .presentationDetents([.large])
            }
            .alert("Image could not be read", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
            .onDisappear {
                activeImportID = UUID()
            }
        }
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
            await prepare(data, importID: importID)
        } catch {
            guard activeImportID == importID else { return }
            errorMessage = error.localizedDescription
        }
    }

    private func prepare(_ data: Data, importID: UUID) async {
        isReadingImage = true
        defer {
            if activeImportID == importID { isReadingImage = false }
        }
        do {
            let prepared = try await ReceiptImageProcessor.prepareAndRecognize(data)
            guard activeImportID == importID else { return }
            receiptImageData = prepared.jpegData
            recognizedText = prepared.recognizedText
        } catch {
            guard activeImportID == importID else { return }
            errorMessage = error.localizedDescription
        }
    }
}

private struct ReceiptEditorView: View {
    @EnvironmentObject private var store: ReceiptVaultStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft: ReceiptDraft
    @State private var warrantyEnabled: Bool
    @State private var isSuggesting = false
    @State private var errorMessage: String?
    @State private var suggestionRequestID = UUID()

    private let entryID: UUID?
    private let imageData: Data?
    private let onSaved: (() -> Void)?

    init(
        entry: ReceiptEntry? = nil,
        initialDraft: ReceiptDraft? = nil,
        imageData: Data? = nil,
        onSaved: (() -> Void)? = nil
    ) {
        let draft = entry.map { ReceiptDraft(entry: $0) } ?? initialDraft ?? ReceiptDraft()
        entryID = entry?.id
        self.imageData = imageData
        self.onSaved = onSaved
        _draft = State(initialValue: draft)
        _warrantyEnabled = State(initialValue: draft.warrantyEndDate != nil)
    }

    var body: some View {
        Form {
            if let previewData = imageData ?? entryID.flatMap({ id in
                store.entry(id: id).flatMap(store.imageData(for:))
            }), let image = UIImage(data: previewData) {
                Section("Receipt image") {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 220)
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel("Selected receipt image")
                }
            }

            Section("Purchase details") {
                TextField("Merchant", text: $draft.merchant)
                    .textInputAutocapitalization(.words)
                TextField("Purchase date", text: $draft.purchaseDateText)
                    .textInputAutocapitalization(.never)
                HStack {
                    TextField("Total", text: $draft.totalText)
                        .keyboardType(.decimalPad)
                    TextField("Currency", text: $draft.currencyCode)
                        .textInputAutocapitalization(.characters)
                        .frame(maxWidth: 90)
                }
                TextField("Items", text: $draft.itemsText, axis: .vertical)
                    .lineLimit(2...5)
            }

            Section("Warranty") {
                Toggle("Track a warranty end date", isOn: $warrantyEnabled)
                    .onChange(of: warrantyEnabled) { _, enabled in
                        if enabled, draft.warrantyEndDate == nil {
                            draft.warrantyEndDate = Calendar.current.date(byAdding: .year, value: 1, to: .now)
                        } else if !enabled {
                            draft.warrantyEndDate = nil
                        }
                    }
                if warrantyEnabled {
                    DatePicker(
                        "Coverage ends",
                        selection: warrantyDateBinding,
                        displayedComponents: .date
                    )
                }
            }

            Section("Notes") {
                TextField("Serial number, return window, or other notes", text: $draft.notes, axis: .vertical)
                    .lineLimit(2...6)
            }

            if !draft.recognizedText.isEmpty {
                Section {
                    Button {
                        Task { await suggestFields() }
                    } label: {
                        if isSuggesting {
                            Label("Reading fields…", systemImage: "sparkles")
                        } else {
                            Label("Suggest fields on device", systemImage: "sparkles")
                        }
                    }
                    .disabled(isSuggesting || !ReceiptFieldSuggester.isAvailable)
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
                    Text("OCR and optional field suggestions run on this device. Confirm every suggested value before saving.")
                }
            }
        }
        .navigationTitle(entryID == nil ? "Review receipt" : "Edit receipt")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: draft) { _, _ in
            suggestionRequestID = UUID()
            isSuggesting = false
        }
        .onDisappear {
            suggestionRequestID = UUID()
            isSuggesting = false
        }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    do {
                        try store.save(draft: draft, replacing: entryID, imageData: imageData)
                        onSaved?()
                        dismiss()
                    } catch {
                        errorMessage = error.localizedDescription
                    }
                }
                .fontWeight(.semibold)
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
    }

    private var warrantyDateBinding: Binding<Date> {
        Binding(
            get: { draft.warrantyEndDate ?? Calendar.current.date(byAdding: .year, value: 1, to: .now) ?? .now },
            set: { draft.warrantyEndDate = $0 }
        )
    }

    private func suggestFields() async {
        let requestID = UUID()
        suggestionRequestID = requestID
        isSuggesting = true
        do {
            let suggestion = try await ReceiptFieldSuggester.suggest(from: draft.recognizedText)
            guard suggestionRequestID == requestID else { return }
            isSuggesting = false
            draft.apply(suggestion)
        } catch {
            guard suggestionRequestID == requestID else { return }
            isSuggesting = false
            errorMessage = error.localizedDescription
        }
    }
}

private struct ReceiptDetailView: View {
    @EnvironmentObject private var store: ReceiptVaultStore
    @State private var isEditing = false
    @State private var confirmDelete = false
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
                            Text(entry.merchant.isEmpty ? "Receipt" : entry.merchant)
                                .font(.largeTitle.bold())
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
                            detailSection("Items", text: entry.itemsText)
                        }
                        if !entry.notes.isEmpty {
                            detailSection("Notes", text: entry.notes)
                        }
                        if !entry.recognizedText.isEmpty {
                            detailSection("Recognized text", text: entry.recognizedText)
                        }
                        ShareLink(item: ReceiptTextExport.text(for: entry)) {
                            Label("Share receipt details", systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding()
                }
                .navigationTitle("Receipt")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            Button("Edit details", systemImage: "pencil") { isEditing = true }
                            Button("Delete receipt", systemImage: "trash", role: .destructive) {
                                confirmDelete = true
                            }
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
                    Text("This removes the saved details and Receipt Vault's private image copy.")
                }
            } else {
                ContentUnavailableView("Receipt not found", systemImage: "receipt")
            }
        }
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
            entry.merchant.isEmpty ? nil : "Merchant: \(entry.merchant)",
            entry.purchaseDateText.isEmpty ? nil : "Purchase date: \(entry.purchaseDateText)",
            entry.totalText.isEmpty ? nil : "Total: \([entry.currencyCode, entry.totalText].filter { !$0.isEmpty }.joined(separator: " "))",
            entry.itemsText.isEmpty ? nil : "Items:\n\(entry.itemsText)",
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
