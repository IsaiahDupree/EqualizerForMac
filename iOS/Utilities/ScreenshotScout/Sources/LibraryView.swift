import PhotosUI
import SwiftUI
import UniformTypeIdentifiers
import Foundation

struct LibraryView: View {
    private enum MediaKind: String, CaseIterable {
        case images = "Images"
        case videos = "Videos"
    }

    @EnvironmentObject private var library: ScreenshotLibrary
    @State private var selectedItems: [PhotosPickerItem] = []
    @State private var selectedVideoItems: [PhotosPickerItem] = []
    @State private var searchText = ""
    @State private var isDebouncingSearch = false
    @State private var mediaKind: MediaKind = .images
    @State private var presentedSheet: LibraryPresentation?
    @State private var inventoryDocument: InventoryExportDocument?
    @State private var isExportingInventory = false
    @State private var isPreparingInventoryExport = false
    @State private var exportAfterPreview = false

    private let columns = [GridItem(.adaptive(minimum: 165), spacing: 14)]

    private var normalizedSearchQuery: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var searchTaskID: String {
        "\(normalizedSearchQuery)|\(library.searchRevision)"
    }

    private var isSearchPending: Bool {
        isDebouncingSearch || library.isSearching
    }

    private var filteredImages: [IndexedImage] {
        guard !normalizedSearchQuery.isEmpty else { return library.images }
        guard library.searchResults?.query == normalizedSearchQuery else { return [] }
        return library.searchResults?.images ?? []
    }

    private var filteredVideos: [IndexedVideo] {
        guard !normalizedSearchQuery.isEmpty else { return library.videos }
        guard library.searchResults?.query == normalizedSearchQuery else { return [] }
        return library.searchResults?.videos ?? []
    }

    private func matchingFrames(for video: IndexedVideo) -> [IndexedVideoFrame] {
        let terms = normalizedSearchQuery.split(whereSeparator: \.isWhitespace).map(String.init)
        guard !terms.isEmpty else { return [] }
        return video.frames.filter { frame in
            let searchable = ([frame.recognizedText, frame.sceneDescription ?? ""] + frame.labels)
                .joined(separator: " ")
            return terms.contains { searchable.localizedCaseInsensitiveContains($0) }
        }
    }

    private func accessibilityDescription(kind: String, labels: [String], recognizedText: String, extra: String? = nil) -> String {
        var details = [kind]
        let visibleLabels = labels.prefix(3).joined(separator: ", ")
        if !visibleLabels.isEmpty { details.append("Labels: \(visibleLabels)") }
        let text = recognizedText.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        if !text.isEmpty { details.append("Recognized text: \(textPrefix(text))") }
        if let extra, !extra.isEmpty { details.append(extra) }
        return details.joined(separator: ". ")
    }

    private func textPrefix(_ text: String) -> String {
        let prefix = String(text.prefix(120))
        return text.count > 120 ? "\(prefix)…" : prefix
    }

    private func sampleTimestamp(_ seconds: Double) -> String {
        guard seconds.isFinite else { return "unknown" }
        let total = Int(min(max(seconds.rounded(), 0), 4_000_000_000))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let remainingSeconds = total % 60
        return hours > 0
            ? String(format: "%d:%02d:%02d", hours, minutes, remainingSeconds)
            : String(format: "%d:%02d", minutes, remainingSeconds)
    }

