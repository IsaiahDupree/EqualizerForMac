import AVKit
import CoreTransferable
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct CreatorProjectListView: View {
    @EnvironmentObject private var store: CreatorCaptureStore
    @State private var isCreatingProject = false

    var body: some View {
        NavigationStack {
            Group {
                if let libraryMessage = store.libraryMessage {
                    ContentUnavailableView(
                        "Shoot library unavailable",
                        systemImage: "externaldrive.badge.exclamationmark",
                        description: Text(libraryMessage)
                    )
                } else if store.projects.isEmpty {
                    ContentUnavailableView {
                        Label("No shoots yet", systemImage: "camera")
                    } description: {
                        Text("Create a project, build a shot list, then capture or attach a photo to each shot.")
                    } actions: {
                        Button("Create Project") { isCreatingProject = true }
                            .buttonStyle(.borderedProminent)
                            .disabled(!store.isLibraryAvailable)
                    }
                } else {
                    List {
                        ForEach(store.projects) { project in
                            NavigationLink {
                                CreatorProjectDetailView(projectID: project.id)
                            } label: {
                                CreatorProjectRow(project: project)
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("Creator Capture")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Link(destination: URL(string: "https://github.com/IsaiahDupree/EqualizerForMac/blob/115137c/iOS/MarketMap/projects/creator-capture/STORE-PRIVACY.md")!) {
                        Label("Privacy Policy", systemImage: "hand.raised")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isCreatingProject = true
                    } label: {
                        Label("New project", systemImage: "plus")
                    }
                    .accessibilityLabel("Create project")
                    .disabled(!store.isLibraryAvailable)
                }
            }
            .sheet(isPresented: $isCreatingProject) {
                NavigationStack {
                    CreatorProjectEditorView(title: "New project") { name, brief in
                        do {
                            _ = try store.createProject(name: name, brief: brief)
                            isCreatingProject = false
                        } catch {
                            store.errorMessage = error.localizedDescription
                        }
                    }
                }
                .presentationDetents([.medium, .large])
            }
            .alert("Creator Capture", isPresented: Binding(
                get: { store.errorMessage != nil },
                set: { if !$0 { store.errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { store.errorMessage = nil }
            } message: {
                Text(store.errorMessage ?? "")
            }
            .protectsPrivateCreatorContent()
        }
    }
}

private struct CreatorProjectRow: View {
    let project: CaptureProject

    private var capturedCount: Int { project.shots.filter(\.isCaptured).count }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(project.name)
                .font(.headline)
            if !project.brief.isEmpty {
                Text(project.brief)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Label("\(capturedCount) of \(project.shots.count) shots captured", systemImage: "checkmark.circle")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

private struct CreatorProjectEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var brief: String

    let title: String
    let onSave: (String, String) -> Void

    init(
        title: String,
        project: CaptureProject? = nil,
        onSave: @escaping (String, String) -> Void
    ) {
        self.title = title
        self.onSave = onSave
        _name = State(initialValue: project?.name ?? "")
        _brief = State(initialValue: project?.brief ?? "")
    }

    var body: some View {
        Form {
            Section("Project") {
                TextField("Project name", text: $name)
                    .textInputAutocapitalization(.words)
                TextField("Brief or goal", text: $brief, axis: .vertical)
                    .lineLimit(2...5)
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    onSave(name, brief)
                    dismiss()
                }
                .fontWeight(.semibold)
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .protectsPrivateCreatorContent()
    }
}

private struct CreatorProjectDetailView: View {
    @EnvironmentObject private var store: CreatorCaptureStore
    @Environment(\.dismiss) private var dismiss
    @State private var isAddingShot = false
    @State private var isEditingProject = false
    @State private var isReviewingCSV = false
    @State private var confirmsProjectDeletion = false

    let projectID: UUID

    var body: some View {
        Group {
            if let project = store.project(id: projectID) {
                List {
                    if !project.brief.isEmpty {
                        Section("Brief") {
                            Text(project.brief)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Section {
                        if project.shots.isEmpty {
                            ContentUnavailableView(
                                "Your shot list is empty",
                                systemImage: "list.bullet.rectangle",
                                description: Text("Add the first shot or moment you want to capture.")
                            )
                            .listRowBackground(Color.clear)
                        } else {
                            ForEach(project.shots) { shot in
                                NavigationLink {
                                    CreatorShotDetailView(
                                        projectID: project.id,
                                        shotID: shot.id,
                                        initialShot: shot
                                    )
                                } label: {
                                    CreatorShotRow(shot: shot)
                                }
                            }
                            .onMove { source, destination in
                                do {
                                    try store.moveShots(projectID: project.id, fromOffsets: source, toOffset: destination)
                                } catch {
                                    store.errorMessage = error.localizedDescription
                                }
                            }
                        }
                    } header: {
                        Text("Shot list")
                    } footer: {
                        Text("Each shot can hold multiple photos and short clips. Media stays in this app until you share it.")
                    }
                }
                .listStyle(.insetGrouped)
                .navigationTitle(project.name)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    if !project.shots.isEmpty {
                        ToolbarItem(placement: .topBarLeading) {
                            EditButton()
                                .disabled(!store.isLibraryAvailable)
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            Button("Edit project", systemImage: "pencil") {
                                isEditingProject = true
                            }
                            .disabled(!store.isLibraryAvailable)
                            Button("Export shot list CSV", systemImage: "square.and.arrow.up") {
                                isReviewingCSV = true
                            }
                            Button("Delete project", systemImage: "trash", role: .destructive) {
                                confirmsProjectDeletion = true
                            }
                            .disabled(!store.isLibraryAvailable)
                        } label: {
                            Label("Project actions", systemImage: "ellipsis.circle")
                        }
                    }
                    ToolbarItem(placement: .bottomBar) {
                        Button {
                            isAddingShot = true
                        } label: {
                            Label("Add Shot", systemImage: "plus")
                        }
                        .frame(maxWidth: .infinity)
                        .disabled(!store.isLibraryAvailable)
                    }
                }
                .sheet(isPresented: $isAddingShot) {
                    NavigationStack {
                        CreatorShotEditorView(
                            projectID: project.id,
                            suggestedTitle: "Shot \(project.shots.count + 1)"
                        )
                    }
                    .presentationDetents([.medium, .large])
                }
                .sheet(isPresented: $isReviewingCSV) {
                    CreatorCSVExportReviewView(projectID: project.id)
                }
                .sheet(isPresented: $isEditingProject) {
                    NavigationStack {
                        CreatorProjectEditorView(title: "Edit project", project: project) { name, brief in
                            do {
                                try store.updateProject(id: project.id, name: name, brief: brief)
                            } catch {
                                store.errorMessage = error.localizedDescription
                            }
                            isEditingProject = false
                        }
                    }
                    .presentationDetents([.medium, .large])
                }
                .protectsPrivateCreatorContent()
                .confirmationDialog(
                    "Delete this project and its private media copies?",
                    isPresented: $confirmsProjectDeletion,
                    titleVisibility: .visible
                ) {
                    Button("Delete Project", role: .destructive) {
                        do {
                            try store.removeProject(id: project.id)
                            dismiss()
                        } catch {
                            store.errorMessage = error.localizedDescription
                        }
                    }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("This removes the shot list and Creator Capture's saved photos, videos, and RAW files. Photos originals are unchanged.")
                }
            } else {
                ContentUnavailableView("Project unavailable", systemImage: "folder.badge.questionmark")
            }
        }
        .protectsPrivateCreatorContent()
    }
}

private struct CreatorShotRow: View {
    let shot: CaptureShot

    var body: some View {
        HStack(spacing: 12) {
            if shot.isCaptured {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .accessibilityHidden(true)
            } else {
                Image(systemName: "circle")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(shot.title)
                    .font(.headline)
                if !shot.notes.isEmpty {
                    Text(shot.notes)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
            Spacer(minLength: 8)
            Text(shot.isCaptured ? "Captured" : "Planned")
                .font(.caption2.weight(.medium))
                .foregroundStyle(shot.isCaptured ? .green : .secondary)
        }
        .padding(.vertical, 3)
        .accessibilityElement(children: .combine)
    }
}

private struct CreatorShotEditorView: View {
    @EnvironmentObject private var store: CreatorCaptureStore
    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var notes = ""

    let projectID: UUID

    init(projectID: UUID, suggestedTitle: String) {
        self.projectID = projectID
        _title = State(initialValue: suggestedTitle)
    }

    var body: some View {
        Form {
            Section("Shot") {
                TextField("Shot title", text: $title)
                    .textInputAutocapitalization(.sentences)
                TextField("Framing, subject, lighting, or reminder", text: $notes, axis: .vertical)
                    .lineLimit(3...7)
            }
        }
        .navigationTitle("Add to Shot List")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Add") {
                    do {
                        _ = try store.addShot(projectID: projectID, title: title, notes: notes)
                        dismiss()
                    } catch {
                        store.errorMessage = error.localizedDescription
                    }
                }
                .disabled(!store.isLibraryAvailable)
            }
        }
        .protectsPrivateCreatorContent()
    }
}

private struct CreatorShotDetailView: View {
    @EnvironmentObject private var store: CreatorCaptureStore
    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var notes: String
    @State private var selectedMedia: [PhotosPickerItem] = []
    @State private var isCameraPresented = false
    @State private var isRAWCameraPresented = false
    @State private var cameraMode: CreatorCameraMode = .photo
    @State private var isPreparingImage = false
    @State private var importTask: Task<Void, Never>?
    @State private var isSuggesting = false
    @State private var suggestionTask: Task<Void, Never>?
    @State private var suggestedNote: String?
    @State private var suggestionRequestID = UUID()
    @State private var activeImportID = UUID()
    @State private var mediaToRemove: CaptureMediaAsset?
    @State private var confirmsShotRemoval = false

    let projectID: UUID
    let shotID: UUID

    init(projectID: UUID, shotID: UUID, initialShot: CaptureShot) {
        self.projectID = projectID
        self.shotID = shotID
        _title = State(initialValue: initialShot.title)
        _notes = State(initialValue: initialShot.notes)
    }

    private var currentShot: CaptureShot? {
        store.shot(projectID: projectID, shotID: shotID)
    }

    private var currentImageURL: URL? {
        currentShot.flatMap(store.imageURL(for:))
    }

    var body: some View {
        Group {
            if let shot = currentShot {
                Form {
                    Section("Shot details") {
                        TextField("Shot title", text: $title)
                            .textInputAutocapitalization(.sentences)
                        TextField("Notes", text: $notes, axis: .vertical)
                            .lineLimit(3...8)
                            .accessibilityHint("Describe framing, subject, lighting, or the intended moment.")
                    }

                    Section("Take or add media") {
                        if shot.mediaAssets.isEmpty {
                            ContentUnavailableView(
                                "No media attached",
                                systemImage: "camera.macro",
                                description: Text("Capture a photo or clip, or select multiple items from Photos.")
                            )
                            .listRowBackground(Color.clear)
                        } else {
                            ForEach(shot.mediaAssets) { media in
                                if let url = store.assetURL(for: media) {
                                    mediaCard(media, url: url, shotTitle: shot.title)
                                } else {
                                    Label("\(media.displayName) is missing. Remove this entry and import it again.", systemImage: "exclamationmark.triangle")
                                        .font(.footnote)
                                        .foregroundStyle(.orange)
                                }
                            }
                        }

                        Button {
                            cameraMode = .photo
                            isCameraPresented = true
                        } label: {
                            Label("Take Photo", systemImage: "camera")
                        }
                        .disabled(isPreparingImage || isSuggesting || !store.isLibraryAvailable || !UIImagePickerController.isSourceTypeAvailable(.camera))

                        Button {
                            isRAWCameraPresented = true
                        } label: {
                            Label("Capture RAW · DNG", systemImage: "camera.aperture")
                        }
                        .disabled(isPreparingImage || isSuggesting || !store.isLibraryAvailable || !UIImagePickerController.isSourceTypeAvailable(.camera))

                        Button {
                            cameraMode = .video
                            isCameraPresented = true
                        } label: {
                            Label("Record a Clip · up to 60 seconds", systemImage: "video.badge.plus")
                        }
                        .disabled(isPreparingImage || isSuggesting || !store.isLibraryAvailable || !UIImagePickerController.isSourceTypeAvailable(.camera))

                        PhotosPicker(
                            selection: $selectedMedia,
                            maxSelectionCount: 20,
                            matching: .any(of: [.images, .videos])
                        ) {
                            Label("Add Photos or Videos", systemImage: "photo.stack")
                        }
                        .disabled(isPreparingImage || isSuggesting || !store.isLibraryAvailable)

                        if isPreparingImage {
                            HStack {
                                ProgressView("Adding selected media…")
                                Spacer()
                                Button("Stop") { cancelImport() }
                                    .disabled(isSuggesting)
                            }
                        }
                    }

                    Section {
                        if isSuggesting {
                            HStack {
                                ProgressView("Preparing on-device suggestion…")
                                Spacer(minLength: 8)
                                Button("Cancel") { cancelSuggestion() }
                            }
                        } else {
                            Button {
                                suggestionTask = Task { await suggestNote() }
                            } label: {
                                Label("Suggest a shot note on device", systemImage: "sparkles")
                            }
                            .disabled(isPreparingImage || currentImageURL == nil || !CreatorImageSuggester.isAvailable)
                        }

                        if let suggestedNote {
                            Text(suggestedNote)
                                .font(.body)
                            Button("Add suggestion to notes") {
                                let existing = notes.trimmingCharacters(in: .whitespacesAndNewlines)
                                notes = existing.isEmpty ? suggestedNote : "\(existing)\n\(suggestedNote)"
                                self.suggestedNote = nil
                            }
                        }

                        if !CreatorImageSuggester.isAvailable {
                            Text("Image suggestions require iOS 27 and an available vision-capable on-device model. You can write shot notes yourself.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } header: {
                        Text("Optional on-device suggestion")
                    } footer: {
                        Text("Suggestions use the first attached image. Review and edit the note; it is added to your shot only when you choose that action and then Save.")
                    }
                }
                .navigationTitle(shot.title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            Button("Delete shot", systemImage: "trash", role: .destructive) {
                                confirmsShotRemoval = true
                            }
                            .disabled(!store.isLibraryAvailable)
                        } label: {
                            Label("Shot actions", systemImage: "ellipsis.circle")
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") { saveDetails() }
                            .fontWeight(.semibold)
                            .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !store.isLibraryAvailable)
                    }
                }
                .onChange(of: selectedMedia) { _, items in
                    guard !items.isEmpty else { return }
                    importTask = Task {
                        await importSelectedMedia(items)
                        selectedMedia = []
                    }
                }
                .sheet(isPresented: $isCameraPresented) {
                    CreatorCameraPicker(mode: cameraMode) { media in
                        isCameraPresented = false
                        guard let media else { return }
                        importTask = Task { await importCapturedMedia(media) }
                    }
                    .ignoresSafeArea()
                }
                .sheet(isPresented: $isRAWCameraPresented) {
                    CreatorRAWCameraView { rawURL, previewJPEG in
                        isRAWCameraPresented = false
                        guard let rawURL else { return }
                        importTask = Task { await importCapturedRAW(rawURL, previewJPEG: previewJPEG) }
                    }
                    .ignoresSafeArea()
                }
                .confirmationDialog(
                    "Remove this private media copy?",
                    isPresented: Binding(
                        get: { mediaToRemove != nil },
                        set: { if !$0 { mediaToRemove = nil } }
                    ),
                    titleVisibility: .visible
                ) {
                    Button("Remove Media", role: .destructive) {
                        guard let mediaToRemove else { return }
                        do {
                            try store.removeCapture(projectID: projectID, shotID: shotID, assetID: mediaToRemove.id)
                        } catch {
                            store.errorMessage = error.localizedDescription
                        }
                        self.mediaToRemove = nil
                    }
                    Button("Cancel", role: .cancel) { mediaToRemove = nil }
                } message: {
                    Text("The source in Photos or Files stays unchanged.")
                }
                .confirmationDialog(
                    "Delete this shot?",
                    isPresented: $confirmsShotRemoval,
                    titleVisibility: .visible
                ) {
                    Button("Delete Shot", role: .destructive) {
                        do {
                            try store.removeShot(projectID: projectID, shotID: shotID)
                            dismiss()
                        } catch {
                            store.errorMessage = error.localizedDescription
                        }
                    }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("This removes the shot and its private media copies from Creator Capture.")
                }
                .onDisappear {
                    activeImportID = UUID()
                    importTask?.cancel()
                    importTask = nil
                    suggestionRequestID = UUID()
                    suggestionTask?.cancel()
                    suggestionTask = nil
                }
                .protectsPrivateCreatorContent()
            } else {
                ContentUnavailableView("Shot unavailable", systemImage: "camera.macro")
            }
        }
    }

    private func saveDetails() {
        do {
            try store.updateShot(projectID: projectID, shotID: shotID, title: title, notes: notes)
        } catch {
            store.errorMessage = error.localizedDescription
        }
    }

    private func mediaCard(_ media: CaptureMediaAsset, url: URL, shotTitle: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if (media.kind == .image || media.kind == .rawImage),
               let previewURL = store.previewURL(for: media),
               let data = try? Data(contentsOf: previewURL),
               let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 360)
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .accessibilityLabel("Photo attached to \(shotTitle)")
            } else if media.kind == .video {
                CreatorVideoPreview(url: url)
                    .frame(height: 250)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .accessibilityLabel("Video clip attached to \(shotTitle)")
            } else if media.kind == .rawImage {
                Label("RAW DNG original", systemImage: "camera.aperture")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 120)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
            }
            HStack(alignment: .firstTextBaseline) {
                Label(
                    media.kind == .rawImage ? "RAW photo" : (media.kind == .image ? "Photo" : "Video clip"),
                    systemImage: media.kind == .rawImage ? "camera.aperture" : (media.kind == .image ? "photo" : "video")
                )
                Spacer()
                Text(ByteCountFormatter.string(fromByteCount: media.byteCount, countStyle: .file))
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            Text(media.displayName)
                .font(.footnote.weight(.medium))
                .lineLimit(2)
            HStack {
                if media.kind == .image {
                    ShareLink(
                        item: SharedCreatorImage(url: url),
                        preview: SharePreview(media.displayName)
                    ) {
                        Label("Share to another app", systemImage: "square.and.arrow.up")
                    }
                } else if media.kind == .rawImage {
                    ShareLink(
                        item: SharedCreatorRAW(url: url),
                        preview: SharePreview(media.displayName)
                    ) {
                        Label("Share DNG with DNG Desk", systemImage: "arrow.up.forward.app")
                    }
                } else {
                    ShareLink(
                        item: SharedCreatorVideo(url: url),
                        preview: SharePreview(media.displayName)
                    ) {
                        Label("Share to another app", systemImage: "square.and.arrow.up")
                    }
                }
                Spacer()
                Button("Remove", role: .destructive) { mediaToRemove = media }
                    .disabled(!store.isLibraryAvailable)
            }
            .font(.footnote)
        }
        .padding(.vertical, 6)
    }

    private func importSelectedMedia(_ items: [PhotosPickerItem]) async {
        let importID = beginImport()
        defer {
            if activeImportID == importID {
                isPreparingImage = false
                importTask = nil
            }
        }
        var added = 0
        var failures: [String] = []
        for item in items {
            guard activeImportID == importID, !Task.isCancelled else { break }
            do {
                let isVideo = item.supportedContentTypes.contains {
                    $0.conforms(to: .movie) || $0.conforms(to: .video)
                }
                if isVideo {
                    guard let movie = try await item.loadTransferable(type: ImportedCreatorMovie.self) else {
                        throw CreatorCaptureError.invalidVideo
                    }
                    defer { try? FileManager.default.removeItem(at: movie.url) }
                    guard activeImportID == importID, !Task.isCancelled else { break }
                    try await store.addVideoCapture(
                        projectID: projectID,
                        shotID: shotID,
                        sourceURL: movie.url,
                        displayName: movie.originalName
                    )
                } else {
                    guard let data = try await item.loadTransferable(type: Data.self), !data.isEmpty else {
                        throw CreatorCaptureError.invalidImage
                    }
                    guard activeImportID == importID, !Task.isCancelled else { break }
                    let prepared = try await CaptureImageProcessor.prepare(data)
                    guard activeImportID == importID, !Task.isCancelled else { break }
                    try store.addPhotoCapture(
                        projectID: projectID,
                        shotID: shotID,
                        jpegData: prepared.jpegData,
                        displayName: "Selected photo"
                    )
                }
                added += 1
            } catch {
                if Task.isCancelled || activeImportID != importID { break }
                failures.append(error.localizedDescription)
            }
        }
        if activeImportID == importID, !failures.isEmpty {
            store.errorMessage = "\(added) item\(added == 1 ? "" : "s") added. Some selected media could not be imported: " + failures.prefix(3).joined(separator: " · ")
        }
    }

    private func importCapturedMedia(_ media: CapturedMedia) async {
        let importID = beginImport()
        defer {
            if activeImportID == importID {
                isPreparingImage = false
                importTask = nil
            }
        }
        do {
            switch media {
            case .photo(let data):
                try await appendPhoto(data, importID: importID, displayName: "Camera photo")
            case .video(let url):
                defer { try? FileManager.default.removeItem(at: url) }
                try await store.addVideoCapture(
                    projectID: projectID,
                    shotID: shotID,
                    sourceURL: url,
                    displayName: "Camera clip"
                )
            }
        } catch {
            guard activeImportID == importID else { return }
            store.errorMessage = error.localizedDescription
        }
    }

    private func importCapturedRAW(_ rawURL: URL, previewJPEG: Data?) async {
        let importID = beginImport()
        defer {
            try? FileManager.default.removeItem(at: rawURL)
            if activeImportID == importID {
                isPreparingImage = false
                importTask = nil
            }
        }
        do {
            try await store.addRAWCapture(
                projectID: projectID,
                shotID: shotID,
                sourceURL: rawURL,
                previewJPEG: previewJPEG
            )
        } catch {
            guard activeImportID == importID else { return }
            store.errorMessage = error.localizedDescription
        }
    }

    private func beginImport() -> UUID {
        let importID = UUID()
        activeImportID = importID
        suggestionRequestID = UUID()
        suggestionTask?.cancel()
        suggestionTask = nil
        suggestedNote = nil
        isPreparingImage = true
        return importID
    }

    private func cancelImport() {
        activeImportID = UUID()
        importTask?.cancel()
        importTask = nil
        suggestionRequestID = UUID()
        suggestionTask?.cancel()
        suggestionTask = nil
        suggestedNote = nil
        isPreparingImage = false
    }

    private func appendPhoto(_ data: Data, importID: UUID, displayName: String) async throws {
        let prepared = try await CaptureImageProcessor.prepare(data)
        guard activeImportID == importID else { return }
        try store.addPhotoCapture(
            projectID: projectID,
            shotID: shotID,
            jpegData: prepared.jpegData,
            displayName: displayName
        )
    }

    private func suggestNote() async {
        guard let imageURL = currentImageURL else { return }
        let requestID = UUID()
        suggestionRequestID = requestID
        isSuggesting = true
        do {
            let note = try await CreatorImageSuggester.suggestSceneNote(imageURL: imageURL)
            guard suggestionRequestID == requestID else { return }
            suggestedNote = note
            isSuggesting = false
            suggestionTask = nil
        } catch {
            guard suggestionRequestID == requestID else { return }
            isSuggesting = false
            suggestionTask = nil
            store.errorMessage = error.localizedDescription
        }
    }

    private func cancelSuggestion() {
        suggestionRequestID = UUID()
        suggestionTask?.cancel()
        suggestionTask = nil
        isSuggesting = false
    }
}

private enum CreatorCameraMode: Equatable {
    case photo
    case video
}

private enum CapturedMedia {
    case photo(Data)
    case video(URL)
}

private struct ImportedCreatorMovie: Transferable, Sendable {
    let url: URL
    let originalName: String

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .movie) { received in
            let suffix = received.file.pathExtension.isEmpty ? "mov" : received.file.pathExtension
            let destination = FileManager.default.temporaryDirectory
                .appending(path: UUID().uuidString)
                .appendingPathExtension(suffix)
            try FileManager.default.copyItem(at: received.file, to: destination)
            return ImportedCreatorMovie(url: destination, originalName: received.file.lastPathComponent)
        }
    }
}

private struct SharedCreatorImage: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .jpeg) { image in
            SentTransferredFile(image.url)
        }
    }
}

