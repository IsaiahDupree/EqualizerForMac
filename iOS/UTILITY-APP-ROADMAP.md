# iOS utility app roadmap

Updated 2026-12-04. Apple's release page lists iOS 27.2.1 as the newest public release, iOS 27.3 beta 3 as the newest iOS beta, and Xcode 27.2 as the newest stable Xcode; Xcode 27.3 beta 2 is the newest Xcode beta listed. The installed Xcode 27.2 SDK now builds all six local utility targets. This is a build roadmap for locally built apps and prototypes. It does not authorize installation on a phone, release, publication, deployment, or cloud builds.

## Portfolio goal

Build the focused utility apps and app features below into complete, locally
buildable iPhone apps or app features, then keep a ranked list of adjacent apps
to build.
Each product needs its core workflow, local data handling, honest capability
gates, a repeatable Mac build command, and a status record. Do not install to an
iPhone, publish, deploy, or trigger a cloud build as part of this goal. The
existing active Codex goal tracks this work.

Completion means every product has a usable core flow, a local build that
compiles against its intended SDK gates, documented setup and privacy behavior,
and an ordered next-step list. Runtime validation that requires an iPhone stays
out of scope; report it as a separate open item.

## Platform baseline

- Apple's newest public iPhone release is iOS 27.2.1 (November 9, 2026); the newest beta listed is iOS 27.3 beta 3 (November 30). Xcode 27.2 is the latest stable release and Xcode 27.3 beta 2 is the latest Xcode beta listed (November 16). This Mac has Xcode 27.2 (build 27B52) with iOS 27.2 and iOS Simulator 27.2 SDKs. `bash iOS/build-utilities.sh` successfully generated and built Sonance EQ, Screenshot Scout, Track Study, Clear Record, Receipt Vault, and Creator Capture for generic iOS Simulator on 2026-12-04. This confirms compilation only; it does not verify behavior on a simulator or iPhone, Apple Intelligence availability, route compatibility, distribution signing, or App Store acceptance. Do not describe a feature as runtime-validated based on a Mac build.
- Vision already provides local OCR, image categorization, visual similarity, and video analysis on earlier supported iOS versions. The Screenshot Scout app uses the system photo picker and Vision; selected image bytes and extracted metadata stay in its app container.
- iOS 27 Foundation Models supports on-device generation tasks such as summarization, extraction, text and image understanding, structured output, and tool calling. Image input requires a model that supports vision. Keep generated content reviewable and use user-selected content. The framework has no built-in video attachment; this portfolio analyzes selected video through sampled frames. The APIs can also integrate other model providers, but this workspace's cloud-spending rule excludes metered hosted inference unless separately authorized.
- iOS 27 Core AI is Apple's new framework for running supported custom models locally. Treat it as a way to add private, offline classification, ranking, or generative features to a defined utility, not as a finished product idea by itself. Model conversion, memory, device capability, performance, and background-inference entitlements must be validated before committing to a Core AI feature.
- iOS 27 App Intents adds richer schemas that make app entities searchable and actions available to Siri/Apple Intelligence. Use it to make EverReach contacts, saved media, practice tracks, and recordings discoverable and actionable. The broader Siri AI experience is still beta-dependent in the current 27.3 beta; keep ordinary App Shortcuts and in-app actions as the reliable path.
- Music Understanding analyzes audio supplied by the user or app, on-device, across rhythm, key, structure, pace, instrument activity, and loudness. Apple currently marks the framework documentation as beta. Start with files the user chooses; do not promise access to protected streaming catalog audio.
- The iOS 27 NowPlaying framework exposes an app's own playback through system surfaces including Lock Screen, Control Center, Dynamic Island, and CarPlay. This makes focused podcast, audiobook, practice, or guided-session players more complete; it does not provide access to another app's audio.
- Camera and imaging updates support fast-launch camera experiences, high-resolution capture, and improved RAW processing. These can improve a creator capture or scanning utility, but do not grant silent access to the photo library or bypass picker/permission requirements.
- Media Device and AVSystemRouting require iOS 27 and are documented for streaming from an iPhone to remote playback hardware. Both the extension and container app require the media-device-extension entitlement. Apple's current guide describes real-time samples being delivered through the extension to that device; it does not document a same-iPhone return path for DSP or unrestricted capture from every app. The Developer Program Agreement says the app bundling the extension should have the sole purpose of delivering and installing it. Keep this path isolated; do not productize it as Sonance EQ's cross-app or same-phone processing without written Apple guidance.

