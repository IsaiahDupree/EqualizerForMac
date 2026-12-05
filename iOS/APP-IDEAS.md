# iOS utility app opportunities

Updated 2026-12-04. Apple's release page currently lists iOS 27.2.1 as the newest public release, iOS 27.3 beta 3 as the newest iOS beta, and Xcode 27.2 as stable. The portfolio now has thirteen locally buildable targets; the full build script does not launch a simulator or install an app on a phone.

These are product hypotheses, not validated demand, revenue forecasts, or blanket compatibility claims. iOS 27 adds useful building blocks, but several app ideas are better features inside the products we already have.

## What iOS 27 adds to the app toolbox

| Capability | What it enables | Important boundary |
|---|---|---|
| Foundation Models | On-device text and image understanding, summaries, extraction, structured output, generation, and tool calling | Device/model capability must be checked. Image input needs a vision-capable model. No built-in video attachment; selected video can be sampled into frames. Cloud model providers exist in the API, but metered cloud inference is outside our current authorization. |
| Core AI | Run supported custom models locally for classification, ranking, or generation | Requires model preparation and device-fit checks for memory, performance, supported hardware, and background inference. A framework alone is not a product. |
| App Intents and Siri/Spotlight schemas | Make app content discoverable and app actions available through system intelligence and natural language | Keep ordinary Shortcuts and in-app controls as the dependable path; broader Siri AI behavior may depend on beta, language, region, and device availability. App Intent data is governed by Apple's use restrictions. |
| Music Understanding | Analyze supplied audio on device across rhythm, key, structure, pace, instruments, and loudness | The framework is beta. Start with user-selected audio files and verify file support and outputs; do not promise protected streaming catalog access. |
| NowPlaying | Connect an app's own playback to Lock Screen, Control Center, Dynamic Island, and CarPlay | System playback surfaces do not grant access to audio from other apps. |
| Camera and imaging improvements | Build faster-launching capture flows, high-resolution capture, and improved RAW workflows | Photo library and file access remain permission- or selection-based. Vision OCR, labels, and similarity are useful existing APIs, not exclusive new iOS 27 access. |
| Media Device / AVSystemRouting | Stream media from an iPhone to supported remote playback hardware | Requires an entitlement and is purpose-limited by Apple's agreement. The docs do not establish a same-phone audio-processing path or unrestricted access to other apps' audio. Do not use this to promise Sonance cross-app EQ. |

## Ranked opportunities

