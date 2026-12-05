import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct RAWStudioHomeView: View {
    @Environment(RAWStudioStore.self) private var store
    @State private var showingImporter = false

    var body: some View {
        NavigationStack {
            Group {
                if store.photos.isEmpty {
                    emptyState
                } else {
                    photoLibrary
                }
            }
            .background(Color(red: 0.055, green: 0.07, blue: 0.078))
            .navigationTitle("RAW Studio")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingImporter = true
                    } label: {
                        Label("Import RAW", systemImage: "plus")
                    }
                    .disabled(store.isImporting)
                }
            }
            .fileImporter(
                isPresented: $showingImporter,
                allowedContentTypes: [.rawImage]
            ) { result in
                switch result {
                case .success(let url):
                    Task { await store.importRAW(from: url) }
                case .failure(let error):
                    if (error as NSError).code != NSUserCancelledError {
                        store.errorMessage = error.localizedDescription
                    }
                }
            }
            .alert("RAW Studio", isPresented: errorIsPresented) {
                Button("OK", role: .cancel) { store.clearError() }
            } message: {
                Text(store.errorMessage ?? "")
            }
        }
        .tint(Color(red: 0.72, green: 0.83, blue: 0.58))
        .preferredColorScheme(.dark)
    }

    private var emptyState: some View {
        VStack(spacing: 18) {
            Image(systemName: "camera.macro")
                .font(.system(size: 46, weight: .light))
                .foregroundStyle(Color(red: 0.72, green: 0.83, blue: 0.58))
            Text("Develop your RAW photos")
                .font(.system(size: 25, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
            Text("Import a RAW or DNG file. Adjust exposure, shadows, detail, and noise reduction, then export a finished JPEG.")
                .font(.system(size: 15, design: .rounded))
                .foregroundStyle(.white.opacity(0.65))
                .multilineTextAlignment(.center)
                .frame(maxWidth: 360)
            importButton
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var photoLibrary: some View {
        List {
            Section {
                ForEach(store.photos) { photo in
                    NavigationLink(value: photo.id) {
                        RAWPhotoRow(photo: photo)
                    }
                    .listRowBackground(Color.white.opacity(0.045))
                }
                .onDelete(perform: deletePhotos)
            } header: {
                Text("LOCAL RAW LIBRARY")
            } footer: {
                Text("Original files stay in RAW Studio's protected app storage. Export creates a separate JPEG only when you ask for it.")
            }
        }
        .scrollContentBackground(.hidden)
        .navigationDestination(for: UUID.self) { photoID in
            RAWStudioDetailView(photoID: photoID)
        }
        .overlay(alignment: .bottom) {
            if store.isImporting {
                ProgressView("Importing and rendering RAW…")
                    .padding(14)
                    .background(.ultraThinMaterial, in: Capsule())
                    .padding(.bottom, 18)
            }
        }
    }

    private var importButton: some View {
        Button {
            showingImporter = true
        } label: {
            Label(store.isImporting ? "Importing…" : "Choose RAW photo", systemImage: "square.and.arrow.down")
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .padding(.horizontal, 20)
                .padding(.vertical, 13)
                .foregroundStyle(Color.black.opacity(0.85))
                .background(Color(red: 0.72, green: 0.83, blue: 0.58), in: Capsule())
        }
        .disabled(store.isImporting)
    }

    private var errorIsPresented: Binding<Bool> {
        Binding(
            get: { store.errorMessage != nil },
            set: { if !$0 { store.clearError() } }
        )
    }

    private func deletePhotos(at offsets: IndexSet) {
        for index in offsets {
            guard store.photos.indices.contains(index) else { continue }
            store.deletePhoto(store.photos[index])
        }
    }
}

private struct RAWPhotoRow: View {
    let photo: RAWPhotoRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "camera.macro")
                    .foregroundStyle(Color(red: 0.72, green: 0.83, blue: 0.58))
                Text(photo.title)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .lineLimit(1)
                Spacer(minLength: 4)
                if photo.usesRAW9 {
                    Text("RAW 9")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(Color(red: 0.72, green: 0.83, blue: 0.58).opacity(0.18), in: Capsule())
                }
            }
            Text("\(photo.pixelWidth) × \(photo.pixelHeight)  ·  \(ByteCountFormatter.string(fromByteCount: photo.byteCount, countStyle: .file))")
                .font(.system(size: 12, design: .rounded))
                .foregroundStyle(.white.opacity(0.58))
        }
        .padding(.vertical, 5)
        .foregroundStyle(.white)
    }
}