## App types enabled or improved by iOS 27

These are product directions mapped to documented capabilities, not claims of
validated demand. Some are standalone candidates; others are better features
inside existing products. Vision and ordinary App Intents existed before iOS 27;
the new model, schema, and system-surface integrations extend those foundations.

| App type | iOS 27 capability | Example for this portfolio | Product boundary / status |
|---|---|---|---|
| Private screenshot and relationship-capture assistant | Foundation Models image understanding, Vision OCR, and App Intents | EverReach turns a user-shared screenshot into editable contact notes and a follow-up draft | Existing EverReach feature; user shares/selects each image, reviews before saving, and no silent message access |
| Creator media librarian | Foundation Models image understanding plus Vision OCR/labels and sampled video frames | Screenshot Scout searches selected footage, surfaces relevant moments, drafts editable descriptions, and groups visual candidates | Existing standalone prototype; keep descriptions reviewable and deletion explicit |
| On-device meeting and interview organizer | Foundation Models text summarization/extraction plus local Speech and App Intents | Clear Record transcribes a saved recording, drafts a local summary, and exposes a review action | Existing standalone prototype; consented foreground recording only, no call capture or arbitrary background recording |
| Music practice and file-library tools | Music Understanding plus the NowPlaying playback surfaces | Track Study tags user-provided audio by key, pace, structure, instruments, and loudness, then helps practice selected passages | Existing standalone prototype; Music Understanding is beta and protected streaming audio is out of scope |
| Private custom-model utilities | Core AI for supported custom models on device | Candidate personal inventory catalog or offline media classifier | Backlog only; first select a narrow user problem and verify model/device fit |
| Siri and Spotlight utility workflows | App Intents entities, schemas, and actions | Find an EverReach contact, open a saved track, mark a practice point, or prepare a recording summary | Cross-app capability layer, not automatically a separate app; Siri AI behavior may depend on beta/region/device support |
| Focused audio and spoken-content players | NowPlaying system integration and existing AVFoundation/audio APIs | Podcast/audiobook study player, speech clarity modes, sleep timer, or guided listening | Prefer features inside Sonance/Clear Record until a distinct audience is evidenced; does not process other apps' audio |
| Camera-first capture and scanning tools | Faster camera launch, high-resolution capture, improved RAW processing, Vision, and Foundation Models | Receipt Vault handles receipt capture; Creator Capture manages a shoot brief, shot list, private photos, and editable image-note suggestions | Both compile locally; photo/camera/model runtime needs review and access remains permission- or selection-based |
| Remote media-device companion | Media Device and AVSystemRouting | A dedicated phone-to-remote-hardware media sender | Technically constrained and agreement-sensitive; not a Sonance EQ route or an unrestricted system-audio processor |

## Ordered product work

