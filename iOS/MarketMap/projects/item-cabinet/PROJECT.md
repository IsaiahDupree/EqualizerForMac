# Item Cabinet — project brief

**Working app name:** Item Cabinet
**Local project:** `iOS/Utilities/PersonalInventory` (`PersonalInventory`)
**Portfolio priority:** 2 of 13
**Brief status:** build-ready local product brief; demand is directional, not validated.

## Product and audience

**Niche:** Households documenting belongings for moving, maintenance, shared storage, and insurance paperwork.

**User job:** Find the item, room, visible label, and attached proof without rebuilding a spreadsheet.

**Product promise:** “A simple private catalog of belongings you choose to document.”

**Demand evidence:** `home-inventory. Dedicated home-inventory listings surfaced in all locales, with more directly relevant results in US/UK, Spanish, German, and Japanese stores. One US/UK Google Play competitor had a 50,000+ install band.` in [`localized-search-evidence-2026-12-06.tsv`](../../data/localized-search-evidence-2026-12-06.tsv). The store evidence is query/result visibility and competitor adoption, not keyword volume or sales demand. See [demand ranking](../../demand-ranking.md) for the method and localized caveats.

## First-release workflow

1. Add an item manually or select/capture photos.
2. Use on-device OCR/barcode tools to suggest text for review.
3. Store category, room/location, brand/model/serial, and notes.
4. Search/filter/export a metadata list and optionally attach a proof record.

## iOS 27 capability and product limits

**Capability:** Vision and Foundation Models image understanding, OCR/barcode tool support, and App Intents for narrow find/open actions.

**Boundary:** No full photo-library scan without permission; no market value, appraisal, authenticity, condition, or insurance-coverage assessment. All recognized fields are suggestions.

The app stays useful when an optional model, HealthKit permission, framework feature, or source file is unavailable. Explain missing capability clearly; do not silently switch to a metered cloud provider. Generated or recognized content is reviewable and never saved or shared without an explicit user action.

## Localization and store discovery

**First localization wave:** en-US/en-GB, de-DE, es-ES/es-MX, and ja-JP first; pt-BR and ko-KR after native terminology/privacy review.

**Apple / Google Play query cluster:** Use “home inventory,” “household item list,” and “room inventory.” Explain photo selection and local search; do not use disaster insurance claims as an app outcome.

**Google Search and AI Search page:** Offer a useful room-by-room inventory checklist with screenshots of actual app behavior and a clear explanation of local storage and export.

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

Ask households to record one room, find three items later, and export a list. Measure setup time and retrieval success without suggesting users replace insurer requirements.

After a future authorized release, use first-party Apple/Google store conversion and query reporting to validate acquisition by locale. Do not treat search placement, install bands, or web impressions as equivalent to willingness to pay.

## Monetization hypothesis

Test whether the audience values one-time purchase, paid advanced workflows, or a subscription before choosing a model. No price or revenue forecast is supported by this research. Keep the core workflow demonstrable before adding a paywall.

## Current local implementation and open gates

**Local MVP implemented:** Private multi-photo catalog with manual entry, local text and supported barcode recognition, category/location filtering, search, label overlap matching, optional on-device editable field suggestions, item photo/detail sharing, reviewed CSV export, and the limited App Shortcut.

**Boundaries:** Vision results and model suggestions are user-reviewable hints, not proof of identity. The app does not assess value, condition, authenticity, or insurance coverage. The on-device model is optional; manual entry/search continue without it. CSV requires an export action and includes serial number, location, and notes while excluding photos, recognized text, and local paths.

**Privacy review:** A source-level data-flow review is in `iOS/Utilities/PersonalInventory/PRIVACY-DATA-REVIEW.md`. Local files use complete file protection and backup exclusion; export/share destinations receive copies outside the app's control.

**Still needs review before release:** Runtime testing of Photos/Camera authorization, Vision text and barcode accuracy, CSV share/save, model availability/output, App Intent invocation, and VoiceOver/dynamic type. The first localization wave and store listing require native-language review. App Store and privacy policy acceptance remain unverified.

**Local build:** `bash iOS/MarketMap/build-portfolio-apps.sh --project PersonalInventory` from the repository root. This compiles for the generic Simulator target only; it does not run tests, launch a simulator, install an app, sign for distribution, publish, deploy, or start a cloud build.

**Build record:** Generic iOS Simulator compile succeeded with the installed iOS 27.2 SDK on 2026-12-08. This verifies source/API compilation only, not runtime behavior or release readiness.

## Product decision

This project is included in the local portfolio. Its independent-app status should follow the validation plan and the rank above. Shared workflows should be consolidated where that reduces user setup without obscuring a distinct audience or job.
