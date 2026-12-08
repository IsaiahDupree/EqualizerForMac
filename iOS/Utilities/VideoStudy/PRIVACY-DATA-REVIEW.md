# Video Study privacy and data-flow review

**Review type:** Source-level local MVP review  
**Date:** 2026-12-08  
**Scope:** `iOS/Utilities/VideoStudy` app, Spotlight entities/App Intents, and local storage. This is not a security certification, device runtime review, or App Store approval.

## Data inventory

| Data | Source | Use | Storage / sharing |
|---|---|---|---|
| Video file | User selects one file through the system document picker | Native AVKit playback | Private Application Support copy until the user deletes it or removes the app; original is unchanged |
| Title, source filename, import date, duration | File name and AVFoundation metadata | Local library, search, and player | `library.json` in app-private Application Support |
| Timestamped note text | User input | Search, notes list, timestamp seeking, user-requested export | `library.json` on device until deleted |
| Resume position | AVPlayer playback position | Reopen at the latest saved location | `library.json`, written periodically and when the app becomes inactive |
| Spotlight title | Local video title, only after the user opts in | Find and open saved videos through Spotlight | Core Spotlight app entity containing only the video ID and title; turning the setting off deletes Video Study's indexed entities |
| Export text | Local title, source filename, and timestamped notes | User-reviewed share/save | Plain-text Markdown; video file, resume position, and subtitle transcript are excluded |

## Controls present in source

- The user selects a file through `fileImporter`; Video Study does not browse the Photos library, read other apps' media, or request microphone access.
- The private video directory and library index use complete file protection and backup-exclusion attributes. Existing app-managed files are marked again at launch. An attribute failure places the library in read-only mode and shows a persistent warning.
- Import can be canceled after the current file or AVFoundation check completes. Failed/canceled imports remove the partial private copy and do not add a library record.
- The video player's playback, subtitle choice, and caption-style preview are provided by `AVPlayerViewController`. Video Study does not extract or save the system-generated subtitle transcript.
- Search is local. Spotlight indexing is off unless the user opts in and contains only the title and stable item ID, never notes, playback time, or media.
- The export review screen shows the exact text and fields before Share or Save to Files. The user chooses each destination; the video is never attached.
- Note deletion and private video-copy deletion are explicit. Delete confirmation states that the original file remains unchanged.
- Sensitive screens are marked privacy-sensitive and covered while the app scene is inactive.
- No account, network client, analytics SDK, cloud model call, automatic transcript, or automatic publishing path is present.

## Limits and residual risks

- A selected video may contain copyrighted or confidential material. The user is responsible for rights to access and any copies they export. Once shared or saved outside the app, the destination controls later retention.
- File protection and backup exclusion are operating-system controls. Backup exclusion is a hint and not an absolute guarantee; complete file protection depends on device state.
- iOS 27 generated subtitles are system-managed and depend on supported playback paths, devices, languages, and media. Video Study does not claim access to transcripts or video from YouTube or other apps.
- Source review does not verify file picker compatibility, codec playback, resume timing, app interruptions/background behavior, generated subtitle availability, Spotlight ranking/invocation, App Intent navigation, export destinations, or deletion at runtime.
- A failed library decode or unsupported schema disables changes to preserve the saved file. Recovery may require a compatible app version; there is no in-app repair or library export from an unreadable index.
- Accessibility, Dynamic Type, localization, and native store copy need supported-device and native-speaker review.
- Source review is not independent privacy, legal, accessibility, or security approval.

## Release boundary

This review supports the local offline MVP only. Before release, validate imported codecs and file sizes, generated subtitles and caption controls on supported iOS 27 devices/languages, Spotlight opt-in/opt-out and entity opening, App Shortcut invocation, progress writes, backup/protection behavior, failed-deletion recovery, export destinations, accessibility, localization, and App Store privacy disclosures.
