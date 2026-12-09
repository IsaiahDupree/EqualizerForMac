# iOS utility app build status

Updated 2026-12-08. This is the working record for the active sequential app-development goal.

## Completion unit

Finish one app's local MVP before opening the next project: implement its core user workflow, real iOS integrations, setup and error states, privacy/capability boundaries, accessibility basics, and project documentation; then compile it for the generic iOS Simulator target with its intended SDK. Builds compile only. Do not run tests unless Isaiah requests them. iPhone installs, publication, deployment, cloud builds, and paid research are out of scope. Device-only behavior and any required qualified reviews remain explicit follow-up gates.

## Portfolio order

| Order | Working app | Project | Status |
|---:|---|---|---|
| 1 | Meno Notes | `LifeStageJournal` | Local MVP implemented; generic Simulator build succeeded with iOS 27.2 SDK on 2026-12-08. No tests or device install. Release gates remain in the project brief. |
| 2 | Item Cabinet | `PersonalInventory` | Local MVP implemented; generic Simulator build succeeded with iOS 27.2 SDK on 2026-12-08. No tests or device install. Release gates remain in the project brief. |
| 3 | Creator Capture | `CreatorCapture` | Local MVP implemented; app and widget targets compiled successfully with the iOS 27.2 SDK on 2026-12-08. No tests or device install. Release gates remain in the project brief. |
| 4 | Track Study | `TrackStudy` | Local MVP implemented; app and widget targets compiled successfully with the iOS 27.2 SDK on 2026-12-08. No tests or device install. Release gates remain in the project brief. |
| 5 | Video Study | `VideoStudy` | Local MVP implemented; compiled successfully with the iOS 27.2 SDK on 2026-12-08. No tests or device install. Release gates remain in the project brief. |
| 6 | ConsentTape | `MeetingNotes` | Local MVP implemented; generic Simulator build succeeded with iOS 27.2 SDK on 2026-12-08. No tests or device install. Runtime/release gates remain in the project brief. |
| 7 | Gear Archive | `ReceiptVault` | Local MVP implemented; generic Simulator build succeeded with iOS 27.2 SDK on 2026-12-08. No tests or device install. Runtime/release gates remain in the project brief. |
| 8 | BriefStack | `PocketBrief` | Local MVP implemented; generic Simulator build succeeded with iOS 27.2 SDK on 2026-12-08. No tests or device install. Runtime/release gates remain in the project brief. |
| 9 | ZoneTrace | `ZoneCoach` | Local MVP implemented; generic Simulator build succeeded with iOS 27.2 SDK on 2026-12-08. No tests or device install. Runtime/release gates remain in the project brief. |
| 10 | Spoken Study | `SpokenStudy` | Local MVP implemented; generic Simulator build succeeded with the installed iOS 27.2 SDK on 2026-12-08. No tests or device install. Runtime/release gates remain in the project brief. |
| 11 | Screenshot Scout | `ScreenshotScout` | Local MVP implemented; generic Simulator build succeeded with the installed iOS 27.2 SDK on 2026-12-08. No tests or device install. Runtime/release gates remain in the project brief. |
| 12 | TuneIndex | `MusicFileDiscovery` | Local MVP implemented; generic Simulator build succeeded with the installed iOS 27.2 SDK on 2026-12-08. No tests or device install. Runtime/release gates remain in the project brief. |
| 13 | DNG Desk | `RAWStudio` | Local MVP implemented; generic Simulator build succeeded with the installed iOS 27.2 SDK on 2026-12-08. No tests or device install. Runtime/release gates remain below. |

## Meno Notes outcome

