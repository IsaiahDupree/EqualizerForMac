# Spoken Study

Spoken Study is a local listening and study utility for audio files the user
chooses. It is for lectures, interviews, podcasts, and audiobooks that the user
owns or has permission to use.

## Current workflow

- Import one or more audio files through the system document picker.
- Keep a private app copy and resume from the last saved position.
- Play at 0.75×–2× speed, seek, and skip by 15 or 30 seconds.
- Import WebVTT/SRT transcripts or paste plain text; search cue text and jump
  to timed passages.
- Save searchable listening notes, favorites, and timestamped bookmarks.
- Share notes and transcript text without including the audio file.
- Publish the app's own playback session to iOS 27 NowPlaying system controls.

The app does not read or modify audio from other apps, protected streaming
catalogs, calls, or system audio. Users select the files and transcripts. Local
copies, transcript text, notes, and the library index remain in the app's
Application Support directory; they are marked to be excluded from device
backups. Exported text leaves the app only when the user invokes the system
share sheet.

## Build

From the repository root:

```sh
xcodegen generate --spec iOS/Utilities/SpokenStudy/project.yml --project iOS/Utilities/SpokenStudy
xcodebuild -project iOS/Utilities/SpokenStudy/SpokenStudy.xcodeproj \
  -scheme SpokenStudy -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO build
```

The full local portfolio command is `bash iOS/build-utilities.sh`. It builds
for a generic iOS Simulator destination and does not launch a simulator or
install to a phone. Runtime audio behavior, interruptions, background playback,
transcript parsing, and Lock Screen/Control Center controls still need review on
a supported iOS 27 device when device testing is in scope.
