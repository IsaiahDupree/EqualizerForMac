# Screenshot Scout — privacy and data-flow review

Reviewed 2026-12-08 from local source. This is a source-level implementation
review, not a device privacy-manifest or App Store review.

## Data flow

| Data | Source and processing | Persistence / sharing |
|---|---|---|
| Still image | User-selected PhotosPicker item, shared image URL, or file-open action. The app rejects transferred images over 100 MB, hashes the selected bytes, downsizes to a 2,200-pixel maximum dimension, and uses Vision OCR/classification on device. | A JPEG copy, SHA-256 digest, recognized text, and labels are stored in the app's `Documents/ScreenshotScout` subfolder. The original Photos/File item is not edited or deleted. |
| Video | User-selected PhotosPicker item or shared movie URL. The app rejects videos over 2 GB, copies the selected original to its private Videos folder, and samples five frames at approximately 8%, 25%, 50%, 75%, and 92% of duration. Vision runs on those frames only. | Full selected video copy, five or fewer sampled frame images, digest, text, labels, duration, and size are stored in the app's private library. The original is untouched. No continuous video scan or automatic transcription is implemented. |
| Scene description | Optional Foundation Models prompt for one local still image or one sampled frame at a time, only when iOS 27 reports the on-device model and image capability available. Prompt instructions restrict output to visible details and prohibit identity/sensitive-trait inference. | Suggestion remains editable and is saved to the index only after explicit Save. The app does not send the source video to the model. A saved description is a search aid, not verified metadata. |
| Review queue and indexes | App-generated JSON records for image/video entries and user-added review-queue items. Index data includes UUIDs, dates, SHA-256 digests, recognized text, Vision labels, optional descriptions, frame times, and queue status. | Separate JSON files inside the app library. They are atomically written and request complete file protection and backup exclusion. Unreadable indexes are preserved and put the library in read-only mode. |
| Search and similarity | Search checks the local OCR text, Vision labels, and saved descriptions. Optional nearest-image ranking uses Vision feature prints on current private image copies. | Search is local. Similarity is displayed only as a review hint; it does not claim proof of duplication or trigger deletion. |
| Inventory export | User selects metadata-only or recognized-detail JSON. | Before Save to Files, the app shows the chosen fields and up to the first 8,000 JSON characters. Metadata includes IDs, dates, sizes, hashes, duration/frame counts, and queue entries. The detail option adds OCR, labels, descriptions, and sampled-frame data. No image/video/frame binaries are included. |
| Share actions | User invokes system Share for recognized text, a sampled frame, timestamped sampled notes, or the private video copy. | Content leaves the app only through the user's selected system share destination. Screenshot Scout has no app network client or upload endpoint. |

## Storage and recovery

The app creates private image, video, sampled-frame, and JSON index files under
its own Documents subfolder. It requests `FileProtectionType.complete` for
managed directories/files and marks them excluded from device backups. Backup
exclusion is guidance and file-protection behavior has not been verified while
the device is locked. If storage protection cannot be confirmed, a JSON index
cannot be decoded, or an index rollback fails, the app preserves existing files
and disables library changes instead of replacing an unreadable index with an
empty one. Index filenames are validated and checked for path/symlink escape
before file operations.

If a media file is missing, its index record and searchable text remain
visible. The user can remove that stale library entry after confirmation and
select the original from Photos again. Removal writes the updated indexes
before deleting only the app's private copy and sampled frames; failed cleanup
is reported. The app-switcher cover obscures library content when the app is
inactive, and sensitive views are marked privacy-sensitive.

The app uses PhotosPicker selection instead of requesting broad Photos-library
access. It requests no camera, microphone, contacts, location, HealthKit,
account, analytics, or general network permissions. It does not scan every
Photos item, upload media, remove original Photos assets, or claim that sampled
frames represent the complete video.

## Verification still needed

- PhotosPicker and shared-file providers, including cancellation while copying,
  reject oversized media cleanly and keep partial files out of the index.
- Vision OCR/classification quality, similarity ranking usefulness, and
  Foundation Models availability/output vary by image and device and need
  representative runtime review.
- Complete file protection and backup exclusion are requested in source;
  locked-device behavior and actual backup treatment are not verified here.
- Exporter and Share destinations, missing-file recovery, storage cleanup,
  privacy cover timing, VoiceOver, Dynamic Type layout, search localization,
  and App Store privacy declarations need runtime/release review.
- The completed local check is a bounded generic iOS Simulator compile with
  Xcode/iOS Simulator SDK 27.2. No tests were run, and no simulator was
  launched or iPhone used.
