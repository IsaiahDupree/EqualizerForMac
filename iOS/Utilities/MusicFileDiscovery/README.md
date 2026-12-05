# Music File Discovery

Music File Discovery is a local catalog for audio files the user chooses. It
uses Apple's iOS 27 Music Understanding framework to index musical descriptors
so a person can search and compare their own files.

## First version

- Import one or more user-selected audio files through the system file picker.
- Keep private copies in the app's Application Support directory and exclude
  the library from device backup.
- Search and sort by title, tempo, key, structure, pace, instrument activity,
  and loudness; filter favorites or analyzed tracks.
- Run cancellable, on-device Music Understanding analysis for rhythm, key,
  structure, pace, instrument activity, and loudness.
- Mark favorites, review a track's descriptor profile, and export visible
  catalog metadata as CSV.
- Invoke the “Search Saved Music” App Shortcut from Siri, Spotlight, or
  Shortcuts, then search titles and locally stored musical descriptors. The
  response includes up to five matching track titles only; it does not return
  audio, file paths, or descriptor details.
- Remove a private copy only after an explicit confirmation. The source file
  selected by the user is left in place.

## Capability boundary

The app analyzes audio supplied through the document picker. It does not read
audio from Spotify, Apple Music, YouTube, or other apps, and it does not claim
Music Understanding can analyze protected streaming catalog items. The app is
an organizer, not a cross-app audio processor or a playback player.

The library, analysis results, and CSV are local. The first version has no
account, telemetry, network calls, cloud model, or automatic file deletion.
The App Shortcut searches the existing local catalog only when a person invokes
it; this action does not index track titles or audio into Spotlight.
Music Understanding is available only when built with an iOS 27 SDK and run on
iOS 27 or later; the file catalog and metadata search are separately usable
without the analyzer.

Apple reference: [App Intents](https://developer.apple.com/documentation/appintents/getting-started-with-the-app-intents-framework).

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
