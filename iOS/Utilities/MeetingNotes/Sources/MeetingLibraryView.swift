import SwiftUI

struct MeetingLibraryView: View {
    @Environment(MeetingNotesStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @State private var consentConfirmed = false
    @State private var summaryReviewDraft: MeetingSummaryDraft?
    @State private var sessionSearch = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    hero
                    Link("Privacy Policy", destination: URL(string: "https://github.com/IsaiahDupree/EqualizerForMac/blob/115137c/iOS/MarketMap/projects/consent-tape/STORE-PRIVACY.md")!)
                        .font(.footnote)
                    if store.needsIndexSaveRetry { pendingIndexSaveCard }
                    else if let warning = store.storageWarning { errorCard(warning, dismissible: false) }
                    else if let error = store.errorMessage { errorCard(error) }
                    if store.missingRecordingCount > 0 {
                        errorCard("\(store.missingRecordingCount) saved session(s) refer to audio that is unavailable. Their notes were preserved; missing files were not recreated.", dismissible: false)
                    }
                    recordingCard
                    sessionList
                    privacyNote
                }
                .padding(20)
                .padding(.bottom, 36)
            }
            .background(Color(red: 0.055, green: 0.065, blue: 0.09).ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $summaryReviewDraft) { draft in
                MeetingSummaryReviewView(draft: draft)
                    .environment(store)
            }
            .onAppear {
                summaryReviewDraft = store.pendingShortcutSummaryDraft
            }
            .onChange(of: store.pendingShortcutSummaryDraft) { _, draft in
                summaryReviewDraft = draft
            }
            .onChange(of: scenePhase) { _, phase in
                if phase != .active {
                    consentConfirmed = false
                    if store.isStartingRecording {
                        if phase == .background {
                            store.cancelPendingRecordingStart(message: "Recording setup was canceled when ConsentTape left the foreground.")
                        }
                    } else if store.isRecording {
                        store.stopRecording()
                        store.errorMessage = "Recording stopped when ConsentTape left the foreground. The saved portion is in your sessions."
                    }
                }
            }
            .onChange(of: store.isRecording) { _, _ in
                consentConfirmed = false
            }
            .onChange(of: store.isStartingRecording) { _, isStarting in
                if !isStarting && !store.isRecording { consentConfirmed = false }
            }
        }
        .protectsMeetingNotesContent()
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Text("CONSENTTAPE")
                        .meetingNotesScaledFont(size: 11, weight: .bold, design: .rounded)
                        .tracking(2.2)
                        .foregroundStyle(.cyan)
                    Text("Conversations,\nkept clear.")
                        .meetingNotesScaledFont(size: 35, weight: .bold, design: .rounded)
                        .tracking(-0.8)
                        .foregroundStyle(.white)
                }
                Spacer()
                Image(systemName: "waveform.and.mic")
                    .meetingNotesScaledFont(size: 31, weight: .medium)
                    .foregroundStyle(.cyan)
                    .frame(width: 72, height: 72)
                    .background(.cyan.opacity(0.12), in: RoundedRectangle(cornerRadius: 23))
            }
            Text("Record a conversation with everyone's agreement. Transcription is optional and requested only when you choose it.")
                .meetingNotesScaledFont(size: 14, design: .rounded)
                .foregroundStyle(.white.opacity(0.64))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(21)
        .background(
            LinearGradient(colors: [Color(red: 0.10, green: 0.17, blue: 0.24), Color(red: 0.085, green: 0.11, blue: 0.16)], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 27)
        )
        .overlay(RoundedRectangle(cornerRadius: 27).stroke(.white.opacity(0.08), lineWidth: 1))
    }

    private var recordingCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            if !store.canEditLibrary {
                Label(store.canModifyLibrary ? "Session save pending" : "Library is read-only", systemImage: "lock.fill")
                    .meetingNotesScaledFont(size: 14, weight: .semibold, design: .rounded)
                    .foregroundStyle(.orange)
                Text(store.needsIndexSaveRetry
                     ? "A recording needs its library index saved before you can make other changes."
                     : "Existing content remains available where readable. New recordings and saved changes are disabled until private storage can be confirmed.")
                    .meetingNotesScaledFont(size: 13, design: .rounded)
                    .foregroundStyle(.white.opacity(0.66))
                    .fixedSize(horizontal: false, vertical: true)
            } else if store.isRecording {
                HStack(spacing: 11) {
                    Circle().fill(.red).frame(width: 11, height: 11)
                    Text("RECORDING")
                        .meetingNotesScaledFont(size: 11, weight: .bold, design: .rounded)
                        .tracking(1.6)
                        .foregroundStyle(.red)
                    Spacer()
                    Text(durationString(store.recordingSeconds))
                        .meetingNotesScaledFont(size: 22, weight: .semibold, design: .monospaced)
                        .foregroundStyle(.white)
                }
                Text("The microphone is active. Stop when the session ends.")
                    .meetingNotesScaledFont(size: 13, design: .rounded)
                    .foregroundStyle(.white.opacity(0.65))
                Button(action: store.stopRecording) {
                    Label("Stop and save", systemImage: "stop.fill")
                        .meetingNotesScaledFont(size: 15, weight: .bold, design: .rounded)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .foregroundStyle(.white)
                        .background(.red, in: RoundedRectangle(cornerRadius: 15))
                }
            } else {
                Toggle(isOn: $consentConfirmed) {
                    Text("Everyone whose voice will be recorded has agreed.")
                        .meetingNotesScaledFont(size: 14, weight: .medium, design: .rounded)
                        .foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .tint(.cyan)
                .disabled(store.isStartingRecording)

                Button {
                    Task { await store.startRecording(consentConfirmed: consentConfirmed) }
                } label: {
                    Group {
                        if store.isStartingRecording {
                            HStack { ProgressView().tint(.black); Text("Starting…") }
                        } else {
                            Label("Start recording", systemImage: "record.circle")
                        }
                    }
                    .meetingNotesScaledFont(size: 15, weight: .bold, design: .rounded)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .foregroundStyle(Color(red: 0.03, green: 0.10, blue: 0.13))
                    .background(consentConfirmed && !store.isStartingRecording ? Color.cyan : Color.gray.opacity(0.35), in: RoundedRectangle(cornerRadius: 15))
                }
                .disabled(!consentConfirmed || store.isStartingRecording)
                .accessibilityIdentifier("startRecording")
                Text("You can stop at any time. Recording is limited to two hours. Consent requirements vary by location; this checklist is a reminder, not legal advice. Speech access is requested only if you later choose on-device transcription.")
                    .meetingNotesScaledFont(size: 12, design: .rounded)
                    .foregroundStyle(.white.opacity(0.46))
            }
        }
        .padding(18)
        .background(Color(red: 0.105, green: 0.12, blue: 0.16), in: RoundedRectangle(cornerRadius: 21))
        .overlay(RoundedRectangle(cornerRadius: 21).stroke(.white.opacity(0.07), lineWidth: 1))
    }

    private var sessionList: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("SAVED SESSIONS")
                    .meetingNotesScaledFont(size: 11, weight: .bold, design: .rounded)
                    .tracking(1.8)
                    .foregroundStyle(.white.opacity(0.55))
                Spacer()
                Text(sessionSearch.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                     ? "\(store.sessions.count)"
                     : "\(matchingSessions.count) OF \(store.sessions.count)")
                    .meetingNotesScaledFont(size: 11, weight: .bold, design: .rounded)
                    .foregroundStyle(.cyan)
            }

            if !store.sessions.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.white.opacity(0.48))
                    TextField("Search title, transcript, summary, or bookmark", text: $sessionSearch)
                        .meetingNotesScaledFont(size: 14, design: .rounded)
                        .foregroundStyle(.white)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .accessibilityIdentifier("sessionLibrarySearch")
                    if !sessionSearch.isEmpty {
                        Button {
                            sessionSearch = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.white.opacity(0.5))
                        }
                        .accessibilityLabel("Clear session search")
                    }
                }
                .padding(13)
                .background(Color(red: 0.105, green: 0.12, blue: 0.16), in: RoundedRectangle(cornerRadius: 15))
                .overlay(RoundedRectangle(cornerRadius: 15).stroke(.white.opacity(0.07), lineWidth: 1))
            }

            if store.sessions.isEmpty {
                ContentUnavailableView("No recordings yet", systemImage: "waveform", description: Text("After a session, find its audio and on-device transcript here."))
                    .foregroundStyle(.white.opacity(0.65))
                    .padding(.top, 8)
            } else if matchingSessions.isEmpty {
                ContentUnavailableView("No matching sessions", systemImage: "magnifyingglass", description: Text("Try words from a title, transcript, summary, or bookmark label."))
                    .foregroundStyle(.white.opacity(0.65))
                    .padding(.top, 8)
            } else {
                ForEach(matchingSessions) { session in
                    NavigationLink {
                        MeetingDetailView(sessionID: session.id)
                    } label: {
                        SessionRow(
                            session: session,
                            searchQuery: sessionSearch.trimmingCharacters(in: .whitespacesAndNewlines),
                            isTranscribing: store.transcribingID == session.id
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var matchingSessions: [MeetingSession] {
        let terms = sessionSearch
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: \.isWhitespace)
            .map(String.init)
        guard !terms.isEmpty else { return store.sessions }
        return store.sessions.filter { session in
            let searchableFields = [session.title, session.transcript, session.aiSummary ?? ""] + (session.bookmarks ?? []).map(\.title)
            return terms.allSatisfy { term in
                searchableFields.contains { $0.localizedStandardContains(term) }
            }
        }
    }

    private var privacyNote: some View {
        Label("Audio and notes use complete file protection and are marked for backup exclusion. Apple treats backup exclusion as guidance. Transcription stays on device.", systemImage: "lock.shield")
            .meetingNotesScaledFont(size: 12, design: .rounded)
            .foregroundStyle(.white.opacity(0.47))
            .fixedSize(horizontal: false, vertical: true)
    }

    private var pendingIndexSaveCard: some View {
        VStack(alignment: .leading, spacing: 11) {
            Label("A recording needs to be saved to the library", systemImage: "externaldrive.badge.exclamationmark")
                .meetingNotesScaledFont(size: 14, weight: .semibold, design: .rounded)
                .foregroundStyle(.orange)
            Text(store.errorMessage ?? "The recording is available during this session. Unlock the device if needed, then retry the index save before leaving ConsentTape.")
                .meetingNotesScaledFont(size: 12, design: .rounded)
                .foregroundStyle(.white.opacity(0.75))
                .fixedSize(horizontal: false, vertical: true)
            Button {
                store.retryPendingIndexSave()
            } label: {
                Label("Retry saving session", systemImage: "arrow.clockwise")
                    .meetingNotesScaledFont(size: 13, weight: .bold, design: .rounded)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .foregroundStyle(.black)
                    .background(Color.cyan, in: RoundedRectangle(cornerRadius: 13))
            }
        }
        .padding(15)
        .background(.orange.opacity(0.09), in: RoundedRectangle(cornerRadius: 15))
    }

    private func errorCard(_ message: String, dismissible: Bool = true) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.circle.fill").foregroundStyle(.orange)
            Text(message).meetingNotesScaledFont(size: 13, design: .rounded).foregroundStyle(.white.opacity(0.82))
            Spacer(minLength: 0)
            if dismissible {
                Button { store.errorMessage = nil } label: { Image(systemName: "xmark").foregroundStyle(.white.opacity(0.5)) }
                    .accessibilityLabel("Dismiss message")
            }
        }
        .padding(14)
        .background(.orange.opacity(0.09), in: RoundedRectangle(cornerRadius: 14))
    }

    private func durationString(_ seconds: Int) -> String {
        String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
}

private struct SessionRow: View {
    let session: MeetingSession
    let searchQuery: String
    let isTranscribing: Bool

    private var matchingExcerpts: [(source: String, text: String)] {
        let terms = searchQuery
            .split(whereSeparator: \.isWhitespace)
            .map(String.init)
        guard !terms.isEmpty else { return [] }

        var excerpts: [(source: String, text: String)] = []
        if let excerpt = terms.lazy.compactMap({ excerpt(in: session.transcript, for: $0) }).first {
            excerpts.append(("TRANSCRIPT", excerpt))
        }
        if let summary = session.aiSummary,
           let excerpt = terms.lazy.compactMap({ excerpt(in: summary, for: $0) }).first {
            excerpts.append(("SUMMARY", excerpt))
        }
        let bookmarkTitles = (session.bookmarks ?? []).map(\.title).joined(separator: " · ")
        if let excerpt = terms.lazy.compactMap({ excerpt(in: bookmarkTitles, for: $0) }).first {
            excerpts.append(("MOMENT", excerpt))
        }
        return excerpts
    }

    private func excerpt(in text: String, for query: String) -> String? {
        let source = text as NSString
        let match = source.range(of: query, options: [.caseInsensitive, .diacriticInsensitive])
        guard match.location != NSNotFound else { return nil }

        let context = 34
        let start = max(0, match.location - context)
        let end = min(source.length, NSMaxRange(match) + context)
        let snippet = source.substring(with: NSRange(location: start, length: end - start))
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
        return (start > 0 ? "…" : "") + snippet + (end < source.length ? "…" : "")
    }

    var body: some View {
        HStack(spacing: 13) {
            Image(systemName: "waveform")
                .meetingNotesScaledFont(size: 16, weight: .semibold)
                .foregroundStyle(.cyan)
                .frame(width: 45, height: 45)
                .background(.cyan.opacity(0.11), in: RoundedRectangle(cornerRadius: 14))
            VStack(alignment: .leading, spacing: 5) {
                Text(session.title).meetingNotesScaledFont(size: 14, weight: .semibold, design: .rounded).foregroundStyle(.white).lineLimit(1)
                Text("\(session.createdAt.formatted(date: .abbreviated, time: .shortened)) · \(Int(session.duration / 60)) min")
                    .meetingNotesScaledFont(size: 11, design: .rounded).foregroundStyle(.white.opacity(0.48))
                ForEach(Array(matchingExcerpts.enumerated()), id: \.offset) { entry in
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(entry.element.source)
                            .meetingNotesScaledFont(size: 9, weight: .bold, design: .rounded)
                            .tracking(0.6)
                            .foregroundStyle(.cyan.opacity(0.85))
                        Text(entry.element.text)
                            .meetingNotesScaledFont(size: 11, design: .rounded)
                            .foregroundStyle(.white.opacity(0.65))
                            .lineLimit(2)
                    }
                    .padding(.top, 2)
                }
            }
            Spacer(minLength: 0)
            if isTranscribing { ProgressView().tint(.cyan) }
            else { Image(systemName: session.transcript.isEmpty ? "text.badge.plus" : "text.alignleft").foregroundStyle(.cyan.opacity(0.8)) }
        }
        .padding(13)
        .background(Color(red: 0.105, green: 0.12, blue: 0.16), in: RoundedRectangle(cornerRadius: 17))
        .overlay(RoundedRectangle(cornerRadius: 17).stroke(.white.opacity(0.06), lineWidth: 1))
    }
}
