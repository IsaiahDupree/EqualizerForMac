# Gear Archive — project brief

**Working app name:** Gear Archive
**Local project:** `iOS/Utilities/ReceiptVault` (`ReceiptVault`)
**Portfolio priority:** 7 of 13
**Brief status:** build-ready local product brief; demand is directional, not validated.

## Product and audience

**Niche:** Camera, outdoor, music, and tool owners organizing proof of purchase, serials, manuals, and warranty dates.

**User job:** Find the receipt and item details when something needs repair, return, or replacement.

**Product promise:** “Keep proof and warranty dates attached to the gear you actually own.”

**Demand evidence:** `gear-warranty; receipt-warranty. US/UK and German searches surfaced specialized warranty tools; Spanish query variants were weak. Top app install bands are small and not keyword volume.` in [`localized-search-evidence-2026-12-06.tsv`](../../data/localized-search-evidence-2026-12-06.tsv). The store evidence is query/result visibility and competitor adoption, not keyword volume or sales demand. See [demand ranking](../../demand-ranking.md) for the method and localized caveats.

## First-release workflow

1. Select a receipt/manual image in Photos, take a photo, or select a PDF from Files.
2. Run on-device OCR and, when available, request optional Foundation Models suggestions for the merchant, gear item, serial, date, amount, currency, and line items.
3. Review and edit the fields, then explicitly save the receipt under a user-entered gear item name. A warranty date is set only when the user chooses one.
4. Search the private catalog, preview and export metadata, or explicitly save the original PDF separately.

## iOS 27 capability and product limits

**Capability:** Vision OCR, optional iOS 27 Foundation Models suggestions, PDFKit rendering, and App Intents for a user-requested local find action.

**Boundary:** User-selected documents only. No tax advice, warranty interpretation, price valuation, product authenticity, background email scanning, or guarantee that an OCR field is correct.

The app stays useful when the optional model is unavailable or a file cannot be read. Explain the missing capability clearly; do not silently switch to a metered cloud provider. Generated or recognized content is reviewable and never saved or shared without an explicit user action. Gear Archive does not send reminders, verify warranty coverage, predict expiry dates, or infer a warranty term.

## Localization and store discovery

**First localization wave:** en-US/en-GB and de-DE first; pt-BR next; Spanish/ja-JP/ko-KR only after more natural store phrases and sample receipts/manuals are reviewed.

**Apple / Google Play query cluster:** Lead with gear records, serial numbers, receipt search, and warranty dates. Do not lead with generic receipt scanning unless expense workflow is implemented.

**Google Search and AI Search page:** Publish clear how-to content on organizing camera or outdoor gear purchase records; do not imply insurance approval or automatic warranty eligibility.

The localized phrase list is in the evidence table. Store listing keywords, titles, and screenshots need native-speaker review before release. Google's AI Search guidance recommends ordinary Search fundamentals and useful content; it does not provide an app-store ranking shortcut. The iOS binary is not a Google Play listing; Android distribution is a separate product/build decision.

## Product requirements

- Keep primary workflows available offline where the OS supports the selected feature.
- Select all media and documents through system pickers or permission prompts initiated by the user.
- Provide a readable empty state, loading/cancel state, and recovery message for unavailable framework/model support.
- Make generated suggestions editable, attributable to their source where possible, and explicitly saved by the user.
- Provide VoiceOver labels, dynamic type support, and a clear destructive-action confirmation.
- Store private content in the app container with file protection and backup behavior documented in the existing implementation; never add analytics or a network dependency without a separately approved privacy/product decision.
- Provide export only through explicit share/save actions, with content preview and predictable file scope.
- Keep OCR, Foundation Models processing, library search, and PDF retention on device; limit PDF import to 40 MB and 50 pages.

## Validation plan

Ask photographers/outdoor users to find proof and a serial number for an item with their current folder/email process, then test the local record workflow.

After a future authorized release, use first-party Apple/Google store conversion and query reporting to validate acquisition by locale. Do not treat search placement, install bands, or web impressions as equivalent to willingness to pay.

## Monetization hypothesis

Test whether the audience values one-time purchase, paid advanced workflows, or a subscription before choosing a model. No price or revenue forecast is supported by this research. Keep the core workflow demonstrable before adding a paywall.

## Current local implementation and open gates

**Implemented local MVP:** Photo picker, in-app camera, and user-selected PDF import; bounded multi-page local OCR; editable gear name, serial number, merchant, purchase, item, note, and optional warranty fields; cancellable on-device field suggestions; local search and an App Intent find workflow; protected, backup-excluded JSON/image/PDF storage with read-only recovery and missing-attachment states; CSV and receipt-text previews; separate original-PDF export; confirmed deletion; and an inactive-scene privacy cover. The source-level data-flow review is [`PRIVACY-DATA-REVIEW.md`](../../../Utilities/ReceiptVault/PRIVACY-DATA-REVIEW.md).

**Not implemented / release gates:** Reminders are intentionally deferred. The UI is currently English-only. Validate field extraction with diverse receipts/manuals; test PDF provider access, OCR, App Intent handoff, model availability, file protection, export behavior, accessibility, and the distinct gear-owner workflow on supported devices. Obtain native review of en-US/en-GB and de-DE wording. Consider merging into Item Cabinet if users want one inventory.

**Local build:** `bash iOS/MarketMap/build-portfolio-apps.sh --project ReceiptVault` compiled successfully for the generic iOS Simulator target with the iOS 27.2 SDK on 2026-12-08. It does not run tests, launch a simulator, install an app, sign for distribution, publish, deploy, or start a cloud build.

## Product decision

This project is included in the local portfolio. Its independent-app status should follow the validation plan and the rank above. Shared workflows should be consolidated where that reduces user setup without obscuring a distinct audience or job.
