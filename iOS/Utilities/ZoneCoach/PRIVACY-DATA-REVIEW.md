# ZoneTrace privacy and data-flow review

Status: source review for the local MVP, 2026-12-08. This is not an App Store privacy label or a runtime security audit.

## Data the app handles

- HealthKit workouts and their reported heart-rate/cycling-power zone groups, read only after the user starts the HealthKit connection flow.
- Preferred heart-rate or cycling-power zone configuration returned by HealthKit.
- Manual workout logs containing an activity name, date, duration, selected metric, optional zone times, and a note.
- A local preference indicating that the HealthKit authorization prompt has previously been requested; it does not indicate that access was granted.

## Where it goes

- HealthKit workouts and zone information are held in memory while the app is open. ZoneTrace does not write them into its manual log or request HealthKit write access.
- Manual entries are stored as JSON under `Application Support/ZoneCoach/manual-sessions.json`.
- The app-managed directory and index request complete file protection and backup exclusion. If the index cannot be decoded, read, or safely protected, it is preserved and manual-log writes are disabled. A failed write attempts to restore the previous index; failure disables later writes and surfaces a recovery message.
- No data is sent to a server. There is no account, network client, analytics, model provider, share/export flow, or background processing.
- Health and manual workout screens request privacy-sensitive treatment and are covered when the app scene is inactive.

## Access and user control

- HealthKit access is requested only after the user taps Connect Apple Health. Requested types are workouts, heart rate, and cycling power; `toShare` is empty.
- HealthKit does not reveal whether read access was denied. Empty results are described as ambiguous: they can mean limited access or no matching workout data.
- If HealthKit is unavailable, the manual log remains usable.
- Manual zone times are entered by the user. Blank fields are stored as unknown values, not zero. Known zone time cannot exceed the total workout duration.
- Manual entries remain separate from HealthKit results and require a separate confirmation to delete.

## Open verification

This review does not verify real-device permission prompts, workout-source zone coverage, multi-activity behavior, file protection while locked, accessibility, localization, or App Store privacy declarations. Manual records are excluded from device backup and may be lost when the app is removed.

## Apple API basis

- [HealthKit updates](https://developer.apple.com/documentation/updates/healthkit)
- [Accessing workout zone data](https://developer.apple.com/documentation/healthkit/accessing-workout-zone-data/)
- [WWDC26: Deliver workout insights with HealthKit workout zones](https://developer.apple.com/videos/play/wwdc2026/207/)
