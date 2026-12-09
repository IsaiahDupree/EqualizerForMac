import SwiftUI

struct MeetingDetailView: View {
    @Environment(MeetingNotesStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var title = ""
    @State private var transcriptDraft = ""
    @State private var summaryDraft = ""
    @State private var summaryTranscriptSnapshot = ""
    @State private var bookmarkDraft: MeetingBookmarkDraft?
    @State private var exportReview: MeetingTextExportReview?
    @State private var isEditingTranscript = false
    @State private var isEditingSummary = false
    @State private var isGeneratingSummary = false
    @State private var summaryGenerationTask: Task<Void, Never>?
    @State private var transcriptionTask: Task<Void, Never>?
    @State private var onDeviceLocales: [Locale] = []
    @State private var confirmDelete = false
    @AppStorage("clearRecord.transcriptionLocaleIdentifier") private var transcriptionLocaleIdentifier = "en-US"

    private let playbackRates: [Float] = [0.75, 1, 1.25, 1.5, 2]

    let sessionID: UUID

    private var session: MeetingSession? { store.sessions.first { $0.id == sessionID } }

    var body: some View {
        Group {
            if let session {
                detail(session)
            } else {
                ContentUnavailableView("Recording not found", systemImage: "waveform.slash")
            }
        }
        .background(Color(red: 0.055, green: 0.065, blue: 0.09).ignoresSafeArea())
        .navigationTitle("Session notes")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    if let session {
                        if !session.transcript.isEmpty || !(session.aiSummary ?? "").isEmpty || !(session.bookmarks ?? []).isEmpty {
                            Button {
                                exportReview = MeetingTextExportReview(
                                    title: "Meeting notes",
                                    content: MeetingNotesExport.text(
                                    for: session,
                                    summaryIsCurrent: store.summaryIsCurrent(for: session)
                                    ),
                                    scope: "Preview of the session title, date, duration, saved summary, transcript, and bookmarked moments. The recording audio is excluded."
                                )
                            } label: {
                                Label("Preview meeting notes export", systemImage: "doc.text.magnifyingglass")
                            }
                            .disabled(isEditingTranscript || isEditingSummary || isGeneratingSummary)
                        }
                        ShareLink(item: store.shareAudioURL(for: session)) {
                            Label("Share audio file", systemImage: "waveform")
                        }
                        .disabled(!FileManager.default.fileExists(atPath: store.audioURL(for: session).path))
                        if !session.transcript.isEmpty && !isEditingTranscript {
                            Button {
                                exportReview = MeetingTextExportReview(
                                    title: "Transcript",
                                    content: session.transcript,
                                    scope: "This export contains only the saved transcript text. Audio and the meeting summary are excluded."
                                )
                            } label: {
                                Label("Preview transcript export", systemImage: "text.alignleft")
                            }
                        }
                        if let summary = session.aiSummary {
                            Button {
                                exportReview = MeetingTextExportReview(
                                    title: "Saved summary",
                                    content: summary,
                                    scope: "This export contains only the saved summary text. Audio and the transcript are excluded."
                                )
                            } label: {
                                Label("Preview saved summary export", systemImage: "text.quote")
                            }
                        }
                    }
                    Button(role: .destructive) { confirmDelete = true } label: {
                        Label("Delete recording and notes", systemImage: "trash")
                    }
                    .disabled(!store.canEditLibrary)
                } label: { Image(systemName: "ellipsis.circle") }
            }
        }
        .confirmationDialog("Delete this recording and its transcript?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete local recording", role: .destructive) {
                if let session { store.remove(session) }
                dismiss()
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This permanently removes only this app's audio file and saved transcript.")
        }
        .sheet(item: $bookmarkDraft) { draft in
            MeetingBookmarkLabelSheet(draft: draft) { label in
                _ = store.addBookmark(sessionID: draft.sessionID, title: label, time: draft.time)
            }
        }
        .sheet(item: $exportReview) { export in
            MeetingTextExportReviewView(export: export)
        }
        .alert("ConsentTape", isPresented: errorPresented) {
            Button("OK", role: .cancel) { store.errorMessage = nil }
        } message: {
            Text(store.errorMessage ?? "The requested action could not be completed.")
        }
        .task {
            onDeviceLocales = OnDeviceTranscriber.onDeviceLocales
            if !onDeviceLocales.contains(where: { $0.identifier == transcriptionLocaleIdentifier }) {
                transcriptionLocaleIdentifier = onDeviceLocales.first?.identifier ?? "en-US"
            }
        }
        .onAppear {
            title = session?.title ?? ""
            transcriptDraft = session?.transcript ?? ""
            summaryDraft = session?.aiSummary ?? ""
            summaryTranscriptSnapshot = session?.transcript ?? ""
        }
        .onChange(of: title) { _, value in
            guard let session else { return }
            store.rename(session, to: value)
        }
        .onChange(of: session?.transcript) { _, value in
            if !isEditingTranscript { transcriptDraft = value ?? "" }
            summaryDraft = session?.aiSummary ?? ""
            summaryTranscriptSnapshot = value ?? ""
            isEditingSummary = false
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                store.stopPlayback(for: sessionID)
                transcriptionTask?.cancel()
            }
        }
        .onDisappear {
            summaryGenerationTask?.cancel()
            transcriptionTask?.cancel()
            store.stopPlayback(for: sessionID)
        }
        .protectsMeetingNotesContent()
    }

    @ViewBuilder
    private func detail(_ session: MeetingSession) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let warning = store.storageWarning {
                    Label(warning, systemImage: "lock.trianglebadge.exclamationmark")
                        .meetingNotesScaledFont(size: 12, design: .rounded)
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(13)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.orange.opacity(0.09), in: RoundedRectangle(cornerRadius: 14))
                }
                if !FileManager.default.fileExists(atPath: store.audioURL(for: session).path) {
                    Label("The private audio file is unavailable. Saved notes remain here; playback, transcription, and audio sharing are unavailable for this session.", systemImage: "waveform.slash")
                        .meetingNotesScaledFont(size: 12, design: .rounded)
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(13)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.orange.opacity(0.09), in: RoundedRectangle(cornerRadius: 14))
                }
                VStack(alignment: .leading, spacing: 10) {
                    Text("SESSION TITLE")
                        .meetingNotesScaledFont(size: 10, weight: .bold, design: .rounded)
                        .tracking(1.5)
                        .foregroundStyle(.white.opacity(0.45))
                    TextField("Meeting title", text: $title)
                        .meetingNotesScaledFont(size: 23, weight: .bold, design: .rounded)
                        .foregroundStyle(.white)
                        .submitLabel(.done)
                        .disabled(!store.canEditLibrary)
                    Text("\(session.createdAt.formatted(date: .long, time: .shortened)) · \(Int(session.duration / 60)) minutes")
                        .meetingNotesScaledFont(size: 12, design: .rounded)
                        .foregroundStyle(.white.opacity(0.5))
                }

                playbackCard(session)

                if session.transcript.isEmpty {
                    VStack(alignment: .leading, spacing: 13) {
                        Label("ON DEVICE", systemImage: "iphone.and.lock")
                            .meetingNotesScaledFont(size: 10, weight: .bold, design: .rounded)
                            .tracking(1.4)
                            .foregroundStyle(.cyan)
                        Text("Create a transcript from the saved recording. Recognition stays on this device.")
                            .meetingNotesScaledFont(size: 14, design: .rounded)
                            .foregroundStyle(.white.opacity(0.68))
                        if onDeviceLocales.isEmpty {
                            Text("No on-device transcription language is currently available. You can still keep and share the recording.")
                                .meetingNotesScaledFont(size: 13, design: .rounded)
                                .foregroundStyle(.orange.opacity(0.9))
                        } else {
                            Picker("Transcription language", selection: $transcriptionLocaleIdentifier) {
                                ForEach(onDeviceLocales, id: \.identifier) { locale in
                                    Text(Locale.current.localizedString(forIdentifier: locale.identifier) ?? locale.identifier)
                                        .tag(locale.identifier)
                                }
                            }
                            .pickerStyle(.menu)
                            .tint(.cyan)
                            .accessibilityIdentifier("transcriptionLanguagePicker")
                        }
                        Button {
                            transcriptionTask?.cancel()
                            transcriptionTask = Task {
                                await store.transcribe(
                                    session,
                                    localeIdentifier: transcriptionLocaleIdentifier
                                )
                                transcriptionTask = nil
                            }
                        } label: {
                            HStack {
                                if store.transcribingID == session.id { ProgressView().tint(.black) }
                                else { Image(systemName: "text.badge.plus") }
                                Text(store.transcribingID == session.id ? "Transcribing…" : "Transcribe on this device")
                            }
                            .meetingNotesScaledFont(size: 14, weight: .bold, design: .rounded)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .foregroundStyle(.black)
                            .background(Color.cyan, in: RoundedRectangle(cornerRadius: 14))
                        }
                        .disabled(!store.canEditLibrary || store.transcribingID != nil || onDeviceLocales.isEmpty)
                        if store.transcribingID == session.id {
                            Button("Cancel transcription", role: .cancel) {
                                transcriptionTask?.cancel()
                            }
                            .meetingNotesScaledFont(size: 12, weight: .semibold, design: .rounded)
                            .foregroundStyle(.white.opacity(0.7))
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .padding(17)
                    .background(Color(red: 0.105, green: 0.12, blue: 0.16), in: RoundedRectangle(cornerRadius: 18))
                } else {
                    VStack(alignment: .leading, spacing: 13) {
                        HStack {
                            Label("TRANSCRIPT", systemImage: "text.alignleft")
                                .meetingNotesScaledFont(size: 10, weight: .bold, design: .rounded)
                                .tracking(1.4)
                                .foregroundStyle(.cyan)
                            Spacer()
                            if !isEditingTranscript {
                                Button {
                                    exportReview = MeetingTextExportReview(
                                        title: "Transcript",
                                        content: session.transcript,
                                        scope: "This export contains only the saved transcript text. Audio and the meeting summary are excluded."
                                    )
                                } label: {
                                    Image(systemName: "square.and.arrow.up").foregroundStyle(.cyan)
                                }
                                .accessibilityLabel("Preview transcript export")
                                Button("Edit") {
                                    transcriptDraft = session.transcript
                                    isEditingTranscript = true
                                }
                                .meetingNotesScaledFont(size: 13, weight: .semibold, design: .rounded)
                                .foregroundStyle(.cyan)
                                .disabled(!store.canEditLibrary || isEditingSummary || isGeneratingSummary)
                            }
                        }
                        if isEditingTranscript {
                            TextEditor(text: $transcriptDraft)
                                .meetingNotesScaledFont(size: 15, design: .rounded)
                                .foregroundStyle(.white.opacity(0.9))
                                .scrollContentBackground(.hidden)
                                .frame(minHeight: 260)
                                .padding(9)
                                .background(Color.black.opacity(0.18), in: RoundedRectangle(cornerRadius: 12))
                            HStack(spacing: 10) {
                                Button("Cancel") {
                                    transcriptDraft = session.transcript
                                    isEditingTranscript = false
                                }
                                .meetingNotesScaledFont(size: 13, weight: .semibold, design: .rounded)
                                .foregroundStyle(.white.opacity(0.7))
                                Spacer()
                                Button {
                                    if store.updateTranscript(session, to: transcriptDraft) {
                                        transcriptDraft = transcriptDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                                        isEditingTranscript = false
                                    }
                                } label: {
                                    Label("Save corrections", systemImage: "checkmark")
                                        .meetingNotesScaledFont(size: 13, weight: .bold, design: .rounded)
                                        .foregroundStyle(.black)
                                        .padding(.horizontal, 13)
                                        .padding(.vertical, 9)
                                        .background(Color.cyan, in: Capsule())
                                }
                            }
                        } else {
                            Text(session.transcript)
                                .meetingNotesScaledFont(size: 15, design: .rounded)
                                .lineSpacing(5)
                                .foregroundStyle(.white.opacity(0.88))
                                .textSelection(.enabled)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(17)
                    .background(Color(red: 0.105, green: 0.12, blue: 0.16), in: RoundedRectangle(cornerRadius: 18))
                }

                if !session.transcript.isEmpty {
                    summaryCard(session)
                }

                Label("Audio stays local and is marked for backup exclusion.", systemImage: "lock.fill")
                    .meetingNotesScaledFont(size: 12, design: .rounded)
                    .foregroundStyle(.white.opacity(0.45))
            }
            .padding(20)
        }
    }

    private func playbackCard(_ session: MeetingSession) -> some View {
        let isActiveSession = store.playbackSessionID == session.id
        let currentTime = isActiveSession ? store.playbackCurrentTime : 0
        let duration = isActiveSession ? store.playbackDuration : session.duration
        let canStartPlayback = !store.isRecording && !store.isStartingRecording && store.transcribingID == nil

        return VStack(alignment: .leading, spacing: 14) {
            Label("RECORDING PLAYBACK", systemImage: "waveform")
                .meetingNotesScaledFont(size: 10, weight: .bold, design: .rounded)
                .tracking(1.4)
                .foregroundStyle(.cyan)

            HStack(spacing: 20) {
                Button {
                    store.seekPlayback(to: max(0, currentTime - 15), in: session)
                } label: {
                    Image(systemName: "gobackward.15")
                        .meetingNotesScaledFont(size: 24, weight: .medium)
                }
                .accessibilityLabel("Back 15 seconds")
                .disabled(!isActiveSession)

                Button {
                    store.togglePlayback(session)
                } label: {
                    Image(systemName: isActiveSession && store.isPlayingAudio ? "pause.fill" : "play.fill")
                        .meetingNotesScaledFont(size: 20, weight: .bold)
                        .frame(width: 54, height: 54)
                        .foregroundStyle(.black)
                        .background(Color.cyan, in: Circle())
                }
                .accessibilityLabel(isActiveSession && store.isPlayingAudio ? "Pause recording" : "Play recording")
                .disabled(!canStartPlayback)

                Button {
                    store.seekPlayback(to: min(duration, currentTime + 15), in: session)
                } label: {
                    Image(systemName: "goforward.15")
                        .meetingNotesScaledFont(size: 24, weight: .medium)
                }
                .accessibilityLabel("Forward 15 seconds")
                .disabled(!isActiveSession)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)

            HStack {
                Label("Speed", systemImage: "speedometer")
                    .meetingNotesScaledFont(size: 12, weight: .medium, design: .rounded)
                    .foregroundStyle(.white.opacity(0.65))
                Spacer()
                Picker("Playback speed", selection: Binding(
                    get: { store.playbackRate },
                    set: { store.setPlaybackRate($0) }
                )) {
                    ForEach(playbackRates, id: \.self) { rate in
                        Text(String(format: "%g×", rate)).tag(rate)
                    }
                }
                .pickerStyle(.menu)
                .tint(.cyan)
                .accessibilityLabel("Playback speed")
            }

            Slider(
                value: Binding(
                    get: { store.playbackTime(for: session.id) },
                    set: { store.seekPlayback(to: $0, in: session) }
                ),
                in: 0...max(duration, 1)
            )
            .tint(.cyan)
            .disabled(!isActiveSession || duration <= 0)
            .accessibilityLabel("Recording position")

            HStack {
                Text(playbackTimestamp(currentTime))
                Spacer()
                Text("−\(playbackTimestamp(max(0, duration - currentTime)))")
            }
            .meetingNotesScaledFont(size: 11, weight: .medium, design: .monospaced)
            .foregroundStyle(.white.opacity(0.55))

            Button {
                let nextNumber = (session.bookmarks ?? []).count + 1
                bookmarkDraft = MeetingBookmarkDraft(
                    sessionID: session.id,
                    time: currentTime,
                    suggestedTitle: "Moment \(nextNumber)"
                )
            } label: {
                Label("Bookmark this moment", systemImage: "bookmark")
                    .meetingNotesScaledFont(size: 13, weight: .semibold, design: .rounded)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .foregroundStyle(.cyan)
            }
            .disabled(!isActiveSession || duration <= 0 || !canStartPlayback)
            .accessibilityHint("Save the current recording position with a label so you can return to it later.")

            if let bookmarks = session.bookmarks, !bookmarks.isEmpty {
                VStack(alignment: .leading, spacing: 9) {
                    Text("BOOKMARKED MOMENTS")
                        .meetingNotesScaledFont(size: 10, weight: .bold, design: .rounded)
                        .tracking(1.3)
                        .foregroundStyle(.white.opacity(0.48))

                    ForEach(bookmarks) { bookmark in
                        HStack(spacing: 10) {
                            Button {
                                store.playBookmark(bookmark, in: session)
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: "bookmark.fill")
                                        .foregroundStyle(.cyan)
                                    Text(bookmark.title)
                                        .lineLimit(1)
                                        .foregroundStyle(.white)
                                    Spacer(minLength: 8)
                                    Text(playbackTimestamp(bookmark.time))
                                        .meetingNotesScaledFont(size: 11, weight: .medium, design: .monospaced)
                                        .foregroundStyle(.white.opacity(0.58))
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Play from \(bookmark.title), \(playbackTimestamp(bookmark.time))")

                            Button(role: .destructive) {
                                _ = store.removeBookmark(bookmark.id, from: session.id)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.white.opacity(0.4))
                            }
                            .accessibilityLabel("Remove bookmark \(bookmark.title)")
                        }
                        .padding(.vertical, 5)
                    }
                }
                .padding(.top, 3)
            }
        }
        .padding(17)
        .background(Color(red: 0.105, green: 0.12, blue: 0.16), in: RoundedRectangle(cornerRadius: 18))
    }

    private func playbackTimestamp(_ time: TimeInterval) -> String {
        let seconds = max(0, Int(time.rounded(.down)))
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    private func summaryCard(_ session: MeetingSession) -> some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                Label("ON-DEVICE MEETING SUMMARY", systemImage: "sparkles")
                    .meetingNotesScaledFont(size: 10, weight: .bold, design: .rounded)
                    .tracking(1.2)
                    .foregroundStyle(.cyan)
                Spacer()
                if let savedSummary = session.aiSummary, !isEditingSummary {
                    Button {
                        exportReview = MeetingTextExportReview(
                            title: "Saved summary",
                            content: savedSummary,
                            scope: "This export contains only the saved summary text. Audio and the transcript are excluded."
                        )
                    } label: {
                        Image(systemName: "square.and.arrow.up").foregroundStyle(.cyan)
                    }
                    .accessibilityLabel("Preview saved summary export")
                }
            }

            if let savedSummary = session.aiSummary, !isEditingSummary {
                Text(savedSummary)
                    .meetingNotesScaledFont(size: 14, design: .rounded)
                    .lineSpacing(4)
                    .foregroundStyle(.white.opacity(0.88))
                    .textSelection(.enabled)

                if !store.summaryIsCurrent(for: session) {
                    Label("The transcript changed after this summary was saved.", systemImage: "exclamationmark.circle")
                        .meetingNotesScaledFont(size: 11, design: .rounded)
                        .foregroundStyle(.orange.opacity(0.9))
                }

                HStack(spacing: 12) {
                    Button("Edit") {
                        summaryDraft = savedSummary
                        summaryTranscriptSnapshot = session.transcript
                        isEditingSummary = true
                    }
                    .meetingNotesScaledFont(size: 13, weight: .semibold, design: .rounded)
                    .foregroundStyle(.cyan)
                    .disabled(!store.canEditLibrary || isEditingTranscript || isGeneratingSummary)
                    Button("Remove summary", role: .destructive) {
                        if store.clearSummary(session.id) { summaryDraft = "" }
                    }
                    .meetingNotesScaledFont(size: 13, weight: .semibold, design: .rounded)
                    .disabled(!store.canEditLibrary || isEditingTranscript || isGeneratingSummary)
                }
            } else if isEditingSummary {
                Text("Review names, decisions, action items, and dates. The model can make mistakes.")
                    .meetingNotesScaledFont(size: 12, design: .rounded)
                    .foregroundStyle(.white.opacity(0.6))
                TextEditor(text: $summaryDraft)
                    .meetingNotesScaledFont(size: 14, design: .rounded)
                    .foregroundStyle(.white.opacity(0.9))
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 210)
                    .padding(9)
                    .background(Color.black.opacity(0.18), in: RoundedRectangle(cornerRadius: 12))
                HStack {
                    Button("Cancel") {
                        summaryDraft = session.aiSummary ?? ""
                        summaryTranscriptSnapshot = session.transcript
                        isEditingSummary = false
                    }
                    .meetingNotesScaledFont(size: 13, weight: .semibold, design: .rounded)
                    .foregroundStyle(.white.opacity(0.7))
                    Spacer()
                    Button {
                        if store.updateSummary(
                            session.id,
                            to: summaryDraft,
                            basedOn: summaryTranscriptSnapshot
                        ) {
                            summaryDraft = summaryDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                            isEditingSummary = false
                        }
                    } label: {
                        Label("Save reviewed summary", systemImage: "checkmark")
                            .meetingNotesScaledFont(size: 12, weight: .bold, design: .rounded)
                            .foregroundStyle(.black)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(Color.cyan, in: Capsule())
                    }
                }
            } else {
                Text("Draft a short summary, decisions, action items, and open questions from the saved transcript.")
                    .meetingNotesScaledFont(size: 13, design: .rounded)
                    .foregroundStyle(.white.opacity(0.66))
            }

            Button {
                summaryGenerationTask = Task { await createSummary(for: session) }
            } label: {
                HStack {
                    if isGeneratingSummary { ProgressView().tint(.black) }
                    else { Image(systemName: "sparkles") }
                    Text(isGeneratingSummary
                         ? (session.transcript.count > 6_000 ? "Summarizing sections on this device…" : "Drafting on this device…")
                         : (store.summaryDraftingSessionID != nil ? "Another draft is in progress…" : (session.aiSummary == nil ? "Create editable draft" : "Refresh draft")))
                }
                .meetingNotesScaledFont(size: 13, weight: .bold, design: .rounded)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .foregroundStyle(.black)
                .background(Color.cyan, in: RoundedRectangle(cornerRadius: 13))
            }
            .disabled(
                !store.canEditLibrary
                    || !FoundationModelsMeetingSummarizer.isAvailable
                    || isGeneratingSummary
                    || isEditingTranscript
                    || isEditingSummary
                    || store.transcribingID == session.id
                    || store.summaryDraftingSessionID != nil
            )
            .opacity(FoundationModelsMeetingSummarizer.isAvailable ? 1 : 0.48)

            if isGeneratingSummary {
                Button("Cancel local draft", role: .cancel) {
                    summaryGenerationTask?.cancel()
                }
                .meetingNotesScaledFont(size: 12, weight: .semibold, design: .rounded)
                .foregroundStyle(.white.opacity(0.7))
                .frame(maxWidth: .infinity, alignment: .center)
            }

            if session.transcript.count > 6_000 {
                Text("Long transcripts are summarized in local sections and combined. Review names, decisions, and action items before sharing.")
                    .meetingNotesScaledFont(size: 11, design: .rounded)
                    .foregroundStyle(.white.opacity(0.48))
            }

            if !FoundationModelsMeetingSummarizer.isAvailable {
                Text(FoundationModelsMeetingSummarizer.unavailableMessage)
                    .meetingNotesScaledFont(size: 11, design: .rounded)
                    .foregroundStyle(.white.opacity(0.48))
            }

            Text("The draft uses only this saved transcript and stays local until you choose to share it.")
                .meetingNotesScaledFont(size: 10, design: .rounded)
                .foregroundStyle(.white.opacity(0.43))
        }
        .padding(17)
        .background(Color(red: 0.105, green: 0.12, blue: 0.16), in: RoundedRectangle(cornerRadius: 18))
    }

    @MainActor
    private func createSummary(for session: MeetingSession) async {
        guard !isGeneratingSummary, !isEditingTranscript, !isEditingSummary else { return }
        isGeneratingSummary = true
        let transcriptSnapshot = session.transcript
        summaryTranscriptSnapshot = transcriptSnapshot
        defer {
            isGeneratingSummary = false
            summaryGenerationTask = nil
        }
        do {
            let draft = try await store.createSummaryDraft(for: session, transcriptSnapshot: transcriptSnapshot)
            summaryDraft = draft
            isEditingSummary = true
        } catch is CancellationError {
            // Cancellation leaves the saved transcript and any existing summary unchanged.
        } catch {
            store.errorMessage = error.localizedDescription
        }
    }

    private var errorPresented: Binding<Bool> {
        Binding(get: { store.errorMessage != nil }, set: { if !$0 { store.errorMessage = nil } })
    }
}
