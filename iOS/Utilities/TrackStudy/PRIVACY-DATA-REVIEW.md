# Track Study privacy and data-flow review

**Review type:** Source-level local MVP review  
**Date:** 2026-12-08  
**Scope:** `iOS/Utilities/TrackStudy` app, App Intent, and widget sources. This is not a security certification, platform runtime review, or App Store approval.

## Data inventory

| Data | Source | Use | Storage / sharing |
|---|---|---|---|
| Audio files | User selects files through the system document picker | Local playback and optional Music Understanding analysis | Private Application Support copy until user removes the track or app; no source copy is sent to a service |
| Track title, duration, import date | File name and AVFoundation metadata | Local library and practice screen | `track.json` in private Application Support |
| Markers and A/B loops | User input or the Siri/Shortcuts marker action | Resume practice at saved passages | `track.json`; only the current playhead time is added by the App Intent |
| Music analysis | User-invoked iOS 27 Music Understanding on a selected local file | Display tempo, key, sections, pace, instrument activity, and loudness | Summary is saved to the local track record; no cloud analysis path is present |
| Playback speed | User setting | Configure local AVPlayer playback | `UserDefaults`; no identity or audio content |
| Widget snapshot | Counts and status derived from the selected local track | Small/medium Home Screen widget | Shared App Group stores only has-track, marker count, loop count, analysis presence, and availability; no title or audio |
| Practice-plan text | Local track record | Explicit user-reviewed share or Save to Files | Contains title, duration, import date, marker/loop text, and available tempo/first key/section count; no audio file |

## Controls present in source

- Audio is selected through `fileImporter`; Track Study does not enumerate the user's wider media library or request microphone access.
- Audio copies, the track index, and their directories receive complete file protection and backup-exclusion attributes. Existing records are re-marked at launch and the index is re-marked after atomic writes.
- If the app cannot read the saved library or establish private-storage controls, it keeps existing files, shows an error, and disables library changes.
- Failed imports remove partial copies and restore the prior in-memory library state. Track deletion requires confirmation and removes only Track Study's private copy.
- Music Understanding is optional and is called only after the user asks to analyze an imported local file. The operation can be canceled; stale results are discarded after track selection changes or the view closes.
- Music values are labeled as detected guidance. The interface separates pace from BPM and says exact key/BPM matches are browsing aids rather than harmonic-compatibility predictions.
- The practice-plan review screen shows the exported fields and complete text before the user shares or saves it. The source audio is never attached.
- The widget snapshot is content-minimal. A missing, invalid, or old snapshot is represented as unavailable rather than as a current empty library.
- The app does not include a network client, account system, analytics SDK, automatic publishing, or an automatic export path.
- Private views are marked privacy-sensitive and covered while the scene is inactive.

## Limits and residual risks

- A selected audio file may contain copyrighted or confidential material. The user is responsible for access rights and any copy they share. A share/save destination receives the exported text and controls its later retention.
- iOS backup exclusion is a filesystem hint to the operating system and is not an absolute guarantee. Complete file protection behavior depends on the device state and OS.
- Source review does not verify the document picker, file format support, playback quality, loop timing, background/lock behavior, Siri/Shortcuts invocation, export destinations, or deletion at runtime.
- Music Understanding is an iOS 27 capability with beta documentation. Framework availability, supported assets, model readiness, output accuracy, and cancellation behavior require supported-device review. There is no access to Apple Music or another app's protected streaming audio.
- App Group registration, widget refresh, deep link, and stale timeline behavior need a signed runtime check.
- The current interface is English. VoiceOver and Dynamic Type behavior, localization, and native-language store copy still need review on a device.
- The source review does not constitute independent privacy, security, accessibility, legal, or music-education review.

## Release boundary

This review supports the local offline MVP only. Before release, validate supported audio formats and playback behavior, Music Understanding on iOS 27 hardware, file-protection/backup settings, actual deletion behavior, App Group provisioning/widget refresh/deep links, App Intent invocation, accessibility, localization, and the intended distribution/privacy disclosures. Do not claim access to streaming audio, exact music interpretation, or guaranteed backup behavior.
