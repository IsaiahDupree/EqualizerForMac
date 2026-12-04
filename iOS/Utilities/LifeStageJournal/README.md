# LifeStage Journal

A private local journal for notes a person chooses to record about their own experience. It can also request read-only access to the iOS 27 HealthKit menopausal-state and bleeding-after-menopause categories.

## Current behavior

- Create, review, and delete dated journal entries with optional topic tags and free-form notes.
- Store journal notes in the app's Application Support directory as JSON with complete file protection and backup exclusion.
- Ask for HealthKit read access only after the user taps **Check Health records**.
- Show returned HealthKit records in a separate section without copying, editing, or writing them back.
- Keep working as a manual journal when HealthKit is unavailable or returns no visible records.
- Make no diagnosis, interpretation, risk estimate, or treatment recommendation.
- Use no network, analytics, account, cloud synchronization, or automatic export.

HealthKit intentionally does not tell an app whether a person denied read access. The empty state therefore does not claim that access was denied or that no record exists. Health records remain governed by HealthKit; journal notes remain local to the app and are excluded from device backups. Deleting the app removes the local journal.

## Build on the Mac

```sh
xcodegen generate --spec project.yml --project LifeStageJournal.xcodeproj
xcodebuild -project LifeStageJournal.xcodeproj -scheme LifeStageJournal \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath /tmp/ios-utility-derived-data/LifeStageJournal \
  -jobs 2 CODE_SIGNING_ALLOWED=NO -quiet build
```

The target requires the iOS 27 SDK. A Simulator compilation verifies API availability and source integration only. Health authorization UI, source data, and the actual Health app remain unverified until runtime testing is authorized.
