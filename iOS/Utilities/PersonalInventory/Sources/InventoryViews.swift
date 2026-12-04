import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct InventoryListView: View {
    @EnvironmentObject private var store: InventoryStore
    @State private var searchText = ""
    @State private var isAddingItem = false

    private var visibleItems: [InventoryItem] {
        let terms = searchText
            .split(whereSeparator: \.isWhitespace)
            .map(String.init)
        guard !terms.isEmpty else { return store.items }
        return store.items.filter { item in
            terms.allSatisfy { item.searchableText.localizedCaseInsensitiveContains($0) }
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if store.items.isEmpty {
                    ContentUnavailableView {
                        Label("Your inventory is empty", systemImage: "shippingbox")
                    } description: {
                        Text("Add equipment, instruments, tools, or other belongings. Details stay on this device.")
                    } actions: {
                        Button("Add First Item") { isAddingItem = true }
                            .buttonStyle(.borderedProminent)
                    }
                } else if visibleItems.isEmpty {
                    ContentUnavailableView(
                        "No matching items",
                        systemImage: "magnifyingglass",
                        description: Text("Try another name, category, serial number, or location.")
                    )
                } else {
                    List {
                        Section {
                            Text("\(visibleItems.count) of \(store.items.count) items")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        ForEach(visibleItems) { item in
                            NavigationLink {
                                InventoryDetailView(itemID: item.id)
                            } label: {
                                InventoryItemRow(item: item)
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                    .searchable(text: $searchText, prompt: "Name, serial, category, location")
                }
            }
            .navigationTitle("Personal Inventory")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if !store.items.isEmpty {
                        ShareLink(item: store.csvExport()) {
                            Label("Export inventory CSV", systemImage: "square.and.arrow.up")
                        }
                        .accessibilityLabel("Share inventory CSV")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isAddingItem = true
                    } label: {
                        Label("Add item", systemImage: "plus")
                    }
                    .accessibilityLabel("Add inventory item")
                }
            }
            .sheet(isPresented: $isAddingItem) {
                NavigationStack {
                    InventoryItemEditorView(initialDraft: InventoryDraft())
                }
                .presentationDetents([.large])
            }
            .alert("Personal Inventory", isPresented: Binding(
                get: { store.errorMessage != nil },
                set: { if !$0 { store.errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { store.errorMessage = nil }
            } message: {
                Text(store.errorMessage ?? "")
            }
        }
    }
}

private struct InventoryItemRow: View {
    let item: InventoryItem

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: item.imageFilename == nil ? "shippingbox" : "shippingbox.fill")
                .font(.title3)
                .foregroundStyle(.tint)
                .frame(width: 34)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(item.name)
                    .font(.headline)
                let subtitle = [item.category, item.brand, item.model]
                    .filter { !$0.isEmpty }
                    .joined(separator: " · ")
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                if !item.serialNumber.isEmpty || !item.location.isEmpty {
                    Text([
                        item.serialNumber.isEmpty ? nil : "S/N \(item.serialNumber)",
                        item.location.isEmpty ? nil : item.location
                    ].compactMap { $0 }.joined(separator: " · "))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

private struct InventoryItemEditorView: View {
    @EnvironmentObject private var store: InventoryStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft: InventoryDraft
    @State private var imageData: Data?
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var isCameraPresented = false
    @State private var isPreparingImage = false
    @State private var isSuggesting = false
    @State private var suggestedFields: InventoryFieldSuggestion?
    @State private var errorMessage: String?
    @State private var activeImportID = UUID()
    @State private var suggestionRequestID = UUID()

    private let itemID: UUID?

    init(initialDraft: InventoryDraft, itemID: UUID? = nil) {
        self.itemID = itemID
        _draft = State(initialValue: initialDraft)
        _imageData = State(initialValue: nil)
    }

    private var savedItem: InventoryItem? {
        itemID.flatMap(store.item(id:))
    }

    private var previewData: Data? {
        imageData ?? savedItem.flatMap(store.imageData(for:))
    }

    private var hasSuggestionInput: Bool {
        previewData != nil || !draft.recognizedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var itemDetailsSection: some View {
        Section("Item details") {
            TextField("Item name", text: $draft.name)
                .textInputAutocapitalization(.words)
            TextField("Category", text: $draft.category)
                .textInputAutocapitalization(.words)
            TextField("Brand", text: $draft.brand)
                .textInputAutocapitalization(.words)
            TextField("Model", text: $draft.model)
                .textInputAutocapitalization(.characters)
            TextField("Serial number", text: $draft.serialNumber)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
            TextField("Storage location", text: $draft.location)
                .textInputAutocapitalization(.words)
            TextField("Notes", text: $draft.notes, axis: .vertical)
                .lineLimit(2...5)
        }
    }

    private var photoSection: some View {
        Section("Photo and label") {
            if let data = previewData, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 260)
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .accessibilityLabel("Inventory item photo")
            } else {
                ContentUnavailableView(
                    "No item photo",
                    systemImage: "camera",
                    description: Text("Add a photo of the item or its label. You can also enter details manually.")
                )
                .listRowBackground(Color.clear)
            }

            PhotosPicker(selection: $selectedPhoto, matching: .images) {
                Label(imageData == nil ? "Choose Photo" : "Replace Photo", systemImage: "photo.on.rectangle")
            }
            .disabled(isPreparingImage || isSuggesting)

            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                Button {
                    isCameraPresented = true
                } label: {
                    Label(imageData == nil ? "Take Photo" : "Retake Photo", systemImage: "camera")
                }
                .disabled(isPreparingImage || isSuggesting)
            }

            if isPreparingImage {
                ProgressView("Reading image locally…")
            }
        }
    }

    @ViewBuilder
    private var suggestionsSection: some View {
        if hasSuggestionInput {
            Section {
                Button {
                    Task { await suggestFields() }
                } label: {
                    if isSuggesting {
                        Label("Reviewing item…", systemImage: "sparkles")
                    } else {
                        Label("Suggest details on device", systemImage: "sparkles")
                    }
                }
                .disabled(isSuggesting || isPreparingImage || !InventoryFieldSuggester.isAvailable)

                if let suggestedFields {
                    suggestionSummary(suggestedFields)
                    Button("Use suggestions for empty fields") {
                        draft.apply(suggestedFields)
                        self.suggestedFields = nil
                    }
                }

                if !InventoryFieldSuggester.isAvailable {
                    Text("Suggestions require iOS 27 and an available on-device model. Review and correct every field before saving.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                DisclosureGroup("Recognized label text") {
                    TextEditor(text: $draft.recognizedText)
                        .frame(minHeight: 130)
                }
            } header: {
                Text("Optional field suggestions")
            } footer: {
                Text("OCR and suggestions stay on this device. The model does not estimate value or verify authenticity.")
            }
        }
    }

    var body: some View {
        Form {
            itemDetailsSection
            photoSection
            suggestionsSection
        }
        .navigationTitle(itemID == nil ? "Add Item" : "Edit Item")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: selectedPhoto) { _, item in
            guard let item else { return }
            Task { await loadPhoto(item) }
        }
        .onChange(of: draft) { _, _ in
            suggestionRequestID = UUID()
            isSuggesting = false
        }
        .sheet(isPresented: $isCameraPresented) {
            InventoryCameraPicker { capturedData in
                isCameraPresented = false
                guard let capturedData else { return }
                Task { await prepareImage(capturedData) }
            }
            .ignoresSafeArea()
        }
        .alert("Item could not be saved", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    do {
                        try store.save(draft: draft, replacing: itemID, imageData: imageData)
                        dismiss()
                    } catch {
                        errorMessage = error.localizedDescription
                    }
                }
                .fontWeight(.semibold)
                .disabled(!draft.hasName || isPreparingImage || isSuggesting)
            }
        }
        .onDisappear {
            activeImportID = UUID()
            suggestionRequestID = UUID()
        }
    }

    @ViewBuilder
    private func suggestionSummary(_ suggestion: InventoryFieldSuggestion) -> some View {
        let lines = [
            suggestion.name.map { "Name: \($0)" },
            suggestion.category.map { "Category: \($0)" },
            suggestion.brand.map { "Brand: \($0)" },
            suggestion.model.map { "Model: \($0)" },
            suggestion.serialNumber.map { "Serial: \($0)" },
            suggestion.notes.map { "Notes: \($0)" }
        ].compactMap { $0 }.filter { !$0.hasSuffix(": ") }
        if lines.isEmpty {
            Text("No fields were suggested. Enter details manually.")
                .font(.caption)
                .foregroundStyle(.secondary)
        } else {
            Text(lines.joined(separator: "\n"))
                .font(.callout)
        }
    }

    private func loadPhoto(_ item: PhotosPickerItem) async {
        let importID = beginImport()
        defer { if activeImportID == importID { isPreparingImage = false } }
        do {
            guard let data = try await item.loadTransferable(type: Data.self) else {
                throw InventoryError.invalidImage
            }
            guard activeImportID == importID else { return }
            try await processAndStore(data, importID: importID)
        } catch {
            guard activeImportID == importID else { return }
            errorMessage = error.localizedDescription
        }
    }

    private func prepareImage(_ data: Data) async {
        let importID = beginImport()
        defer { if activeImportID == importID { isPreparingImage = false } }
        do {
            try await processAndStore(data, importID: importID)
        } catch {
            guard activeImportID == importID else { return }
            errorMessage = error.localizedDescription
        }
    }

    private func beginImport() -> UUID {
        let importID = UUID()
        activeImportID = importID
        suggestionRequestID = UUID()
        suggestedFields = nil
        isPreparingImage = true
        return importID
    }

    private func processAndStore(_ data: Data, importID: UUID) async throws {
        let prepared = try await InventoryImageProcessor.prepareAndRecognize(data)
        guard activeImportID == importID else { return }
        imageData = prepared.jpegData
        draft.recognizedText = prepared.recognizedText
    }

    private func suggestFields() async {
        let requestID = UUID()
        suggestionRequestID = requestID
        isSuggesting = true
        do {
            let suggestion = try await InventoryFieldSuggester.suggest(
                from: draft.recognizedText,
                imageData: previewData
            )
            guard suggestionRequestID == requestID else { return }
            suggestedFields = suggestion
            isSuggesting = false
        } catch {
            guard suggestionRequestID == requestID else { return }
            isSuggesting = false
            errorMessage = error.localizedDescription
        }
    }
}

private struct InventoryDetailView: View {
    @EnvironmentObject private var store: InventoryStore
    @Environment(\.dismiss) private var dismiss
    @State private var isEditing = false
    @State private var confirmsDeletion = false

    let itemID: UUID

    var body: some View {
        Group {
            if let item = store.item(id: itemID) {
                List {
                    if let data = store.imageData(for: item), let image = UIImage(data: data) {
                        Section("Photo") {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFit()
                                .frame(maxHeight: 320)
                                .frame(maxWidth: .infinity)
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                                .accessibilityLabel("Photo of \(item.name)")
                            if let imageURL = store.imageURL(for: item) {
                                ShareLink(item: imageURL) {
                                    Label("Share item photo", systemImage: "square.and.arrow.up")
                                }
                            }
                        }
                    }

                    Section("Details") {
                        detailRow("Category", item.category)
                        detailRow("Brand", item.brand)
                        detailRow("Model", item.model)
                        detailRow("Serial number", item.serialNumber)
                        detailRow("Location", item.location)
                        detailRow("Notes", item.notes)
                    }

                    if !item.recognizedText.isEmpty {
                        Section("Recognized label text") {
                            Text(item.recognizedText)
                                .textSelection(.enabled)
                        }
                    }

                    Section {
                        ShareLink(item: store.shareText(for: item)) {
                            Label("Share item details", systemImage: "square.and.arrow.up")
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .navigationTitle(item.name)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            Button("Edit details", systemImage: "pencil") { isEditing = true }
                            Button("Delete item", systemImage: "trash", role: .destructive) {
                                confirmsDeletion = true
                            }
                        } label: {
                            Label("Item actions", systemImage: "ellipsis.circle")
                        }
                    }
                }
                .sheet(isPresented: $isEditing) {
                    NavigationStack {
                        InventoryItemEditorView(initialDraft: InventoryDraft(item: item), itemID: item.id)
                    }
                    .presentationDetents([.large])
                }
                .confirmationDialog(
                    "Delete this item and its private photo copy?",
                    isPresented: $confirmsDeletion,
                    titleVisibility: .visible
                ) {
                    Button("Delete Item", role: .destructive) {
                        do {
                            try store.remove(item)
                            dismiss()
                        } catch {
                            store.errorMessage = error.localizedDescription
                        }
                    }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("The inventory record and Personal Inventory's private image copy will be removed. Photos originals are unchanged.")
                }
            } else {
                ContentUnavailableView("Item unavailable", systemImage: "shippingbox")
            }
        }
    }

    @ViewBuilder
    private func detailRow(_ title: String, _ value: String) -> some View {
        if !value.isEmpty {
            LabeledContent(title, value: value)
        }
    }
}

private struct InventoryCameraPicker: UIViewControllerRepresentable {
    let onCapture: (Data?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.mediaTypes = [UTType.image.identifier]
        picker.cameraCaptureMode = .photo
        picker.allowsEditing = false
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ picker: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onCapture: onCapture)
    }

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let onCapture: (Data?) -> Void

        init(onCapture: @escaping (Data?) -> Void) {
            self.onCapture = onCapture
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            let image = info[.originalImage] as? UIImage
            onCapture(image?.jpegData(compressionQuality: 0.92))
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onCapture(nil)
        }
    }
}