| Priority | Product type | Concrete app direction | Build decision and guardrail |
|---:|---|---|---|
| 1 | Personalized audio playback and EQ | **Sonance EQ for iPhone**: edit and audition EQ on user-selected files; AUv3 for compatible hosts; saved profiles, A/B, speech modes, timer, and accessible controls | Keep building on established audio APIs. Do not claim it processes every other app. Media Device same-phone routing is not an approved foundation. |
| 2 | Creator and personal media library | **Screenshot Scout**: index user-selected photos/videos, search OCR and sampled frames, review similar images, describe a chosen frame, export an inventory, and manage private copies | Existing prototype; local build passes. Keep description suggestions reviewable and deletion explicit. |
| 3 | Relationship capture assistant | **EverReach Capture**: share a screenshot, review OCR/contact match, save an edited note, and optionally draft a follow-up | Implemented in EverReach. The Xcode 27.2 native Debug host/share extension compile and local Expo iOS bundle export passed. Integrated Release workspace build stalled in `ibtool` waiting on CoreSimulator; no simulator was launched. Runtime share handoff remains unverified. User selection/share is the access boundary. |
| 4 | Consented meeting/interview notes | **Clear Record**: foreground recording, local transcription, searchable sessions, bookmarks, editable summary drafts, and App Shortcuts | Existing prototype; local build passes. No call capture or arbitrary background recording. |
| 5 | Music practice and file library | **Track Study**: analyze user-provided tracks, find practice points by musical descriptors, mark passages, and slow playback | Existing prototype; local build passes. Music Understanding is beta and runtime results still need review. |
| 6 | Speech and headphone sound profiles | **Sonance Voice / Headphone Coach / Sleep / Focus** modes for dialogue clarity, listening preferences, timer, and speaker profiles | Start as Sonance EQ features because they share the same playback and DSP. Split only if a separate audience and workflow emerge. The preference assistant does not measure a headphone. |
| 7 | Receipt and warranty organizer | Capture/select a receipt, extract merchant/date/amount/item fields for review, attach a warranty date, and search locally | Receipt Vault is now implemented as a locally buildable iOS 17+ prototype using Vision OCR and optional iOS 27 on-device text extraction. Its image, OCR, and editable fields remain user-selected/reviewed; camera, picker, OCR accuracy, and model behavior need supported-runtime review. |
| 8 | Creator capture and shot list | Projects and briefs, shot checklist, multiple photo/video attachments, per-item preview/share/remove, editable on-device scene-note suggestions, CSV shot-list export, and user-initiated media handoff into Screenshot Scout | Creator Capture now imports mixed selections, records clips up to 60 seconds, migrates prior single-image project indexes, and shares image/movie files for Screenshot Scout indexing. Generic Simulator compilation passes; runtime camera, share-sheet, file-open, and model behavior still need review. |
| 9 | Personal inventory catalog | Capture/select multiple images; OCR visible labels; browse by category/location; match a scanned label against saved item fields and OCR; suggest editable item/category/brand/model/serial details; search locally; export metadata | Personal Inventory now supports multiple private photos per item, category/location filters, and a user-reviewed label match flow ranked by exact word overlap with visible match fields. Legacy single-photo index entries remain readable. The iOS 27 image suggestion path remains optional. Matches are suggestions; the app makes no price, authenticity, or condition claims. |
| 10 | Music file discovery | Search user-supplied files by key, pace, structure, instrument activity, and energy/loudness descriptors | Implemented as a standalone local catalog/search prototype. It is distinct from Track Study's practice-player workflow. Music Understanding is iOS 27-only and beta; no protected-stream or other-app audio access is assumed. |
| 11 | Spoken-content study player | A focused player for user-owned podcast/audiobook files with transcript search, bookmarks, speed controls, and NowPlaying surfaces | Implemented as Spoken Study; its iOS 27 generic Simulator target builds. Runtime playback and system-control behavior remain unverified. |
| 12 | Siri/Spotlight utility layer | Find an EverReach contact, open a saved track or Video Study library item, mark a practice point, or prepare a transcript summary using app entities/actions | Video Study now provides an opt-in, title-only Spotlight index, an OpenIntent, and App Shortcuts. Extend the pattern to the other apps where it fits. The dedicated Video schema was announced in iOS 27.3 beta; this Mac's stable Xcode 27.2 SDK does not contain it yet. |
| 13 | Custom offline AI assistant | A specialized inventory, media, or document utility using an on-device Core AI model | Exploratory until a user problem, model, hardware floor, memory budget, and performance target are chosen. |
| 14 | Remote media-device sender | A dedicated iPhone-to-remote-hardware media sender | Technically and contractually constrained; not recommended as a Sonance EQ extension without written Apple guidance. |
| 15 | Document and research workbench | A local-first notebook that catalogs user-selected documents, extracts searchable metadata, and exports explicit summaries | SwiftUI's new document and large-list support can improve the workflow; document-picker access and user review still define the boundary. |
| 16 | Widget companion | A Home Screen/Lock Screen glance view for a saved Sonance preset, Track Study practice point, or EverReach follow-up | Treat widgets and App Intent configuration as a feature of an existing app, with the main app remaining the full workflow. |
| 17 | Heart-rate and cycling-zone coach | A personal training log that charts workouts against authorized heart-rate or cycling-power zones | Implemented as Zone Coach using iOS 27 `HKWorkoutZoneGroup` data and preferred thresholds, plus separate one-to-ten-zone manual entries. HealthKit permission, device-source coverage, and data availability need runtime validation. |
| 18 | RAW photo development utility | **RAW Studio** imports user-selected RAW/DNG files, applies editable `CIRAWFilter` exposure/shadow/contrast/noise/sharpness adjustments, preserves the private source, and exports a developed full-resolution JPEG | Implemented as a local iOS 27 target; generic Simulator build passes with Xcode 27.2. RAW 9 is selected per file when the SDK reports support. Camera-file coverage, decoder resources, memory use, and export quality need runtime checks. |
| 19 | Controller companion or game | A controller practice utility or original iOS game built for expanded controller support | Possible with new controller/tooling support, but outside the current utility-app build order. |
| 20 | Menopause and life-stage health journal | A private journal for user-entered notes with optional read-only HealthKit menopausal-state and bleeding-after-menopause records | Implemented as LifeStage Journal, a local iOS 27 prototype. Journal files use complete file protection and are excluded from backups; Health records are not copied or changed. No diagnosis, risk scoring, treatment advice, cloud sync, or analytics. HealthKit runtime access remains unverified. |
| 21 | Accessible video study player | Video Study is a local player for user-selected lessons or interviews, with native subtitle controls, timestamped notes, resume, search, and plain-text note export | Implemented as a separate iOS 27 target and included in the portfolio build command. It uses AVPlayerViewController for system subtitle choices and caption-style preview; generation depends on the supported device, language, media, and playback path. It does not transcribe or access other apps' audio. |
| 22 | RAW photo development utility | RAW Studio imports one user-selected RAW/DNG file at a time, previews with Core Image RAW 9 when supported, saves per-image edits, restores source defaults, and exports a separate JPEG | Implemented as a standalone locally buildable target; Xcode 27.2 generic Simulator build passed. The app does not capture photos or write to Photos; runtime rendering and export remain unverified. |

