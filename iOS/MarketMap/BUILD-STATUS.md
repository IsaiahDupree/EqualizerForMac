# iOS utility app build status

Updated 2026-12-08. This is the working record for the active sequential app-development goal.

## Completion unit

Finish one app's local MVP before opening the next project: implement its core user workflow, real iOS integrations, setup and error states, privacy/capability boundaries, accessibility basics, and project documentation; then compile it for the generic iOS Simulator target with its intended SDK. Builds compile only. Do not run tests unless Isaiah requests them. iPhone installs, publication, deployment, cloud builds, and paid research are out of scope. Device-only behavior and any required qualified reviews remain explicit follow-up gates.

## Portfolio order

| Order | Working app | Project | Status |
|---:|---|---|---|
| 1 | Meno Notes | `LifeStageJournal` | Local MVP implemented; generic Simulator build succeeded with iOS 27.2 SDK on 2026-12-08. No tests or device install. Release gates remain in the project brief. |
| 2 | Item Cabinet | `PersonalInventory` | Local MVP implemented; generic Simulator build succeeded with iOS 27.2 SDK on 2026-12-08. No tests or device install. Release gates remain in the project brief. |
| 3 | Creator Capture | `CreatorCapture` | Next |
| 4 | Track Study | `TrackStudy` | Queued |
| 5 | Video Study | `VideoStudy` | Queued |
| 6 | ConsentTape | `MeetingNotes` | Queued |
| 7 | Gear Archive | `ReceiptVault` | Queued |
| 8 | BriefStack | `PocketBrief` | Queued |
| 9 | ZoneTrace | `ZoneCoach` | Queued |
| 10 | Spoken Study | `SpokenStudy` | Queued |
| 11 | Screenshot Scout | `ScreenshotScout` | Queued |
| 12 | TuneIndex | `MusicFileDiscovery` | Queued |
| 13 | DNG Desk | `RAWStudio` | Queued |

## Meno Notes outcome

- Dated personal notes: create, edit, review, and confirmed delete.
- Optional context tags, six-month counts of self-entered notes, and tag counts without symptom scoring or interpretation.
- Date-ranged appointment note, editable and explicitly confirmed as reviewed before share/save. Export excludes HealthKit records.
- Optional user-initiated, read-only HealthKit categories; manual journal remains usable if unavailable.
- Local file protection, backup exclusion, storage-recovery behavior, privacy-sensitive views, and inactive-scene cover.
- Source-level data-flow review: `Utilities/LifeStageJournal/PRIVACY-DATA-REVIEW.md`.
- Generic Simulator compile passed; HealthKit runtime behavior, accessibility, translations, and release review were not verified.

## Item Cabinet outcome

- Manual item records with category, location, serial/model details, notes, multi-photo selection/capture, and browse/search.
- On-device Vision text and barcode reading; label matching ranks text overlaps and does not claim identity verification.
- Optional Foundation Models item-field suggestions stay device-side, can be cancelled, remain editable, and avoid value/condition/authenticity guesses.
- Protected local JSON/photo copies, backup exclusion, recovery state, and private-content screen cover.
- CSV preview and explicit share/save file export; metadata scope is disclosed and spreadsheet formula-like fields are prefixed for safer opening.
- Source-level data-flow review: `Utilities/PersonalInventory/PRIVACY-DATA-REVIEW.md`.
- Generic Simulator compile passed; camera/picker/Vision/model/export/Shortcut runtime behavior, accessibility, localization, and release review were not verified.
