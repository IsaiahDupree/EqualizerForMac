# ZoneTrace — project brief

**Working app name:** ZoneTrace
**Local project:** `iOS/Utilities/ZoneCoach` (`ZoneCoach`)
**Portfolio priority:** 9 of 13
**Brief status:** build-ready local product brief; demand is directional, not validated.

## Product and audience

**Niche:** Cyclists and endurance athletes who want to review their completed workout time in intensity zones.

**User job:** Show whether a recorded ride or workout spent time in the athlete’s configured heart-rate or cycling-power zones.

**Product promise:** “Review reported zone time from the workouts already in Health.”

**Demand evidence:** `cycling-heart-rate-zones; cycling-zones. Dedicated zone products appeared in English, German, and Japanese; broad heart-rate apps are not direct evidence for this product.` in [`localized-search-evidence-2026-12-06.tsv`](../../data/localized-search-evidence-2026-12-06.tsv). The store evidence is query/result visibility and competitor adoption, not keyword volume or sales demand. See [demand ranking](../../demand-ranking.md) for the method and localized caveats.

## First-release workflow

1. Ask for read-only HealthKit access after the user requests it.
2. List completed workouts with reported heart-rate or cycling-power zone groups.
3. Show thresholds, time-in-zone, and the source/configuration.
4. Keep manual workout records separate and explicitly user-entered.

## iOS 27 capability and product limits

**Capability:** iOS 27 HealthKit workout-zone groups and preferred thresholds for heart rate and cycling power.

**Boundary:** No write permission required; no medical advice, prescribed training, or inferred zones from absent data. HealthKit may return no visible records without revealing whether the user denied permission.

The app stays useful when an optional model, HealthKit permission, framework feature, or source file is unavailable. Explain missing capability clearly; do not silently switch to a metered cloud provider. Generated or recognized content is reviewable and never saved or shared without an explicit user action.

## Localization and store discovery

**First localization wave:** en-US/en-GB first; de-DE/ja-JP next where dedicated zone products appeared; pt-BR/es-MX/es-ES/ko-KR after local athlete phrase research.

**Apple / Google Play query cluster:** Use “review cycling power zones” or “heart-rate zone history” only where those reports exist. Say “workout review,” not “coach,” unless actual planning/recommendations are added and reviewed.

**Google Search and AI Search page:** Write an athlete-facing explainer about how to interpret reported time-in-zone, clearly distinguishing app display from training or medical advice.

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

Test with cyclists using varied workout sources and ask whether the reported zone view changes a real review decision. Track missing-zone frequency.

After a future authorized release, use first-party Apple/Google store conversion and query reporting to validate acquisition by locale. Do not treat search placement, install bands, or web impressions as equivalent to willingness to pay.

## Monetization hypothesis

Test whether the audience values one-time purchase, paid advanced workflows, or a subscription before choosing a model. No price or revenue forecast is supported by this research. Keep the core workflow demonstrable before adding a paywall.

## Current local implementation and open gates

**Already present:** Implemented read-only workout-zone browsing, separate manual log, and explicit HealthKit request.

**Still needs review:** Review authorization and source coverage on hardware with real workouts; report empty/unsupported source cases honestly.

**Local build:** `bash iOS/MarketMap/build-portfolio-apps.sh --project ZoneCoach` from the repository root. This compiles for the generic Simulator target only; it does not run tests, launch a simulator, install an app, sign for distribution, publish, deploy, or start a cloud build.

## Product decision

This project is included in the local portfolio. Its independent-app status should follow the validation plan and the rank above. Shared workflows should be consolidated where that reduces user setup without obscuring a distinct audience or job.
