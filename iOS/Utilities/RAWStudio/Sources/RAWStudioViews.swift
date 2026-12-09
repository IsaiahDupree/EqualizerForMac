import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct RAWStudioHomeView: View {
    @Environment(RAWStudioStore.self) private var store
    @State private var showingImporter = false
    @State private var showingDeleteConfirmation = false
    @State private var pendingDeletion: [RAWPhotoRecord] = []

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if let storageMessage = store.storageMessage {
                    storageWarning(storageMessage)
                }
                Group {
                    if store.photos.isEmpty {
                        emptyState
                    } else {
                        photoLibrary
                    }
                }
            }
            .background(Color(red: 0.055, green: 0.07, blue: 0.078))
            .overlay(alignment: .bottom) {
                importProgress
            }
            .navigationTitle("DNG Desk")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Link(destination: URL(string: "https://github.com/IsaiahDupree/EqualizerForMac/blob/115137c/iOS/MarketMap/projects/dng-desk/STORE-PRIVACY.md")!) {
                        Label("Privacy Policy", systemImage: "hand.raised")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingImporter = true
                    } label: {
                        Label("Import RAW", systemImage: "plus")
                    }
                    .disabled(store.isImporting || !store.canModifyLibrary)
                    .accessibilityHint("Choose a RAW photo up to 512 mebibytes")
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
            .alert("DNG Desk", isPresented: errorIsPresented) {
                Button("OK", role: .cancel) { store.clearError() }
            } message: {
                Text(store.errorMessage ?? "")
            }
            .confirmationDialog(
                pendingDeletion.count == 1 ? "Delete this RAW copy?" : "Delete these RAW copies?",
                isPresented: $showingDeleteConfirmation,
                titleVisibility: .visible
            ) {
                Button("Delete \(pendingDeletion.count) RAW \(pendingDeletion.count == 1 ? "Copy" : "Copies")", role: .destructive) {
                    let photos = pendingDeletion
                    pendingDeletion = []
                    for photo in photos { store.deletePhoto(photo) }
                }
                Button("Cancel", role: .cancel) { pendingDeletion = [] }
            } message: {
                Text("This removes only DNG Desk's private copies. The files you originally selected remain unchanged.")
            }
        }
        .tint(Color(red: 0.72, green: 0.83, blue: 0.58))
        .preferredColorScheme(.dark)
        .protectsDNGDeskContent()
    }

    private var emptyState: some View {
        VStack(spacing: 18) {
            Image(systemName: "camera.macro")
                .font(.system(size: 46, weight: .light))
                .foregroundStyle(Color(red: 0.72, green: 0.83, blue: 0.58))
            Text("Develop your RAW photos")
                .font(.system(.title2, design: .rounded, weight: .semibold))
                .foregroundStyle(.white)
            Text("Import a RAW or DNG file. Adjust exposure, shadows, detail, and noise reduction, then export a finished JPEG.")
                .font(.system(.body, design: .rounded))
                .foregroundStyle(.white.opacity(0.65))
                .multilineTextAlignment(.center)
                .frame(maxWidth: 360)
            importButton
            Text("Imports are limited to 512 MiB per file. DNG Desk stores a private copy; make sure your device has room.")
                .font(.system(.footnote, design: .rounded))
                .foregroundStyle(.white.opacity(0.52))
                .multilineTextAlignment(.center)
                .frame(maxWidth: 360)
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
                Text("DNG Desk keeps a protected private copy. Import is limited to 512 MiB per file. Export creates a separate JPEG only after review.")
            }
        }
        .scrollContentBackground(.hidden)
        .navigationDestination(for: UUID.self) { photoID in
            RAWStudioDetailView(photoID: photoID)
        }
    }

    @ViewBuilder
    private var importProgress: some View {
        if store.isImporting {
            VStack(spacing: 8) {
                ProgressView(store.importStatus ?? "Importing RAW…")
                Button(store.isCancellingImport ? "Stopping after current step…" : "Stop after current step") {
                    store.cancelImport()
                }
                .font(.system(.footnote, design: .rounded, weight: .semibold))
                .disabled(store.isCancellingImport)
            }
            .padding(14)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
            .padding(.bottom, 18)
        } else if let importStatus = store.importStatus {
            Text(importStatus)
                .font(.system(.footnote, design: .rounded))
                .padding(12)
                .background(.ultraThinMaterial, in: Capsule())
                .padding(.bottom, 18)
        }
    }

    private var importButton: some View {
        Button {
            showingImporter = true
        } label: {
            Label(store.isImporting ? "Importing…" : "Choose RAW photo", systemImage: "square.and.arrow.down")
                .font(.system(.body, design: .rounded, weight: .semibold))
                .padding(.horizontal, 20)
                .padding(.vertical, 13)
                .foregroundStyle(Color.black.opacity(0.85))
                .background(Color(red: 0.72, green: 0.83, blue: 0.58), in: Capsule())
        }
        .disabled(store.isImporting || !store.canModifyLibrary)
    }

    private var errorIsPresented: Binding<Bool> {
        Binding(
            get: { store.errorMessage != nil },
            set: { if !$0 { store.clearError() } }
        )
    }

    private func deletePhotos(at offsets: IndexSet) {
        guard store.canModifyLibrary else { return }
        pendingDeletion = offsets.compactMap { store.photos.indices.contains($0) ? store.photos[$0] : nil }
        showingDeleteConfirmation = !pendingDeletion.isEmpty
    }

    private func storageWarning(_ message: String) -> some View {
        Label(message, systemImage: "lock.trianglebadge.exclamationmark")
            .font(.system(.footnote, design: .rounded))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(Color.orange.opacity(0.22))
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
                    .font(.system(.body, design: .rounded, weight: .semibold))
                    .lineLimit(1)
                Spacer(minLength: 4)
                if photo.usesRAW9 {
                    Text("RAW 9")
                        .font(.system(.caption2, design: .rounded, weight: .bold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(Color(red: 0.72, green: 0.83, blue: 0.58).opacity(0.18), in: Capsule())
                }
            }
            Text("\(photo.pixelWidth) × \(photo.pixelHeight)  ·  \(ByteCountFormatter.string(fromByteCount: photo.byteCount, countStyle: .file))")
                .font(.system(.footnote, design: .rounded))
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
    @State private var showingExportReview = false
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
        .protectsDNGDeskContent()
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    if let photo = store.photo(id: photoID) {
                        Button("Reset adjustments", systemImage: "arrow.counterclockwise") {
                            store.resetAdjustments(for: photo.id)
                        }
                        .disabled(!store.canModifyLibrary || photo.adjustments == photo.originalAdjustments)
                        Button("Export developed JPEG", systemImage: "square.and.arrow.up") {
                            reviewExport(for: photo)
                        }
                        .disabled(isPreparingExport)
                        Divider()
                        Button("Delete RAW copy", systemImage: "trash", role: .destructive) {
                            showingDeleteConfirmation = true
                        }
                        .disabled(!store.canModifyLibrary)
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .task(id: photoID) { store.select(photoID) }
        .confirmationDialog(
            "Delete this RAW copy from DNG Desk?",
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
            Text("The original file you imported is unchanged. This removes only DNG Desk's private copy.")
        }
        .fileExporter(
            isPresented: $isExporting,
            document: exportDocument,
            contentType: .jpeg,
            defaultFilename: exportFilename
        ) { result in
            if case .failure(let error) = result, (error as NSError).code != NSUserCancelledError {
                store.errorMessage = error.localizedDescription
            }
            exportDocument = nil
        }
        .sheet(isPresented: $showingExportReview) {
            if let photo = store.photo(id: photoID) {
                RAWExportReviewView(
                    photo: photo,
                    preview: store.previewJPEG(for: photoID).flatMap { UIImage(data: $0) },
                    onCancel: { showingExportReview = false },
                    onCreateJPEG: {
                        showingExportReview = false
                        Task { await prepareExport(for: photo) }
                    }
                )
                .protectsDNGDeskContent()
            }
        }
    }

    @ViewBuilder
    private func detail(_ photo: RAWPhotoRecord) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                if let storageMessage = store.storageMessage {
                    Label(storageMessage, systemImage: "lock.trianglebadge.exclamationmark")
                        .font(.system(.footnote, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.orange.opacity(0.22), in: RoundedRectangle(cornerRadius: 12))
                }
                preview(photo)
                VStack(alignment: .leading, spacing: 6) {
                    Text(photo.sourceFilename)
                        .font(.system(.subheadline, design: .rounded, weight: .medium))
                        .foregroundStyle(.white.opacity(0.84))
                        .lineLimit(1)
                    Text("\(photo.pixelWidth) × \(photo.pixelHeight) pixels · \(photo.usesRAW9 ? "Apple RAW 9 decoder" : "System RAW decoder")")
                        .font(.system(.footnote, design: .rounded))
                        .foregroundStyle(.white.opacity(0.54))
                }

                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text("DEVELOP")
                            .font(.system(.footnote, design: .rounded, weight: .bold))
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
                .disabled(!store.canModifyLibrary)
                .opacity(store.canModifyLibrary ? 1 : 0.65)

                Button {
                    reviewExport(for: photo)
                } label: {
                    HStack {
                        if isPreparingExport {
                            ProgressView().tint(Color.black)
                        } else {
                            Image(systemName: "eye")
                        }
                        Text(isPreparingExport ? "Rendering full-resolution JPEG…" : "Review JPEG export")
                    }
                    .font(.system(.body, design: .rounded, weight: .bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .foregroundStyle(Color.black.opacity(0.86))
                    .background(accent, in: RoundedRectangle(cornerRadius: 15))
                }
                .disabled(isPreparingExport)
                Text("Export creates a new JPEG. Your RAW original remains unchanged.")
                    .font(.system(.footnote, design: .rounded))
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
                    if let previewMessage = store.previewMessage {
                        Image(systemName: "photo.badge.exclamationmark")
                            .font(.system(.title2))
                        Text(previewMessage)
                            .font(.system(.footnote, design: .rounded))
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.white.opacity(0.7))
                    } else {
                        ProgressView()
                        Text("Preparing preview…")
                            .font(.system(.footnote, design: .rounded))
                            .foregroundStyle(.white.opacity(0.58))
                    }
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
                    .font(.system(.subheadline, design: .rounded, weight: .medium))
                    .foregroundStyle(.white.opacity(0.82))
                Spacer()
                Text(valueText(value))
                    .font(.system(.footnote, design: .monospaced))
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
            .accessibilityValue(valueText(value))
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

    private func reviewExport(for photo: RAWPhotoRecord) {
        exportFilename = "\(photo.title)-developed"
        showingExportReview = true
    }
}

private struct RAWExportReviewView: View {
    let photo: RAWPhotoRecord
    let preview: UIImage?
    let onCancel: () -> Void
    let onCreateJPEG: () -> Void

    private let accent = Color(red: 0.72, green: 0.83, blue: 0.58)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let preview {
                        Image(uiImage: preview)
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                            .accessibilityLabel("Preview of the developed JPEG")
                    } else {
                        ContentUnavailableView("Preview unavailable", systemImage: "photo.badge.exclamationmark", description: Text("Return to the photo and wait for its preview before exporting."))
                    }

                    VStack(alignment: .leading, spacing: 7) {
                        Text(photo.title)
                            .font(.system(.title3, design: .rounded, weight: .semibold))
                        Text("\(photo.pixelWidth) × \(photo.pixelHeight) pixels")
                            .font(.system(.subheadline, design: .rounded))
                            .foregroundStyle(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("CURRENT DEVELOPMENT")
                            .font(.system(.caption, design: .rounded, weight: .bold))
                            .tracking(0.8)
                            .foregroundStyle(accent)
                        Text("Exposure \(photo.adjustments.exposure, specifier: "%+.1f") EV · Shadow lift \(photo.adjustments.boostShadowAmount, specifier: "%.2f")")
                        if photo.capabilities.contrast {
                            Text("Local contrast \(photo.adjustments.contrastAmount, specifier: "%.2f")")
                        }
                        if photo.capabilities.luminanceNoiseReduction {
                            Text("Luminance noise reduction \(photo.adjustments.luminanceNoiseReductionAmount, specifier: "%.2f")")
                        }
                        if photo.capabilities.sharpness {
                            Text("Sharpness \(photo.adjustments.sharpnessAmount, specifier: "%.2f")")
                        }
                    }
                    .font(.system(.body, design: .rounded))
                    .padding(15)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))

                    Label("Creates one new JPEG at the dimensions shown. Your private RAW copy and the original selected file remain unchanged.", systemImage: "doc.on.doc")
                        .font(.system(.subheadline, design: .rounded))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    Button(action: onCreateJPEG) {
                        Label("Create JPEG", systemImage: "square.and.arrow.up")
                            .font(.system(.body, design: .rounded, weight: .semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(accent)
                    .foregroundStyle(.black)
                    .disabled(preview == nil)
                    .accessibilityHint("Render the full resolution JPEG and choose where to save it")
                }
                .padding(20)
            }
            .navigationTitle("Review JPEG")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel", action: onCancel)
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

private struct DNGDeskPrivacyCover: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .privacySensitive()
            .overlay {
                if scenePhase != .active {
                    ZStack {
                        Color(red: 0.055, green: 0.07, blue: 0.078).ignoresSafeArea()
                        VStack(spacing: 10) {
                            Image(systemName: "lock.fill")
                                .font(.system(.title2, design: .default, weight: .semibold))
                            Text("DNG Desk is private")
                                .font(.system(.headline, design: .rounded, weight: .semibold))
                            Text("Return to the app to view your RAW library.")
                                .font(.system(.subheadline, design: .rounded))
                                .multilineTextAlignment(.center)
                        }
                        .foregroundStyle(.white)
                        .padding(24)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isModal)
                    .transition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.15), value: scenePhase)
    }
}

private extension View {
    func protectsDNGDeskContent() -> some View {
        modifier(DNGDeskPrivacyCover())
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
