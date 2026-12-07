# Creator Capture — project brief

**Working app name:** Creator Capture
**Local project:** `iOS/Utilities/CreatorCapture` (`CreatorCapture`)
**Portfolio priority:** 3 of 13
**Brief status:** build-ready local product brief; demand is directional, not validated.

## Product and audience

**Niche:** Solo creators and small video/photo crews planning one shoot at a time.

**User job:** Keep the brief, shot reminders, and captured files together so no planned shot gets lost.

**Product promise:** “Plan a shoot and collect the source shots in one private project.”

**Demand evidence:** `creator-shot-planner. US results showed dedicated shot-list tools and an app with a 100,000+ install band; dedicated competitors appeared in UK, Germany, Japan, and Korea. Translation coverage is uneven.` in [`localized-search-evidence-2026-12-06.tsv`](../../data/localized-search-evidence-2026-12-06.tsv). The store evidence is query/result visibility and competitor adoption, not keyword volume or sales demand. See [demand ranking](../../demand-ranking.md) for the method and localized caveats.

## First-release workflow

1. Create a project brief and ordered shot checklist.
2. Capture/select photos and clips for each shot.
3. Preview/share an item or remove only the app’s private copy after confirmation.
4. Export a metadata-only shot inventory and pass selected media to the library search utility.

## iOS 27 capability and product limits

**Capability:** Camera capture and RAW DNG where the active device format supports it; optional iOS 27 image understanding can draft an editable scene note. A minimal widget can show counts without media names.

**Boundary:** Camera features vary by hardware; no claim that every iPhone can produce RAW DNG at the same resolution. Media remains user-controlled; no automatic publishing or background camera.

The app stays useful when an optional model, HealthKit permission, framework feature, or source file is unavailable. Explain missing capability clearly; do not silently switch to a metered cloud provider. Generated or recognized content is reviewable and never saved or shared without an explicit user action.

## Localization and store discovery

**First localization wave:** en-US/en-GB first; de-DE and ja-JP next where shot-list tools appeared; Korean after native phrase review; current es-MX/es-ES/pt-BR shot-list seeds were noisy.

**Apple / Google Play query cluster:** Lead with shoot planning, shot list, and captured media attached to a brief. Distinguish from a camera filter/editor.

**Google Search and AI Search page:** Show a sample creator brief and shot checklist with original screenshots, explaining that it does not post or publish content.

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

Observe creators planning a real short shoot and compare omitted shots, setup time, and file handoff with their current notes/camera roll.

After a future authorized release, use first-party Apple/Google store conversion and query reporting to validate acquisition by locale. Do not treat search placement, install bands, or web impressions as equivalent to willingness to pay.

## Monetization hypothesis

Test whether the audience values one-time purchase, paid advanced workflows, or a subscription before choosing a model. No price or revenue forecast is supported by this research. Keep the core workflow demonstrable before adding a paywall.

## Current local implementation and open gates

**Already present:** Implemented local projects/briefs, shot checklist, processed/RAW capture when supported, selected media attachments, CSV export, and count-only widget.

**Still needs review:** Review active camera formats/resolution, DNG preservation, import handoff, file storage, accessibility, and the chosen direct competitor workflow.

**Local build:** `bash iOS/MarketMap/build-portfolio-apps.sh --project CreatorCapture` from the repository root. This compiles for the generic Simulator target only; it does not run tests, launch a simulator, install an app, sign for distribution, publish, deploy, or start a cloud build.

## Product decision

This project is included in the local portfolio. Its independent-app status should follow the validation plan and the rank above. Shared workflows should be consolidated where that reduces user setup without obscuring a distinct audience or job.
