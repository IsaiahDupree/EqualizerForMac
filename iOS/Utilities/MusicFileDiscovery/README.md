# TuneIndex

TuneIndex is a local catalog for audio files a person chooses. It uses Apple's
iOS 27 Music Understanding framework to analyze selected audio on device, then
searches the saved key, BPM, structure, pace, instrument activity, and
loudness descriptors. The framework reports pace separately from BPM and does
not identify compatible keys or recommend a mix.

## First version

- Import up to 20 user-selected audio files per batch through the system file
  picker. Files larger than 500 MB are rejected during a bounded coordinated
  copy.
- Keep private copies in the app's Application Support directory. Audio and
  index writes request complete file protection and backup exclusion; those
  settings are reapplied when opening the library and after index updates.
- Search and sort by title, tempo, key, structure, pace, instrument activity,
  and loudness; filter favorites or analyzed tracks.
- Run cancellable, on-device Music Understanding analysis for rhythm, key,
  structure, pace, instrument activity, and loudness.
- Mark favorites, review a track's descriptor profile, and export visible
  catalog metadata as CSV.
- Invoke the “Search Saved Music” App Shortcut from Siri, Spotlight, or
  Shortcuts, then search titles and locally stored musical descriptors. The
  intent requires device authentication and returns up to five matching track
  titles only; it does not return audio, file paths, or descriptor details.
- Review the CSV fields and a preview of the visible rows before using the
  system Save to Files flow. Spreadsheet-formula-like titles are escaped.
- Remove a private copy only after an explicit confirmation. The source file
  selected by the user is left in place.

## Capability boundary

The app analyzes audio supplied through the document picker. It does not read
audio from Spotify, Apple Music, YouTube, or other apps, and it does not claim
Music Understanding can analyze protected streaming catalog items. The app is
an organizer, not a cross-app audio processor or a playback player.

The library, analysis results, and CSV are local. The first version has no
account, telemetry, network calls, cloud model, or playback engine. Failed
imports clean up their incomplete private copy when possible; cataloged tracks
are deleted only after explicit confirmation. The App Shortcut searches the
existing local catalog only when a person invokes it; it does not index track
titles or audio into Spotlight.
Files, analysis, search, favorites, and export can work on the app's minimum
supported OS. Music Understanding analysis is compiled only with a current
SDK and runs only on iOS 27 or later. Apple's `analyze(for:)` documentation
currently labels the API Beta, so analysis availability, output, performance,
and final release behavior remain device/runtime gates.

Apple reference: [App Intents](https://developer.apple.com/documentation/appintents/getting-started-with-the-app-intents-framework).
Apple references: [Music Understanding](https://developer.apple.com/documentation/musicunderstanding), its [Beta analyze(for:) API](https://developer.apple.com/documentation/musicunderstanding/musicunderstandingsession/analyze%28for%3A%29), Apple's [WWDC26 introduction](https://developer.apple.com/videos/play/wwdc2026/253/) describing on-device/offline analysis, and [App Intent authentication policy](https://developer.apple.com/documentation/appintents/intentauthenticationpolicy).

## Build on the Mac

From the `iOS/` directory in this repository:

```sh
xcodegen generate --spec Utilities/MusicFileDiscovery/project.yml --project Utilities/MusicFileDiscovery
xcodebuild -project Utilities/MusicFileDiscovery/MusicFileDiscovery.xcodeproj \
  -scheme MusicFileDiscovery \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath "${TMPDIR:-/tmp}/ios-utility-derived-data/MusicFileDiscovery" \
  -jobs 2 CODE_SIGNING_ALLOWED=NO build
```

The project is included in `bash build-utilities.sh`. A generic simulator build
confirms compilation only; it does not validate analysis behavior, audio-file
compatibility, model availability, signing, or device performance. No iPhone
installation is part of this project scope.

The project includes a source-level data flow and recovery review in
[`PRIVACY-DATA-REVIEW.md`](PRIVACY-DATA-REVIEW.md). Localization and Store
metadata still need native-language review before any release.