    private func videoAccessibilityExtra(for video: IndexedVideo) -> String? {
        var details: [String] = []
        let descriptions = video.sceneDescriptions.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        if !descriptions.isEmpty { details.append("Frame descriptions: \(textPrefix(descriptions))") }
        let times = matchingFrames(for: video).map { sampleTimestamp($0.timeSeconds) }
        if !times.isEmpty { details.append("Search matches at sampled moments \(times.joined(separator: ", "))") }
        return details.isEmpty ? nil : details.joined(separator: ". ")
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    hero
                    Link("Privacy Policy", destination: URL(string: "https://github.com/IsaiahDupree/EqualizerForMac/blob/115137c/iOS/MarketMap/projects/screenshot-scout/STORE-PRIVACY.md")!)
                        .font(.footnote)
                    if let storageMessage = library.storageMessage {
                        storageWarningBanner(storageMessage)
                    }
                    searchField
                    Picker("Media type", selection: $mediaKind) {
                        ForEach(MediaKind.allCases, id: \.self) { kind in
                            Text(kind.rawValue).tag(kind)
                        }
                    }
                    .pickerStyle(.segmented)

                    if mediaKind == .images {
                        if library.images.isEmpty { emptyState } else { libraryGrid }
                    } else {
                        if library.videos.isEmpty { emptyVideoState } else { videoGrid }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 18)
                .padding(.bottom, 40)
            }
            .background(Color(red: 0.055, green: 0.065, blue: 0.09).ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $presentedSheet, onDismiss: {
                if exportAfterPreview {
                    exportAfterPreview = false
                    isExportingInventory = true
                }
            }) { presentation in
                switch presentation {
                case .image(let item):
                    ImageDetailView(item: item)
                        .environmentObject(library)
                        .presentationDragIndicator(.visible)
                case .video(let item):
                    VideoDetailView(item: item)
                        .environmentObject(library)
                        .presentationDragIndicator(.visible)
                case .reviewQueue:
                    ReviewQueueView()
                        .environmentObject(library)
                        .presentationDragIndicator(.visible)
                case .storageReview:
                    StorageReviewView()
                        .environmentObject(library)
                        .presentationDragIndicator(.visible)
                case .inventoryExport(let data, let includeRecognizedDetails, _):
                    InventoryExportPreview(data: data, includeRecognizedDetails: includeRecognizedDetails) {
                        inventoryDocument = InventoryExportDocument(data: data)
                        exportAfterPreview = true
                    }
                    .presentationDragIndicator(.visible)
                }
            }
            .fileExporter(
                isPresented: $isExportingInventory,
                document: inventoryDocument,
                contentType: .json,
                defaultFilename: "Screenshot-Scout-Inventory"
            ) { result in
                if case .failure(let error) = result {
                    library.errorMessage = error.localizedDescription
                }
                inventoryDocument = nil
            }
            .onChange(of: selectedItems) { _, newItems in
                guard !newItems.isEmpty else { return }
                Task {
                    await library.importItems(newItems)
                    selectedItems = []
                }
            }
            .onChange(of: selectedVideoItems) { _, newItems in
                guard !newItems.isEmpty else { return }
                Task {
                    await library.importVideoItems(newItems)
                    selectedVideoItems = []
                }
            }
            .task(id: searchTaskID) {
                let query = normalizedSearchQuery
                guard !query.isEmpty else {
                    isDebouncingSearch = false
                    await library.search(query: "")
                    return
                }
                isDebouncingSearch = true
                library.cancelSearch()
                do {
                    try await Task.sleep(for: .milliseconds(180))
                } catch { return }
                guard !Task.isCancelled else { return }
                isDebouncingSearch = false
                await library.search(query: query)
            }
            .onDisappear { library.cancelSearch() }
            .alert("Could not process selected media", isPresented: errorPresented) {
                Button("OK", role: .cancel) { library.errorMessage = nil }
            } message: {
                Text(library.errorMessage ?? "Please try selecting the image again.")
            }
        }
        .protectsScreenshotScoutContent()
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Text("SCREENSHOT SCOUT")
                        .font(.system(.caption, design: .rounded, weight: .bold))
                        .tracking(2.1)
                        .foregroundStyle(Color.cyan.opacity(0.9))
                    Text("Your media,\nfindable again.")
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                        .tracking(-0.8)
                        .foregroundStyle(.white)
                }
                Spacer(minLength: 0)
                Image(systemName: "viewfinder")
                    .font(.system(size: 32, weight: .medium))
                    .foregroundStyle(Color.cyan)
                    .frame(width: 72, height: 72)
                    .background(Color.cyan.opacity(0.12), in: RoundedRectangle(cornerRadius: 24))
            }

            HStack(spacing: 10) {
                stat(value: "\(library.images.count)", title: "IMAGES")
                Rectangle().fill(.white.opacity(0.13)).frame(width: 1, height: 30)
                stat(value: "\(library.videos.count)", title: "VIDEOS")
                Spacer()
                if mediaKind == .images {
                    PhotosPicker(selection: $selectedItems, maxSelectionCount: 40, matching: .images) {
                        Label("Add images", systemImage: "plus")
                            .font(.system(.footnote, design: .rounded, weight: .semibold))
                            .foregroundStyle(Color(red: 0.03, green: 0.10, blue: 0.13))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                            .background(Color.cyan, in: Capsule())
                    }
                    .disabled(!library.canModifyLibrary || library.isImporting || library.isImportingVideos)
                } else {
                    PhotosPicker(selection: $selectedVideoItems, maxSelectionCount: 8, matching: .videos) {
                        Label("Add videos", systemImage: "plus")
                            .font(.system(.footnote, design: .rounded, weight: .semibold))
                            .foregroundStyle(Color(red: 0.03, green: 0.10, blue: 0.13))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                            .background(Color.cyan, in: Capsule())
                    }
                    .disabled(!library.canModifyLibrary || library.isImporting || library.isImportingVideos)
                }
            }

            HStack {
                Menu {
                    Button("Metadata only") { prepareInventoryExport(includeRecognizedDetails: false) }
                    Button("Include recognized text and labels") {
                        prepareInventoryExport(includeRecognizedDetails: true)
                    }
                } label: {
                    Label(isPreparingInventoryExport ? "Preparing…" : "Export inventory", systemImage: "square.and.arrow.up")
                        .font(.system(.caption, design: .rounded, weight: .semibold))
                        .foregroundStyle(.cyan)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 10)
                        .background(.white.opacity(0.08), in: Capsule())
                }
                .disabled(
                    isPreparingInventoryExport
                        || library.isImporting
                        || library.isImportingVideos
                        || (library.images.isEmpty && library.videos.isEmpty)
                )

                Spacer(minLength: 8)
                Text("JSON index only · no media copies")
                    .font(.system(.caption2, design: .rounded, weight: .medium))
                    .foregroundStyle(.white.opacity(0.48))
            }

            Button { presentedSheet = .reviewQueue } label: {
                Label("Review queue · \(library.reviewQueue.count)", systemImage: "tray.full")
                    .font(.system(.caption, design: .rounded, weight: .semibold))
                    .foregroundStyle(.cyan)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 10)
                    .background(.white.opacity(0.08), in: Capsule())
            }
            .buttonStyle(.plain)

            Button { presentedSheet = .storageReview } label: {
                Label("Review local storage", systemImage: "internaldrive")
                    .font(.system(.caption, design: .rounded, weight: .semibold))
                    .foregroundStyle(.cyan)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 10)
                    .background(.white.opacity(0.08), in: Capsule())
            }
            .buttonStyle(.plain)

            if library.isImporting {
                HStack(spacing: 10) {
                    ProgressView().tint(.cyan)
                    Text(library.isCancellingImageImport
                         ? "Stopping after the current image…"
                         : "Reading text and image details on this device…")
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.7))
                    Spacer(minLength: 0)
                    Button(library.isCancellingImageImport ? "Stopping…" : "Stop") {
                        library.cancelImageImport()
                    }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.cyan)
                    .disabled(library.isCancellingImageImport)
                }
            } else if library.isImportingVideos {
                HStack(spacing: 10) {
                    ProgressView().tint(.cyan)
                    Text("Finding text and scenes in selected videos on this device…")
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.7))
                    Spacer(minLength: 0)
                    Button("Cancel") { library.cancelVideoImport() }
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.cyan)
                }
            } else if let message = library.statusMessage {
                Text(message).font(.footnote).foregroundStyle(.cyan.opacity(0.9))
            }
        }
        .padding(20)
        .background(
            LinearGradient(colors: [Color(red: 0.10, green: 0.16, blue: 0.23), Color(red: 0.09, green: 0.11, blue: 0.16)], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 28)
        )
        .overlay(RoundedRectangle(cornerRadius: 28).stroke(.white.opacity(0.08), lineWidth: 1))
    }

    private func stat(value: String, title: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.system(.title3, design: .rounded, weight: .bold)).foregroundStyle(.white)
            Text(title).font(.system(.caption2, design: .rounded, weight: .bold)).tracking(1.1).foregroundStyle(.white.opacity(0.5))
        }
    }

    private var searchField: some View {
        HStack(spacing: 11) {
            if isSearchPending {
                ProgressView().tint(.cyan)
            } else {
                Image(systemName: "magnifyingglass").foregroundStyle(.cyan)
            }
            TextField("Search words, scenes, or labels", text: $searchText)
                .font(.system(.body, design: .rounded))
                .foregroundStyle(.white)
                .autocorrectionDisabled()
            if !searchText.isEmpty {
                Button { searchText = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.white.opacity(0.5))
                }
            }
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 14)
        .background(.white.opacity(0.065), in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(.white.opacity(0.08), lineWidth: 1))
    }

    private var libraryGrid: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(searchText.isEmpty ? "YOUR IMAGE LIBRARY" : "IMAGE SEARCH RESULTS")
                    .font(.system(.caption, design: .rounded, weight: .bold))
                    .tracking(1.8)
                    .foregroundStyle(.white.opacity(0.58))
                Spacer()
                Text("\(filteredImages.count) ITEMS")
                    .font(.system(.caption2, design: .rounded, weight: .semibold))
                    .tracking(1)
                    .foregroundStyle(.white.opacity(0.38))
            }

            if filteredImages.isEmpty {
                if isSearchPending {
                    ProgressView("Searching your image index…")
                        .tint(.cyan)
                        .foregroundStyle(.white.opacity(0.7))
                        .frame(maxWidth: .infinity)
                        .padding(.top, 28)
                } else {
                    ContentUnavailableView.search(text: searchText)
                        .foregroundStyle(.white.opacity(0.7))
                        .padding(.top, 20)
                }
            } else {
                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(filteredImages) { item in
                        Button { presentedSheet = .image(item) } label: { ImageCard(item: item, url: library.imageURL(for: item)) }
                            .buttonStyle(.plain)
                            .accessibilityLabel(accessibilityDescription(
                                kind: "Image",
                                labels: item.labels,
                                recognizedText: item.recognizedText,
                                extra: FileManager.default.fileExists(atPath: library.imageURL(for: item).path) ? nil : "Private image copy unavailable"
                            ))
                            .accessibilityHint("Opens image details, the full recognized text, and review actions.")
                    }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "photo.stack")
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(.cyan.opacity(0.85))
                .frame(width: 76, height: 76)
                .background(.cyan.opacity(0.1), in: Circle())
            Text("Start with a few screenshots")
                .font(.system(.title3, design: .rounded, weight: .semibold))
                .foregroundStyle(.white)
            Text("Choose screenshots or photos to recognize their text, group visual labels, and search your private library.")
                .font(.system(.subheadline, design: .rounded))
                .multilineTextAlignment(.center)
                .foregroundStyle(.white.opacity(0.58))
                .frame(maxWidth: 310)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 42)
        .padding(.horizontal, 22)
        .background(.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 24))
    }

    private var videoGrid: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(searchText.isEmpty ? "YOUR VIDEO LIBRARY" : "VIDEO SEARCH RESULTS")
                    .font(.system(.caption, design: .rounded, weight: .bold))
                    .tracking(1.8)
                    .foregroundStyle(.white.opacity(0.58))
                Spacer()
                Text("\(filteredVideos.count) ITEMS")
                    .font(.system(.caption2, design: .rounded, weight: .semibold))
                    .tracking(1)
                    .foregroundStyle(.white.opacity(0.38))
            }

            if filteredVideos.isEmpty {
                if isSearchPending {
                    ProgressView("Searching your video index…")
                        .tint(.cyan)
                        .foregroundStyle(.white.opacity(0.7))
                        .frame(maxWidth: .infinity)
                        .padding(.top, 28)
                } else {
                    ContentUnavailableView.search(text: searchText)
                        .foregroundStyle(.white.opacity(0.7))
                        .padding(.top, 20)
                }
            } else {
                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(filteredVideos) { item in
                        Button { presentedSheet = .video(item) } label: {
                            VideoCard(
                                item: item,
                                thumbnailURL: item.frames.first.map { library.frameURL(for: $0) },
                                matchingFrames: matchingFrames(for: item)
                            )
                        }
                            .buttonStyle(.plain)
                            .accessibilityLabel(accessibilityDescription(
                                kind: "Video",
                                labels: item.labels,
                                recognizedText: item.recognizedText,
                                extra: [
                                    videoAccessibilityExtra(for: item),
                                    FileManager.default.fileExists(atPath: library.videoURL(for: item).path) ? nil : "Private video copy unavailable"
                                ].compactMap { $0 }.joined(separator: ". ")
                            ))
                            .accessibilityHint("Opens the video and its sampled moments for review.")
                    }
                }
            }
        }
    }

    private var emptyVideoState: some View {
        VStack(spacing: 14) {
            Image(systemName: "film.stack")
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(.cyan.opacity(0.85))
                .frame(width: 76, height: 76)
                .background(.cyan.opacity(0.1), in: Circle())
            Text("Find a moment inside your videos")
                .font(.system(.title3, design: .rounded, weight: .semibold))
                .foregroundStyle(.white)
            Text("Select videos to scan a few frames for visible text and scene labels. Search results point to the video and sampled moments for your review.")
                .font(.system(.subheadline, design: .rounded))
                .multilineTextAlignment(.center)
                .foregroundStyle(.white.opacity(0.58))
                .frame(maxWidth: 320)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 42)
        .padding(.horizontal, 22)
        .background(.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 24))
    }

    private func storageWarningBanner(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Label("Library is read-only", systemImage: "lock.trianglebadge.exclamationmark")
                .font(.headline)
                .foregroundStyle(.orange)
            Text(message)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 15))
        .accessibilityElement(children: .combine)
    }

    private var errorPresented: Binding<Bool> {
        Binding(get: { library.errorMessage != nil }, set: { if !$0 { library.errorMessage = nil } })
    }

    private func prepareInventoryExport(includeRecognizedDetails: Bool) {
        guard !isPreparingInventoryExport else { return }
        isPreparingInventoryExport = true
        Task {
            do {
                let data = try await library.makeInventoryExport(
                    includeRecognizedDetails: includeRecognizedDetails
                )
                presentedSheet = .inventoryExport(data: data, includeRecognizedDetails: includeRecognizedDetails, id: UUID())
            } catch {
                library.errorMessage = error.localizedDescription
            }
            isPreparingInventoryExport = false
        }
    }
}

