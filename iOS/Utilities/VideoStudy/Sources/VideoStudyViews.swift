import AVKit
import SwiftUI
import UniformTypeIdentifiers

struct VideoStudyHomeView: View {
    @Environment(VideoStudyStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @State private var showImporter = false
    @State private var noteDraft = ""
    @State private var searchText = ""
    @State private var videoToDelete: StudyVideo?
    @State private var videoToExport: StudyVideo?

    private var filteredVideos: [StudyVideo] {
        guard !searchText.isEmpty else { return store.videos }
        return store.videos.filter { $0.searchableText.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        NavigationStack {
            List {
                if let warning = store.storageWarning {
                    Section("Private storage") {
                        Label(warning, systemImage: "exclamationmark.lock.fill")
                            .foregroundStyle(.orange)
                    }
                }
                if store.isImporting {
                    Section("Import") {
                        Text(store.importStatusMessage ?? "Preparing selected video…")
                        Button(store.isCancellingImport ? "Stopping after current step…" : "Cancel import") {
                            store.cancelImport()
                        }
                        .disabled(store.isCancellingImport)
                    }
                } else if let status = store.importStatusMessage {
                    Section("Import") {
                        Text(status)
                            .foregroundStyle(.secondary)
                    }
                }
                if let video = store.currentVideo {
                    playbackSection(video)
                    notesSection(video)
                } else {
                    Section {
                        ContentUnavailableView {
                            Label("Study a video", systemImage: "captions.bubble")
                        } description: {
                            Text("Import a lesson, interview, or other video you have access to. Use the system player for subtitle choices and style settings, then add notes at specific moments.")
                        } actions: {
                            Button("Choose Video") { showImporter = true }
                                .buttonStyle(.borderedProminent)
                                .disabled(!store.canModifyLibrary)
                        }
                        .frame(maxWidth: .infinity)
                        .listRowBackground(Color.clear)
                    }
                }

                Section("Library · \(filteredVideos.count)") {
                    if filteredVideos.isEmpty {
                        Text(store.videos.isEmpty ? "Your imported videos will appear here." : "No videos match this search.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(filteredVideos) { video in
                            Button {
                                store.open(video)
                                noteDraft = ""
                            } label: {
                                videoRow(video)
                            }
                            .buttonStyle(.plain)
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button(role: .destructive) {
                                    videoToDelete = video
                                } label: {
                                    Label("Delete Copy", systemImage: "trash")
                                }
                                .disabled(!store.canModifyLibrary)
                            }
                        }
                    }
                }

                Section("Spotlight") {
                    Toggle(
                        "Show video titles in Spotlight",
                        isOn: Binding(
                            get: { store.spotlightEnabled },
                            set: { store.setSpotlightEnabled($0) }
                        )
                    )
                    Text("Only video titles are indexed after you turn this on. Notes, playback position, and video files stay out of Spotlight.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Video Study")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Link(destination: URL(string: "https://github.com/IsaiahDupree/EqualizerForMac/blob/115137c/iOS/MarketMap/projects/video-study/STORE-PRIVACY.md")!) {
                        Label("Privacy Policy", systemImage: "hand.raised")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showImporter = true
                    } label: {
                        Label("Import Video", systemImage: "plus")
                    }
                    .disabled(store.isImporting || !store.canModifyLibrary)
                }
            }
            .searchable(text: $searchText, prompt: "Search videos and notes")
            .fileImporter(
                isPresented: $showImporter,
                allowedContentTypes: [.movie, .video],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    guard let url = urls.first else { return }
                    Task { await store.importVideo(from: url) }
                case .failure(let error):
                    store.errorMessage = error.localizedDescription
                }
            }
            .confirmationDialog(
                "Delete the imported copy?",
                isPresented: Binding(
                    get: { videoToDelete != nil },
                    set: { if !$0 { videoToDelete = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("Delete Copy", role: .destructive) {
                    if let videoToDelete { store.deleteVideoCopy(videoToDelete) }
                    videoToDelete = nil
                }
                Button("Cancel", role: .cancel) { videoToDelete = nil }
            } message: {
                Text("This removes only Video Study's private copy and its notes. The original file remains unchanged.")
            }
            .alert(
                "Video Study",
                isPresented: Binding(
                    get: { store.errorMessage != nil },
                    set: { if !$0 { store.errorMessage = nil } }
                )
            ) {
                Button("OK") { store.errorMessage = nil }
            } message: {
                Text(store.errorMessage ?? "")
            }
            .onChange(of: scenePhase) { _, phase in
                if phase != .active { store.saveProgress() }
            }
            .sheet(item: $videoToExport) { video in
                VideoStudyExportReviewView(
                    videoTitle: video.title,
                    noteCount: video.notes.count,
                    text: store.markdownExport(for: video)
                )
            }
            .protectsVideoStudyContent()
        }
    }

    private func playbackSection(_ video: StudyVideo) -> some View {
        Section("Now studying") {
            VStack(alignment: .leading, spacing: 12) {
                NativeStudyPlayer(player: store.player)
                    .frame(maxWidth: .infinity)
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .accessibilityLabel("Video player for \(video.title)")

                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(video.title).font(.headline)
                        Text("\(VideoStudyFormatting.duration(video.duration)) · \(video.sourceFilename)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                    Spacer(minLength: 8)
                    Button {
                        videoToExport = video
                    } label: {
                        Label("Review notes export", systemImage: "square.and.arrow.up")
                            .labelStyle(.iconOnly)
                    }
                    .accessibilityLabel("Review and export study notes for \(video.title)")
                }

                Label("Use the player's subtitle menu for available captions and caption styles. Generated subtitles depend on device, language, region, and media support; Video Study does not receive a transcript.", systemImage: "captions.bubble")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                HStack(spacing: 10) {
                    Text(VideoStudyFormatting.timestamp(store.currentTime))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("Current position \(VideoStudyFormatting.timestamp(store.currentTime))")
                    TextField("Note at this moment", text: $noteDraft, axis: .vertical)
                        .lineLimit(1...3)
                        .textFieldStyle(.roundedBorder)
                        .submitLabel(.done)
                        .accessibilityLabel("Study note at the current video position")
                    Button {
                        if store.addNote(noteDraft) {
                            noteDraft = ""
                        }
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title2)
                    }
                    .disabled(noteDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !store.canModifyLibrary)
                    .accessibilityLabel("Add note at current video position")
                }
            }
            .padding(.vertical, 6)
        }
    }

    private func notesSection(_ video: StudyVideo) -> some View {
        Section("Study notes · \(video.notes.count)") {
            if video.notes.isEmpty {
                Text("Add a note while watching to save the current timestamp.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(video.notes.sorted { $0.seconds < $1.seconds }) { note in
                    Button {
                        store.seek(to: note.seconds)
                    } label: {
                        HStack(alignment: .top, spacing: 12) {
                            Text(VideoStudyFormatting.timestamp(note.seconds))
                                .font(.caption.monospacedDigit().weight(.semibold))
                                .foregroundStyle(.tint)
                            Text(note.text)
                                .font(.body)
                                .foregroundStyle(.primary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Jump to note at \(VideoStudyFormatting.timestamp(note.seconds)): \(note.text)")
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) {
                            store.deleteNote(note, from: video.id)
                        } label: {
                            Label("Delete Note", systemImage: "trash")
                        }
                        .disabled(!store.canModifyLibrary)
                    }
                }
            }
        }
    }

    private func videoRow(_ video: StudyVideo) -> some View {
        HStack(spacing: 12) {
            Image(systemName: store.currentVideoID == video.id ? "play.rectangle.fill" : "play.rectangle")
                .font(.title2)
                .foregroundStyle(.tint)
                .frame(width: 34)
            VStack(alignment: .leading, spacing: 3) {
                Text(video.title).font(.headline).lineLimit(1)
                Text("\(VideoStudyFormatting.duration(video.duration)) · \(video.notes.count) notes")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if video.lastPosition > 0 {
                    Text("Resume at \(VideoStudyFormatting.timestamp(video.lastPosition))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if store.currentVideoID == video.id {
                Image(systemName: "waveform")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens and resumes this imported video")
    }
}

private struct NativeStudyPlayer: UIViewControllerRepresentable {
    let player: AVPlayer

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        controller.player = player
        controller.showsPlaybackControls = true
        controller.videoGravity = .resizeAspect
        controller.updatesNowPlayingInfoCenter = true
        return controller
    }

    func updateUIViewController(_ controller: AVPlayerViewController, context: Context) {
        if controller.player !== player {
            controller.player = player
        }
    }
}
