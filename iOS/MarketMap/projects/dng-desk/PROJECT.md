# DNG Desk — project brief

**Working app name:** DNG Desk
**Local project:** `iOS/Utilities/RAWStudio` (`RAWStudio`)
**Portfolio priority:** 13 of 13
**Brief status:** build-ready local product brief; demand is directional, not validated.

## Product and audience

**Niche:** Travel, real-estate, and product photographers who need a focused RAW/DNG development pass on iPhone or iPad.

**User job:** Make a controlled exposure/color adjustment and export a separate full-resolution image.

**Product promise:** “A focused RAW edit that keeps the original file intact.”

**Demand evidence:** `raw-photo. Mature RAW editors dominated all eight stores. This is a competition signal, not a market-size estimate.` in [`localized-search-evidence-2026-12-06.tsv`](../../data/localized-search-evidence-2026-12-06.tsv). The store evidence is query/result visibility and competitor adoption, not keyword volume or sales demand. See [demand ranking](../../demand-ranking.md) for the method and localized caveats.

## First-release workflow

1. Select a RAW/DNG file.
2. Preview supported RAW processing and adjust exposure/shadows/contrast/noise/sharpness.
3. Save per-image settings, restore source defaults, and export a separate JPEG.
4. Keep the source in a private local folder until the user explicitly removes it.

## iOS 27 capability and product limits

**Capability:** Core Image RAW processing and iOS 27 high-resolution capture improvements where supported by device and format.

**Boundary:** Do not claim universal RAW decoder support or identical performance across devices. Preserve source; edits must not misrepresent products or properties.

The app stays useful when an optional model, HealthKit permission, framework feature, or source file is unavailable. Explain missing capability clearly; do not silently switch to a metered cloud provider. Generated or recognized content is reviewable and never saved or shared without an explicit user action.

## Localization and store discovery

**First localization wave:** en-US/en-GB and de-DE first; ja-JP next for photography; other markets only after native photo terminology and sample-file review.

**Apple / Google Play query cluster:** Position around a clear file format and a specific workflow such as “develop DNG on iPad”; avoid broad “professional editor” claims without parity.

**Google Search and AI Search page:** Show exact before/after on a user-owned sample and explain what is preserved; optimize quality and accuracy over high-volume templated SEO.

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

Ask photographers to edit their own DNGs and compare export quality, memory use, and task completion with their current app.

After a future authorized release, use first-party Apple/Google store conversion and query reporting to validate acquisition by locale. Do not treat search placement, install bands, or web impressions as equivalent to willingness to pay.

## Monetization hypothesis

Test whether the audience values one-time purchase, paid advanced workflows, or a subscription before choosing a model. No price or revenue forecast is supported by this research. Keep the core workflow demonstrable before adding a paywall.

## Current local implementation and open gates

**Already present:** Implemented selected RAW/DNG import, Core Image RAW controls, source preservation, and separate JPEG export.

**Still needs review:** Review supported formats, memory/performance across target devices, color/export quality, large-file handling, and target-user willingness to switch.

**Local build:** `bash iOS/MarketMap/build-portfolio-apps.sh --project RAWStudio` from the repository root. This compiles for the generic Simulator target only; it does not run tests, launch a simulator, install an app, sign for distribution, publish, deploy, or start a cloud build.

## Product decision

This project is included in the local portfolio. Its independent-app status should follow the validation plan and the rank above. Shared workflows should be consolidated where that reduces user setup without obscuring a distinct audience or job.
