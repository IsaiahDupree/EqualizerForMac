# ZoneTrace

ZoneTrace is a local iOS 27+ utility for reviewing heart-rate and cycling-power zone summaries that completed workouts expose through HealthKit. It also has a manual workout log for sessions whose source does not provide zone data.

## Current workflow

- The user explicitly asks the app to request HealthKit read access for workouts, heart rate, and cycling power. The app does not request permission to write health data.
- The user switches between heart-rate and cycling-power views.
- The app queries up to 100 recent workouts and reads `HKWorkoutZoneGroup` data from the workout, or the first activity with matching zone data when the workout total has no zone group.
- Each workout detail shows the reported zone duration, thresholds, activity scope, workout source name, and zone-configuration source. Workouts without zone data are shown as such; the app does not calculate replacement zone values from raw samples.
- The user can record an activity, date, duration, zone count, optional per-zone time, and a note. Blank zone times remain unknown (not zero), and known values cannot exceed workout duration.
- Manual records are saved in an app-local JSON file with complete file protection and backup exclusion. A damaged or unprotectable log is preserved and made read-only. HealthKit results are kept in memory and are not copied into the manual log.
- An inactive-scene cover hides health and manual workout details when the app is backgrounded. There is no export, account, network client, telemetry, HealthKit write access, or model dependency.

## Build

From the repository's `iOS/` directory, run:

```sh
bash build-utilities.sh
```

The target requires the iOS 27 SDK because it uses the workout-zone APIs introduced in iOS 27. The build script compiles for the generic iOS Simulator target only. It does not launch a simulator, install on a phone, run tests, sign for distribution, or publish the app.

Local MVP compilation succeeded with Xcode/iOS Simulator SDK 27.2 on 2026-12-08. No tests or device install were performed.

## Privacy and limitations

- HealthKit access is optional. HealthKit intentionally does not tell an app whether the user denied read access, so an empty query result is described as ambiguous rather than proof of denial.
- Zone availability depends on the workout source and its HealthKit data. The app does not promise that every workout includes zones.
- Manual values are user-entered, unknown values remain distinct, and records are labeled separately from HealthKit workout data.
- The manual log stays on this device and is excluded from device backups; reinstalling or removing the app can remove it.
- HealthKit queries and local manual records are not sent to a server. The app does not provide medical advice or prescribe a training plan.
- Actual authorization prompts, workout-source coverage, and zone data must be reviewed on supported runtime hardware when physical testing is in scope.

## Apple API basis

- iOS 27 HealthKit supports heart-rate and cycling-power workout zones and preferred zone configurations.
- `HKWorkout.zoneGroupsByType` and `HKWorkoutActivity.zoneGroupsByType` provide completed workout zone groups; `HKWorkoutZoneDuration` contains time in each zone.
- `HKHealthStore.preferredWorkoutZoneConfiguration(for:)` provides the preferred zone configuration when available.

References: [HealthKit updates](https://developer.apple.com/documentation/updates/healthkit), [Accessing workout zone data](https://developer.apple.com/documentation/healthkit/accessing-workout-zone-data/), and [WWDC26: Deliver workout insights with HealthKit workout zones](https://developer.apple.com/videos/play/wwdc2026/207/).
