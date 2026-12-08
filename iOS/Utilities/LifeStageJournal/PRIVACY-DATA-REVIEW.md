# Meno Notes privacy and data-flow review

**Review type:** Source-level local MVP review  
**Date:** 2026-12-08  
**Scope:** `iOS/Utilities/LifeStageJournal` source, project configuration, and stated product workflow. This is not a legal opinion, clinical review, App Store approval, or runtime security certification.

## Data inventory

| Data | Source | Use | Storage / lifetime |
|---|---|---|---|
| Journal entry ID, selected date, topic tags, free-form note | User entry | Display, edit, personal counts, appointment draft | One JSON file in the app's Application Support container until the user deletes entries or removes the app |
| Menopausal-state and bleeding-after-menopause category samples | HealthKit, only after a user taps **Check Health records** and answers Apple's permission prompt | Read-only display in a separate list | Queried from HealthKit; the app does not copy the samples into its journal or export them |
| Appointment-note text | Locally assembled from selected journal entries; user may edit it | Preview and explicit share/save | In view memory until dismissal; a copy leaves the app only when the user selects a system share or Files destination |
| Monthly entry counts and topic counts | Derived in memory from local journal entries | Show user their own recorded notes | Recomputed from the journal; not separately persisted |

## Controls present in source

- Journal JSON is written atomically with complete file protection and excluded from device backups.
- Journal screens are marked privacy-sensitive and show a neutral cover when the app scene becomes inactive, including while a journal form or appointment-note screen is open.
- If the existing journal cannot be read, write actions are disabled; the code does not replace the unreadable file with an empty journal.
- HealthKit permission is requested only from a user-initiated action. The app requests read types only and does not write Health data.
- The app contains no network client, account, analytics, automatic sync, or automatic export.
- The HealthKit empty state explains that Apple does not reveal whether read access was denied; empty results are not represented as proof that no record exists.
- The appointment draft contains only journal notes, remains editable, and requires an explicit review toggle before share/save controls become available. A confirmation appears before rebuilding over edits.
- Entry deletion requires a confirmation dialog.
- The product language and charts state that counts are not clinical interpretation or diagnosis.

## Limits and residual risks

- Journal notes are sensitive free-form text. File protection applies through the operating system; the app has no separate in-app Face ID/passcode gate while the device is unlocked.
- Once the user exports or shares appointment text, recipients and destination apps control their copies. The app cannot revoke them.
- Source review does not verify HealthKit authorization behavior, actual category data availability, app-switcher capture behavior, accessibility, or user understanding at runtime. The inactive-scene privacy cover is a mitigation, not a guarantee against screenshots while the app is active.
- No independent privacy, medical, legal, or accessibility reviewer has approved this MVP.
- German UI/store localization is not present. Do not release health-sensitive translated copy until a qualified native-language reviewer checks it.

## Release boundary

This review supports the local offline MVP scope only. Before a commercial release, review current Apple HealthKit and App Review requirements, privacy disclosures, retention/deletion behavior, the HealthKit permission sheet, translations, accessibility, and the actual build on supported hardware. Do not describe Meno Notes as diagnostic, clinically validated, or capable of recommending treatment.