| Order | App / product | Form | Build boundary and next milestone |
|---|---|---|---|
| 1 | Sonance EQ for iPhone | Standalone app plus AUv3 | Existing prototype plays user-selected files with parametric EQ, built-in presets, A/B, live meters, output correction, speech modes, and Siri/Shortcuts actions to enable or disable bypass. Everyday Workout, Focus, and Late Night curves use calculated peak-response headroom and disable bypass when applied. A preference-guided headphone profile assistant creates editable curves, previews the response and preamp headroom, saves profiles to presets, and can apply a suggestion for A/B comparison. A/B exposes the active curve to VoiceOver and provides separate temporary output trims that only attenuate each side by up to 12 dB, without changing saved EQ or presets; trims reset when the edited curve, audio file, or workspace changes. Perceived-level listening validation remains open. Keep improving this on stable APIs. Keep cross-app route support out of Sonance EQ; public docs target remote hardware and the agreement says the app bundling it should exist solely to deliver and install the extension. Require written Apple guidance before resuming same-phone product work. |
| 2 | Screenshot Scout / Creator Library | Standalone utility | Index user-selected images and videos with local OCR, Vision labels, exact duplicate detection backed by in-memory SHA-256 sets rebuilt from JSON indexes, stoppable multi-image imports, cancellable visual-similarity ranking for images, multi-term search across stored OCR/scene-description/label fields without rebuilding combined strings per query, search across five sampled video frames with matching timestamps shown in results, user-controlled JSON inventory export, timestamped text-only notes from sampled video frames, and a persistent review queue searchable across OCR, labels, and saved descriptions. A local-storage screen measures indexed private image, video, and frame copies, sorts items by actual file size, refreshes when the library changes, and requires confirmation before deleting an app copy; Photos originals remain untouched. Library cards and queue rows have concise VoiceOver labels for media type, labels, text or description excerpts, and matching sampled timestamps. It reapplies backup-exclusion hints to the local library, media and index files, and rolls back an image copy if indexing fails. Optional iOS 27 Foundation Models descriptions cover an image or one sampled video frame at a time, preserve edits during generation, and require review before saving. The iOS 27 model paths compiled with Xcode 27.2 in the 2026-12-04 build; review model availability and description quality on a supported runtime. |
| 3 | EverReach Capture | Feature in EverReach | The in-app picker and one-image Share extension both feed the screenshot review flow. The Goal Picker also opens that review flow directly in LOCAL_ONLY iOS builds; Apple Vision extraction and contact-note saves stay on device, while follow-up drafting and image attachment require connected mode. The extension writes one pending image to a backup-excluded App Group inbox, then asks the user to open EverReach manually; the app routes to review after authentication and onboarding. Local Vision OCR can suggest up to five explicit full-name contact matches, ordered by the first mention in OCR with a stable alphabetical tie-break; selecting a match only changes the review target. Editable notes, optional screenshot attachment, and separate follow-up drafting remain explicit user actions. Switching/removing the selected image or leaving capture invalidates in-flight analysis and note drafting; a suggestion is also discarded if the user edits the note or OCR source while generation is running. Native App Shortcuts open capture or prefill the authenticated People search with a contact name; contact notes remain in EverReach and search text is excluded from analytics. ESLint and the Expo iOS JavaScript export passed on 2026-11-23, including ordered multiple-match and local-only capture flows; native extension, App Group, and iOS 27 model targets still need an independent local compile and integration review; runtime flow remains pending. |
| 4 | Sonance Voice and Headphone Profiles | Sonance EQ modes | Keep dialogue, podcast, audiobook, headphone, sleep, focus, speaker, and A/B profiles within the EQ product while they use the same playback and DSP engine. A listening-preference assistant now makes a moderate editable EQ starting point without claiming headphone measurement or model correction. A 15–90 minute sleep timer is part of the player prototype. Split only if customer evidence supports a distinct app. |
| 5 | Track Study (music practice and library organizer) | Standalone app | Locally buildable iOS 17+ app imports multiple user-selected audio files in a stoppable batch into a private library, migrates the prior single-track record, excludes each file and the index from device backups, and leaves existing records intact if a file import fails. Users search by title, all analyzed key spans, tempo, instrument labels, pace values, and marker or loop name; multiple terms can match across fields, result rows show up to two matching metadata labels, and the library count reflects the filtered set. VoiceOver announces duration, analyzed key and tempo, and search-match metadata on each selectable row. Tracks sort by title or import date, with optional earliest-key/tempo sorting after analysis. Each selected track retains its practice markers, A/B repeat loops, and analysis. It supports seeking and pitch-preserving 0.5×–1× practice speed, plus a user-initiated text plan export that never attaches audio. Music analysis can be canceled; changing tracks, removing a track, or leaving the app discards stale results. When analysis is available, detected section, key, pace, and first instrument spans can jump the playhead to a practice point; detected keys display standard note symbols such as D♭ and F♯. Pace is labeled as perceived events/minute, separately from BPM, and integrated/peak loudness are shown. Siri/Shortcuts can mark the current playhead. The iOS 27 Music Understanding path requests all six documented dimensions. The Music Understanding path compiled with Xcode 27.2 in the 2026-12-04 build; review beta results with supported user-provided audio before relying on them. |
| 6 | Clear Record (Meeting Notes) | Standalone local utility | iOS 17 prototype records after explicit consent, stores audio and notes locally, marks its folder, recordings, and index for backup exclusion, stops on interruption/background, and provides foreground-only playback with seeking, 15-second skips, saved pitch-preserving speed choices from 0.75× to 2×, and labeled playback bookmarks that can be searched and exported. Its private session list searches titles, transcript text, saved summaries, and bookmark labels locally; all whitespace-separated query words can match across different fields, and transcript, summary, or bookmark hits show labeled excerpts. Playback pauses on interruption and stops on app backgrounding, recording, transcription, or leaving the detail screen. The app lists system-supported on-device speech locales and lets the user correct transcripts. Siri/Shortcuts can transcribe the newest saved recording using on-device Speech checks. On iOS 27, a foreground summary shortcut can prepare a local draft, return only a neutral status to Siri, and open an editable in-app review sheet; the draft is not saved until the user taps Save. A user-initiated combined text export includes the saved transcript and summary, labels a stale summary, and excludes audio. The optional iOS 27 Foundation Models path supports up to 120,000 transcript characters with local section summaries and successive consolidation, preserves transcript-to-summary provenance, and keeps summary actions unavailable during active edits. Playback, bookmarks, backup-exclusion metadata, App Intents, and the iOS 27 model path compiled with Xcode 27.2 in the 2026-12-04 build; review long-transcript output and recording behavior on a supported runtime. Do not promise call capture, arbitrary background recording, or network transcription. |
| 7 | Receipt Vault | Standalone local utility | A new iOS 17+ app lets a person choose a receipt photo or take a camera photo, downsamples a private JPEG, reads text with on-device Vision, optionally suggests merchant/date/total/currency/items with the available iOS 27 on-device language model, and presents every field for editing before save. It stores metadata in an atomic local JSON index, searches receipt and OCR fields on device, tracks a user-entered warranty end date with an in-app status, supports confirmed deletion of its private image copy, and shares explicit metadata-only CSV/text exports. The target compiled in the 2026-12-04 Xcode 27.2 six-app build; photo/camera/OCR/model runtime behavior remains unverified. It does not verify warranty coverage or schedule reminders. |
| 8 | Creator Capture and Shot List | Standalone local utility | An iOS 17+ app lets a person create projects and briefs, add shot reminders with editable notes, capture a still with the system camera or select one image per shot, review and share private image copies, and export shot-list metadata as CSV. An optional iOS 27 vision-capable Foundation Model suggests an editable scene note after an explicit tap. The target compiled in the 2026-12-04 Xcode 27.2 six-app build; camera, picker, image quality, and model runtime behavior remain unverified. |

