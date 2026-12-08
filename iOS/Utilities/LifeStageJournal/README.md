# Meno Notes

A private local journal for notes a person chooses to record about their own experience. It can also request read-only access to the iOS 27 HealthKit menopausal-state and bleeding-after-menopause categories.

## Current behavior

- Create, edit, review, and confirm deletion of dated journal entries with optional topic tags and free-form notes.
- See a six-month count of personal entries and a count of the tags used in those entries; the app does not score or interpret symptoms.
- Prepare an appointment note from a user-selected date range, edit the text, and explicitly confirm review before sharing or saving a plain-text file.
- Store journal notes in the app's Application Support directory as JSON with complete file protection and backup exclusion.
- Mark journal views as privacy-sensitive and cover the interface when the app scene becomes inactive.
- Ask for HealthKit read access only after the user taps **Check Health records**.
- Show returned HealthKit records in a separate section without copying, editing, or writing them back.
- Keep working as a manual journal when HealthKit is unavailable or returns no visible records.
- Make no diagnosis, interpretation, risk estimate, or treatment recommendation.
- Use no network, analytics, account, cloud synchronization, or automatic export.

HealthKit intentionally does not tell an app whether a person denied read access. The empty state therefore does not claim that access was denied or that no record exists. Health records remain governed by HealthKit; journal notes remain local to the app and are excluded from device backups. Deleting the app removes the local journal.

Appointment notes include only journal entries. A Share or Save action opens the system UI after the user reviews and confirms the text; any exported copy is outside this app's storage controls. HealthKit records are not included.

## Localization

The interface is currently English. Date formatting follows the device locale, including en-US and en-GB. German UI and store copy remain a release gate for native-language and health-language review; pt-BR, Spanish, Japanese, and Korean remain later localization waves as described in the project brief. No translated health wording is claimed as reviewed.

## Local MVP review

The current local MVP includes the journal, editable entries, personal trend counts, reviewed appointment-note export, and optional read-only HealthKit access. It is an offline prototype, not a medical device or a clinically reviewed product. The privacy/data-flow review is in `PRIVACY-DATA-REVIEW.md`. Device authorization UI and data availability still require future runtime review; no phone installation is part of this build task.

## Build on the Mac

```sh
xcodegen generate --spec project.yml --project LifeStageJournal.xcodeproj
xcodebuild -project LifeStageJournal.xcodeproj -scheme LifeStageJournal \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath /tmp/ios-utility-derived-data/LifeStageJournal \
  -jobs 2 CODE_SIGNING_ALLOWED=NO -quiet build
```

The target requires the iOS 27 SDK. A Simulator compilation verifies API availability and source integration only. Health authorization UI, source data, and the actual Health app remain unverified until runtime testing is authorized.
