import SwiftUI
import UniformTypeIdentifiers

struct SpokenStudyLibraryView: View {
    @Environment(SpokenStudyStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @State private var showingAudioImporter = false
    @State private var selectedTrackID: UUID?
    @State private var trackToRemove: SpokenTrack?
    @State private var searchText = ""
    @State private var favoritesOnly = false

    private let background = Color(red: 0.055, green: 0.065, blue: 0.095)
    private let panel = Color(red: 0.105, green: 0.12, blue: 0.16)
    private let accent = Color(red: 0.45, green: 0.83, blue: 0.78)

    private var selectedTrackBinding: Binding<SpokenTrack?> {
        Binding(
            get: { selectedTrackID.flatMap { store.track(id: $0) } },
            set: { selectedTrackID = $0?.id }
        )
    }

    private var visibleTracks: [SpokenTrack] {
        store.matchingTracks(for: searchText, favoritesOnly: favoritesOnly)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                background.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 17) {
                        hero
                        importCard
                        if let currentTrack = store.player.currentTrack {
                            nowPlayingCard(currentTrack)
                        }
                        searchCard
                        libraryCard
                        privacyCard
                    }
                    .padding(.horizontal, 17)
                    .padding(.top, 12)
                    .padding(.bottom, 35)
                }
            }
            .navigationTitle("Spoken Study")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Link(destination: URL(string: "https://github.com/IsaiahDupree/EqualizerForMac/blob/115137c/iOS/MarketMap/projects/spoken-study/STORE-PRIVACY.md")!) {
                        Label("Privacy Policy", systemImage: "hand.raised")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingAudioImporter = true } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Import audio files")
                    .disabled(!store.canWriteLibrary || store.isImporting)
                }
            }
            .fileImporter(
                isPresented: $showingAudioImporter,
                allowedContentTypes: [.audio],
                allowsMultipleSelection: true
            ) { result in
                switch result {
                case .success(let urls): Task { await store.importAudio(from: urls) }
                case .failure(let error):
                    if (error as NSError).code != NSUserCancelledError { store.errorMessage = error.localizedDescription }
                }
            }
            .sheet(item: selectedTrackBinding) { track in
                SpokenStudyDetailView(trackID: track.id)
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
            }
            .confirmationDialog(
                "Remove \(trackToRemove?.title ?? "audio") from your library?",
                isPresented: Binding(
                    get: { trackToRemove != nil },
                    set: { if !$0 { trackToRemove = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("Remove private copy", role: .destructive) {
                    if let trackToRemove {
                        do { try store.remove(trackToRemove) }
                        catch { store.errorMessage = error.localizedDescription }
                    }
                    trackToRemove = nil
                }
                Button("Cancel", role: .cancel) { trackToRemove = nil }
            } message: {
                Text("This removes the copy stored by Spoken Study. The original file you selected remains where it is.")
            }
            .alert(
                "Spoken Study",
                isPresented: Binding(
                    get: { store.errorMessage != nil || store.player.errorMessage != nil },
                    set: { if !$0 { store.errorMessage = nil; store.player.errorMessage = nil } }
                )
            ) {
                Button("OK", role: .cancel) { store.errorMessage = nil; store.player.errorMessage = nil }
            } message: {
                Text(store.errorMessage ?? store.player.errorMessage ?? "")
            }
            .onChange(of: scenePhase) { _, phase in
                if phase != .active { store.persistCurrentPosition() }
            }
            .preferredColorScheme(.dark)
        }
        .protectsSpokenStudyContent()
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("SPOKEN STUDY")
                        .font(.system(.caption2, design: .rounded, weight: .bold))
                        .tracking(2.3)
                        .foregroundStyle(accent)
                    Text("Listen closer.\nPick up where you left off.")
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                        .tracking(-0.7)
                        .foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Image(systemName: "text.book.closed.fill")
                    .font(.system(size: 25, weight: .medium))
                    .foregroundStyle(accent)
                    .frame(width: 59, height: 59)
                    .background(accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 19))
            }
            Text("A local player for lectures, interviews, podcasts, and audiobooks you choose. Import a transcript to search it and jump straight to a passage.")
                .font(.system(.footnote, design: .rounded))
                .foregroundStyle(.white.opacity(0.68))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 3)
    }

    private var importCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Bring your own listening material", systemImage: "lock.shield")
                .font(.system(.subheadline, design: .rounded, weight: .semibold))
                .foregroundStyle(.white)
            Text("Choose audio files you own or have permission to use. Add a WebVTT, SRT, or plain-text transcript when you have one.")
                .font(.system(.caption, design: .rounded))
                .foregroundStyle(.white.opacity(0.64))
                .fixedSize(horizontal: false, vertical: true)
            Button { showingAudioImporter = true } label: {
                Label(store.isImporting ? "Importing…" : "Choose audio files", systemImage: "folder.badge.plus")
                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .foregroundStyle(Color(red: 0.04, green: 0.11, blue: 0.12))
                    .background(accent, in: RoundedRectangle(cornerRadius: 14))
            }
            .disabled(store.isImporting || !store.canWriteLibrary)
            if !store.canWriteLibrary, let warning = store.libraryStorageMessage {
                Label("Library is read-only. \(warning)", systemImage: "lock.trianglebadge.exclamationmark")
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if store.isImporting {
                HStack {
                    Text(store.importStatus ?? "Importing selected audio…")
                    Spacer()
                    Button("Stop") { store.cancelImport() }
                        .disabled(store.isCancellingImport)
                }
                .font(.system(.caption, design: .rounded, weight: .medium))
                .foregroundStyle(.white.opacity(0.67))
            } else if let importStatus = store.importStatus {
                Text(importStatus)
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(.white.opacity(0.58))
            }
        }
        .padding(15)
        .background(panel, in: RoundedRectangle(cornerRadius: 19))
    }

    private var searchCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 9) {
                Image(systemName: "magnifyingglass").foregroundStyle(accent)
                TextField("Search title, transcript, bookmark, or note", text: $searchText)
                    .font(.system(.caption, design: .rounded))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .accessibilityLabel("Search the local library, transcripts, bookmarks, and notes")
                if !searchText.isEmpty {
                    Button { searchText = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.white.opacity(0.5))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear search")
                }
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 10)
            .background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 12))

            Button { favoritesOnly.toggle() } label: {
                Label(favoritesOnly ? "Showing favorites" : "Show favorites", systemImage: favoritesOnly ? "star.fill" : "star")
                    .font(.system(.caption, design: .rounded, weight: .semibold))
                    .foregroundStyle(favoritesOnly ? Color.black : .white.opacity(0.8))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(favoritesOnly ? accent : .white.opacity(0.07), in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(12)
        .background(panel.opacity(0.75), in: RoundedRectangle(cornerRadius: 16))
    }

    private var libraryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("YOUR LIBRARY")
                    .font(.system(.caption2, design: .rounded, weight: .bold))
                    .tracking(1.8)
                    .foregroundStyle(accent)
                Spacer()
                Text(searchText.isEmpty && !favoritesOnly ? "\(store.tracks.count) items" : "\(visibleTracks.count) of \(store.tracks.count)")
                    .font(.system(.caption2, design: .rounded, weight: .medium))
                    .foregroundStyle(.white.opacity(0.55))
            }
            if visibleTracks.isEmpty {
                ContentUnavailableView(
                    store.tracks.isEmpty ? "Your listening shelf starts here" : "No matches found",
                    systemImage: store.tracks.isEmpty ? "headphones" : "magnifyingglass",
                    description: Text(store.tracks.isEmpty ? "Import an audio file to begin. Your files stay in this app." : "Try another title, transcript phrase, bookmark, or note.")
                )
                .foregroundStyle(.white.opacity(0.66))
                .padding(.vertical, 12)
            } else {
                ForEach(visibleTracks) { item in
                    libraryRow(item)
                    if item.id != visibleTracks.last?.id { Divider().overlay(.white.opacity(0.08)) }
                }
            }
        }
        .padding(14)
        .background(panel, in: RoundedRectangle(cornerRadius: 19))
    }

    private func libraryRow(_ item: SpokenTrack) -> some View {
        HStack(spacing: 10) {
            Button { selectedTrackID = item.id } label: {
                HStack(spacing: 11) {
                    Image(systemName: "waveform")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(accent)
                        .frame(width: 39, height: 39)
                        .background(accent.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.title)
                            .font(.system(.footnote, design: .rounded, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text(rowSubtitle(item))
                            .font(.system(.caption2, design: .rounded))
                            .foregroundStyle(.white.opacity(0.58))
                            .lineLimit(1)
                        if !item.transcriptCues.isEmpty {
                            Text("Transcript · \(item.transcriptCues.count) cues")
                                .font(.system(.caption2, design: .rounded, weight: .medium))
                                .foregroundStyle(accent.opacity(0.88))
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(item.title), \(rowSubtitle(item))")
            .accessibilityHint("Opens transcript, notes, and listening controls")

            Button {
                Task { await store.togglePlayback(trackID: item.id) }
            } label: {
                Image(systemName: store.player.currentTrack?.id == item.id && store.player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Color.black)
                    .frame(width: 34, height: 34)
                    .background(accent, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(store.player.currentTrack?.id == item.id && store.player.isPlaying ? "Pause \(item.title)" : "Play \(item.title)")
            .disabled(store.audioURL(for: item) == nil)

            Menu {
                Button {
                    store.toggleFavorite(trackID: item.id)
                } label: {
                    Label(item.isFavorite ? "Remove favorite" : "Add favorite", systemImage: item.isFavorite ? "star.slash" : "star")
                }
                Button(role: .destructive) { trackToRemove = item } label: {
                    Label("Remove private copy", systemImage: "trash")
                }
                .disabled(!store.canWriteLibrary)
            } label: {
                Image(systemName: item.isFavorite ? "star.fill" : "ellipsis")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(item.isFavorite ? accent : .white.opacity(0.62))
                    .frame(width: 28, height: 34)
            }
            .disabled(!store.canWriteLibrary)
            .accessibilityLabel(item.isFavorite ? "Favorite track actions" : "Track actions")
        }
        .padding(.vertical, 5)
    }

    private func nowPlayingCard(_ item: SpokenTrack) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Image(systemName: "waveform.circle.fill").foregroundStyle(accent)
                Text("NOW LISTENING")
                    .font(.system(.caption2, design: .rounded, weight: .bold))
                    .tracking(1.6)
                    .foregroundStyle(accent)
                Spacer()
                Text("\(Int(store.player.playbackRate * 100))%")
                    .font(.system(.caption2, design: .rounded, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.64))
            }
            HStack(alignment: .center) {
                Button { selectedTrackID = item.id } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.title).font(.system(.footnote, design: .rounded, weight: .semibold)).foregroundStyle(.white).lineLimit(1)
                        Text("\(SpokenStudyStore.timeString(store.player.currentTime)) / \(SpokenStudyStore.timeString(store.player.duration))")
                            .font(.system(.caption2, design: .monospaced)).foregroundStyle(.white.opacity(0.58))
                    }
                }
                .buttonStyle(.plain)
                Spacer()
                Button { store.player.skip(by: -15) } label: { Image(systemName: "gobackward.15") }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Back 15 seconds")
                Button {
                    Task { await store.togglePlayback(trackID: item.id) }
                } label: {
                    Image(systemName: store.player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.black)
                        .frame(width: 35, height: 35)
                        .background(accent, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(store.player.isPlaying ? "Pause playback" : "Resume playback")
                Button { store.player.skip(by: 30) } label: { Image(systemName: "goforward.30") }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Forward 30 seconds")
            }
            Slider(
                value: Binding(get: { store.player.currentTime }, set: { store.player.seek(to: $0) }),
                in: 0...max(store.player.duration, 1)
            )
            .tint(accent)
            .accessibilityLabel("Listening position")
        }
        .foregroundStyle(.white)
        .padding(14)
        .background(LinearGradient(colors: [panel, Color(red: 0.10, green: 0.19, blue: 0.19)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 18))
    }

    private var privacyCard: some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: "iphone.and.arrow.forward").foregroundStyle(accent)
            Text("Audio, transcripts, notes, and bookmarks stay in this app and are marked to be excluded from device backups. Spoken Study only plays files you import; it cannot control audio from other apps.")
                .font(.system(.caption2, design: .rounded))
                .foregroundStyle(.white.opacity(0.55))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 3)
    }

    private func rowSubtitle(_ item: SpokenTrack) -> String {
        guard store.audioURL(for: item) != nil else { return "Private audio copy unavailable · notes remain available" }
        let duration = SpokenStudyStore.timeString(item.duration)
        let resume = item.lastPosition > 2 ? " · resume \(SpokenStudyStore.timeString(item.lastPosition))" : ""
        return "\(item.source.isEmpty ? "Imported audio" : item.source) · \(duration)\(resume)"
    }
}

