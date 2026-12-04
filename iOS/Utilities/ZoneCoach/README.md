# Zone Coach

Zone Coach is a local iOS 27+ utility for reviewing heart-rate and cycling-power zone summaries that completed workouts expose through HealthKit. It also has a manual workout log for sessions whose source does not provide zone data.

## Current workflow

- The user explicitly asks the app to request HealthKit read access for workouts, heart rate, and cycling power. The app does not request permission to write health data.
- The user switches between heart-rate and cycling-power views.
- The app queries up to 100 recent workouts and reads `HKWorkoutZoneGroup` data from the workout, or the first activity with matching zone data when the workout total has no zone group.
- Each workout detail shows the reported zone duration, thresholds, scope, and configuration source. Workouts without zone data are shown as such; the app does not calculate replacement zone values from raw samples.
- The user can record an activity, date, duration, time in one to ten manually selected zones, and a note. Zone values start blank, and the total time assigned to zones cannot exceed workout duration.
- Manual records are saved in an app-local JSON file with file protection. HealthKit results are kept in memory and are not copied into the manual log.

## Build

From the repository's `iOS/` directory, run:

```sh
bash build-utilities.sh
```

The target requires the iOS 27 SDK because it uses the workout-zone APIs introduced in iOS 27. The build script compiles for the generic iOS Simulator target only. It does not launch a simulator, install on a phone, run tests, sign for distribution, or publish the app.

## Privacy and limitations

- HealthKit access is optional. HealthKit intentionally does not tell an app whether the user denied read access, so an empty query result is described as ambiguous rather than proof of denial.
- Zone availability depends on the workout source and its HealthKit data. The app does not promise that every workout includes zones.
- Manual values are user-entered and labeled separately from imported HealthKit workout data.
- HealthKit queries and local manual records are not sent to a server. The app does not provide medical advice or prescribe a training plan.
- Actual authorization prompts, workout-source coverage, and zone data must be reviewed on supported runtime hardware when physical testing is in scope.

## Apple API basis

- iOS 27 HealthKit supports heart-rate and cycling-power workout zones.
- `HKWorkout.zoneGroupsByType` and `HKWorkoutActivity.zoneGroupsByType` provide completed workout zone groups; `HKWorkoutZoneDuration` contains time in each zone.
- `HKHealthStore.preferredWorkoutZoneConfiguration(for:)` provides the preferred zone configuration when available.

References: [iOS 27 release notes](https://developer.apple.com/documentation/ios-ipados-release-notes/ios-ipados-27-release-notes), [Accessing workout zone data](https://developer.apple.com/documentation/healthkit/accessing-workout-zone-data/), and [WWDC26: Deliver workout insights with HealthKit workout zones](https://developer.apple.com/videos/play/wwdc2026/207/).
