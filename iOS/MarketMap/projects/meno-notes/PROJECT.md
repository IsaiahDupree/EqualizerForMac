# Meno Notes — project brief

**Working app name:** Meno Notes
**Local project:** `iOS/Utilities/LifeStageJournal` (`LifeStageJournal`)
**Portfolio priority:** 1 of 13
**Brief status:** build-ready local product brief; demand is directional, not validated.

## Product and audience

**Niche:** People tracking their own peri/menopause experience and preparing questions for a clinician.

**User job:** Keep a private dated record of symptoms, context, and questions without turning it into a diagnosis.

**Product promise:** “A private place to record what you want to remember for yourself and your appointments.”

**Demand evidence:** `menopause-symptom-journal; menopause-journal. Specialist listings appeared in all eight locales, indicating a visible category and real competition. Relevant first-result Google install bands varied widely; the report does not treat them as keyword volume.` in [`localized-search-evidence-2026-12-06.tsv`](../../data/localized-search-evidence-2026-12-06.tsv). The store evidence is query/result visibility and competitor adoption, not keyword volume or sales demand. See [demand ranking](../../demand-ranking.md) for the method and localized caveats.

## First-release workflow

1. Record a dated note and optional topic/context tags.
2. Review trends over time in the user’s own notes without assigning a diagnosis or severity score.
3. Optionally request read-only supported HealthKit life-stage records.
4. Prepare a user-reviewed appointment note or export only when explicitly requested.

## iOS 27 capability and product limits

**Capability:** HealthKit menopause-state category records introduced in iOS 27; Foundation Models can optionally organize user-selected text into a draft with review.

**Boundary:** Sensitive health data. No diagnosis, risk estimate, treatment/HRT recommendation, medication guidance, or inference from missing HealthKit data. Do not upload health notes or HealthKit data.

The app stays useful when an optional model, HealthKit permission, framework feature, or source file is unavailable. Explain missing capability clearly; do not silently switch to a metered cloud provider. Generated or recognized content is reviewable and never saved or shared without an explicit user action.

## Localization and store discovery

**First localization wave:** en-US/en-GB and de-DE first; pt-BR and Spanish next with human health-language review; ja-JP/ko-KR only with culturally competent review and local privacy/legal checks.

**Apple / Google Play query cluster:** Use calm, non-diagnostic language such as “symptom journal,” “private notes,” and “appointment questions.” Avoid clinical outcomes or claims that the app treats menopause.

**Google Search and AI Search page:** Create helpful, medically reviewed information only if a qualified reviewer is available; keep product content separate from medical advice and make privacy behavior easy to understand.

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

Interview people in different life stages about current tracking tools, privacy expectations, and what they take to appointments. Test private entry and export before any AI feature.

After a future authorized release, use first-party Apple/Google store conversion and query reporting to validate acquisition by locale. Do not treat search placement, install bands, or web impressions as equivalent to willingness to pay.

## Monetization hypothesis

Test whether the audience values one-time purchase, paid advanced workflows, or a subscription before choosing a model. No price or revenue forecast is supported by this research. Keep the core workflow demonstrable before adding a paywall.

## Current local implementation and open gates

**Local MVP implemented:** Create, edit, review, and confirmed delete of dated notes; optional context tags; six-month self-recorded note counts; tag counts; a user-edited appointment note with an explicit review confirmation before share/save; and optional read-only HealthKit category display. No account, server, analytics, or cloud sync.

**Boundaries:** The appointment draft reproduces user-entered journal material for the selected dates; it does not use a model, assign meaning, or include HealthKit data. Share/save is initiated by an explicit user action. If local journal storage cannot be opened, the app disables writes and leaves the unreadable file untouched.

**Still needs review before release:** Runtime review on supported hardware and Health data, a qualified human review of privacy/data handling and health-sensitive store copy, accessibility review with VoiceOver and larger text, German health-language localization, and trademark review. The privacy/data-flow review is in `iOS/Utilities/LifeStageJournal/PRIVACY-DATA-REVIEW.md`. These are not claimed complete based on a Simulator compile.

**Local build:** `bash iOS/MarketMap/build-portfolio-apps.sh --project LifeStageJournal` from the repository root. This compiles for the generic Simulator target only; it does not run tests, launch a simulator, install an app, sign for distribution, publish, deploy, or start a cloud build.

## Product decision

This project is included in the local portfolio. Its independent-app status should follow the validation plan and the rank above. Shared workflows should be consolidated where that reduces user setup without obscuring a distinct audience or job.