### EverReach Capture refinement — 2026-11-23

Goal suggestions now use saved contact fields, interests, and interaction history, with a neutral first-contact option. The message composer routes the selected image into screenshot review and carries its contact and image metadata through both the primary and mobile app trees. This flow does not supply sample OCR or an invented goal. The primary app can review locally with Vision in `LOCAL_ONLY`; follow-up drafting and image attachment remain connected-mode actions.

### Screenshot Scout refinement — 2026-11-23

Video detail cards now let the user share an individual sampled frame as a still image, with VoiceOver announcing its source timestamp. The action shares the selected frame file; it does not attach or share the source video.

### Track Study refinement — 2026-11-23

The local library now surfaces up to five other analyzed tracks that share the selected track's detected first key, exact BPM, or both. Selecting a match opens it for practice. The labels describe exact metadata matches and do not claim harmonic compatibility or a smooth transition.

## Product boundaries

The named products above are intentionally fewer than the idea list: Voice, headphone tuning, sleep, focus, speaker tuning, and A/B comparison share Sonance's DSP and profiles; screenshot organization and creator media cleanup share one user-selected media index; contact capture belongs in EverReach. This keeps separate apps for distinct jobs and keeps related controls together.

## Build sequence

1. Keep Sonance EQ as the first product and continue its standalone file-player and AUv3 experience; cross-app audio-route claims remain out of scope.
2. Continue Screenshot Scout on stable PhotosUI and Vision APIs; its iOS 27 image-description paths compile with Xcode 27.2. Next review model availability/output and larger-library behavior when supported runtime testing is back in scope.
3. Continue Clear Record; its playback, App Intents, and iOS 27 summary code compile with Xcode 27.2. Next review long-transcript boundaries, on-device locale availability, consent, and interruption behavior at runtime.
4. Build EverReach's native share extension, App Group, App Intents, and Foundation Models integration in its separate repository. Its JavaScript export has passed, but today's six-app Xcode suite did not include it; compile and inspect the extension targets before considering that app build complete.
5. Continue Track Study; its iOS 27 Music Understanding analyzer compiles with Xcode 27.2. Next review beta API results, supported file formats, and library migrations on supported runtime input.
6. Keep Media Device out of Sonance EQ pending written Apple guidance. Public documentation targets remote playback hardware, and the agreement limits the purpose of an app bundling the extension. Physical iPhone installation is outside the current goal.
7. Keep Sonance's guided headphone profile, Voice, sleep, focus, and speaker modes together while they share its DSP/player. Promote one to a separate app only after it demonstrates a distinct job and audience.
8. Creator Capture now has a complete local project-to-photo workflow. Review camera and Photos picker behavior on supported runtime hardware when device testing returns to scope.