- Dated personal notes: create, edit, review, and confirmed delete.
- Optional context tags, six-month counts of self-entered notes, and tag counts without symptom scoring or interpretation.
- Date-ranged appointment note, editable and explicitly confirmed as reviewed before share/save. Export excludes HealthKit records.
- Optional user-initiated, read-only HealthKit categories; manual journal remains usable if unavailable.
- Local file protection, backup exclusion, storage-recovery behavior, privacy-sensitive views, and inactive-scene cover.
- Source-level data-flow review: `Utilities/LifeStageJournal/PRIVACY-DATA-REVIEW.md`.
- Generic Simulator compile passed; HealthKit runtime behavior, accessibility, translations, and release review were not verified.

## Item Cabinet outcome

- Manual item records with category, location, serial/model details, notes, multi-photo selection/capture, and browse/search.
- On-device Vision text and barcode reading; label matching ranks text overlaps and does not claim identity verification.
- Optional Foundation Models item-field suggestions stay device-side, can be cancelled, remain editable, and avoid value/condition/authenticity guesses.
- Protected local JSON/photo copies, backup exclusion, recovery state, and private-content screen cover.
- CSV preview and explicit share/save file export; metadata scope is disclosed and spreadsheet formula-like fields are prefixed for safer opening.
- Source-level data-flow review: `Utilities/PersonalInventory/PRIVACY-DATA-REVIEW.md`.
- Generic Simulator compile passed; camera/picker/Vision/model/export/Shortcut runtime behavior, accessibility, localization, and release review were not verified.

## Creator Capture outcome

- Private shoot briefs with reorderable shot lists; attach user-selected photos and clips or capture them in-app, and review/share/remove only the app's private copies.
- Optional iOS 27 on-device scene-note suggestions are cancellable, editable, and saved only after explicit confirmation. DNG capture is surfaced only when supported by the active camera format.
- CSV review shows the fields and first three ordered records before explicit share/save; it exports shot metadata only and prefixes formula-like text.
- Local project and media files use file protection and backup exclusion; the app uses an inactive-scene privacy cover. Its widget reports aggregate counts only and distinguishes unavailable snapshots.
- Source-level data-flow review: `Utilities/CreatorCapture/PRIVACY-DATA-REVIEW.md`.
- App and widget targets compiled for generic iOS Simulator with the installed iOS 27.2 SDK. No tests or device install; camera, DNG, permissions, on-device model, App Group/widget, export destinations, accessibility, localization, and release review remain unverified.

## Track Study outcome

- User-selected local audio import with ordered batch progress, stop-after-current-file control, partial-failure reporting, audio-track validation, and cleanup of failed/partial copies.
- Local playback with pitch-preserving speed options; saved markers, A/B loops, search/sort, and navigation to optional analysis timestamps.
- Optional cancellable iOS 27 Music Understanding analysis stays local, labels pace separately from BPM, describes exact matches as browsing aids, and does not claim streaming access or harmonic compatibility.
- Complete file protection and backup-exclusion requests cover the app-managed library. If the library is unreadable or private-storage controls fail, existing files are preserved and writes are disabled.
- Full practice-plan text is reviewed before Share or Save to Files. Audio is never part of that export. The Siri marker action reports a failed save accurately.
- The widget stores only counts/status and distinguishes unavailable data from an empty library; private screens are covered while inactive.
- Source-level data-flow review: `Utilities/TrackStudy/PRIVACY-DATA-REVIEW.md`.
- App and widget targets compiled for generic iOS Simulator with the installed iOS 27.2 SDK. No tests or device install; file picker/playback, framework output, Siri, App Group/widget, export destinations, accessibility, localization, and release review remain runtime/release gates.

## Video Study outcome

