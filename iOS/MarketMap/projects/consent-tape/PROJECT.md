# ConsentTape — project brief

**Working app name:** ConsentTape
**Local project:** `iOS/Utilities/MeetingNotes` (`MeetingNotes`)
**Portfolio priority:** 6 of 13
**Brief status:** build-ready local product brief; demand is directional, not validated.

## Product and audience

**Niche:** Interviewers, researchers, and small teams capturing consented in-person conversations.

**User job:** Record with visible consent confirmation, return to key moments, and prepare a reviewed transcript and summary.

**Product promise:** “A simple local recorder built for careful review of consented conversations.”

**Demand evidence:** `consented-meeting-notes. All locales showed recorder/note products; English results include established services and a 5M+ install-band competitor. Mature category, so trust and workflow must be the wedge.` in [`localized-search-evidence-2026-12-06.tsv`](../../data/localized-search-evidence-2026-12-06.tsv). The store evidence is query/result visibility and competitor adoption, not keyword volume or sales demand. See [demand ranking](../../demand-ranking.md) for the method and localized caveats.

## First-release workflow

1. Confirm participant consent before starting each recording.
2. Record in the foreground with a visible stop action; stop on app deactivation or audio interruption.
3. Transcribe only when the selected locale reports supported on-device recognition.
4. Bookmark moments, edit transcript and summary drafts, review, preview exact text exports, and share selected text or audio explicitly.

## iOS 27 capability and product limits

**Capability:** On-device Speech recognition where the OS reports support; iOS 27 Foundation Models for a reviewable summary of transcript text; App Intents for specific user-invoked workflows.

**Boundary:** No calls, hidden/background recording, other-app/system audio capture, cloud transcription, or automatic sharing. Consent requirements differ by jurisdiction; the app must not present its checkbox as legal advice.

The app stays useful when an optional model, Speech locale, or source file is unavailable. Explain missing capability clearly; do not silently switch to a network provider. Generated or recognized content is reviewable and never saved or shared without an explicit user action.

## Localization and store discovery

**Current UI localization:** English only. Speech language labels come from the operating system, but the app's own interface and export text are not translated yet. Consider en-GB, ja-JP, ko-KR, and de-DE only after native-speaker consent/privacy copy review and confirmation of on-device Speech support.

**Apple / Google Play query cluster:** Describe recording, searchable notes, and local review truthfully. Do not promise “AI meeting transcription” for unsupported locales or automatic calendar/call capture.

**Google Search and AI Search page:** Create consent and interview preparation resources with jurisdiction-specific review; keep legal statements out of generic generated copy. Google AI Search guidance favors useful human-centered content, not mass-produced pages.

The localized phrase list is in the evidence table. Store listing keywords, titles, and screenshots need native-speaker review before release. Google's AI Search guidance recommends ordinary Search fundamentals and useful content; it does not provide an app-store ranking shortcut. The iOS binary is not a Google Play listing; Android distribution is a separate product/build decision.

## Product requirements

- Keep primary workflows available offline where the OS supports the selected feature.
- Select all media and documents through system pickers or permission prompts initiated by the user.
- Provide a readable empty state, loading/cancel state, and recovery message for unavailable framework/model support.
- Make generated suggestions editable, attributable to their source where possible, and explicitly saved by the user.
- Provide VoiceOver labels, dynamic type support, and a clear destructive-action confirmation.
- Store private content in the app container with complete file protection and backup-exclusion requests. Make the library read-only if protection, index decoding, or recovery fails. Never add analytics or a network dependency without a separately approved privacy/product decision.
- Provide export only through explicit share/save actions, with content preview and predictable file scope.

## Validation plan

Compare a 30-minute interview review task against the current voice memo + notes workflow with independent interviewers. Measure consent completion, transcript corrections, and summary edits.

After a future authorized release, use first-party Apple/Google store conversion and query reporting to validate acquisition by locale. Do not treat search placement, install bands, or web impressions as equivalent to willingness to pay.

## Monetization hypothesis

Test whether the audience values one-time purchase, paid advanced workflows, or a subscription before choosing a model. No price or revenue forecast is supported by this research. Keep the core workflow demonstrable before adding a paywall.

## Current local implementation and open gates

**MVP implemented:** Foreground recording with per-session consent confirmation, visible stop state, background/interruption handling, a two-hour cap, searchable sessions, playback controls, bookmarks, editable on-device transcripts, cancellable Speech recognition with no network fallback, optional reviewable Foundation Models summaries and App Intents, text export previews, separate explicit audio export, confirmed deletion, Dynamic Type-scaled text, VoiceOver labels, inactive-scene privacy cover, app-container file protection, backup-exclusion requests, path validation, missing-media reporting, fail-closed read-only recovery for storage/index errors, and a retry path for a recording whose index write fails. Source-level data-flow review: [PRIVACY-DATA-REVIEW.md](../../../Utilities/MeetingNotes/PRIVACY-DATA-REVIEW.md).

**Runtime/release gates:** Confirm microphone and Speech permission prompts; background and interruption stop behavior; complete file protection while locked; device-specific Speech locales, recognition quality, and cancellation; playback; Foundation Models availability and summary quality; App Shortcuts; Dynamic Type/VoiceOver; and share/save destinations. Consent sufficiency, localized consent copy, privacy labels, and App Store acceptance require separate review. No iPhone has been installed to or used for validation.

**Local build:** The portfolio build script compiled MeetingNotes successfully for generic iOS Simulator with the installed iOS 27.2 SDK on 2026-12-08. This compile does not run tests, launch a simulator, install an app, sign for distribution, publish, deploy, or start a cloud build.

## Product decision

This project is included in the local portfolio. Its independent-app status should follow the validation plan and the rank above. Shared workflows should be consolidated where that reduces user setup without obscuring a distinct audience or job.