## Adjacent app shortlist

The full candidate inventory and evidence boundaries are in [APP-IDEAS.md](APP-IDEAS.md). After the current six-app suite, the next candidates to scope are:

1. **Personal Inventory Catalog** — select or capture object images, suggest editable names/categories/serial details, and export an inventory; no automatic valuation claims.
2. **Music File Discovery** — search user-provided audio by Music Understanding descriptors; do not rely on protected streaming catalog access.
3. **Focused spoken-content player** — study playback for user-owned audio with transcript/bookmark controls and NowPlaying system surfaces.
4. **Creator Capture expansion** — multi-photo/video takes and a handoff into Screenshot Scout, after the first camera and photo-picker workflow gets runtime review.

These are backlog candidates, not demand forecasts. Build one as a separate product only when it has a distinct user, core workflow, and locally compilable target.
## Evidence

- [Apple iOS releases](https://developer.apple.com/news/releases/)
- [iOS 27 release notes](https://developer.apple.com/documentation/ios-ipados-release-notes/ios-ipados-27-release-notes)
- [Xcode 27 release notes](https://developer.apple.com/documentation/Xcode-Release-Notes/xcode-27-release-notes)
- [Xcode 27.2 release notes](https://developer.apple.com/documentation/xcode-release-notes/xcode-27_2-release-notes)
- [Foundation Models](https://developer.apple.com/documentation/foundationmodels)
- [Foundation Models image attachments](https://developer.apple.com/documentation/foundationmodels/analyzing-images-with-multimodal-prompting)
- [Foundation Models image capability](https://developer.apple.com/documentation/foundationmodels/languagemodelcapabilities/capability/vision)
- [Foundation Models text generation](https://developer.apple.com/documentation/foundationmodels/generating-content-and-performing-tasks-with-foundation-models)
- [App Intents and App Shortcuts](https://developer.apple.com/documentation/appintents/getting-started-with-the-app-intents-framework)
- [App Intent supported modes](https://developer.apple.com/documentation/appintents/appintent/supportedmodes)
- [App Shortcuts provider](https://developer.apple.com/documentation/appintents/appshortcutsprovider)
- [Siri AI Developer Preview](https://developer.apple.com/news/?id=gdk2umrf)
- [Expo Router deep links](https://docs.expo.dev/router/basics/navigation/)
- [Vision](https://developer.apple.com/documentation/vision)
- [Music Understanding](https://developer.apple.com/documentation/musicunderstanding)
- [Music Understanding pace results](https://developer.apple.com/documentation/musicunderstanding/paceresult)
- [Music Understanding loudness results](https://developer.apple.com/documentation/musicunderstanding/loudnessresult)
- [Music Understanding WWDC26 overview](https://developer.apple.com/videos/play/wwdc2026/253/)
- [AVPlayer default playback rate](https://developer.apple.com/documentation/avfoundation/avplayer/defaultrate)
- [AVPlayerItem time pitch algorithm](https://developer.apple.com/documentation/avfoundation/avplayeritem/audiotimepitchalgorithm)
- [Time pitch algorithm settings](https://developer.apple.com/documentation/avfoundation/time-pitch-algorithm-settings)
- [Media Device](https://developer.apple.com/documentation/MediaDevice)
- [Routing and streaming media to remote devices](https://developer.apple.com/documentation/AVSystemRouting/routing-and-streaming-media-to-remote-devices)
- [Apple Developer Program License Agreement, Section 3.3.7(L)](https://developer.apple.com/support/terms/apple-developer-program-license-agreement/)
- [Routing and streaming media](https://developer.apple.com/documentation/avsystemrouting/routing-and-streaming-media-to-remote-devices)
