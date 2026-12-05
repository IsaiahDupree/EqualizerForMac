# Video Study

Video Study is a local video player for lessons, interviews, and other videos
the user has permission to view. It combines the native iOS player with
timestamped personal notes.

## Core workflow

- Choose one video through the Files document picker.
- Keep a private app copy and resume from the last saved playback position.
- Use `AVPlayerViewController` so the system provides playback, subtitle
  selection, and caption-style preview controls.
- Add notes at the current playback time and tap a note to seek back to it.
- Search video titles, source filenames, and note text.
- Open a saved title from Spotlight after explicitly enabling title indexing.
- Resume the latest video or open a selected video with App Shortcuts.
- Share notes as plain text without sharing the video.
- Delete an imported app copy after confirmation; the original file is unchanged.

iOS 27 can provide generated subtitles during supported playback. The system
decides whether generation or translation is available for the device, language,
and media. Video Study does not perform its own transcription and does not
access audio or video from other apps.

## Local data and privacy

The selected video is copied to the app's Application Support directory. The
video copy and JSON library are excluded from backups and use complete file
protection. Notes and resume positions stay in that local library. Spotlight
indexing is off by default; when enabled, only video titles are indexed. Notes,
playback position, and media files are not added to Spotlight. Turning the
setting off removes Video Study entities from its Spotlight index. No account,
network service, analytics, or model API is used. The user chooses every file
and explicitly invokes the system share sheet to export notes.

The app uses generic `AppEntity` and `IndexedEntity` support in the stable
Xcode 27.2 SDK. Apple's dedicated Video App Schema is available in iOS 27.3
beta release notes but is not present in the stable SDK used for this build.

## Build

From the repository root:

```sh
xcodegen generate --spec iOS/Utilities/VideoStudy/project.yml --project iOS/Utilities/VideoStudy
xcodebuild -project iOS/Utilities/VideoStudy/VideoStudy.xcodeproj \
  -scheme VideoStudy -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO build
```

The portfolio build command is `bash iOS/build-utilities.sh`. It compiles for a
generic iOS Simulator destination only; it does not run tests, launch a
simulator, install to a phone, publish, deploy, or start cloud builds. Runtime
subtitle availability, playback, file imports, background behavior, and note
recovery, App Shortcut invocation, and Spotlight indexing remain unverified
until supported-device testing is in scope.

## Apple references

- [Making app entities available in Spotlight](https://developer.apple.com/documentation/appintents/making-app-entities-available-in-spotlight)
- [App schemas](https://developer.apple.com/documentation/appintents/app-schema-domains)
- [iOS 27.3 release notes](https://developer.apple.com/documentation/ios-ipados-release-notes/ios-ipados-27_3-release-notes)
