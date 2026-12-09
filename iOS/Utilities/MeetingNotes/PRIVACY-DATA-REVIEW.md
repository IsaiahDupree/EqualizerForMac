# ConsentTape privacy and data-flow review

Review scope: local source implementation for the ConsentTape MVP. This is an engineering review, not a legal opinion, App Store review, or runtime security certification.

## Data inventory

| Data | Source | Local use and storage | External disclosure |
|---|---|---|---|
| Microphone audio | User starts a foreground recording after confirming everyone present agreed | App-managed .m4a file in Application Support; complete file protection and backup-exclusion request | Only if the user separately chooses Share audio |
| Session title, date, duration, filename | Created by the app; title can be edited by the user | sessions.json in Application Support | Included in the combined notes text only after preview and explicit share |
| Transcript | Optional, user-triggered Speech recognition with requiresOnDeviceRecognition | Saved in the protected local index; editable by the user | Transcript-only or combined notes export after review and explicit share |
| Summary draft and saved summary | Optional on-device Foundation Models request based only on the selected saved transcript | Draft remains in memory until reviewed; saved summary is stored in the protected local index | Summary-only or combined notes export after review and explicit share |
| Bookmarks | User labels a playback timestamp | Saved in the local index | Included in combined notes export after preview |
| Playback rate and transcription locale preference | User selection | UserDefaults | Not transmitted |

## Data flow

1. Microphone permission is requested only when the user starts recording. A per-recording consent confirmation is required before permission is requested. The UI shows a recording state and Stop control.
2. Audio is written to an app-managed file created with complete file protection, marked for backup exclusion, and rechecked after recorder setup and recording. Recording stops when the app deactivates or an audio interruption begins. If setup is pending and the app backgrounds, the pending start is canceled; the app also checks that it is active immediately before recording.
3. Speech permission is requested only after the user chooses transcription. The locale list is filtered through supportsOnDeviceRecognition; each request requires on-device recognition. The Speech task can be canceled, and a canceled task does not save a transcript.
4. Optional Foundation Models summary generation reads only the selected transcript snapshot. The draft is cancellable, editable, and checked against the transcript snapshot before save.
5. Text exports display the exact selected fields and content in a review sheet before presenting the system share sheet. Audio export is a separate action. No export runs automatically.
6. Deletion is confirmed. The app removes the index entry first and then deletes only the validated app-managed filename. If index persistence fails, the in-memory session and file are retained.

## Storage safeguards and recovery

- The existing ClearRecord storage path is preserved for compatibility.
- On launch, the app reapplies backup exclusion and complete file protection to the directory, index, and every referenced audio file.
- On write, the directory and destination files are checked again. The JSON index uses atomic writes with complete file protection.
- If directory, index, or audio protection cannot be confirmed, or the index cannot be decoded, the app sets canModifyLibrary to false. Existing data is retained where readable and mutation controls are disabled. If an otherwise protected recording cannot be written to the index, it remains available in the current session and the user can retry the index save before other changes.
- An unreadable sessions.json is preserved; it is never silently treated as an empty library and overwritten.
- Session audio filenames are validated as app-local .m4a basenames before resolving, reading, sharing, or deleting a path. Invalid/missing audio references leave the note record visible and are reported to the user.
- Backup exclusion is best effort. Users who need portability can explicitly export selected content. No automatic network synchronization exists.
- Sensitive screens apply privacySensitive and a neutral cover whenever the scene is not active.

## Capability and consent boundaries

- Recording captures microphone input only. No calls, system audio, other apps, hidden capture, or background capture.
- The consent checkbox cannot determine whether consent is legally sufficient. Consent rules vary by jurisdiction and the app provides no legal advice.
- Speech locale support and accuracy vary by hardware, OS configuration, language, accent, and recording quality. Unsupported on-device recognition leaves the original recording intact.
- Foundation Models may be unavailable and can make mistakes. Summary claims are suggestions that require transcript review.
- No speaker identification, transcription guarantee, legal/compliance conclusion, automatic calendar/contact import, or automatic share is claimed.

## Runtime gates not covered by this source review

No tests, simulator launches, phone installs, network calls, or distribution steps were performed for this review. Device/runtime validation is still required for microphone and Speech permission flows, file protection while locked, interruption and foreground behavior, Speech locale availability and cancellation, AVAudio recording/playback, Foundation Models availability and output quality, App Shortcuts, Dynamic Type and VoiceOver, and share/save destinations. Store privacy labels and consent/legal copy require separate review before publication.
