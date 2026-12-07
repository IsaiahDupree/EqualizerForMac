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
2. Record in the foreground with persistent state and a visible stop action.
3. Transcribe only when the selected locale reports supported on-device recognition.
4. Bookmark moments, edit transcript and summary drafts, review, and export selected text or audio explicitly.

## iOS 27 capability and product limits

**Capability:** On-device Speech recognition where the OS reports support; iOS 27 Foundation Models for a reviewable summary of transcript text; App Intents for specific user-invoked workflows.

**Boundary:** No calls, hidden/background recording, other-app/system audio capture, cloud transcription, or automatic sharing. Consent requirements differ by jurisdiction; the app must not present its checkbox as legal advice.

The app stays useful when an optional model, HealthKit permission, framework feature, or source file is unavailable. Explain missing capability clearly; do not silently switch to a metered cloud provider. Generated or recognized content is reviewable and never saved or shared without an explicit user action.

## Localization and store discovery

**First localization wave:** en-US/en-GB first; ja-JP/ko-KR and de-DE after Speech locale support and consent/privacy copy review; other locales only when on-device transcription capability is confirmed.

**Apple / Google Play query cluster:** Describe recording, searchable notes, and local review truthfully. Do not promise “AI meeting transcription” for unsupported locales or automatic calendar/call capture.

**Google Search and AI Search page:** Create consent and interview preparation resources with jurisdiction-specific review; keep legal statements out of generic generated copy. Google AI Search guidance favors useful human-centered content, not mass-produced pages.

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

Compare a 30-minute interview review task against the current voice memo + notes workflow with independent interviewers. Measure consent completion, transcript corrections, and summary edits.

After a future authorized release, use first-party Apple/Google store conversion and query reporting to validate acquisition by locale. Do not treat search placement, install bands, or web impressions as equivalent to willingness to pay.

## Monetization hypothesis

Test whether the audience values one-time purchase, paid advanced workflows, or a subscription before choosing a model. No price or revenue forecast is supported by this research. Keep the core workflow demonstrable before adding a paywall.

## Current local implementation and open gates

**Already present:** Implemented foreground recording, on-device transcription gating, searchable sessions, bookmarks, editable summaries, local storage, and explicit export.

**Still needs review:** Runtime-check supported Speech locales, permissions, interruption/foreground stop behavior, long transcript quality, and the actual in-person consent flow.

**Local build:** `bash iOS/MarketMap/build-portfolio-apps.sh --project MeetingNotes` from the repository root. This compiles for the generic Simulator target only; it does not run tests, launch a simulator, install an app, sign for distribution, publish, deploy, or start a cloud build.

## Product decision

This project is included in the local portfolio. Its independent-app status should follow the validation plan and the rank above. Shared workflows should be consolidated where that reduces user setup without obscuring a distinct audience or job.
