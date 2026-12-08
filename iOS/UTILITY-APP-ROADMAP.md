# iOS utility app roadmap

Updated 2026-12-08. The active portfolio goal is to map customer niches and localizations, screen store discovery with public no-paid evidence, and build the local iOS utility projects. The completed research and app briefs are in [`MarketMap/`](MarketMap/README.md); sequential implementation progress is in [`MarketMap/BUILD-STATUS.md`](MarketMap/BUILD-STATUS.md).

## Scope

- Thirteen existing local Swift utility projects, each mapped to a niche and an app working name.
- Eight storefront-language pairs across US/UK English, Mexican/Spain Spanish, Brazilian Portuguese, German, Japanese, and Korean.
- Apple App Store and Google Play result screening, plus separate Google web/AI Search guidance.
- Local Xcode builds only. No paid research, cloud builds, publication, deployment, or phone installation.

## Completion state

- Public store search: 160 Apple and 160 Google Play localized result records collected.
- App capability/boundary matrix: [`app-capability-matrix.md`](MarketMap/app-capability-matrix.md).
- Pilot ranking and localization plan: [`demand-ranking.md`](MarketMap/demand-ranking.md).
- Project brief: one `PROJECT.md` per working app name under [`projects/`](MarketMap/projects/README.md).
- Local app display names are aligned with the selected working names after a US top-result exact-title screen. This screen is not trademark clearance.
- Local compilation is run through the serialized, unsigned portfolio build command below.

## Build

Build all 13 mapped app schemes:

```sh
bash iOS/MarketMap/build-portfolio-apps.sh
```

Build one local project:

```sh
bash iOS/MarketMap/build-portfolio-apps.sh --project TrackStudy
```

The script targets a generic iOS Simulator destination and uses one Xcode job at a time. It does not run tests, launch a simulator, install to a device, sign for distribution, publish, deploy, or start a hosted build. Device-only behavior such as model availability, HealthKit authorization, generated subtitle support, and camera/RAW capabilities remains documented as an open runtime check in the individual briefs.

## Pilot order

See the [qualitative demand ranking](MarketMap/demand-ranking.md). The current pilot sequence is Meno Notes, Item Cabinet, Creator Capture, Track Study, and Video Study. Remaining projects are retained with a merge, separate-validation, or defer decision so that the portfolio does not confuse local prototypes with validated standalone products.