- User-selected video import with visible progress and cancel-after-current-step behavior; invalid and canceled copies are removed before a library record is committed.
- AVPlayerViewController playback, timestamped notes, search, saved resume position, and explicit private-copy deletion. The app uses the system's subtitle selection and style controls and does not receive or save generated transcripts.
- Opt-in Spotlight indexing includes only video titles and IDs; App Shortcuts can open a selected item or resume the latest imported video.
- The video directory and JSON library request complete file protection and backup exclusion. Attribute failure makes library changes read-only; failed deletion restores the record when possible.
- Study-note text is previewed with its fields and exact contents before Share or Save to Files; video, resume position, and captions are excluded.
- Sensitive screens use an inactive-scene cover. Source-level data-flow review: `Utilities/VideoStudy/PRIVACY-DATA-REVIEW.md`.
- Generic iOS Simulator compile passed with the installed iOS 27.2 SDK. No tests or device install; codec playback, subtitles/languages, progress/resume, Spotlight, App Shortcuts, export destinations, accessibility, localization, and release review remain runtime/release gates.

## ConsentTape outcome

- Consent-confirmed foreground recording with a visible stop control, background/interruption stop behavior, two-hour cap, searchable session library, playback, seeking, playback speed, and labeled moment bookmarks.
- Speech permission is requested only for user-started transcription. The locale picker reflects system-reported on-device support; recognition requires on-device processing, supports cancellation, and does not overwrite an existing transcript. Transcript corrections are editable and saved locally.
- Optional iOS 27 Foundation Models summaries use the saved transcript only, remain editable, can be canceled, and require explicit review/save. App Intents expose specific foreground workflows without automatic capture, save, or share.
- Complete file protection and backup-exclusion requests cover the app directory, session index, and recordings. Unreadable indexes are preserved; protection failures disable changes; a failed session-index save remains visible during the current session with an explicit retry action. Audio names are validated before file access.
- Meeting-note, transcript-only, and summary-only exports show their contents and file scope before the system share sheet. Audio remains a separate explicit export. Deletion requires confirmation and changes the index before removing the selected app recording.
- Dynamic Type-scaled text, VoiceOver labels, an inactive-scene privacy cover, participant-consent caveat, missing-audio state, and setup/storage error messages are implemented. Source-level data-flow review: `Utilities/MeetingNotes/PRIVACY-DATA-REVIEW.md`.
- Generic iOS Simulator compile passed with the installed iOS 27.2 SDK on 2026-12-08. No tests, simulator launch, or phone install; microphone/Speech permission, interruption timing, file protection while locked, device Speech locales and accuracy, Foundation Models output, App Shortcuts, playback, accessibility, export destinations, localization, and release/legal review remain gates.

## Gear Archive outcome

- Local receipt/gear records through a Photos picker, camera capture, or coordinated Files PDF import. PDFs are capped at 40 MB and 50 pages; Vision reads pages locally and the first page preview plus the original PDF are stored separately.
- Editable gear name, serial number, merchant, purchase date, amount, currency, other purchased items, notes, and an optional user-entered warranty date. No warranty term is inferred, coverage interpreted, or reminder scheduled.
- Optional cancellable iOS 27 Foundation Models field suggestions use OCR text on device, require an available system model, and remain editable until the user saves.
- Protected local JSON, image, and PDF files request complete file protection and backup exclusion. Damaged indexes are preserved; protection failures disable changes; missing attachments remain visible as recovery states.
- Local search includes the gear name, serial, purchase/warranty data, notes, and OCR. The Find Gear Receipts App Intent opens the local search without reading record details or match counts aloud.
- CSV and per-record text show the exact content before Share/Save. CSV protects formula-like values and excludes OCR and attachments; original PDF export is a separate user action. Confirmed deletion removes only the app's private copies after the index update.
- Dynamic system text, VoiceOver-aware labels, inactive-scene privacy cover, and data-flow review: `Utilities/ReceiptVault/PRIVACY-DATA-REVIEW.md`.
- Generic iOS Simulator compile passed with the installed iOS 27.2 SDK on 2026-12-08. No tests or device install; Photo/camera/PDF provider behavior, OCR quality, Siri/App Intent handoff, Foundation Models, file protection while locked, export destinations, accessibility, translations, and release review remain gates.

## BriefStack outcome