private enum LibraryPresentation: Identifiable {
    case image(IndexedImage)
    case video(IndexedVideo)
    case reviewQueue
    case storageReview
    case inventoryExport(data: Data, includeRecognizedDetails: Bool, id: UUID)

    var id: String {
        switch self {
        case .image(let item): "image:\(item.id.uuidString)"
        case .video(let item): "video:\(item.id.uuidString)"
        case .reviewQueue: "review-queue"
        case .storageReview: "storage-review"
        case .inventoryExport(_, _, let id): "inventory-export:\(id.uuidString)"
        }
    }
}

private struct InventoryExportPreview: View {
    @Environment(\.dismiss) private var dismiss
    let data: Data
    let includeRecognizedDetails: Bool
    let onSave: () -> Void

    private var jsonText: String { String(data: data, encoding: .utf8) ?? "The JSON preview could not be decoded." }
    private var visiblePreview: String { String(jsonText.prefix(8_000)) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 15) {
                    Label("Review inventory export", systemImage: "doc.text.magnifyingglass")
                        .font(.headline)
                    Text(includeRecognizedDetails
                         ? "This JSON contains asset identifiers, import dates, sizes, hashes, review-queue entries, OCR text, Vision labels, scene descriptions, and sampled-frame details."
                         : "This JSON contains asset identifiers, import dates, sizes, hashes, frame counts, and review-queue entries. It excludes OCR text, Vision labels, and scene descriptions.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("The export contains no image, video, or frame files. Recognized text can include private content visible in your media.")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.orange)
                    Text(visiblePreview)
                        .font(.system(.caption, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
                        .privacySensitive()
                    if jsonText.count > visiblePreview.count {
                        Text("Showing the first 8,000 characters. The saved file will contain the complete inventory described above.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    Button {
                        onSave()
                        dismiss()
                    } label: {
                        Label("Continue to Save JSON", systemImage: "square.and.arrow.down")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.cyan)
                }
                .padding(18)
            }
            .navigationTitle("Export preview")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .protectsScreenshotScoutContent()
    }
}

private struct InventoryExportDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }

    let data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

private struct ImageCard: View {
    let item: IndexedImage
    let url: URL

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Group {
                if let image = UIImage(contentsOfFile: url.path) {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    Rectangle().fill(.white.opacity(0.06))
                        .overlay(Image(systemName: "photo").foregroundStyle(.white.opacity(0.3)))
                }
            }
            .frame(height: 142)
            .frame(maxWidth: .infinity)
            .clipped()

            VStack(alignment: .leading, spacing: 8) {
                Text(item.labels.prefix(2).joined(separator: " · ").capitalized.isEmpty ? "Image" : item.labels.prefix(2).joined(separator: " · ").capitalized)
                    .font(.system(.footnote, design: .rounded, weight: .semibold))
                    .lineLimit(1)
                    .foregroundStyle(.white)
                Text(item.recognizedText.isEmpty ? "No visible text" : item.recognizedText.replacingOccurrences(of: "\n", with: " "))
                    .font(.system(.caption, design: .rounded))
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .foregroundStyle(.white.opacity(0.56))
                Text(item.importedAt.formatted(date: .abbreviated, time: .omitted).uppercased())
                    .font(.system(.caption2, design: .rounded, weight: .medium))
                    .tracking(0.8)
                    .foregroundStyle(.cyan.opacity(0.75))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
        }
        .background(Color(red: 0.105, green: 0.12, blue: 0.16), in: RoundedRectangle(cornerRadius: 17))
        .clipShape(RoundedRectangle(cornerRadius: 17))
        .overlay(RoundedRectangle(cornerRadius: 17).stroke(.white.opacity(0.07), lineWidth: 1))
    }
}