## Current build order

1. Keep improving Sonance EQ's standalone file player and AUv3; reserve route claims for verified supported paths.
2. Finish Screenshot Scout's runtime review items when device testing is in scope.
3. EverReach's Xcode 27.2 native Debug host/share extension compile and local Expo iOS bundle export passed. The integrated Release workspace build remains unverified after `ibtool` stalled on a CoreSimulator service request. Runtime share handoff and model availability remain unverified.
4. Review Clear Record playback, consent, speech locales, and long-summary behavior.
5. Review Track Study's Music Understanding results on supported user-provided files.
6. Receipt Vault has a complete first local workflow and an Xcode 27.2 simulator-target compile. Creator Capture has a local multi-media project workflow and Screenshot Scout handoff. Personal Inventory has a multi-photo item catalog, browse filters, and label matching. Music File Discovery has a searchable local audio catalog with six Music Understanding descriptors, favorites, cancellation, and CSV export. Zone Coach now reads iOS 27 HealthKit workout-zone summaries and has a separate local manual log.
7. LifeStage Journal has a local dated-note workflow and optional read-only HealthKit category records, with complete file protection and backup exclusion. Its Xcode 27.2 target compiles; HealthKit runtime authorization and data coverage remain open.

Current command: `bash iOS/build-utilities.sh` from this `iOS/` directory. It builds thirteen targets for the generic iOS Simulator with signing disabled; it does not run tests, launch a simulator, install to a phone, publish, deploy, or start cloud builds.

## Apple references

- [iOS and iPadOS releases](https://developer.apple.com/news/releases/)
- [What's new in iOS 27](https://developer.apple.com/wwdc26/guides/ios/)
- [Foundation Models](https://developer.apple.com/documentation/foundationmodels)
- [Core AI](https://developer.apple.com/documentation/coreai)
- [App Intents](https://developer.apple.com/documentation/appintents)
- [Music Understanding](https://developer.apple.com/documentation/musicunderstanding)
- [NowPlaying](https://developer.apple.com/documentation/nowplaying)
- [HealthKit data types](https://developer.apple.com/documentation/healthkit/data-types)
- [HealthKit workout zones WWDC26](https://developer.apple.com/videos/play/wwdc2026/207/)
- [HealthKit menopause categories](https://developer.apple.com/documentation/healthkit/hkcategorytypeidentifier)
- [Routing and streaming media to remote devices](https://developer.apple.com/documentation/avsystemrouting/routing-and-streaming-media-to-remote-devices)
- [Apple Developer Program License Agreement](https://developer.apple.com/support/terms/apple-developer-program-license-agreement/)
