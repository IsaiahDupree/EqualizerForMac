# Video Study — project brief

**Working app name:** Video Study
**Local project:** `iOS/Utilities/VideoStudy` (`VideoStudy`)
**Portfolio priority:** 5 of 13
**Brief status:** local MVP implemented; demand is directional, not validated.

## Product and audience

**Niche:** Students, certification learners, and interview researchers reviewing a selected video file.

**User job:** Find a point in a lesson or interview using subtitles, timestamped notes, and a saved resume point.

**Product promise:** “Keep your notes attached to the moments you need to revisit.”

**Demand evidence:** `lecture-study-notes; video-study-captions. Direct lecture-note results appeared in US, Germany, and Korea; results were noisier in other locales.` in [`localized-search-evidence-2026-12-06.tsv`](../../data/localized-search-evidence-2026-12-06.tsv). The store evidence is query/result visibility and competitor adoption, not keyword volume or sales demand. See [demand ranking](../../demand-ranking.md) for the method and localized caveats.

## First-release workflow

1. Choose a permitted file through Files.
2. Play with AVKit subtitle and caption-style controls.
3. Add/search timestamped notes and resume from the last position.
4. Use opt-in title-only Spotlight indexing and export notes without the video.

## iOS 27 capability and product limits

**Capability:** AVKit can expose iOS 27 generated-subtitle controls for supported playback. App Intents/Spotlight can expose opted-in titles and actions.

**Boundary:** Generated subtitle availability depends on device, language, region, and playback/media path. User-selected files only; no access to YouTube or other apps’ audio/video.

The app stays useful when an optional model, HealthKit permission, framework feature, or source file is unavailable. Explain missing capability clearly; do not silently switch to a metered cloud provider. Generated or recognized content is reviewable and never saved or shared without an explicit user action.

## Localization and store discovery

**First localization wave:** en-US/en-GB first; de-DE and ko-KR as next research markets; ja-JP, Spanish, and pt-BR only after confirming subtitle language/translation support and native search phrasing.

**Apple / Google Play query cluster:** Describe selected-video notes, resume, and subtitle controls. Do not use “auto transcription” if the system is presenting captions and the app does not receive a transcript.

**Google Search and AI Search page:** Show a real “watch, mark, review” workflow for a selected accessible file and list caption availability limitations in plain language.

The localized phrase list is in the evidence table. Store listing keywords, titles, and screenshots need native-speaker review before release. Google's AI Search guidance recommends ordinary Search fundamentals and useful content; it does not provide an app-store ranking shortcut. The iOS binary is not a Google Play listing; Android distribution is a separate product/build decision.

## Product requirements

- Keep primary workflows available offline where the OS supports the selected feature.
- Select all media and documents through system pickers or permission prompts initiated by the user.
- Provide a readable empty state, loading/cancel state, and recovery message for unavailable framework/model support.
- Make generated suggestions editable, attributable to their source where possible, and explicitly saved by the user.
- Provide VoiceOver labels, dynamic type support, and a clear destructive-action confirmation.
- Store private content in the app container with file protection and backup behavior documented in the existing implementation; never add analytics or a network dependency without a separately approved privacy/product decision.
- Provide export only through explicit share/save actions, with content preview and predictable file scope.

## Validation plan

Observe students and interview researchers locating exact points in source videos; measure the time to find and revisit a moment.

After a future authorized release, use first-party Apple/Google store conversion and query reporting to validate acquisition by locale. Do not treat search placement, install bands, or web impressions as equivalent to willingness to pay.

## Monetization hypothesis

Test whether the audience values one-time purchase, paid advanced workflows, or a subscription before choosing a model. No price or revenue forecast is supported by this research. Keep the core workflow demonstrable before adding a paywall.

## Current local implementation and open gates

**Local implementation:** Private selected-file playback through AVKit; resume position; timestamped notes/search; opt-in title-only Spotlight; App Shortcuts; cancellable import with partial-copy cleanup; explicit delete-copy confirmation; reviewed note export; complete file protection and backup-exclusion recovery; and an inactive-scene privacy cover.

**Capability boundary:** Generated subtitles and caption-style controls come from iOS during supported AVKit playback. Availability depends on playback path, device, language, and media. Video Study does not receive or save the transcript and cannot access videos from YouTube or other apps.

**Privacy review:** Source-level data flow and runtime gates are documented in `iOS/Utilities/VideoStudy/PRIVACY-DATA-REVIEW.md`.

**Still needs review:** Verify generated subtitle availability and locales, file-open flow, video formats, progress/resume behavior, Spotlight/App Shortcut invocation, share/save destinations, deletion recovery, accessibility, and localization on supported runtime devices.

**Local build:** `bash iOS/MarketMap/build-portfolio-apps.sh --project VideoStudy` from the repository root. This compiles for the generic Simulator target only; it does not run tests, launch a simulator, install an app, sign for distribution, publish, deploy, or start a cloud build.

**Build record:** Generic iOS Simulator compile succeeded for Video Study with the installed iOS 27.2 SDK on 2026-12-08. Compilation only; runtime and release behavior were not verified.

## Product decision

This project is included in the local portfolio. Its independent-app status should follow the validation plan and the rank above. Shared workflows should be consolidated where that reduces user setup without obscuring a distinct audience or job.