- User-selected PDF/TXT/Markdown imports use coordinated copies with visible cancellation and bounded size/page/character limits. PDFKit extracts selectable text with page markers; scanned PDFs are clearly rejected without OCR.
- Apple's on-device Foundation Models creates a structured, editable draft with cancellation checks and source page references where available. The generated or edited draft is saved only after an explicit Save action.
- Local search, optional title-only Spotlight/App Intents, and an optional WidgetKit extension are included. The widget shares only document/brief-present booleans through its App Group.
- Local source, extracted text, and index request complete file protection and backup exclusion. Damaged indexes are preserved and read-only; missing attachments remain visible. Content screens use an inactive-scene privacy cover.
- Exact plain-text content is previewed before Share or Save to Files. Export excludes the source and other library records.
- Source-level data-flow review: `Utilities/PocketBrief/PRIVACY-DATA-REVIEW.md`.
- No tests or device install. Foundation Models availability/quality, picker providers, App Group/widget, Spotlight/App Intents, locked-device protection, exports, accessibility, localization, and release review remain gates.
- Generic Simulator build passed with Xcode/iOS Simulator SDK 27.2 on 2026-12-08. No tests or device install.

## ZoneTrace outcome

- User-initiated, read-only HealthKit access for workouts, heart rate, and cycling power. Up to 100 recent workouts show HealthKit's zone durations, thresholds, workout source, activity scope, and threshold configuration source; absent zone groups are displayed as missing rather than inferred.
- Preferred heart-rate or cycling-power thresholds are shown when HealthKit provides them. Empty HealthKit results are explicitly ambiguous because the API does not reveal whether read access was denied.
- Separate manual workout logs allow one to ten zones. Blank time values persist as unknown rather than zero; known zone time is capped at workout duration.
- Manual JSON data requests complete file protection and backup exclusion. Damaged/unprotectable logs are preserved and read-only. HealthKit records remain in memory and are never copied into manual records.
- Health and manual details use an inactive-scene privacy cover. No account, network client, telemetry, HealthKit writes, export, or model dependency.
- Source-level data-flow review: `Utilities/ZoneCoach/PRIVACY-DATA-REVIEW.md`.
- Generic Simulator build passed with Xcode/iOS Simulator SDK 27.2 on 2026-12-08. No tests or device install; HealthKit permission/source coverage, locked-device protection, accessibility, localization, and release privacy declarations remain gates.

## Spoken Study outcome

- User-selected audio import creates a private copy capped at 1 GB per file, checks that the file contains playable audio, and reports partial failures. Users can listen at 0.75×–2× speed, seek, skip, and resume from a locally saved position.
- User-provided VTT, SRT, or UTF-8 text transcripts are capped at 10 MB and 500,000 characters. Search, cue seeking, notes, favorites, and timestamped bookmarks stay in the local library. No other-app, system-output, call, or protected-stream audio access and no automatic transcription are implemented.
- The app's own playback is exposed through iOS 27 NowPlaying controls. A Siri App Shortcut explicitly resumes the latest imported item without reading its title aloud.
- Optional cancellable Foundation Models generation uses transcript text only, caps each request at 50,000 characters, and presents an editable draft that remains unsaved until explicit review/save. The model is not replaced with a cloud service when unavailable.
- The local index, transcripts, and audio copies request complete file protection and backup exclusion. Damaged/unsupported indexes are preserved and read-only; failed writes attempt rollback. Missing audio remains visible while notes/transcripts stay available.
- Text export previews the exact notes, transcript, saved guide, and bookmarks; audio is excluded. Track removal is confirmed and affects only the app's private copy. The app uses an inactive-scene privacy cover and Dynamic Type-aware semantic text styles with VoiceOver labels.
- Source-level data-flow review: `Utilities/SpokenStudy/PRIVACY-DATA-REVIEW.md`.
- Generic iOS Simulator compile passed with the installed iOS 27.2 SDK on 2026-12-08. No tests or device install; background/interruption behavior, route changes, transcript dialects, Foundation Models output, Siri handoff, locked-device protection, backups, exports, VoiceOver, Dynamic Type layout, localization, and release review remain runtime/release gates.

