# Spoken Study — project brief

**Working app name:** Spoken Study
**Local project:** `iOS/Utilities/SpokenStudy` (`SpokenStudy`)
**Portfolio priority:** 10 of 13
**Brief status:** build-ready local product brief; demand is directional, not validated.

## Product and audience

**Niche:** Language learners and students studying lectures, interviews, podcasts, or audiobooks they can lawfully use.

**User job:** Resume a supplied audio file, search an imported transcript, and return to saved timestamps.

**Product promise:** “A private study player for audio and transcripts you bring.”

**Demand evidence:** `podcast-transcript-search; spoken-study. The query frequently returned broad transcription/player apps. Specialist transcript results appeared but were inconsistent by locale.` in [`localized-search-evidence-2026-12-06.tsv`](../../data/localized-search-evidence-2026-12-06.tsv). The store evidence is query/result visibility and competitor adoption, not keyword volume or sales demand. See [demand ranking](../../demand-ranking.md) for the method and localized caveats.

## First-release workflow

1. Import a file and optional SRT/VTT/plain-text transcript.
2. Resume playback with speed and skip controls.
3. Search transcript cues, jump to a cue, and save timestamped notes/bookmarks.
4. Share notes/transcript text by explicit system action; show app-owned playback in NowPlaying surfaces.

## iOS 27 capability and product limits

**Capability:** iOS 27 NowPlaying integration for the app’s own playback, App Intents, and on-device summary of selected transcript text.

**Boundary:** The app does not read audio from streaming services, another app, calls, or system output. It only summarizes supplied text; it does not currently promise automatic podcast transcription.

The app stays useful when an optional model, HealthKit permission, framework feature, or source file is unavailable. Explain missing capability clearly; do not silently switch to a metered cloud provider. Generated or recognized content is reviewable and never saved or shared without an explicit user action.

## Localization and store discovery

**First localization wave:** en-US/en-GB first; ja-JP/ko-KR as a language-learning use case after native learner review; de-DE, es-MX/es-ES, and pt-BR when transcript/cue handling and store terms are localized.

**Apple / Google Play query cluster:** Lead with study bookmarks and searchable imported transcripts. Avoid “transcribe any podcast” or rights-incompatible claims.

**Google Search and AI Search page:** Build a tutorial around an accessible transcript file and language-study workflow; clearly distinguish a user-provided transcript from a generated transcript.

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

Ask language learners to study a 10-minute audio excerpt using a supplied transcript and compare missed/replayed moments with their current player.

After a future authorized release, use first-party Apple/Google store conversion and query reporting to validate acquisition by locale. Do not treat search placement, install bands, or web impressions as equivalent to willingness to pay.

## Monetization hypothesis

Test whether the audience values one-time purchase, paid advanced workflows, or a subscription before choosing a model. No price or revenue forecast is supported by this research. Keep the core workflow demonstrable before adding a paywall.

## Current local implementation and open gates

**Already present:** Implemented file-based player, resume, transcripts, notes, bookmarks, speed control, local search, explicit export, and NowPlaying support.

**Still needs review:** Review playback interruptions/background constraints, transcript parsing, and system playback controls on runtime hardware.

**Local build:** `bash iOS/MarketMap/build-portfolio-apps.sh --project SpokenStudy` from the repository root. This compiles for the generic Simulator target only; it does not run tests, launch a simulator, install an app, sign for distribution, publish, deploy, or start a cloud build.

## Product decision

This project is included in the local portfolio. Its independent-app status should follow the validation plan and the rank above. Shared workflows should be consolidated where that reduces user setup without obscuring a distinct audience or job.
