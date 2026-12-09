# ConsentTape

ConsentTape is a local-first interview and meeting recorder for iPhone and iPad, with an iOS 17 baseline and optional iOS 27 Foundation Models summaries.

## Core workflow

1. Confirm that everyone whose voice will be recorded has agreed.
2. Start a visible foreground recording and stop it manually, when the app deactivates, or when an audio interruption begins. A recording is limited to two hours.
3. Find saved sessions by title, transcript, summary, or bookmark label. Play recordings, seek, change playback speed, and bookmark moments.
4. Request on-device transcription for a language the current device reports as supported. Correct the transcript before saving if needed.
5. Optionally create an editable on-device summary on supported iOS 27 devices. Review and save it explicitly.
6. Preview the exact text and fields before sharing or saving notes. Share audio only through its separate, explicit audio-file action.

The consent checklist is a reminder, not legal advice. Recording consent requirements vary by location. ConsentTape does not establish that a recording is lawful.

## Data and privacy

- Audio is recorded through the app's microphone permission. ConsentTape does not capture calls, other apps' audio, or system playback.
- Audio files and the session index remain in the app's Application Support directory. The directory, index, and audio files request complete file protection and backup exclusion.
- Backup exclusion is a request to the operating system, not a guarantee. No cloud account, analytics SDK, app server, advertising SDK, or third-party transcription provider is used.
- If private storage cannot be confirmed, the library switches to read-only mode. Existing content remains available where readable; new recordings and saved changes are disabled. An unreadable index is preserved rather than overwritten. If a completed recording cannot be indexed, ConsentTape keeps it available in the current session and offers an explicit retry before allowing other changes.
- Transcription requests require on-device recognition. The app never falls back to network recognition. Speech permission is requested only after the user chooses transcription.
- Foundation Models summaries use only the saved transcript and are optional. Drafts can be canceled, remain editable, and are not saved until the user chooses Save. Model output may omit or invent details; review names, dates, decisions, and action items against the transcript.
- Text exports show their exact contents in a preview. The combined notes export includes title, date, duration, summary, transcript, and bookmarked moments as available; it never includes audio. Transcript-only and summary-only exports are separate. The system share sheet may offer destinations such as Save to Files.
- Audio export is a separate explicit action and includes only the selected app recording. ConsentTape never shares automatically.
- Deletion requires confirmation, updates the local index first, then removes only the selected app-managed audio file. If the index cannot be saved, the record and audio are kept.
- Private views are marked sensitive and covered while the app is inactive. User text scales with Dynamic Type. Recording setup is canceled if the app backgrounds while a microphone permission request is pending.

The existing ClearRecord Application Support directory and clearRecord.* preferences are retained for continuity with earlier local versions. This is a storage namespace only; the app is branded ConsentTape.

## Platform integrations and boundaries

| Integration | Used for | Boundary |
|---|---|---|
| AVFAudio / AVAudioRecorder | Foreground microphone recording | Does not record calls or receive another app's/system audio |
| AVAudioPlayer | Local playback, seeking, and playback speed | Playback stops on app deactivation; background playback is not enabled |
| Speech | Explicit transcription of a saved recording | Requires an OS-reported on-device locale and permission; no network fallback |
| Foundation Models | Optional editable transcript summary | iOS 27+, compatible device and available model required; output requires human review |
| App Intents | User-invoked transcription and summary workflows | Runs in the foreground; no automatic capture, sharing, or summary save |
| Application Support | Local sessions, transcript, summary, bookmarks, and audio | Complete file protection and backup-exclusion requests are verified on each launch/write; failures block changes |

The app does not access Contacts, Calendar, Photos, Health, external microphones, meeting platforms, or other apps' data. It does not identify speakers or generate legal/compliance advice. It does not claim word-perfect transcription, speaker diarization, cloud backup, or universal language support.

## Local build

From the repository root, run:

> bash iOS/MarketMap/build-portfolio-apps.sh --project MeetingNotes

The portfolio build script runs XcodeGen and a single-job generic iOS Simulator compile with signing disabled. It does not run tests, launch a simulator, install to a device, archive, upload, publish, deploy, or invoke a cloud build.

## Verification and open gates

The local MVP source has been compiled with the installed iOS SDK. No test suite or simulator/device run is part of this goal. Actual microphone prompts, consent UX, interruptions, file protection while locked, Speech permissions and supported locales, cancellation timing, playback, Dynamic Type/VoiceOver behavior, Foundation Models availability and output quality, App Shortcuts, and share-sheet destinations remain runtime/release checks on supported hardware. The first localization is English; all store copy and legal/privacy wording require appropriate review before distribution.

Apple API references: [AVAudioRecorder](https://developer.apple.com/documentation/avfaudio/avaudiorecorder), [AVAudioPlayer](https://developer.apple.com/documentation/avfaudio/avaudioplayer), [Handling audio interruptions](https://developer.apple.com/documentation/avfaudio/handling-audio-interruptions), [Speech recognition](https://developer.apple.com/documentation/speech), [Foundation Models](https://developer.apple.com/documentation/foundationmodels), [App Intents](https://developer.apple.com/documentation/appintents/app-intents), and [iCloud backup data optimization](https://developer.apple.com/documentation/foundation/optimizing-your-app-s-data-for-icloud-backup).
