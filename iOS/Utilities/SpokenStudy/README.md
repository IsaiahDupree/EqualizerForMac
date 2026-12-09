# Spoken Study

Spoken Study is an offline-first listening and study utility for audio files
and transcripts the user selects. It is intended for lectures, interviews,
podcasts, and audiobooks the user owns or has permission to use.

## User workflow

1. Import audio using the system file picker. Spoken Study makes a private copy
   (up to 1 GB per file) and checks that it contains a playable audio track.
2. Listen, seek, skip, change speed from 0.75× to 2×, and resume at the saved
   position. Background playback is enabled for the app's own audio session.
3. Import a WebVTT, SRT, or UTF-8 text transcript (up to 10 MB and 500,000
   characters), or paste/edit one. Search transcript cues and jump to a timed
   passage when timestamps were supplied.
4. Save notes, favorites, and timestamped bookmarks. An optional study guide
   uses Apple's on-device Foundation Models on supported iOS 27 devices. Review
   and edit the draft before explicitly saving it.
5. Use the “Resume Latest Spoken Study Audio” App Shortcut to resume the most
   recently imported item. The system Now Playing session exposes controls for
   Spoken Study's own playback.
6. Review the text contents before sharing or saving them. Export includes the
   selected track's notes, transcript, saved study guide, and bookmarks; audio
   is never included in a text export.

Audio and transcript import are user initiated through the document picker.
Source files remain where the user selected them; the app's copy, index,
transcript, notes, and saved study guide live in the app's Application Support
directory, request complete file protection, and request exclusion from device
backups. The app contains no analytics, login, cloud model, or network client.
If private-storage controls fail or the index cannot be decoded, the existing
library is preserved and editing is disabled.

Spoken Study does not access or modify audio from other apps, protected music
or video streams, calls, or system output. It does not automatically
transcribe audio. Foundation Models receives only the selected transcript text
and remains unavailable with a clear message if the system model is not ready;
generation is cancellable, limited to 50,000 characters per request, and never
saved without review. Now Playing shows the selected title, source, duration,
elapsed playback time, and controls to the operating system. It does not show
transcripts, bookmarks, or notes.

## Local build

From the repository root:

```sh
bash iOS/MarketMap/build-portfolio-apps.sh --project SpokenStudy
```

This generates the Xcode project and compiles for a generic iOS Simulator
destination with bounded concurrency and code signing disabled. It does not
run tests, launch a simulator, install on a phone, sign for distribution,
publish, deploy, or start a cloud build.

See [PRIVACY-DATA-REVIEW.md](PRIVACY-DATA-REVIEW.md) for data flow and runtime
gates.