private struct SpokenStudyDetailView: View {
    @Environment(SpokenStudyStore.self) private var store
    let trackID: UUID

    @State private var notesDraft = ""
    @State private var sourceDraft = ""
    @State private var transcriptSearch = ""
    @State private var showingTranscriptEditor = false
    @State private var showingTranscriptImporter = false
    @State private var showingExportPreview = false
    @State private var showingBookmarkPrompt = false
    @State private var bookmarkTitle = ""

    private var item: SpokenTrack? { store.track(id: trackID) }
    private var player: SpokenPlayer { store.player }
    private var cues: [SpokenTranscriptCue] {
        guard let item else { return [] }
        let terms = transcriptSearch.trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: \.isWhitespace).map(String.init)
        guard !terms.isEmpty else { return item.transcriptCues }
        return item.transcriptCues.filter { cue in
            terms.allSatisfy { cue.text.localizedStandardContains($0) }
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.055, green: 0.065, blue: 0.095).ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if let item {
                            header(item)
                            playbackPanel(item)
                            bookmarkPanel(item)
                            transcriptPanel(item)
                            SpokenStudyBriefPanel(trackID: item.id, savedBrief: item.studyBrief)
                            notesPanel
                            exportButton
                        } else {
                            ContentUnavailableView("Audio removed", systemImage: "waveform", description: Text("This item is no longer in your listening library."))
                                .foregroundStyle(.white)
                        }
                    }
                    .padding(17)
                    .padding(.bottom, 28)
                }
            }
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("LISTENING NOTES")
                        .font(.system(.caption2, design: .rounded, weight: .bold))
                        .tracking(1.8)
                        .foregroundStyle(Color(red: 0.45, green: 0.83, blue: 0.78))
                }
            }
            .fileImporter(
                isPresented: $showingTranscriptImporter,
                allowedContentTypes: Self.transcriptTypes,
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    guard let url = urls.first else { return }
                    Task {
                        do { try await store.importTranscript(from: url, for: trackID) }
                        catch { store.errorMessage = error.localizedDescription }
                    }
                case .failure(let error):
                    if (error as NSError).code != NSUserCancelledError { store.errorMessage = error.localizedDescription }
                }
            }
            .sheet(isPresented: $showingTranscriptEditor) {
                if let item {
                    TranscriptEditorSheet(initialText: item.transcriptText) { text in
                        store.saveTranscript(trackID: trackID, text: text)
                    }
                }
            }
            .sheet(isPresented: $showingExportPreview) {
                if let item {
                    SpokenStudyExportPreview(title: item.title, text: store.exportText(for: item))
                }
            }
            .alert("Save a listening bookmark", isPresented: $showingBookmarkPrompt) {
                TextField("Moment label", text: $bookmarkTitle)
                Button("Save bookmark") {
                    store.addBookmark(trackID: trackID, title: bookmarkTitle)
                    bookmarkTitle = ""
                }
                Button("Cancel", role: .cancel) { bookmarkTitle = "" }
            } message: {
                Text("The current playback time is saved with this label.")
            }
            .onAppear {
                notesDraft = item?.notes ?? ""
                sourceDraft = item?.source ?? ""
            }
            .onChange(of: item?.notes) { _, value in notesDraft = value ?? "" }
            .onChange(of: item?.source) { _, value in sourceDraft = value ?? "" }
            .preferredColorScheme(.dark)
        }
        .protectsSpokenStudyContent()
    }

    private static var transcriptTypes: [UTType] {
        [
            .plainText,
            UTType(filenameExtension: "vtt") ?? .plainText,
            UTType(filenameExtension: "srt") ?? .plainText
        ]
    }

    private func header(_ item: SpokenTrack) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(item.title)
                .font(.system(.title2, design: .rounded, weight: .bold))
                .tracking(-0.5)
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
            Text("\(item.source.isEmpty ? "Imported audio" : item.source) · \(SpokenStudyStore.timeString(item.duration))")
                .font(.system(.caption, design: .rounded))
                .foregroundStyle(.white.opacity(0.56))
            HStack(spacing: 8) {
                TextField("Source, speaker, or series", text: $sourceDraft)
                    .font(.system(.caption, design: .rounded))
                    .textFieldStyle(.roundedBorder)
                    .disabled(!store.canWriteLibrary)
                    .onSubmit { store.saveSource(trackID: trackID, source: sourceDraft) }
                Button {
                    store.saveSource(trackID: trackID, source: sourceDraft)
                } label: {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(Color(red: 0.45, green: 0.83, blue: 0.78))
                }
                .accessibilityLabel("Save source name")
                .disabled(!store.canWriteLibrary)
            }
        }
    }

    private func playbackPanel(_ item: SpokenTrack) -> some View {
        let isLoaded = player.currentTrack?.id == trackID
        let hasAudio = store.audioURL(for: item) != nil
        return VStack(spacing: 13) {
            if !hasAudio {
                Label("Private audio copy is missing. Notes and transcript remain available; import the original audio again to listen.", systemImage: "exclamationmark.triangle")
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Slider(
                value: Binding(get: { player.currentTrack?.id == trackID ? player.currentTime : item.lastPosition }, set: { value in
                    if player.currentTrack?.id == trackID { player.seek(to: value) }
                }),
                in: 0...max(item.duration, 1)
            )
            .tint(Color(red: 0.45, green: 0.83, blue: 0.78))
            .accessibilityLabel("Playback position")
            HStack {
                Text(SpokenStudyStore.timeString(player.currentTrack?.id == trackID ? player.currentTime : item.lastPosition))
                Spacer()
                Text(SpokenStudyStore.timeString(item.duration))
            }
            .font(.system(.caption2, design: .monospaced))
            .foregroundStyle(.white.opacity(0.55))
            HStack(spacing: 28) {
                Button { if isLoaded { player.skip(by: -15) } } label: { Image(systemName: "gobackward.15").font(.system(size: 23)) }
                    .accessibilityLabel("Back 15 seconds")
                    .disabled(!isLoaded)
                Button {
                    Task { await store.togglePlayback(trackID: trackID) }
                } label: {
                    Image(systemName: player.currentTrack?.id == trackID && player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(Color.black)
                        .frame(width: 56, height: 56)
                        .background(Color(red: 0.45, green: 0.83, blue: 0.78), in: Circle())
                }
                .accessibilityLabel(player.currentTrack?.id == trackID && player.isPlaying ? "Pause" : "Play")
                .disabled(!hasAudio)
                Button { if isLoaded { player.skip(by: 30) } } label: { Image(systemName: "goforward.30").font(.system(size: 23)) }
                    .accessibilityLabel("Forward 30 seconds")
                    .disabled(!isLoaded)
            }
            Menu {
                ForEach(SpokenPlayer.supportedRates, id: \.self) { rate in
                    Button("\(Int(rate * 100))%\(abs(player.playbackRate - rate) < 0.001 ? " · Current" : "")") {
                        player.setPlaybackRate(rate)
                    }
                }
            } label: {
                Label("Playback speed · \(Int(player.playbackRate * 100))%", systemImage: "speedometer")
                    .font(.system(.caption, design: .rounded, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.84))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(.white.opacity(0.07), in: Capsule())
            }
            Button {
                bookmarkTitle = ""
                showingBookmarkPrompt = true
            } label: {
                Label("Bookmark this moment", systemImage: "bookmark")
                    .font(.system(.caption, design: .rounded, weight: .semibold))
                    .foregroundStyle(Color(red: 0.45, green: 0.83, blue: 0.78))
            }
            .padding(.top, 2)
            .disabled(!store.canWriteLibrary)
        }
        .padding(15)
        .background(Color(red: 0.105, green: 0.12, blue: 0.16), in: RoundedRectangle(cornerRadius: 18))
    }

    private func bookmarkPanel(_ item: SpokenTrack) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                sectionTitle("BOOKMARKS", symbol: "bookmark.fill")
                Spacer()
                Text("\(item.bookmarks.count)")
                    .font(.system(.caption2, design: .rounded))
                    .foregroundStyle(.white.opacity(0.55))
            }
            if item.bookmarks.isEmpty {
                Text("Save a moment while listening to return to it later.")
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(.white.opacity(0.55))
            } else {
                ForEach(item.bookmarks.sorted { $0.seconds < $1.seconds }) { bookmark in
                    HStack(spacing: 8) {
                        Button {
                            if player.currentTrack?.id != trackID {
                                Task {
                                    await store.startPlayback(trackID: trackID)
                                    guard player.currentTrack?.id == trackID else { return }
                                    player.seek(to: bookmark.seconds)
                                    if !player.isPlaying { await player.play() }
                                }
                            } else if !player.isPlaying {
                                player.seek(to: bookmark.seconds)
                                Task { await player.play() }
                            } else {
                                player.seek(to: bookmark.seconds)
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Text(SpokenStudyStore.timeString(bookmark.seconds))
                                    .font(.system(.caption2, design: .monospaced))
                                    .foregroundStyle(Color(red: 0.45, green: 0.83, blue: 0.78))
                                Text(bookmark.title)
                                    .font(.system(.caption, design: .rounded, weight: .medium))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                Spacer(minLength: 0)
                                Image(systemName: "play.circle.fill").foregroundStyle(.white.opacity(0.65))
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Play bookmark \(bookmark.title) at \(SpokenStudyStore.timeString(bookmark.seconds))")
                        .disabled(store.audioURL(for: item) == nil)
                        Button(role: .destructive) {
                            store.removeBookmark(trackID: trackID, bookmarkID: bookmark.id)
                        } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.white.opacity(0.42)) }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Remove bookmark \(bookmark.title)")
                            .disabled(!store.canWriteLibrary)
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .padding(13)
        .background(Color(red: 0.09, green: 0.105, blue: 0.14), in: RoundedRectangle(cornerRadius: 16))
    }

    private func transcriptPanel(_ item: SpokenTrack) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                sectionTitle("TRANSCRIPT", symbol: "text.quote")
                Spacer()
                Menu {
                    Button { showingTranscriptImporter = true } label: { Label("Import .vtt, .srt, or .txt", systemImage: "doc.badge.plus") }
                        .disabled(!store.canWriteLibrary)
                    Button { showingTranscriptEditor = true } label: { Label("Paste or edit transcript", systemImage: "square.and.pencil") }
                        .disabled(!store.canWriteLibrary)
                    if !item.transcriptText.isEmpty {
                        Button { showingExportPreview = true } label: { Label("Review and export", systemImage: "square.and.arrow.up") }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: 17))
                        .foregroundStyle(.white.opacity(0.8))
                }
                .accessibilityLabel("Transcript actions")
            }
            if item.transcriptText.isEmpty {
                Text("Import a WebVTT or SRT file to jump between timed transcript cues, or paste plain text for local search.")
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(.white.opacity(0.58))
                    .fixedSize(horizontal: false, vertical: true)
                Button { showingTranscriptImporter = true } label: {
                    Label("Import transcript", systemImage: "doc.text.magnifyingglass")
                        .font(.system(.caption, design: .rounded, weight: .semibold))
                        .foregroundStyle(Color(red: 0.45, green: 0.83, blue: 0.78))
                }
                .disabled(!store.canWriteLibrary)
            } else {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.white.opacity(0.5))
                    TextField("Search this transcript", text: $transcriptSearch)
                        .font(.system(.caption, design: .rounded))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    if !transcriptSearch.isEmpty {
                        Button { transcriptSearch = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.white.opacity(0.45)) }
                            .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 9)
                .background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 11))
                HStack {
                    Text("\(item.transcriptCues.count) cues")
                    Spacer()
                    Text(transcriptSearch.isEmpty ? "Tap a timed line to play from there" : "\(cues.count) matches")
                }
                .font(.system(.caption2, design: .rounded))
                .foregroundStyle(.white.opacity(0.48))
                if cues.isEmpty {
                    Text("No transcript lines match that search.")
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(.white.opacity(0.55))
                } else {
                    ForEach(cues.prefix(180)) { cue in
                        Button {
                            Task {
                                if player.currentTrack?.id != trackID {
                                    await store.startPlayback(trackID: trackID)
                                }
                                guard player.currentTrack?.id == trackID else { return }
                                player.seek(to: cue.startSeconds)
                                if !player.isPlaying { await player.play() }
                            }
                        } label: {
                            HStack(alignment: .top, spacing: 9) {
                                Text(SpokenStudyStore.timeString(cue.startSeconds))
                                    .font(.system(.caption2, design: .monospaced))
                                    .foregroundStyle(Color(red: 0.45, green: 0.83, blue: 0.78))
                                    .frame(width: 42, alignment: .leading)
                                Text(cue.text)
                                    .font(.system(.caption, design: .rounded))
                                    .foregroundStyle(.white.opacity(0.82))
                                    .multilineTextAlignment(.leading)
                                Spacer(minLength: 0)
                            }
                            .padding(.vertical, 5)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("At \(SpokenStudyStore.timeString(cue.startSeconds)): \(cue.text)")
                        .accessibilityHint("Seeks playback to this transcript cue")
                    }
                    if cues.count > 180 {
                        Text("Showing the first 180 matches. Refine the search to narrow the list.")
                            .font(.system(.caption2, design: .rounded))
                            .foregroundStyle(.white.opacity(0.48))
                    }
                }
            }
        }
        .padding(13)
        .background(Color(red: 0.09, green: 0.105, blue: 0.14), in: RoundedRectangle(cornerRadius: 16))
    }

    private var notesPanel: some View {
        VStack(alignment: .leading, spacing: 9) {
            sectionTitle("LISTENING NOTES", symbol: "pencil.and.list.clipboard")
            TextEditor(text: $notesDraft)
                .font(.system(.caption, design: .rounded))
                .scrollContentBackground(.hidden)
                .foregroundStyle(.white)
                .frame(minHeight: 85)
                .padding(8)
                .background(.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 11))
                .accessibilityLabel("Listening notes")
            Button {
                store.saveNotes(trackID: trackID, notes: notesDraft)
            } label: {
                Label("Save notes", systemImage: "checkmark")
                    .font(.system(.caption, design: .rounded, weight: .semibold))
            }
            .buttonStyle(.bordered)
            .tint(Color(red: 0.45, green: 0.83, blue: 0.78))
            .disabled(!store.canWriteLibrary)
        }
        .padding(13)
        .background(Color(red: 0.09, green: 0.105, blue: 0.14), in: RoundedRectangle(cornerRadius: 16))
    }

    private var exportButton: some View {
        Button {
            showingExportPreview = true
        } label: {
            Label("Export notes and transcript", systemImage: "square.and.arrow.up")
                .font(.system(.caption, design: .rounded, weight: .semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
        }
        .buttonStyle(.bordered)
        .tint(Color(red: 0.45, green: 0.83, blue: 0.78))
    }

    private func sectionTitle(_ title: String, symbol: String) -> some View {
        Label(title, systemImage: symbol)
            .font(.system(.caption2, design: .rounded, weight: .bold))
            .tracking(1.4)
            .foregroundStyle(Color(red: 0.45, green: 0.83, blue: 0.78))
    }
}

private struct SpokenStudyBriefPanel: View {
    @Environment(SpokenStudyStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    let trackID: UUID
    let savedBrief: String?

    @State private var draft: String
    @State private var hasGeneratedDraft = false
    @State private var isGenerating = false
    @State private var errorMessage: String?
    @State private var generationTask: Task<Void, Never>?

    init(trackID: UUID, savedBrief: String?) {
        self.trackID = trackID
        self.savedBrief = savedBrief
        _draft = State(initialValue: savedBrief ?? "")
    }

    private var track: SpokenTrack? { store.track(id: trackID) }
    private var hasTranscript: Bool { !(track?.transcriptText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true) }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            Label("ON-DEVICE STUDY GUIDE", systemImage: "sparkles")
                .font(.system(.caption2, design: .rounded, weight: .bold))
                .tracking(1.4)
                .foregroundStyle(Color(red: 0.45, green: 0.83, blue: 0.78))
            Text("Create a reviewable outline from this supplied transcript. Generation uses Apple's on-device model; it does not send audio or text to a cloud service.")
                .font(.system(.caption, design: .rounded))
                .foregroundStyle(.white.opacity(0.58))
                .fixedSize(horizontal: false, vertical: true)
            if draft.isEmpty {
                if isGenerating {
                    HStack(spacing: 10) {
                        ProgressView().tint(.white)
                        Text("Preparing a study guide on this device…")
                            .font(.system(.caption, design: .rounded))
                            .foregroundStyle(.white.opacity(0.74))
                    }
                } else if !hasTranscript {
                    Label("Import or paste a transcript to use study guide generation.", systemImage: "text.badge.plus")
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(.white.opacity(0.58))
                } else if !SpokenStudySummarizer.isAvailable {
                    Label(SpokenStudySummarizer.availabilityMessage, systemImage: "info.circle")
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(.white.opacity(0.58))
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                TextEditor(text: $draft)
                    .font(.system(.caption, design: .rounded))
                    .scrollContentBackground(.hidden)
                    .foregroundStyle(.white)
                    .frame(minHeight: 170)
                    .padding(8)
                    .background(.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 11))
                    .accessibilityLabel("Editable study guide")
                    .disabled(isGenerating)
                Text(hasGeneratedDraft ? "Generated draft · check every point against the transcript before keeping it." : "Saved locally · edit this guide and save your changes.")
                    .font(.system(.caption2, design: .rounded))
                    .foregroundStyle(.white.opacity(0.52))
            }
            if let errorMessage {
                Text(errorMessage)
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                if isGenerating {
                    Button("Stop") { cancelGeneration(message: "Generation stopped. No draft was saved.") }
                        .buttonStyle(.bordered)
                } else if hasTranscript && SpokenStudySummarizer.isAvailable {
                    Button(draft.isEmpty ? "Generate study guide" : "Regenerate") { generate() }
                        .buttonStyle(.bordered)
                        .disabled(!hasTranscript)
                }
                Spacer()
                if !draft.isEmpty {
                    Button("Save guide") {
                        guard store.saveStudyBrief(trackID: trackID, brief: draft) else {
                            errorMessage = store.errorMessage ?? "The study guide could not be saved."
                            return
                        }
                        hasGeneratedDraft = false
                        errorMessage = nil
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color(red: 0.45, green: 0.83, blue: 0.78))
                    .disabled(!store.canWriteLibrary || isGenerating || (!hasGeneratedDraft && draft == (savedBrief ?? "")))
                }
            }
            if !store.canWriteLibrary {
                Text("The library is read-only, so a generated guide can be reviewed but not saved.")
                    .font(.system(.caption2, design: .rounded))
                    .foregroundStyle(.orange)
            }
        }
        .padding(13)
        .background(Color(red: 0.09, green: 0.105, blue: 0.14), in: RoundedRectangle(cornerRadius: 16))
        .onDisappear { cancelGeneration(message: nil) }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { cancelGeneration(message: "Generation stopped when Spoken Study moved to the background. No draft was saved.") }
        }
    }

    private func generate() {
        generationTask?.cancel()
        isGenerating = true
        errorMessage = nil
        generationTask = Task {
            do {
                let generated = try await store.generateStudyBrief(trackID: trackID)
                guard !Task.isCancelled else { return }
                draft = generated
                hasGeneratedDraft = true
            } catch is CancellationError {
                errorMessage = "Generation stopped. No draft was saved."
            } catch {
                errorMessage = error.localizedDescription
            }
            isGenerating = false
            generationTask = nil
        }
    }

    private func cancelGeneration(message: String?) {
        guard isGenerating else { return }
        generationTask?.cancel()
        generationTask = nil
        isGenerating = false
        errorMessage = message
    }
}

