# Creator Capture

Creator Capture is a local shoot-planning utility. A person creates a project
and brief, adds and reorders shot reminders, then attaches multiple photos and video clips to
each shot. They can take a processed still, capture a camera RAW DNG when the
active camera exposes a supported DNG format, record a clip up to 60 seconds, or
select up to 20 mixed images and videos from Photos in one import. Every item
has an individual preview where available, share action, and confirmed removal
action. Projects can be exported as a metadata-only CSV.

The RAW capture path uses `AVCapturePhotoOutput`, selects a DNG RAW pixel format
reported by the active camera, and requests that format's largest supported
photo dimensions before starting the session. Camera support and maximum
resolution vary by hardware and active camera format.

Photos are resized to at most 3072 pixels on the longest side and stored as
private JPEG copies. Camera RAW captures are retained as DNG originals in
Creator Capture's protected, backup-excluded storage; an optional small JPEG
preview is stored separately. Video clips are kept as private local copies in
their original format. The app stores project metadata in an atomic JSON index
under Application Support. Existing project files that contain the earlier
single `imageFilename` field are migrated when decoded. Creator Capture makes
no network calls and does not write to Photos. Removing an item or project
only removes Creator Capture's private copies.

Each RAW card can share its original DNG through the system share sheet. DNG
Desk declares support for DNG files and imports the user-selected handoff as
its own protected local copy. Creator Capture does not convert the DNG to
JPEG for that handoff. Camera RAW support depends on the active camera's
AVFoundation capabilities; the app reports when DNG capture is unavailable.

The app offers an optional iOS 27 on-device scene-note suggestion for the first
attached image. It requires an available vision-capable Foundation Model and
always remains editable. Sharing a media file opens the system share sheet;
Screenshot Scout can accept shared image and movie files, add them to its own
local library, and run its own local indexing. Each app keeps its own copy and
index. File handoff, camera, Photos picker, and model availability still need
supported-runtime review. The DNG handoff and RAW capture have only been
compiled on Mac; their runtime behavior has not been verified.

The Creator Capture Home Screen widget shows only aggregate project, shot, and
media counts. It shares those integers and a library-availability flag through
an App Group; it never shares project names, briefs, shot titles, or images. If
the App Group data cannot be read, the widget shows a recovery message instead
of presenting zero counts as current. The widget opens the app's shoot list.
Entitlement registration, widget refresh, and deep-link behavior require
supported-runtime validation.

Project metadata and private image, video, and RAW folders use complete file
protection and backup exclusion. The app marks sensitive screens and covers
them while inactive. CSV export shows the fields and the first three ordered
shot records before the user chooses Share or Save. The CSV contains project,
order, title, notes, media count/types, and creation date; it contains no media
files or file paths. Formula-like fields are prefixed before export. Sharing an
individual image, clip, or DNG sends only that selected asset through the
system share UI. `PRIVACY-DATA-REVIEW.md` records the source-level data flow.

Apple references: [AVCapturePhotoOutput](https://developer.apple.com/documentation/avfoundation/avcapturephotooutput), [RAW pixel formats](https://developer.apple.com/documentation/avfoundation/avcapturephotooutput/supportedrawphotopixelformattypes%28for%3A%29), [maximum photo dimensions](https://developer.apple.com/documentation/avfoundation/avcapturephotooutput/maxphotodimensions), [DNG uniform type](https://developer.apple.com/documentation/uniformtypeidentifiers/uttype-swift.struct/dng), [WidgetKit](https://developer.apple.com/documentation/widgetkit).

## Build

From the Software workspace root, generate and build this target with:

```sh
xcodegen generate --spec iOS/Utilities/CreatorCapture/project.yml --project iOS/Utilities/CreatorCapture
xcodebuild -project iOS/Utilities/CreatorCapture/CreatorCapture.xcodeproj -scheme CreatorCapture -destination 'generic/platform=iOS Simulator' -jobs 1 CODE_SIGNING_ALLOWED=NO build
```

Or build the utility portfolio with:

```sh
bash iOS/build-utilities.sh
```

The project, reorderable shot list, multi-media import, previews, local storage,
transfer, CSV file export, and count-only widget target iOS 17. On-device scene
suggestions are gated to iOS 27, are based on the first attached image, can be
cancelled, and are added only after the user's action.
A Mac build confirms compilation only; it does not verify device-specific
camera behavior, DNG availability/maximum dimensions, share-sheet discovery,
import completion, Foundation Models availability/output, App Group entitlement
provisioning, widget refresh, or widget-to-app navigation. The current UI is
English; localized interface and store copy need native-language review.