private struct RAWStudioDetailView: View {
    @Environment(RAWStudioStore.self) private var store
    let photoID: UUID
    @State private var showingDeleteConfirmation = false
    @State private var isPreparingExport = false
    @State private var isExporting = false
    @State private var exportDocument: RAWJPEGExportDocument?
    @State private var exportFilename = "developed-photo"

    private let accent = Color(red: 0.72, green: 0.83, blue: 0.58)

    var body: some View {
        Group {
            if let photo = store.photo(id: photoID) {
                detail(photo)
            } else {
                ContentUnavailableView("RAW photo not found", systemImage: "photo.badge.exclamationmark")
            }
        }
        .background(Color(red: 0.055, green: 0.07, blue: 0.078))
        .navigationTitle(store.photo(id: photoID)?.title ?? "RAW Photo")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    if let photo = store.photo(id: photoID) {
                        Button("Reset adjustments", systemImage: "arrow.counterclockwise") {
                            store.resetAdjustments(for: photo.id)
                        }
                        .disabled(photo.adjustments == photo.originalAdjustments)
                        Button("Export developed JPEG", systemImage: "square.and.arrow.up") {
                            Task { await prepareExport(for: photo) }
                        }
                        .disabled(isPreparingExport)
                        Divider()
                        Button("Delete RAW copy", systemImage: "trash", role: .destructive) {
                            showingDeleteConfirmation = true
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .task(id: photoID) { store.select(photoID) }
        .confirmationDialog(
            "Delete this RAW copy from RAW Studio?",
            isPresented: $showingDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete RAW Copy", role: .destructive) {
                if let photo = store.photo(id: photoID) {
                    store.deletePhoto(photo)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The original file you imported is unchanged. This removes only RAW Studio's private copy.")
        }
        .fileExporter(
            isPresented: $isExporting,
            document: exportDocument,
            contentType: .jpeg,
            defaultFilename: exportFilename
        ) { result in
            if case .failure(let error) = result {
                store.errorMessage = error.localizedDescription
            }
            exportDocument = nil
        }
    }

    @ViewBuilder
    private func detail(_ photo: RAWPhotoRecord) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                preview(photo)
                VStack(alignment: .leading, spacing: 6) {
                    Text(photo.sourceFilename)
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.84))
                        .lineLimit(1)
                    Text("\(photo.pixelWidth) × \(photo.pixelHeight) pixels · \(photo.usesRAW9 ? "Apple RAW 9 decoder" : "System RAW decoder")")
                        .font(.system(size: 11, design: .rounded))
                        .foregroundStyle(.white.opacity(0.54))
                }

                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text("DEVELOP")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .tracking(1.2)
                            .foregroundStyle(accent)
                        Spacer()
                        if store.isRenderingPreview {
                            ProgressView()
                                .controlSize(.small)
                        }
                    }
                    adjustment(
                        "Exposure",
                        symbol: "sun.max",
                        keyPath: \.exposure,
                        range: -4...4,
                        photo: photo,
                        valueText: { String(format: "%+.1f EV", $0) }
                    )
                    adjustment(
                        "Shadow lift",
                        symbol: "sun.haze",
                        keyPath: \.boostShadowAmount,
                        range: 0...2,
                        photo: photo,
                        valueText: { String(format: "%.2f", $0) }
                    )
                    if photo.capabilities.contrast {
                        adjustment(
                            "Local contrast",
                            symbol: "circle.lefthalf.filled",
                            keyPath: \.contrastAmount,
                            range: 0...1,
                            photo: photo,
                            valueText: { String(format: "%.2f", $0) }
                        )
                    }
                    if photo.capabilities.luminanceNoiseReduction {
                        adjustment(
                            "Luminance noise reduction",
                            symbol: "circle.dotted",
                            keyPath: \.luminanceNoiseReductionAmount,
                            range: 0...1,
                            photo: photo,
                            valueText: { String(format: "%.2f", $0) }
                        )
                    }
                    if photo.capabilities.sharpness {
                        adjustment(
                            "Sharpness",
                            symbol: "triangle",
                            keyPath: \.sharpnessAmount,
                            range: 0...1,
                            photo: photo,
                            valueText: { String(format: "%.2f", $0) }
                        )
                    }
                }
                .padding(17)
                .background(Color.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 19))

                Button {
                    Task { await prepareExport(for: photo) }
                } label: {
                    HStack {
                        if isPreparingExport {
                            ProgressView().tint(Color.black)
                        } else {
                            Image(systemName: "square.and.arrow.up")
                        }
                        Text(isPreparingExport ? "Rendering full-resolution JPEG…" : "Export developed JPEG")
                    }
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .foregroundStyle(Color.black.opacity(0.86))
                    .background(accent, in: RoundedRectangle(cornerRadius: 15))
                }
                .disabled(isPreparingExport)
                Text("Export creates a new JPEG. Your RAW original remains unchanged.")
                    .font(.system(size: 11, design: .rounded))
                    .foregroundStyle(.white.opacity(0.54))
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            .padding(18)
        }
        .scrollIndicators(.hidden)
        .background(Color(red: 0.055, green: 0.07, blue: 0.078))
    }

    @ViewBuilder
    private func preview(_ photo: RAWPhotoRecord) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18)
                .fill(Color.white.opacity(0.04))
            if let data = store.previewJPEG(for: photo.id), let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 18))
            } else {
                VStack(spacing: 9) {
                    ProgressView()
                    Text("Preparing preview…")
                        .font(.system(size: 12, design: .rounded))
                        .foregroundStyle(.white.opacity(0.58))
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 280)
        .accessibilityLabel("Developed preview of \(photo.title)")
    }

    private func adjustment(
        _ title: String,
        symbol: String,
        keyPath: WritableKeyPath<RAWAdjustmentValues, Float>,
        range: ClosedRange<Float>,
        photo: RAWPhotoRecord,
        valueText: (Float) -> String
    ) -> some View {
        let value = photo.adjustments[keyPath: keyPath]
        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 7) {
                Image(systemName: symbol)
                    .frame(width: 17)
                    .foregroundStyle(accent)
                Text(title)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.82))
                Spacer()
                Text(valueText(value))
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.61))
                    .monospacedDigit()
            }
            Slider(
                value: Binding(
                    get: { Double(store.photo(id: photo.id)?.adjustments[keyPath: keyPath] ?? value) },
                    set: { store.setAdjustment(keyPath, to: Float($0), for: photo.id) }
                ),
                in: Double(range.lowerBound)...Double(range.upperBound)
            )
            .tint(accent)
            .accessibilityLabel(title)
        }
    }

    private func prepareExport(for photo: RAWPhotoRecord) async {
        isPreparingExport = true
        defer { isPreparingExport = false }
        do {
            let data = try await store.renderFullResolutionJPEG(for: photo.id)
            exportDocument = RAWJPEGExportDocument(data: data)
            exportFilename = "\(photo.title)-developed"
            isExporting = true
        } catch {
            store.errorMessage = error.localizedDescription
        }
    }
}

struct RAWJPEGExportDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.jpeg] }

    let data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw RAWStudioError.cannotExport
        }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