## Screenshot Scout outcome

- Imports user-selected images (up to 100 MB) and videos (up to 2 GB), performs local Vision OCR/classification, samples up to five video frames, and offers cancellable image descriptions through the on-device Foundation Models framework when supported.
- Searches recognized text, labels, descriptions, and sampled timestamps; exact SHA-256 duplicates are skipped. Visual similarity remains a manual review hint.
- Includes a persistent review queue, local storage review, missing-copy recovery states, explicit private-copy deletion, and JSON inventory preview before Save to Files.
- Library data requests complete file protection and backup exclusion. Unreadable indexes, unsafe index paths, and failed rollback preserve existing files and disable changes. App content is obscured when inactive.
- Source-level data-flow review: `Utilities/ScreenshotScout/PRIVACY-DATA-REVIEW.md`.
- Generic Simulator compile passed with the installed iOS 27.2 SDK on 2026-12-08. No tests or device install; Photos/File provider behavior, Vision/model quality, locked-device protection, backup behavior, share/export destinations, accessibility, localization, and release review remain gates.

## TuneIndex outcome

- Imports user-selected audio through coordinated, bounded 1 MB copies, rejecting files over 500 MB and batches above 20. AVFoundation confirms an audio track and duration before the local index is updated.
- Uses Music Understanding on device for rhythm/BPM, key, structure, pace, instrument activity, and loudness when the iOS 27 SDK/runtime is available. Analysis is sequential and cancellable; fields are kept distinct, with pace shown separately from BPM and no key-compatibility claims.
- Provides multi-field search, favorite/analyzed filters, sorting, descriptor detail, and an authenticated App Shortcut that returns up to five matching titles. CSV export previews its scope and content and excludes audio paths/files.
- App-managed audio/index files request complete file protection and backup exclusion; the app reapplies them after writes. Damaged/newer indexes, unsafe paths, storage-attribute errors, and failed partial-copy cleanup preserve existing records and disable mutations. Missing audio remains visible; confirmed removal touches only the private copy. Catalog content is covered while the app is inactive.
- Source-level data-flow review: `Utilities/MusicFileDiscovery/PRIVACY-DATA-REVIEW.md`.
- Generic Simulator compile passed with the installed iOS 27.2 SDK on 2026-12-08. No tests or device install. Music Understanding is documented as Beta; file-provider behavior, codec/model output, Siri authentication/response, locked-device protection, backup behavior, exports, accessibility, localization, and release review remain gates.

## DNG Desk outcome

- Imports a user-selected RAW/DNG through Files or explicit document handoff; copies it with coordinated 1 MiB chunks and a hard 512 MiB limit while leaving the selected source unchanged.
- Uses `CIRAWFilter` for a selected-image preview, exposure/shadow controls and file-supported contrast/detail/noise controls; saves per-image settings and restores decoder defaults.
- Shows a missing-copy recovery message, stop-after-current-step import state, and a visible read-only warning when app-managed storage protection cannot be confirmed.
- Reviews the preview, dimensions, and active adjustments before full-resolution JPEG rendering and system file export. All delete entry points require confirmation and remove only the app's private copy.
- Requests complete file protection and backup exclusion; includes inactive-scene privacy cover, Dynamic Type text styles, and VoiceOver slider values. Source-level data-flow review: `Utilities/RAWStudio/PRIVACY-DATA-REVIEW.md`.
- Generic Simulator compile succeeded with Xcode 27.2 and iOS Simulator SDK 27.2 on 2026-12-08. No tests, simulator launch, or device install. Sample RAW/provider support, RAW 9 behavior, peak memory, export quality/metadata, locked-device protection, accessibility, localization, and release review remain gates.
