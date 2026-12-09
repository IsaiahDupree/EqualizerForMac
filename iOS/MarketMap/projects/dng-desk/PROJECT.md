# DNG Desk — project brief

**Working app name:** DNG Desk
**Local project:** `iOS/Utilities/RAWStudio` (`RAWStudio`)
**Portfolio priority:** 13 of 13
**Brief status:** local MVP complete; demand is directional, not validated.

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

**Capability:** Core Image RAW processing, with the RAW 9 decoder selected only for formats and devices where `CIRAWFilter` reports it as supported.

**Boundary:** Do not claim universal RAW decoder support or identical performance across devices. Preserve the selected source; edits must not misrepresent products or properties. RAW 9 is selected only if the active `CIRAWFilter` reports that decoder version as supported. Core Image decode work cannot be interrupted mid-call, and a 512 MiB input cap does not guarantee bounded peak decoder memory.

## Localization and store discovery

**First localization wave:** en-US/en-GB and de-DE first; ja-JP next for photography; other markets only after native photo terminology and sample-file review.

**Apple / Google Play query cluster:** Position around a clear file format and a specific workflow such as “develop DNG on iPad”; avoid broad “professional editor” claims without parity.

**Google Search and AI Search page:** Show exact before/after on a user-owned sample and explain what is preserved; optimize quality and accuracy over high-volume templated SEO.

The localized phrase list is in the evidence table. Store listing keywords, titles, and screenshots need native-speaker review before release. Google's AI Search guidance recommends ordinary Search fundamentals and useful content; it does not provide an app-store ranking shortcut. The iOS binary is not a Google Play listing; Android distribution is a separate product/build decision.

## Product requirements

- Import user-selected RAW files through the system document picker or explicit DNG handoff; copy the source privately and never modify it.
- Enforce a 512 MiB per-file limit before and during coordinated chunked copying in 1 MiB buffers.
- Show empty, import progress, stop-after-current-step, unsupported/decode error, and missing-copy states.
- Expose exposure and shadow lift plus the detail controls supported for that file; save edit values per image and restore that file's decoder defaults.
- Review the current preview, dimensions, and adjustments before rendering a new full-resolution JPEG and opening the system file exporter.
- Require confirmation for all destructive deletion paths; delete only the app's private copy.
- Provide VoiceOver labels, semantic Dynamic Type text, and a privacy cover while inactive.
- Request complete file protection and backup exclusion for app-managed local content. Preserve existing content and disable changes if storage protection cannot be confirmed; document that device behavior still needs verification.
- Do not add a network, analytics, cloud processing, or third-party AI dependency to this first release without a separate product/privacy decision.

## Validation plan

Ask photographers to edit their own DNGs and compare export quality, memory use, and task completion with their current app.

After a future authorized release, use first-party Apple/Google store conversion and query reporting to validate acquisition by locale. Do not treat search placement, install bands, or web impressions as equivalent to willingness to pay.

## Monetization hypothesis

Test whether the audience values one-time purchase, paid advanced workflows, or a subscription before choosing a model. No price or revenue forecast is supported by this research. Keep the core workflow demonstrable before adding a paywall.

## Current local implementation and open gates

**MVP complete:** User-selected and explicitly handed-off RAW import; coordinated 1 MiB chunked copy with a hard 512 MiB limit; Core Image preview and per-file exposure/shadow/available detail controls; saved per-image values and decoder-default reset; storage-protection and read-only failure states; a missing-copy recovery state; confirmed private-copy deletion; inactive-scene privacy cover; and a preview/settings review before full-resolution JPEG export. The original user-selected source is left unchanged. Source-level flow is documented in `iOS/Utilities/RAWStudio/PRIVACY-DATA-REVIEW.md`.

**Remaining runtime and commercial gates:** Verify representative camera formats and file providers on supported iPhones/iPads; RAW 9 availability and output; file protection while locked and backup behavior; peak memory, thermal/load, cancellation and full-resolution export; output color/metadata; Dynamic Type/VoiceOver layout; native localization; and target-photographer willingness to switch. The generic Simulator compile does not establish any of these.

**Local build:** `bash iOS/MarketMap/build-portfolio-apps.sh --project RAWStudio` from the repository root. This compiles for the generic Simulator target only; it does not run tests, launch a simulator, install an app, sign for distribution, publish, deploy, or start a cloud build.

## Product decision

This project is included in the local portfolio. Its independent-app status should follow the validation plan and the rank above. Shared workflows should be consolidated where that reduces user setup without obscuring a distinct audience or job.
