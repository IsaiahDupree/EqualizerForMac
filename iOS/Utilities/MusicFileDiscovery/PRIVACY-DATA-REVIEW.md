# TuneIndex — privacy and data-flow review

Reviewed 2026-12-08 from local source. This is a source-level review; it does
not verify device backup behavior, locked-device protection, runtime framework
availability, or App Store privacy declarations.

## Data flow

| Data | Source and processing | Persistence / sharing |
|---|---|---|
| Audio file | A person selects audio through Apple's document picker. The app coordinates a local read and copies in bounded 1 MB chunks, stopping at 500 MB. The batch limit is 20 files. AVFoundation checks that a readable audio track and finite duration exist. | Private file copy under the app's Application Support `MusicFileDiscovery/Audio` directory. The original selection is not edited, renamed, moved, or deleted. |
| Music descriptors | A person starts analysis for imported copies. When compiled with a current SDK and running on iOS 27+, Apple's Music Understanding framework analyzes the local AVAsset on device for rhythm/BPM, key, structure, pace, instrument activity, and loudness. | The result is stored locally with the catalog entry. Analysis can fail or return unavailable fields; the UI does not infer missing values. Pace is distinct from fixed BPM. The app does not infer harmonic compatibility. |
| Catalog index | The app creates UUIDs and saves the selected file name as a display title, import date, duration, favorite state, and optional analysis fields. | Local JSON index in Application Support. An unreadable or newer schema is preserved and blocks mutations. File names are constrained to a single path component and resolved paths must stay inside the app's Audio directory. |
| Search and App Shortcut | Search matches only the in-memory local title and saved descriptor fields. The “Search Saved Music” App Intent runs only after authentication and returns up to five matching titles. | No Spotlight indexing, file paths, audio bytes, or descriptor detail is returned by the intent. The query and search run on device. |
| CSV export | A person reviews a CSV preview generated from tracks currently visible after search, filter, and sort. It contains title, duration, favorite state, BPM, keys, section count, average pace, instruments, integrated loudness, and peak. | Save to Files is user initiated. Audio and source paths are excluded. Formula-like file titles are prefixed before CSV escaping. Large previews are visibly truncated; the saved file still includes all visible rows. |
| Deletion | The person confirms removal from the track menu. | The updated index is saved before TuneIndex deletes its private audio copy. The source selection remains untouched. If cleanup fails, the app reports that the private copy remains. |

## Storage and recovery

The Application Support folder, audio directory, imported copies, and JSON
index request `FileProtectionType.complete` and backup exclusion. These
attributes are reapplied when the catalog opens and after atomic index writes.
If storage preparation, file protection, or backup metadata cannot be
confirmed, the app preserves records, shows a recovery warning, and disables
library mutations. An unreadable or unsupported index is never replaced with
an empty catalog. Backup exclusion is a system hint, and actual behavior while
the device is locked or during backup has not been verified here.

If a failed import cannot remove its partial private copy, TuneIndex preserves
the existing catalog, reports that the unindexed file may remain, and disables
further library changes for the current run.

If an indexed file is missing or resolves outside the app's Audio directory,
the track remains visible and searchable from saved metadata with a recovery
message. The user can remove the stale entry, then select the original file
again. The app-switcher cover obscures catalog content while the scene is not
active.

The app requests no broad media-library, microphone, camera, contacts,
location, HealthKit, account, analytics, or network access. Music files enter
only through a user selection. TuneIndex does not inspect Apple Music,
Spotify, YouTube, another app's audio route, protected streams, or subscription
catalogs.

## Capability and release gates

- Music Understanding is conditional on the current SDK and iOS 27 runtime;
  Apple's [framework documentation](https://developer.apple.com/documentation/musicunderstanding)
  describes the six dimensions, and its
  [`analyze(for:)` reference](https://developer.apple.com/documentation/musicunderstanding/musicunderstandingsession/analyze%28for%3A%29)
  currently marks the method Beta. Compile success does not verify supported
  codecs, analysis readiness, model output, performance, or battery use on a
  device.
- Validate file-provider coordination, oversized/unknown-size files, batch
  cancellation, malformed audio, partial-copy cleanup, and missing-file
  recovery on supported devices.
- Verify file protection while locked, actual backup exclusion, App Intent
  authentication (the search intent requests authentication using Apple's
  [App Intents policy](https://developer.apple.com/documentation/appintents/intentauthenticationpolicy))
  and spoken response behavior, CSV destinations, VoiceOver,
  Dynamic Type layout, and localized search vocabulary at runtime.
- The completed local check is a bounded generic iOS Simulator compile with
  Xcode/iOS Simulator SDK 27.2 on 2026-12-08. No tests were run, no simulator
  was launched, and no iPhone was used.
