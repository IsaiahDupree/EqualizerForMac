import PhotosUI
import SwiftUI
import UniformTypeIdentifiers
import CoreTransferable

struct InventoryListView: View {
    @EnvironmentObject private var store: InventoryStore
    @State private var searchText = ""
    @State private var isAddingItem = false
    @State private var isMatchingLabel = false
    @State private var isReviewingExport = false
    @State private var selectedCategory = "All"
    @State private var selectedLocation = "All"

    private var categories: [String] {
        Array(Set(store.items.map { $0.category.isEmpty ? "Uncategorized" : $0.category }))
            .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    private var locations: [String] {
        Array(Set(store.items.map { $0.location.isEmpty ? "Unassigned" : $0.location }))
            .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    private var visibleItems: [InventoryItem] {
        let terms = searchText
            .split(whereSeparator: \.isWhitespace)
            .map { String($0).folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current) }
        return store.items.filter { item in
            let searchableText = item.searchableText.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            let matchesSearch = terms.allSatisfy { searchableText.contains($0) }
            let itemCategory = item.category.isEmpty ? "Uncategorized" : item.category
            let itemLocation = item.location.isEmpty ? "Unassigned" : item.location
            let matchesCategory = selectedCategory == "All" || itemCategory == selectedCategory
            let matchesLocation = selectedLocation == "All" || itemLocation == selectedLocation
            return matchesSearch && matchesCategory && matchesLocation
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if let libraryMessage = store.libraryMessage {
                    ContentUnavailableView(
                        "Inventory unavailable",
                        systemImage: "externaldrive.badge.exclamationmark",
                        description: Text(libraryMessage)
                    )
                } else if store.items.isEmpty {
                    ContentUnavailableView {
                        Label("Your inventory is empty", systemImage: "shippingbox")
                    } description: {
                        Text("Add equipment, instruments, tools, or other belongings. Details stay on this device.")
                    } actions: {
                        Button("Add First Item") { isAddingItem = true }
                            .buttonStyle(.borderedProminent)
                            .disabled(!store.isLibraryAvailable)
                    }
                } else if visibleItems.isEmpty {
                    ContentUnavailableView {
                        Label("No matching items", systemImage: "magnifyingglass")
                    } description: {
                        Text("Try another name, category, serial number, or location.")
                    } actions: {
                        Button("Clear search and browse filters") {
                            searchText = ""
                            selectedCategory = "All"
                            selectedLocation = "All"
                        }
                        .buttonStyle(.bordered)
                    }
                } else {
                    List {
                        Section("Browse") {
                            HStack {
                                Menu {
                                    Button("All categories") { selectedCategory = "All" }
                                    ForEach(categories, id: \.self) { category in
                                        Button(category) { selectedCategory = category }
                                    }
                                } label: {
                                    Label(selectedCategory == "All" ? "Category" : selectedCategory, systemImage: "square.grid.2x2")
                                }

                                Spacer(minLength: 8)

                                Menu {
                                    Button("All locations") { selectedLocation = "All" }
                                    ForEach(locations, id: \.self) { location in
                                        Button(location) { selectedLocation = location }
                                    }
                                } label: {
                                    Label(selectedLocation == "All" ? "Location" : selectedLocation, systemImage: "mappin.and.ellipse")
                                }
                            }
                            .font(.subheadline)
                        }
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
            .navigationTitle("Item Cabinet")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Link(destination: URL(string: "https://github.com/IsaiahDupree/EqualizerForMac/blob/115137c/iOS/MarketMap/projects/item-cabinet/STORE-PRIVACY.md")!) {
                        Label("Privacy Policy", systemImage: "hand.raised")
                    }
                }
                ToolbarItem(placement: .topBarLeading) {
                    if !store.items.isEmpty {
                        Button {
                            isReviewingExport = true
                        } label: {
                            Label("Export inventory CSV", systemImage: "square.and.arrow.up")
                        }
                        .accessibilityHint("Review the included fields and item data before sharing or saving the CSV")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("Add item", systemImage: "plus") { isAddingItem = true }
                            .disabled(!store.isLibraryAvailable)
                        Button("Match a label", systemImage: "barcode.viewfinder") { isMatchingLabel = true }
                            .disabled(store.items.isEmpty)
                    } label: {
                        Label("Inventory actions", systemImage: "ellipsis.circle")
                    }
                }
            }
            .sheet(isPresented: $isAddingItem) {
                NavigationStack {
                    InventoryItemEditorView(initialDraft: InventoryDraft())
                }
                .presentationDetents([.large])
            }
            .sheet(isPresented: $isMatchingLabel) {
                NavigationStack {
                    InventoryLabelMatchView()
                }
                .presentationDetents([.large])
            }
            .sheet(isPresented: $isReviewingExport) {
                InventoryExportReviewView()
            }
            .alert("Item Cabinet", isPresented: Binding(
                get: { store.errorMessage != nil },
                set: { if !$0 { store.errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { store.errorMessage = nil }
            } message: {
                Text(store.errorMessage ?? "")
            }
            .protectsPrivateInventoryContent()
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
    @State private var imageData: [PendingInventoryPhoto] = []
    @State private var selectedPhotos: [PhotosPickerItem] = []
    @State private var removedExistingPhotoFilenames = Set<String>()
    @State private var pendingSavedPhotoFilename: String?
    @State private var isConfirmingSavedPhotoRemoval = false
    @State private var isCameraPresented = false
    @State private var isPreparingImage = false
    @State private var isSuggesting = false
    @State private var suggestionTask: Task<Void, Never>?
    @State private var suggestedFields: InventoryFieldSuggestion?
    @State private var errorMessage: String?
    @State private var activeImportID = UUID()
    @State private var suggestionRequestID = UUID()

    private let itemID: UUID?

    init(initialDraft: InventoryDraft, itemID: UUID? = nil) {
        self.itemID = itemID
        _draft = State(initialValue: initialDraft)
        _imageData = State(initialValue: [])
    }

    private var savedItem: InventoryItem? {
        itemID.flatMap(store.item(id:))
    }

    private var previewData: Data? {
        imageData.last?.data ?? existingPhotoFilenames.first.flatMap(store.imageData(for:))
    }

    private var existingPhotoFilenames: [String] {
        (savedItem?.imageFilenames ?? []).filter { !removedExistingPhotoFilenames.contains($0) }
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
        Section("Photos and labels") {
            if existingPhotoFilenames.isEmpty && imageData.isEmpty {
                ContentUnavailableView(
                    "No item photos",
                    systemImage: "camera",
                    description: Text("Add one or more photos of the item and its labels. You can also enter details manually.")
                )
                .listRowBackground(Color.clear)
            } else {
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .top, spacing: 12) {
                        ForEach(existingPhotoFilenames, id: \.self) { filename in
                            if let data = store.imageData(for: filename) {
                                photoCard(data: data, title: "Saved photo") {
                                    pendingSavedPhotoFilename = filename
                                    isConfirmingSavedPhotoRemoval = true
                                }
                            }
                        }
                        ForEach(imageData) { photo in
                            photoCard(data: photo.data, title: "New photo") {
                                imageData.removeAll { $0.id == photo.id }
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
                .scrollIndicators(.hidden)
            }

            PhotosPicker(
                selection: $selectedPhotos,
                maxSelectionCount: 20,
                matching: .images
            ) {
                Label("Add Photos", systemImage: "photo.stack")
            }
            .disabled(isPreparingImage || isSuggesting)

            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                Button {
                    isCameraPresented = true
                } label: {
                    Label("Take Photo", systemImage: "camera")
                }
                .disabled(isPreparingImage || isSuggesting)
            }

            if isPreparingImage {
                HStack {
                    ProgressView("Reading label text and barcodes locally…")
                    Spacer(minLength: 8)
                    Button("Cancel") {
                        activeImportID = UUID()
                        isPreparingImage = false
                        selectedPhotos = []
                    }
                }
            }
        }
    }

    private func photoCard(data: Data, title: String, remove: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 132, height: 132)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .accessibilityLabel(title)
            }
            HStack {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 4)
                Button(role: .destructive, action: remove) {
                    Image(systemName: "xmark.circle.fill")
                        .accessibilityLabel("Remove \(title.lowercased())")
                }
                .buttonStyle(.plain)
            }
            .frame(width: 132)
        }
    }

    @ViewBuilder
    private var suggestionsSection: some View {
        if hasSuggestionInput {
            Section {
                if isSuggesting {
                    HStack {
                        ProgressView("Preparing on-device suggestions…")
                        Spacer(minLength: 8)
                        Button("Cancel") { cancelSuggestions() }
                    }
                } else {
                    Button {
                        suggestionTask = Task { await suggestFields() }
                    } label: {
                        Label("Suggest details on device", systemImage: "sparkles")
                    }
                    .disabled(isPreparingImage || !InventoryFieldSuggester.isAvailable)
                }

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
                Text("Suggestions use this item's selected photo, when available, and recognized text. They stay on this device; review every field. The model does not estimate value or verify authenticity.")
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
        .onChange(of: selectedPhotos) { _, selected in
            guard !selected.isEmpty else { return }
            Task {
                await loadPhotos(selected)
                selectedPhotos = []
            }
        }
        .onChange(of: draft) { _, _ in
            suggestionRequestID = UUID()
            suggestionTask?.cancel()
            suggestionTask = nil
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
        .confirmationDialog(
            "Remove this saved photo from Item Cabinet?",
            isPresented: $isConfirmingSavedPhotoRemoval,
            titleVisibility: .visible,
            presenting: pendingSavedPhotoFilename
        ) { filename in
            Button("Remove saved copy", role: .destructive) {
                removedExistingPhotoFilenames.insert(filename)
                pendingSavedPhotoFilename = nil
            }
            Button("Cancel", role: .cancel) {
                pendingSavedPhotoFilename = nil
            }
        } message: { _ in
            Text("The copy is removed only if you save these changes. The original in Photos is unchanged.")
        }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    do {
                        try store.save(
                            draft: draft,
                            replacing: itemID,
                            addingImages: imageData.map(\.data),
                            removingImageFilenames: removedExistingPhotoFilenames
                        )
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
            suggestionTask?.cancel()
            suggestionTask = nil
        }
        .protectsPrivateInventoryContent()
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

    private func loadPhotos(_ selections: [PhotosPickerItem]) async {
        let importID = beginImport()
        defer { if activeImportID == importID { isPreparingImage = false } }
        var failures: [String] = []
        for selection in selections {
            guard activeImportID == importID else { break }
            do {
                guard let data = try await selection.loadTransferable(type: Data.self) else {
                    throw InventoryError.invalidImage
                }
                guard activeImportID == importID else { break }
                try await processAndStore(data, importID: importID)
            } catch {
                failures.append(error.localizedDescription)
            }
        }
        if activeImportID == importID, !failures.isEmpty {
            errorMessage = "\(imageData.count) photos added. Some selections could not be read: " + failures.prefix(3).joined(separator: " · ")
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
        imageData.append(PendingInventoryPhoto(data: prepared.jpegData))
        let newText = prepared.recognizedText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !newText.isEmpty {
            let oldText = draft.recognizedText.trimmingCharacters(in: .whitespacesAndNewlines)
            draft.recognizedText = oldText.isEmpty ? newText : "\(oldText)\n\(newText)"
        }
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
            suggestionTask = nil
        } catch {
            guard suggestionRequestID == requestID else { return }
            isSuggesting = false
            suggestionTask = nil
            errorMessage = error.localizedDescription
        }
    }

    private func cancelSuggestions() {
        suggestionRequestID = UUID()
        suggestionTask?.cancel()
        suggestionTask = nil
        isSuggesting = false
    }
}

private struct InventoryLabelMatchView: View {
    @EnvironmentObject private var store: InventoryStore
    @Environment(\.dismiss) private var dismiss
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var isCameraPresented = false
    @State private var isRecognizing = false
    @State private var recognizedText = ""
    @State private var errorMessage: String?
    @State private var activeRequestID = UUID()

    private var matches: [InventoryItemMatch] {
        store.matches(forLabelText: recognizedText)
    }

    var body: some View {
        Form {
            Section("Scan an item label") {
                Text("Choose or capture a label. Item Cabinet reads visible text and supported barcode payloads on this device, then compares them with your saved item details.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                PhotosPicker(selection: $selectedPhoto, matching: .images) {
                    Label("Choose Label Photo", systemImage: "photo.on.rectangle")
                }

                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                    Button {
                        isCameraPresented = true
                    } label: {
                        Label("Capture Label", systemImage: "camera")
                    }
                }

                if isRecognizing {
                    ProgressView("Reading label locally…")
                }
            }

            if !recognizedText.isEmpty {
                Section("Review recognized text") {
                    TextEditor(text: $recognizedText)
                        .frame(minHeight: 120)
                        .accessibilityLabel("Recognized label text used to find possible items")
                }

                Section {
                    if matches.isEmpty {
                        ContentUnavailableView(
                            "No possible matches",
                            systemImage: "shippingbox",
                            description: Text("Review the OCR or add this item to your inventory.")
                        )
                        .listRowBackground(Color.clear)
                    } else {
                        ForEach(matches) { match in
                            NavigationLink {
                                InventoryDetailView(itemID: match.item.id)
                            } label: {
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(match.item.name)
                                        .font(.headline)
                                    let context = [match.item.category, match.item.brand, match.item.model]
                                        .filter { !$0.isEmpty }
                                        .joined(separator: " · ")
                                    if !context.isEmpty {
                                        Text(context)
                                            .font(.subheadline)
                                            .foregroundStyle(.secondary)
                                    }
                                    Text("Matched: \(match.matchedFields.joined(separator: ", "))")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    Text(match.matchedTerms.joined(separator: " · "))
                                        .font(.caption2)
                                        .foregroundStyle(.tertiary)
                                }
                            }
                        }
                    }
                } header: {
                    Text("Possible matches · \(matches.count)")
                } footer: {
                    Text("Matches are ranked from overlapping text. Review the item details before deciding they refer to the same object.")
                }
            }
        }
        .navigationTitle("Match a Label")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Done") { dismiss() }
            }
        }
        .onChange(of: selectedPhoto) { _, photo in
            guard let photo else { return }
            Task {
                await loadPhoto(photo)
                selectedPhoto = nil
            }
        }
        .sheet(isPresented: $isCameraPresented) {
            InventoryCameraPicker { data in
                isCameraPresented = false
                guard let data else { return }
                Task { await recognize(data) }
            }
            .ignoresSafeArea()
        }
        .alert("Label could not be read", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
        .onDisappear { activeRequestID = UUID() }
        .protectsPrivateInventoryContent()
    }

    private func loadPhoto(_ item: PhotosPickerItem) async {
        let requestID = UUID()
        activeRequestID = requestID
        isRecognizing = true
        do {
            guard let data = try await item.loadTransferable(type: Data.self) else {
                throw InventoryError.invalidImage
            }
            guard activeRequestID == requestID else { return }
            await recognize(data, requestID: requestID)
        } catch {
            guard activeRequestID == requestID else { return }
            isRecognizing = false
            errorMessage = error.localizedDescription
        }
    }

    private func recognize(_ data: Data, requestID: UUID = UUID()) async {
        activeRequestID = requestID
        isRecognizing = true
        do {
            let prepared = try await InventoryImageProcessor.prepareAndRecognize(data)
            guard activeRequestID == requestID else { return }
            recognizedText = prepared.recognizedText
            isRecognizing = false
            if recognizedText.isEmpty {
                errorMessage = "No readable text or supported barcode was found. Try a clearer label photo or enter the details manually."
            }
        } catch {
            guard activeRequestID == requestID else { return }
            isRecognizing = false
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
                    if !item.imageFilenames.isEmpty {
                        Section("Photos · \(item.imageFilenames.count)") {
                            ScrollView(.horizontal) {
                                LazyHStack(alignment: .top, spacing: 14) {
                                    ForEach(item.imageFilenames, id: \.self) { filename in
                                        if let data = store.imageData(for: filename),
                                           let image = UIImage(data: data) {
                                            VStack(alignment: .leading, spacing: 8) {
                                                Image(uiImage: image)
                                                    .resizable()
                                                    .scaledToFit()
                                                    .frame(width: 260, height: 280)
                                                    .clipShape(RoundedRectangle(cornerRadius: 14))
                                                    .accessibilityLabel("Photo of \(item.name)")
                                                if let imageURL = store.imageURL(for: filename) {
                                                    ShareLink(
                                                        item: SharedInventoryImage(url: imageURL),
                                                        preview: SharePreview(item.name)
                                                    ) {
                                                        Label("Share photo", systemImage: "square.and.arrow.up")
                                                    }
                                                    .font(.footnote)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                            .scrollIndicators(.hidden)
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
                    "Delete this item and its private photo copies?",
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
                    Text("The inventory record and Item Cabinet's private image copies will be removed. Photos originals are unchanged.")
                }
            } else {
                ContentUnavailableView("Item unavailable", systemImage: "shippingbox")
            }
        }
        .protectsPrivateInventoryContent()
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

private struct SharedInventoryImage: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .jpeg) { image in
            SentTransferredFile(image.url)
        }
    }
}
