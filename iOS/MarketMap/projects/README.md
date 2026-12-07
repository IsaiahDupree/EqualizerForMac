# Local iOS utility projects

Each folder has a product brief for one working app name. The working titles passed a narrow exact-title screen of the first ten US Apple and Google Play results; none are trademark-cleared. Each brief maps to an existing local Swift project and gives its user niche, first-release workflow, iOS 27 capabilities, limits, localization plan, store-search cluster, validation question, and local build command.

| Pilot order | Working app name | Local Swift project | Brief | Market decision |
|---:|---|---|---|---|
| 1 | Meno Notes | `LifeStageJournal` | [PROJECT.md](meno-notes/PROJECT.md) | Strongest cross-locale result relevance; sensitive-health and privacy review required |
| 2 | Item Cabinet | `PersonalInventory` | [PROJECT.md](item-cabinet/PROJECT.md) | Clear household job and direct results in multiple locales |
| 3 | Creator Capture | `CreatorCapture` | [PROJECT.md](creator-capture/PROJECT.md) | Specific shot-list search intent; localization varies |
| 4 | Track Study | `TrackStudy` | [PROJECT.md](track-study/PROJECT.md) | Strong iOS 27 fit; demand and supported-file behavior need user validation |
| 5 | Video Study | `VideoStudy` | [PROJECT.md](video-study/PROJECT.md) | Clear study workflow; subtitle availability varies by media/device/language |
| 6 | ConsentTape | `MeetingNotes` | [PROJECT.md](consent-tape/PROJECT.md) | Mature category; privacy-first interview task needs differentiation |
| 7 | Gear Archive | `ReceiptVault` | [PROJECT.md](gear-archive/PROJECT.md) | Test as an inventory feature before a separate app |
| 8 | BriefStack | `PocketBrief` | [PROJECT.md](brief-stack/PROJECT.md) | Generic PDF space is crowded; validate a specific document-to-checklist task |
| 9 | ZoneTrace | `ZoneCoach` | [PROJECT.md](zone-trace/PROJECT.md) | HealthKit data-source coverage needs validation |
| 10 | Spoken Study | `SpokenStudy` | [PROJECT.md](spoken-study/PROJECT.md) | Local transcript study; consider merging with Video Study |
| 11 | Screenshot Scout | `ScreenshotScout` | [PROJECT.md](screenshot-scout/PROJECT.md) | Do not enter as a generic phone cleaner |
| 12 | TuneIndex | `MusicFileDiscovery` | [PROJECT.md](tune-index/PROJECT.md) | Candidate catalog mode inside Track Study unless DJs show a distinct job |
| 13 | DNG Desk | `RAWStudio` | [PROJECT.md](dng-desk/PROJECT.md) | Established RAW editors dominate; defer standalone positioning |

## Build

Build all 13 app schemes locally:

```sh
bash iOS/MarketMap/build-portfolio-apps.sh
```

Build one scheme by project ID:

```sh
bash iOS/MarketMap/build-portfolio-apps.sh --project TrackStudy
```

The script serializes Xcode builds, targets generic iOS Simulator, and disables code signing. It does not run tests, launch a simulator, install on a phone, publish, deploy, or use cloud compute.
