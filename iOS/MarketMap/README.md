# iOS 27 utility portfolio map

Status: **market screen complete; 13 local app briefs created; local build in progress**.

This portfolio maps iOS 27 capabilities to customer niches and eight storefront localizations, screens Apple App Store and Google Play search results, ranks the best next pilots, and gives every selected working app name a project brief tied to an existing local Swift implementation.

## What the research covers

- 20 broad and micro-niche search phrases across `en-US`, `en-GB`, `es-MX`, `es-ES`, `pt-BR`, `de-DE`, `ja-JP`, and `ko-KR`.
- 160 Apple App Store result records and 160 Google Play result records, collected with direct public storefront search using local StoreBridge modules.
- First-result adoption fields on Google Play, Apple app rating counts where supplied, and a separate top-ten exact-title screen for 13 working app names.
- A qualitative pilot order based on result relevance, visible competitor maturity, iOS 27 feature fit, localization quality, and the existing project's readiness.
- Thirteen production-oriented local project briefs that describe a niche, promise, workflow, iOS capability, boundary, locale plan, ASO/AI-search approach, validation question, implementation status, and build command.

No paid ASO or research providers, metered AI/API calls, hosted builds, publication, app installs, or deployment were used. Google Trends was attempted as a free supplemental signal but the public endpoint returned HTTP 429, so no numeric trend values are included.

## Read the results

- [Demand ranking and localization recommendations](demand-ranking.md)
- [App and iOS 27 capability/boundary matrix](app-capability-matrix.md)
- [All 13 local project briefs](projects/README.md)
- [Niche/localization phrase map](niche-localization-matrix.tsv)
- [Normalized 160-row evidence table](data/localized-search-evidence-2026-12-06.tsv)
- [Broad storefront query snapshot](data/store-search-snapshot-2026-12-06.json)
- [Localized micro-niche snapshot](data/micro-niche-search-snapshot-2026-12-06.json)
- [Working-name screen](data/working-name-screen-2026-12-06.json)
- [Public storefront collector](scripts/collect_public_store_signals.mjs)
- [Micro-niche collector](scripts/collect_micro_niche_signals.mjs)
- [Working-name screen collector](scripts/screen_working_names.mjs)
- [Local portfolio build script](build-portfolio-apps.sh)

## How to interpret demand

App Store and Google Play search results show what products are discoverable for a query; they do not expose reliable per-keyword search volume in the data collected here. Search-result presence, rank, ratings, install bands, and review counts remain separate proxies. A top result's install band is adoption for that app, never installs attributable to the query. Missing or irrelevant localized results are marked as weak evidence, not as zero demand.

The study keeps three search surfaces distinct:

1. App Store ASO: Apple title, subtitle, keywords, category, user behavior, ratings, and reviews.
2. Google Play ASO: listing text and country/device-dependent search results.
3. Google web/AI search: useful, crawlable product/help pages. Google says current AI Search features use its core Search systems; there is no special AI SEO schema or keyword-stuffing method.

For a future listing, measure search impressions and conversion in the store's own reporting. Until an app is released, this evidence is competitive discovery—not first-party demand validation.

## iOS 27 capability boundaries

Foundation Models add on-device text and image understanding, structured output, tools, and dynamic profiles. Music Understanding adds on-device analysis of key, rhythm, structure, pace, instrument activity, and loudness. HealthKit adds workout-zone and menopause-state data types. Generated subtitles can appear through supported AVKit playback. App Intents can expose specific app actions and entities to system surfaces.

These APIs remain permission- and availability-bound. They do not grant silent access to a photo library, documents, messages, subscription media, or other apps' audio. Media Device / AVSystemRouting is accessory-specific, not a universal system-audio processor; Apple's current entitlement and developer-program terms limit the container app to delivering/installing an extension that sends user-selected media to another device.

## Local builds

Build all 13 market-map apps with one serial, unsigned Xcode command:

```sh
bash iOS/MarketMap/build-portfolio-apps.sh
```

Build a single project, such as Track Study:

```sh
bash iOS/MarketMap/build-portfolio-apps.sh --project TrackStudy
```

The command compiles for a generic iOS Simulator destination only. It does not run tests, launch a simulator, install to a phone, sign for distribution, publish, deploy, or start a cloud build. Runtime-only requirements remain listed in each project brief.

## Primary platform references

- Apple: [iOS 27 developer guide](https://developer.apple.com/wwdc26/guides/ios/), [Foundation Models](https://developer.apple.com/documentation/foundationmodels), [Music Understanding](https://developer.apple.com/documentation/musicunderstanding), [HealthKit updates](https://developer.apple.com/documentation/Updates/HealthKit), [generated subtitles](https://developer.apple.com/videos/play/wwdc2026/256/), [App Intents](https://developer.apple.com/documentation/appintents), [App Store search](https://developer.apple.com/app-store/search/), [App Store localization](https://developer.apple.com/help/app-store-connect/manage-app-information/localize-app-information/), [Media Device entitlement](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.media-device-extension), and [Developer Program terms](https://developer.apple.com/support/terms/apple-developer-program-license-agreement/).
- Google: [Google Play search visibility](https://support.google.com/googleplay/android-developer/answer/9042516), [Play listing localization](https://support.google.com/googleplay/android-developer/answer/9844778), and [AI Search guidance](https://developers.google.com/search/docs/fundamentals/ai-optimization-guide).
