# Screenshot Scout — project brief

**Working app name:** Screenshot Scout
**Local project:** `iOS/Utilities/ScreenshotScout` (`ScreenshotScout`)
**Portfolio priority:** 11 of 13
**Brief status:** build-ready local product brief; demand is directional, not validated.

## Product and audience

**Niche:** Creators and small businesses who need to find a specific selected photo or video moment, not clean a whole phone.

**User job:** Find the right image, screenshot, or clip by visible words, scene, and sampled moment.

**Product promise:** “A private searchable shelf for the media you choose.”

**Demand evidence:** `product-photo-library; photo-library. Generic cleanup is highly competitive; product-photo search was inconsistent by locale.` in [`localized-search-evidence-2026-12-06.tsv`](../../data/localized-search-evidence-2026-12-06.tsv). The store evidence is query/result visibility and competitor adoption, not keyword volume or sales demand. See [demand ranking](../../demand-ranking.md) for the method and localized caveats.

## First-release workflow

1. Select still images (up to 100 MB each) and videos (up to 2 GB each) through the system picker.
2. Index visible text and scene labels on-device; sample selected video frames.
3. Optionally draft a short description for one image/frame with the on-device model, then edit and save it.
4. Search, queue items for later review, preview metadata-only or recognized-detail JSON inventory, and remove only the app’s private copy after confirmation.

## iOS 27 capability and product limits

**Capability:** Vision OCR/classification and optional iOS 27 Foundation Models image understanding. Video is sampled into still frames because Foundation Models does not accept a video as a built-in image input.

**Boundary:** Never scan the entire library without user permission. Similarity is only a review hint; it cannot prove duplication. Do not delete Photos originals or upload media.

The app stays useful when an optional model, HealthKit permission, framework feature, or source file is unavailable. Explain missing capability clearly; do not silently switch to a metered cloud provider. Generated or recognized content is reviewable and never saved or shared without an explicit user action.

## Localization and store discovery

**First localization wave:** en-US, en-GB, de-DE first; es-MX/es-ES/pt-BR after native-language query and screenshot review; ja-JP/ko-KR after local terminology review.

**Apple / Google Play query cluster:** Lead with “search selected photos and clips”; cluster terms around photo search, video frame search, product image catalog, and screenshot text. Avoid “duplicate cleaner” unless that workflow is implemented and clearly reviewed.

**Google Search and AI Search page:** Publish one guide showing a real creator asset retrieval workflow with original screenshots and privacy behavior. Describe sampled frames and selected-media access plainly.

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

Ask creators to locate 10 old product images/clips using their current method, then compare time-to-find with a selected private library.

After a future authorized release, use first-party Apple/Google store conversion and query reporting to validate acquisition by locale. Do not treat search placement, install bands, or web impressions as equivalent to willingness to pay.

## Monetization hypothesis

Test whether the audience values one-time purchase, paid advanced workflows, or a subscription before choosing a model. No price or revenue forecast is supported by this research. Keep the core workflow demonstrable before adding a paywall.

## Current local implementation and open gates

**Local MVP implementation:** User-selected image/video and shared-file import with 100 MB image and 2 GB video caps, local Vision OCR/classification, five sampled video frames, cancellable processing, exact-hash duplicate handling, multi-term search, optional cancellable per-image/frame Foundation Models descriptions, persistent review queue, searchable stored fields, storage review, explicit inventory preview/export, share actions, VoiceOver labels, Dynamic Type-aware semantic text, complete file protection requests, backup exclusion requests, index-path validation, read-only damaged-index recovery, missing-copy recovery guidance, confirmed private-copy deletion, and an inactive-scene privacy cover. The source-level data-flow review is [`../../Utilities/ScreenshotScout/PRIVACY-DATA-REVIEW.md`](../../Utilities/ScreenshotScout/PRIVACY-DATA-REVIEW.md).

**Runtime/release gates:** Photos/file provider behavior, large-file rejection, cancellation timing, cleanup and recovery states, Vision quality, image-model availability/output, actual file protection while locked, backup behavior, export and share destinations, VoiceOver, Dynamic Type layout, localized OCR/search terms, and store privacy/review need device or runtime review. The app does not scan the full Photos library, upload media, analyze every video frame, prove duplicates from visual similarity, or remove Photos originals.

**Local build:** `bash iOS/MarketMap/build-portfolio-apps.sh --project ScreenshotScout` from the repository root. This compiles for the generic Simulator target only; it does not run tests, launch a simulator, install an app, sign for distribution, publish, deploy, or start a cloud build.

## Product decision

This project is included in the local portfolio. Its independent-app status should follow the validation plan and the rank above. Shared workflows should be consolidated where that reduces user setup without obscuring a distinct audience or job. The local MVP is implemented and a bounded generic iOS Simulator build passed with the installed iOS 27.2 SDK on 2026-12-08. No tests or device install were performed.
