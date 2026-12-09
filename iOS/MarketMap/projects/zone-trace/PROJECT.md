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

If HealthKit is unavailable, manual logging remains available. If the user has not granted access, an empty HealthKit result is ambiguous because the API does not reveal whether read access was denied. Keep user-entered records visibly separate from HealthKit results. No cloud fallback, training prescription, diagnosis, or inferred zone values.

## Localization and store discovery

**First localization wave:** en-US/en-GB first; de-DE/ja-JP next where dedicated zone products appeared; pt-BR/es-MX/es-ES/ko-KR after local athlete phrase research.

**Apple / Google Play query cluster:** Use “review cycling power zones” or “heart-rate zone history” only where those reports exist. Say “workout review,” not “coach,” unless actual planning/recommendations are added and reviewed.

**Google Search and AI Search page:** Write an athlete-facing explainer about how to interpret reported time-in-zone, clearly distinguishing app display from training or medical advice.

The localized phrase list is in the evidence table. Store listing keywords, titles, and screenshots need native-speaker review before release. Google's AI Search guidance recommends ordinary Search fundamentals and useful content; it does not provide an app-store ranking shortcut. The iOS binary is not a Google Play listing; Android distribution is a separate product/build decision.

## Product requirements

- Request only read access to workouts, heart rate, and cycling power after the user chooses Connect Apple Health. Never write HealthKit data.
- Show HealthKit-provided zone ranges, durations, workout source, scope, and configuration source; do not derive replacement zones from raw samples when a group is absent.
- Keep manual records distinct, user-entered, and editable only through the manual log. Unknown zone times must remain unknown, not be stored as zero.
- Provide clear unavailable, loading/refresh, empty, and ambiguous HealthKit states.
- Provide VoiceOver labels, dynamic system text, a destructive-action confirmation, and an inactive-scene privacy cover.
- Store manual records in protected app-local JSON excluded from backups. Preserve an unreadable index and disable writes if safe storage/recovery fails. Do not add analytics or network access.

## Validation plan

Test with cyclists using varied workout sources and ask whether the reported zone view changes a real review decision. Track missing-zone frequency.

After a future authorized release, use first-party Apple/Google store conversion and query reporting to validate acquisition by locale. Do not treat search placement, install bands, or web impressions as equivalent to willingness to pay.

## Monetization hypothesis

Test whether the audience values one-time purchase, paid advanced workflows, or a subscription before choosing a model. No price or revenue forecast is supported by this research. Keep the core workflow demonstrable before adding a paywall.

## Current local implementation and open gates

**Implemented local MVP:** Explicit read-only HealthKit access for workouts, heart rate, and cycling power; recent workout browsing; HealthKit-reported time-in-zone, range, workout source, scope, and configuration source; preferred thresholds; missing-zone states; and a distinct manual log that preserves unknown values. The manual log uses protected local storage excluded from backups, damaged-index preservation, and read-only recovery. Sensitive screens are covered while inactive.

**Still needs runtime/release review:** Verify HealthKit permission prompts, real source coverage, workout activity groups, preferred configurations, empty/error behavior, file protection while locked, VoiceOver and Dynamic Type, localization, and App Store health/privacy declarations. The current UI is English-only. No tests or device install were run.

**Build evidence:** Generic iOS Simulator compile succeeded with Xcode/iOS Simulator SDK 27.2 on 2026-12-08.

**Local build:** `bash iOS/MarketMap/build-portfolio-apps.sh --project ZoneCoach` from the repository root. This compiles for the generic Simulator target only; it does not run tests, launch a simulator, install an app, sign for distribution, publish, deploy, or start a cloud build.

## Product decision

This project is included in the local portfolio. Its independent-app status should follow the validation plan and the rank above. Shared workflows should be consolidated where that reduces user setup without obscuring a distinct audience or job.