private struct SharedCreatorVideo: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .movie) { video in
            SentTransferredFile(video.url)
        }
    }
}

private struct SharedCreatorRAW: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: UTType("com.adobe.raw-image")!) { rawImage in
            SentTransferredFile(rawImage.url)
        }
    }
}

private struct CreatorVideoPreview: View {
    let url: URL
    @State private var player: AVPlayer?

    var body: some View {
        Group {
            if let player {
                VideoPlayer(player: player)
            } else {
                ProgressView("Loading clip…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onAppear { player = AVPlayer(url: url) }
        .onDisappear { player?.pause() }
        .onChange(of: url) { _, newURL in
            player?.pause()
            player = AVPlayer(url: newURL)
        }
    }
}

private struct CreatorCameraPicker: UIViewControllerRepresentable {
    let mode: CreatorCameraMode
    let onCapture: (CapturedMedia?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.mediaTypes = [mode == .photo ? UTType.image.identifier : UTType.movie.identifier]
        picker.cameraCaptureMode = mode == .photo ? .photo : .video
        picker.allowsEditing = false
        if mode == .video {
            picker.videoQuality = .typeMedium
            picker.videoMaximumDuration = 60
        }
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ picker: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(mode: mode, onCapture: onCapture)
    }

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let mode: CreatorCameraMode
        let onCapture: (CapturedMedia?) -> Void

        init(mode: CreatorCameraMode, onCapture: @escaping (CapturedMedia?) -> Void) {
            self.mode = mode
            self.onCapture = onCapture
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            if mode == .photo {
                let image = info[.originalImage] as? UIImage
                onCapture(image?.jpegData(compressionQuality: 0.92).map(CapturedMedia.photo))
            } else if let sourceURL = info[.mediaURL] as? URL {
                let suffix = sourceURL.pathExtension.isEmpty ? "mov" : sourceURL.pathExtension
                let retainedURL = FileManager.default.temporaryDirectory
                    .appending(path: UUID().uuidString)
                    .appendingPathExtension(suffix)
                do {
                    try FileManager.default.copyItem(at: sourceURL, to: retainedURL)
                    try FileManager.default.setAttributes(
                        [.protectionKey: FileProtectionType.complete],
                        ofItemAtPath: retainedURL.path
                    )
                    onCapture(.video(retainedURL))
                } catch {
                    try? FileManager.default.removeItem(at: retainedURL)
                    onCapture(nil)
                }
            } else {
                onCapture(nil)
            }
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onCapture(nil)
        }
    }
}