private struct TranscriptEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var text: String
    let onSave: (String) -> Bool

    init(initialText: String, onSave: @escaping (String) -> Bool) {
        _text = State(initialValue: initialText)
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            TextEditor(text: $text)
                .font(.system(.footnote, design: .rounded))
                .padding(12)
                .navigationTitle("Transcript")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            if onSave(text) { dismiss() }
                        }
                    }
                }
        }
        .preferredColorScheme(.dark)
        .protectsSpokenStudyContent()
    }
}

private struct SpokenStudyExportPreview: View {
    @Environment(\.dismiss) private var dismiss
    @State private var isSaving = false
    @State private var errorMessage: String?

    let title: String
    let text: String

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Label("Review this export", systemImage: "doc.text.magnifyingglass")
                        .font(.headline)
                    Text("Only the text shown below will be shared or saved. The original audio file is excluded.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(title)
                        .font(.headline)
                    Text(text)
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
            .navigationTitle("Export preview")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save text") { isSaving = true }
                }
            }
            .fileExporter(
                isPresented: $isSaving,
                document: SpokenStudyTextDocument(text: text),
                contentType: .plainText,
                defaultFilename: "SpokenStudy-Notes"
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
        .protectsSpokenStudyContent()
    }
}

private struct SpokenStudyTextDocument: FileDocument {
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
