import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct CreatorProjectListView: View {
    @EnvironmentObject private var store: CreatorCaptureStore
    @State private var isCreatingProject = false

    var body: some View {
        NavigationStack {
            Group {
                if store.projects.isEmpty {
                    ContentUnavailableView {
                        Label("No shoots yet", systemImage: "camera")
                    } description: {
                        Text("Create a project, build a shot list, then capture or attach a photo to each shot.")
                    } actions: {
                        Button("Create Project") { isCreatingProject = true }
                            .buttonStyle(.borderedProminent)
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
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isCreatingProject = true
                    } label: {
                        Label("New project", systemImage: "plus")
                    }
                    .accessibilityLabel("Create project")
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
    }
}

private struct CreatorProjectDetailView: View {
    @EnvironmentObject private var store: CreatorCaptureStore
    @Environment(\.dismiss) private var dismiss
    @State private var isAddingShot = false
    @State private var isEditingProject = false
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
                        }
                    } header: {
                        Text("Shot list")
                    } footer: {
                        Text("Capture a new photo or choose one image for each shot. Photos stay in this app until you share them.")
                    }
                }
                .listStyle(.insetGrouped)
                .navigationTitle(project.name)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            Button("Edit project", systemImage: "pencil") {
                                isEditingProject = true
                            }
                            if let export = store.csvExport(projectID: project.id) {
                                ShareLink(item: export) {
                                    Label("Share shot list CSV", systemImage: "square.and.arrow.up")
                                }
                            }
                            Button("Delete project", systemImage: "trash", role: .destructive) {
                                confirmsProjectDeletion = true
                            }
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
                .confirmationDialog(
                    "Delete this project and its private image copies?",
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
                    Text("This removes the shot list and Creator Capture's saved image copies. It does not delete Photos originals.")
                }
            } else {
                ContentUnavailableView("Project unavailable", systemImage: "folder.badge.questionmark")
            }
        }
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
            }
        }
    }
}

private struct CreatorShotDetailView: View {
    @EnvironmentObject private var store: CreatorCaptureStore
    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var notes: String
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var isCameraPresented = false
    @State private var isPreparingImage = false
    @State private var isSuggesting = false
    @State private var suggestedNote: String?
    @State private var suggestionRequestID = UUID()
    @State private var activeImportID = UUID()
    @State private var confirmsCaptureRemoval = false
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

                    Section("Capture") {
                        if let imageURL = currentImageURL,
                           let imageData = try? Data(contentsOf: imageURL),
                           let image = UIImage(data: imageData) {
                            VStack(alignment: .leading, spacing: 10) {
                                Image(uiImage: image)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(maxHeight: 360)
                                    .frame(maxWidth: .infinity)
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                                    .accessibilityLabel("Captured photo for \(shot.title)")
                                ShareLink(item: imageURL) {
                                    Label("Share captured photo", systemImage: "square.and.arrow.up")
                                }
                            }
                        } else {
                            ContentUnavailableView(
                                "No photo attached",
                                systemImage: "camera",
                                description: Text("Capture this shot with the camera or select an existing photo.")
                            )
                            .listRowBackground(Color.clear)
                        }

                        Button {
                            isCameraPresented = true
                        } label: {
                            Label(shot.isCaptured ? "Retake Photo" : "Take Photo", systemImage: "camera")
                        }
                        .disabled(isPreparingImage || isSuggesting || !UIImagePickerController.isSourceTypeAvailable(.camera))

                        PhotosPicker(selection: $selectedPhoto, matching: .images) {
                            Label(shot.isCaptured ? "Replace with Photo" : "Choose Photo", systemImage: "photo.on.rectangle")
                        }
                        .disabled(isPreparingImage || isSuggesting)

                        if isPreparingImage {
                            ProgressView("Preparing local photo…")
                        }

                        if shot.isCaptured {
                            Button("Remove Photo", role: .destructive) {
                                confirmsCaptureRemoval = true
                            }
                            .disabled(isPreparingImage || isSuggesting)
                        }
                    }

                    Section {
                        Button {
                            Task { await suggestNote() }
                        } label: {
                            if isSuggesting {
                                Label("Reviewing image…", systemImage: "sparkles")
                            } else {
                                Label("Suggest a shot note on device", systemImage: "sparkles")
                            }
                        }
                        .disabled(isSuggesting || isPreparingImage || currentImageURL == nil || !CreatorImageSuggester.isAvailable)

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
                        Text("Suggestions are editable. Review the image and note before saving.")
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
                        } label: {
                            Label("Shot actions", systemImage: "ellipsis.circle")
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") { saveDetails() }
                            .fontWeight(.semibold)
                            .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                .onChange(of: selectedPhoto) { _, item in
                    guard let item else { return }
                    Task { await importPhoto(item) }
                }
                .sheet(isPresented: $isCameraPresented) {
                    CreatorCameraPicker { data in
                        isCameraPresented = false
                        guard let data else { return }
                        Task { await importImage(data) }
                    }
                    .ignoresSafeArea()
                }
                .confirmationDialog(
                    "Remove the private copy of this photo?",
                    isPresented: $confirmsCaptureRemoval,
                    titleVisibility: .visible
                ) {
                    Button("Remove Photo", role: .destructive) {
                        do {
                            try store.removeCapture(projectID: projectID, shotID: shotID)
                        } catch {
                            store.errorMessage = error.localizedDescription
                        }
                    }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("The original in Photos, if there is one, stays unchanged.")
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
                    Text("This removes the shot and its private image copy from Creator Capture.")
                }
                .onDisappear {
                    activeImportID = UUID()
                    suggestionRequestID = UUID()
                }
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

    private func importPhoto(_ item: PhotosPickerItem) async {
        let importID = beginImport()
        defer {
            if activeImportID == importID { isPreparingImage = false }
        }
        do {
            guard let data = try await item.loadTransferable(type: Data.self) else {
                throw CreatorCaptureError.invalidImage
            }
            guard activeImportID == importID else { return }
            try await prepareAndSave(data, importID: importID)
        } catch {
            guard activeImportID == importID else { return }
            store.errorMessage = error.localizedDescription
        }
    }

    private func importImage(_ data: Data) async {
        let importID = beginImport()
        defer {
            if activeImportID == importID { isPreparingImage = false }
        }
        do {
            try await prepareAndSave(data, importID: importID)
        } catch {
            guard activeImportID == importID else { return }
            store.errorMessage = error.localizedDescription
        }
    }

    private func beginImport() -> UUID {
        let importID = UUID()
        activeImportID = importID
        suggestionRequestID = UUID()
        suggestedNote = nil
        isPreparingImage = true
        return importID
    }

    private func prepareAndSave(_ data: Data, importID: UUID) async throws {
        let prepared = try await CaptureImageProcessor.prepare(data)
        guard activeImportID == importID else { return }
        try store.saveCapture(projectID: projectID, shotID: shotID, jpegData: prepared.jpegData)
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
        } catch {
            guard suggestionRequestID == requestID else { return }
            isSuggesting = false
            store.errorMessage = error.localizedDescription
        }
    }
}

private struct CreatorCameraPicker: UIViewControllerRepresentable {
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
