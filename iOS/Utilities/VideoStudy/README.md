# Video Study

Video Study is a local video player for lessons, interviews, and other videos
the user has permission to view. It combines the native iOS player with
timestamped personal notes.

## Core workflow

- Choose one video through the Files document picker. Import shows progress,
  can be canceled after its current copy/validation step, and removes a partial
  copy when canceled or invalid.
- Keep a private app copy and resume from the last saved playback position.
- Use `AVPlayerViewController` so the system provides playback, subtitle
  selection, and caption-style preview controls.
- Add notes at the current playback time and tap a note to seek back to it.
- Search video titles, source filenames, and note text.
- Open a saved title from Spotlight after explicitly enabling title indexing.
- Resume the latest video or open a selected video with App Shortcuts.
- Review the exact timestamped note text, then share it or save it to Files
  without sharing the video.
- Delete an imported app copy after confirmation; the original file is unchanged.

iOS 27 can provide generated subtitles during supported playback. The system
decides whether generation or translation is available for the device, language,
and media. Video Study does not perform its own transcription and does not
access audio or video from other apps.

## Local data and privacy

The selected video is copied to the app's Application Support directory. The
app requests backup exclusion and complete file protection for its private
video copy, local library, and storage directory. Existing files are marked
again at launch. If the library cannot be read or private-storage controls
cannot be confirmed, Video Study preserves existing files and disables
changes. Notes and resume positions stay in that local library. Spotlight
indexing is off by default; when enabled, only video titles and item IDs are
indexed. Notes, playback position, and media files are not added to Spotlight.
Turning the setting off removes Video Study entities from its Spotlight index.
Before export, a review screen shows the exact title, source filename, and note
text; it excludes the video, resume position, and subtitle transcript. No
account, network service, analytics, or model API is used. The user chooses
every file and share/save destination.

The app uses generic `AppEntity` and `IndexedEntity` support in the stable
Xcode 27.2 SDK. Apple's dedicated Video App Schema is available in iOS 27.3
beta release notes but is not present in the stable SDK used for this build.

Generated subtitles are provided by iOS during supported playback; the
AVPlayerViewController subtitle menu exposes system subtitle selection and
style controls. The app does not receive or save a generated transcript.
Availability varies by device, language, playback path, and media.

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

The local Video Study MVP compiled successfully for the generic iOS Simulator
with the installed iOS 27.2 SDK on 2026-12-08. This verifies compilation only;
no tests or simulator/device launch were performed.

## Apple references

- [Making app entities available in Spotlight](https://developer.apple.com/documentation/appintents/making-app-entities-available-in-spotlight)
- [App schemas](https://developer.apple.com/documentation/appintents/app-schema-domains)
- [Discover generated subtitles and subtitle styles — WWDC26](https://developer.apple.com/videos/play/wwdc2026/256/)
- [iOS 27.3 release notes](https://developer.apple.com/documentation/ios-ipados-release-notes/ios-ipados-27_3-release-notes)
