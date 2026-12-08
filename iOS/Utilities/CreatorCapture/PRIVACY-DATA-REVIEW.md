# Creator Capture privacy and data-flow review

**Review type:** Source-level local MVP review  
**Date:** 2026-12-08  
**Scope:** `iOS/Utilities/CreatorCapture` source, project configuration, widget bridge, and documented workflows. This is not a security certification, App Store approval, or runtime camera review.

## Data inventory

| Data | Source | Use | Storage / lifetime |
|---|---|---|---|
| Project names and briefs | User entry | Organize shoots and display on device | Local `projects.json` in Application Support until the user deletes the project or removes the app |
| Shot titles and notes | User entry or user-reviewed on-device suggestion | Ordered shot checklist and optional export | Local project index until deletion |
| Captured/imported photos, clips, and DNG files | User-initiated camera capture or Photos/file selection | Attach source media to a shot; local preview; user-selected share/handoff | App-private Images, Videos, and RAW directories until the user removes an asset or project or removes the app |
| Processed photo / DNG preview | User-selected photo or camera DNG | Display a smaller preview | Private JPEG copy in the Images directory |
| Scene-note suggestion | iOS 27 Foundation Models, if available and user-invoked | Draft one editable sentence about visible composition | Temporary view state until the user adds it to notes; no network request; source is the first attached image |
| Widget snapshot | Counts derived from local records | Show aggregate projects/shots/media counts | App Group stores only three integers and a library-availability flag; no names, briefs, notes, images, or paths |
| CSV output | Local project/shot metadata | User-reviewed shot-list export | Created only when the user selects Share or Save; outside app control after handoff |

## Controls present in source

- Application Support and its Images, Videos, and RAW directories are excluded from device backup. Existing media/index files are marked with complete file protection; new media and JSON writes request complete file protection.
- Photos and videos are chosen through PhotosUI. The app does not enumerate the whole library or write to Photos. Camera and microphone descriptions are present for the user-initiated camera flows.
- Processed image copies are resized and re-encoded. DNG camera captures retain the original DNG in the private RAW folder and keep a separate optional JPEG preview. Video copies retain their selected format.
- Foundation Models use an optional on-device path. The prompt is limited to a short visible-scene note, rejects instructions embedded in the image, and disallows identity/sensitive-trait inference. The user can cancel; the suggestion stays editable and is not saved until explicitly applied and the shot is saved.
- Index decode failure disables writes and preserves the original file. Missing media is surfaced in the shot view. Media, shot, and project removal each require explicit confirmation and remove only Creator Capture's copies.
- The shot list supports reordering; CSV includes an order column so exported order is explicit.
- CSV preview lists fields and up to three ordered records. CSV includes project, order, title, notes, media count/types, and creation time; it excludes media contents, file names, and paths. Formula-like text values receive a leading apostrophe.
- The widget App Group snapshot contains aggregate counts and a library-availability flag only. A missing snapshot is shown as unavailable, not as a current zero-count library.
- Sensitive views are marked privacy-sensitive and use a neutral cover when the app scene becomes inactive.
- Sharing an individual media asset is an explicit user action through the system share sheet. No network client, account, analytics, background camera, automatic publishing, or automatic export is present.

## Limits and residual risks

- Project briefs, location context in notes, and photos may contain confidential client material. File protection applies through the operating system; the app has no separate in-app authentication gate while the device is unlocked.
- A user-selected share/save destination receives a copy and controls its later retention. The app cannot revoke a shared copy.
- The RAW capture UI reports unsupported DNG capability, but exact camera selection, DNG dimensions, and supported file formats vary by hardware.
- Source review does not verify camera/microphone authorization, Photos picker delivery, media memory/disk behavior, share-sheet destinations, Foundation Models output/cancellation, App Group provisioning, or widget refresh at runtime.
- App Group provisioning and entitlement availability must be checked in the actual signing profile before distribution.
- No independent privacy, localization, accessibility, or creator-workflow reviewer has approved this MVP.

## Release boundary

This review supports the local offline MVP only. Before a release, validate camera capabilities and permission copy, file handoff into Screenshot Scout and DNG Desk, actual DNG and movie compatibility, App Group signing/refresh/deep links, deletion/backup behavior, accessibility, and localized UI/store copy. Do not claim every iPhone produces RAW DNG, universal share-sheet availability, or automatic publishing.
