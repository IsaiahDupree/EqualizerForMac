import SwiftUI
import UniformTypeIdentifiers

struct SpokenStudyLibraryView: View {
    @Environment(SpokenStudyStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @State private var showingAudioImporter = false
    @State private var showingExporter = false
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
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingAudioImporter = true } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Import audio files")
                }
            }
            .fileImporter(
                isPresented: $showingAudioImporter,
                allowedContentTypes: [.audio],
                allowsMultipleSelection: true
            ) { result in
                switch result {
                case .success(let urls): Task { await store.importAudio(from: urls) }
                case .failure(let error): store.errorMessage = error.localizedDescription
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
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("SPOKEN STUDY")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .tracking(2.3)
                        .foregroundStyle(accent)
                    Text("Listen closer.\nPick up where you left off.")
                        .font(.system(size: 30, weight: .bold, design: .rounded))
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
                .font(.system(size: 13, design: .rounded))
                .foregroundStyle(.white.opacity(0.68))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 3)
    }

    private var importCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Bring your own listening material", systemImage: "lock.shield")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
            Text("Choose audio files you own or have permission to use. Add a WebVTT, SRT, or plain-text transcript when you have one.")
                .font(.system(size: 12, design: .rounded))
                .foregroundStyle(.white.opacity(0.64))
                .fixedSize(horizontal: false, vertical: true)
            Button { showingAudioImporter = true } label: {
                Label(store.isImporting ? "Importing…" : "Choose audio files", systemImage: "folder.badge.plus")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .foregroundStyle(Color(red: 0.04, green: 0.11, blue: 0.12))
                    .background(accent, in: RoundedRectangle(cornerRadius: 14))
            }
            .disabled(store.isImporting)
            if store.isImporting {
                HStack {
                    Text(store.importStatus ?? "Importing selected audio…")
                    Spacer()
                    Button("Stop") { store.cancelImport() }
                        .disabled(store.isCancellingImport)
                }
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.67))
            } else if let importStatus = store.importStatus {
                Text(importStatus)
                    .font(.system(size: 11, design: .rounded))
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
                    .font(.system(size: 12, design: .rounded))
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
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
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
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .tracking(1.8)
                    .foregroundStyle(accent)
                Spacer()
                Text(searchText.isEmpty && !favoritesOnly ? "\(store.tracks.count) items" : "\(visibleTracks.count) of \(store.tracks.count)")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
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
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text(rowSubtitle(item))
                            .font(.system(size: 10, design: .rounded))
                            .foregroundStyle(.white.opacity(0.58))
                            .lineLimit(1)
                        if !item.transcriptCues.isEmpty {
                            Text("Transcript · \(item.transcriptCues.count) cues")
                                .font(.system(size: 9, weight: .medium, design: .rounded))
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

            Menu {
                Button {
                    store.toggleFavorite(trackID: item.id)
                } label: {
                    Label(item.isFavorite ? "Remove favorite" : "Add favorite", systemImage: item.isFavorite ? "star.slash" : "star")
                }
                Button(role: .destructive) { trackToRemove = item } label: {
                    Label("Remove private copy", systemImage: "trash")
                }
            } label: {
                Image(systemName: item.isFavorite ? "star.fill" : "ellipsis")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(item.isFavorite ? accent : .white.opacity(0.62))
                    .frame(width: 28, height: 34)
            }
            .accessibilityLabel(item.isFavorite ? "Favorite track actions" : "Track actions")
        }
        .padding(.vertical, 5)
    }

    private func nowPlayingCard(_ item: SpokenTrack) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Image(systemName: "waveform.circle.fill").foregroundStyle(accent)
                Text("NOW LISTENING")
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .tracking(1.6)
                    .foregroundStyle(accent)
                Spacer()
                Text("\(Int(store.player.playbackRate * 100))%")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.64))
            }
            HStack(alignment: .center) {
                Button { selectedTrackID = item.id } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.title).font(.system(size: 13, weight: .semibold, design: .rounded)).foregroundStyle(.white).lineLimit(1)
                        Text("\(SpokenStudyStore.timeString(store.player.currentTime)) / \(SpokenStudyStore.timeString(store.player.duration))")
                            .font(.system(size: 10, design: .monospaced)).foregroundStyle(.white.opacity(0.58))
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
            Text("Audio, transcripts, notes, and bookmarks stay in this app. Spoken Study plays files you import; it cannot control audio from other apps.")
                .font(.system(size: 10, design: .rounded))
                .foregroundStyle(.white.opacity(0.55))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 3)
    }

    private func rowSubtitle(_ item: SpokenTrack) -> String {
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
                            notesPanel
                            exportButton(item)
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
                        .font(.system(size: 10, weight: .bold, design: .rounded))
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
                    do { try store.importTranscript(from: url, for: trackID) }
                    catch { store.errorMessage = error.localizedDescription }
                case .failure(let error): store.errorMessage = error.localizedDescription
                }
            }
            .sheet(isPresented: $showingTranscriptEditor) {
                if let item {
                    TranscriptEditorSheet(initialText: item.transcriptText) { text in
                        store.saveTranscript(trackID: trackID, text: text)
                    }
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
                .font(.system(size: 25, weight: .bold, design: .rounded))
                .tracking(-0.5)
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
            Text("\(item.source.isEmpty ? "Imported audio" : item.source) · \(SpokenStudyStore.timeString(item.duration))")
                .font(.system(size: 11, design: .rounded))
                .foregroundStyle(.white.opacity(0.56))
            HStack(spacing: 8) {
                TextField("Source, speaker, or series", text: $sourceDraft)
                    .font(.system(size: 11, design: .rounded))
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { store.saveSource(trackID: trackID, source: sourceDraft) }
                Button {
                    store.saveSource(trackID: trackID, source: sourceDraft)
                } label: {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(Color(red: 0.45, green: 0.83, blue: 0.78))
                }
                .accessibilityLabel("Save source name")
            }
        }
    }

    private func playbackPanel(_ item: SpokenTrack) -> some View {
        VStack(spacing: 13) {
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
            .font(.system(size: 10, design: .monospaced))
            .foregroundStyle(.white.opacity(0.55))
            HStack(spacing: 28) {
                Button { player.skip(by: -15) } label: { Image(systemName: "gobackward.15").font(.system(size: 23)) }
                    .accessibilityLabel("Back 15 seconds")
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
                Button { player.skip(by: 30) } label: { Image(systemName: "goforward.30").font(.system(size: 23)) }
                    .accessibilityLabel("Forward 30 seconds")
            }
            Menu {
                ForEach(SpokenPlayer.supportedRates, id: \.self) { rate in
                    Button("\(Int(rate * 100))%\(abs(player.playbackRate - rate) < 0.001 ? " · Current" : "")") {
                        player.setPlaybackRate(rate)
                    }
                }
            } label: {
                Label("Playback speed · \(Int(player.playbackRate * 100))%", systemImage: "speedometer")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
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
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color(red: 0.45, green: 0.83, blue: 0.78))
            }
            .padding(.top, 2)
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
                    .font(.system(size: 10, design: .rounded))
                    .foregroundStyle(.white.opacity(0.55))
            }
            if item.bookmarks.isEmpty {
                Text("Save a moment while listening to return to it later.")
                    .font(.system(size: 11, design: .rounded))
                    .foregroundStyle(.white.opacity(0.55))
            } else {
                ForEach(item.bookmarks.sorted { $0.seconds < $1.seconds }) { bookmark in
                    HStack(spacing: 8) {
                        Button {
                            player.seek(to: bookmark.seconds)
                            if player.currentTrack?.id != trackID {
                                Task { await store.startPlayback(trackID: trackID); player.seek(to: bookmark.seconds) }
                            } else if !player.isPlaying {
                                Task { await player.play() }
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Text(SpokenStudyStore.timeString(bookmark.seconds))
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundStyle(Color(red: 0.45, green: 0.83, blue: 0.78))
                                Text(bookmark.title)
                                    .font(.system(size: 11, weight: .medium, design: .rounded))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                Spacer(minLength: 0)
                                Image(systemName: "play.circle.fill").foregroundStyle(.white.opacity(0.65))
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Play bookmark \(bookmark.title) at \(SpokenStudyStore.timeString(bookmark.seconds))")
                        Button(role: .destructive) {
                            store.removeBookmark(trackID: trackID, bookmarkID: bookmark.id)
                        } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.white.opacity(0.42)) }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Remove bookmark \(bookmark.title)")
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
                    Button { showingTranscriptEditor = true } label: { Label("Paste or edit transcript", systemImage: "square.and.pencil") }
                    if !item.transcriptText.isEmpty {
                        ShareLink(item: store.exportText(for: item)) { Label("Share study notes and transcript", systemImage: "square.and.arrow.up") }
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
                    .font(.system(size: 11, design: .rounded))
                    .foregroundStyle(.white.opacity(0.58))
                    .fixedSize(horizontal: false, vertical: true)
                Button { showingTranscriptImporter = true } label: {
                    Label("Import transcript", systemImage: "doc.text.magnifyingglass")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color(red: 0.45, green: 0.83, blue: 0.78))
                }
            } else {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.white.opacity(0.5))
                    TextField("Search this transcript", text: $transcriptSearch)
                        .font(.system(size: 11, design: .rounded))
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
                .font(.system(size: 9, design: .rounded))
                .foregroundStyle(.white.opacity(0.48))
                if cues.isEmpty {
                    Text("No transcript lines match that search.")
                        .font(.system(size: 11, design: .rounded))
                        .foregroundStyle(.white.opacity(0.55))
                } else {
                    ForEach(cues.prefix(180)) { cue in
                        Button {
                            Task {
                                if player.currentTrack?.id != trackID {
                                    await store.startPlayback(trackID: trackID)
                                }
                                player.seek(to: cue.startSeconds)
                                if !player.isPlaying { await player.play() }
                            }
                        } label: {
                            HStack(alignment: .top, spacing: 9) {
                                Text(SpokenStudyStore.timeString(cue.startSeconds))
                                    .font(.system(size: 9, design: .monospaced))
                                    .foregroundStyle(Color(red: 0.45, green: 0.83, blue: 0.78))
                                    .frame(width: 42, alignment: .leading)
                                Text(cue.text)
                                    .font(.system(size: 11, design: .rounded))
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
                            .font(.system(size: 9, design: .rounded))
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
                .font(.system(size: 12, design: .rounded))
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
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
            }
            .buttonStyle(.bordered)
            .tint(Color(red: 0.45, green: 0.83, blue: 0.78))
        }
        .padding(13)
        .background(Color(red: 0.09, green: 0.105, blue: 0.14), in: RoundedRectangle(cornerRadius: 16))
    }

    private func exportButton(_ item: SpokenTrack) -> some View {
        ShareLink(item: store.exportText(for: item)) {
            Label("Export notes and transcript", systemImage: "square.and.arrow.up")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
        }
        .buttonStyle(.bordered)
        .tint(Color(red: 0.45, green: 0.83, blue: 0.78))
    }

    private func sectionTitle(_ title: String, symbol: String) -> some View {
        Label(title, systemImage: symbol)
            .font(.system(size: 9, weight: .bold, design: .rounded))
            .tracking(1.4)
            .foregroundStyle(Color(red: 0.45, green: 0.83, blue: 0.78))
    }
}

private struct TranscriptEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var text: String
    let onSave: (String) -> Void

    init(initialText: String, onSave: @escaping (String) -> Void) {
        _text = State(initialValue: initialText)
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            TextEditor(text: $text)
                .font(.system(size: 13, design: .rounded))
                .padding(12)
                .navigationTitle("Transcript")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") { onSave(text); dismiss() }
                    }
                }
        }
        .preferredColorScheme(.dark)
    }
}
