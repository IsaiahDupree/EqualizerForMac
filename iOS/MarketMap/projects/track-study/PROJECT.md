# Track Study — project brief

**Working app name:** Track Study
**Local project:** `iOS/Utilities/TrackStudy` (`TrackStudy`)
**Portfolio priority:** 4 of 13
**Brief status:** local MVP implemented; demand is directional, not validated.

## Product and audience

**Niche:** Self-taught musicians, private teachers, and students practicing from audio files they own or may use.

**User job:** Find and repeat a passage using its key, tempo, section, pace, or an explicit marker.

**Product promise:** “Turn a selected practice track into searchable sections and repeatable exercises.”

**Demand evidence:** `music-key-tempo-practice; music-practice. Many stores returned music learning and tempo tools. A specific US BPM/key Google result had a 100+ install band; broad learning apps are not direct evidence for this workflow.` in [`localized-search-evidence-2026-12-06.tsv`](../../data/localized-search-evidence-2026-12-06.tsv). The store evidence is query/result visibility and competitor adoption, not keyword volume or sales demand. See [demand ranking](../../demand-ranking.md) for the method and localized caveats.

## First-release workflow

1. Import local audio through Files.
2. Analyze key, rhythm, structure, pace, instrument activity, and loudness when Music Understanding is available.
3. Mark passages, set A/B loops, slow playback, and jump from analysis timestamps.
4. Search the local library and invoke a user-requested marker shortcut.

## iOS 27 capability and product limits

**Capability:** Music Understanding (iOS 27) plus AVFoundation playback and App Intents. The framework analyzes user-provided AVAssets/buffers on-device across six musical dimensions.

**Boundary:** No protected Apple Music or other streaming catalog access, no other-app audio, no microphone capture, no guarantee that tempo/key/structure is correct, and no harmonic-compatibility prediction.

The app stays useful when an optional model, HealthKit permission, framework feature, or source file is unavailable. Explain missing capability clearly; do not silently switch to a metered cloud provider. Generated or recognized content is reviewable and never saved or shared without an explicit user action.

## Localization and store discovery

**First localization wave:** en-US/en-GB first; de-DE and ja-JP next where music-practice/BPM terms surfaced; pt-BR/ko-KR after native phrase validation; es-MX/es-ES after localized music terminology review.

**Apple / Google Play query cluster:** Lead with practice loops, track sections, and slow playback for selected files. Use BPM/key only as discovered descriptors, not guaranteed answers.

**Google Search and AI Search page:** Create a musician-led practice lesson using a legal/user-owned example file and explain when local file access is required. Show repeat-loop workflow rather than generic “AI music analysis.”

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

Ask musicians to analyze their own files and practice a passage; measure analysis completion, correction of key/BPM, and repeat sessions. Confirm framework behavior with varied file formats.

After a future authorized release, use first-party Apple/Google store conversion and query reporting to validate acquisition by locale. Do not treat search placement, install bands, or web impressions as equivalent to willingness to pay.

## Monetization hypothesis

Test whether the audience values one-time purchase, paid advanced workflows, or a subscription before choosing a model. No price or revenue forecast is supported by this research. Keep the core workflow demonstrable before adding a paywall.

## Current local implementation and open gates

**Local MVP implemented:** Private local audio library with batch Files import/cancel/partial-failure status; file protection and backup-exclusion handling; pitch-preserving practice playback with variable speed; ordered markers and saved A/B loops; local search/sort and exact metadata matches; optional cancellable iOS 27 Music Understanding; reviewable text export; App Shortcut; and a content-minimal widget with an unavailable state.

**Capability boundaries:** Users select local files they own or may use. The app does not access Apple Music or other apps' protected streams, record microphone input, predict harmonic compatibility, or send audio to a service. Music Understanding results are approximate guidance. If local file protection or library reading fails, existing content remains available for playback and changes are disabled.

**Privacy review:** Source-level data flow and residual risks are documented in `iOS/Utilities/TrackStudy/PRIVACY-DATA-REVIEW.md`.

**Still needs review:** Verify framework output and supported files on actual iOS 27 runtime hardware; check document-picker and playback formats, system audio interruptions/background behavior, App Shortcut, App Group provisioning/widget refresh/deep link, export destinations, VoiceOver/Dynamic Type, and translations. These are device/runtime and release gates, not local build requirements.

**Local build:** `bash iOS/MarketMap/build-portfolio-apps.sh --project TrackStudy` from the repository root. This compiles for the generic Simulator target only; it does not run tests, launch a simulator, install an app, sign for distribution, publish, deploy, or start a cloud build.

**Build record:** Generic iOS Simulator compile succeeded for the app and widget targets with the installed iOS 27.2 SDK on 2026-12-08. Compilation only; runtime and release behavior were not verified.

## Product decision

This project is included in the local portfolio. Its independent-app status should follow the validation plan and the rank above. Shared workflows should be consolidated where that reduces user setup without obscuring a distinct audience or job.
