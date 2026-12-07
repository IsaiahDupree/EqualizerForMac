# BriefStack — project brief

**Working app name:** BriefStack
**Local project:** `iOS/Utilities/PocketBrief` (`PocketBrief`)
**Portfolio priority:** 8 of 13
**Brief status:** build-ready local product brief; demand is directional, not validated.

## Product and audience

**Niche:** Students, freelancers, and households converting selected PDFs and notes into a reviewable checklist.

**User job:** Turn a long selected document into a short outline and explicit candidate actions.

**Product promise:** “A private first draft of the points and follow-ups in a document you choose.”

**Demand evidence:** `pdf-action-list; pdf-brief. Generic PDF products have very large adoption and dominate search; the narrow action-item phrase returned mixed results.` in [`localized-search-evidence-2026-12-06.tsv`](../../data/localized-search-evidence-2026-12-06.tsv). The store evidence is query/result visibility and competitor adoption, not keyword volume or sales demand. See [demand ranking](../../demand-ranking.md) for the method and localized caveats.

## First-release workflow

1. Select a PDF/TXT/Markdown file.
2. Extract accessible text locally; show missing/scanned text clearly.
3. Generate a structured draft outline/action list only when the local model is ready.
4. Edit/review the result and export plain text or invoke a user-requested App Shortcut.

## iOS 27 capability and product limits

**Capability:** iOS 27 Foundation Models for local structured generation; Vision OCR for selected scanned content if implemented/available; App Intents for selected document actions.

**Boundary:** No silent file crawling or cloud API. Model output is a draft, not a source of truth or legal/tax/medical/financial advice. Scanned/large PDFs may be unsupported or incomplete.

The app stays useful when an optional model, HealthKit permission, framework feature, or source file is unavailable. Explain missing capability clearly; do not silently switch to a metered cloud provider. Generated or recognized content is reviewable and never saved or shared without an explicit user action.

## Localization and store discovery

**First localization wave:** en-US/en-GB first; de-DE and pt-BR next after text extraction/model-language quality review; es-MX/es-ES, ja-JP, and ko-KR only after local document testing.

**Apple / Google Play query cluster:** Lead with selected PDF to editable action list; mention offline/local only if all processing remains local. Avoid “chat with any PDF” unless the feature covers that scope reliably.

**Google Search and AI Search page:** Use a real sample document with permission and show citations/quotes back to source pages where feasible. State that summaries can omit details and need review.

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

Have users complete a document-to-action task and compare the draft against a manually checked source. Measure corrections and time saved, not model output volume.

After a future authorized release, use first-party Apple/Google store conversion and query reporting to validate acquisition by locale. Do not treat search placement, install bands, or web impressions as equivalent to willingness to pay.

## Monetization hypothesis

Test whether the audience values one-time purchase, paid advanced workflows, or a subscription before choosing a model. No price or revenue forecast is supported by this research. Keep the core workflow demonstrable before adding a paywall.

## Current local implementation and open gates

**Already present:** Implemented local file import, text extraction, on-device structured brief, App Intents, optional title-only Spotlight, and text export.

**Still needs review:** Verify model availability/languages, scanned PDF handling, long-document quality, source traceability, cancellation, and failure states.

**Local build:** `bash iOS/MarketMap/build-portfolio-apps.sh --project PocketBrief` from the repository root. This compiles for the generic Simulator target only; it does not run tests, launch a simulator, install an app, sign for distribution, publish, deploy, or start a cloud build.

## Product decision

This project is included in the local portfolio. Its independent-app status should follow the validation plan and the rank above. Shared workflows should be consolidated where that reduces user setup without obscuring a distinct audience or job.
