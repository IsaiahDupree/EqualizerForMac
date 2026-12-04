# Creator Capture

Creator Capture is a local shoot-planning utility. A person creates a project
and brief, adds shot reminders, then attaches multiple photos and video clips to
each shot. They can take a still, record a clip up to 60 seconds, or select up
to 20 mixed images and videos from Photos in one import. Every item has an
individual preview, share action, and confirmed removal action. Projects can
be exported as a metadata-only CSV.

Photos are resized to at most 3072 pixels on the longest side and stored as
private JPEG copies. Video clips are kept as private local copies in their
original format. The app stores project metadata in an atomic JSON index under
Application Support. Existing project files that contain the earlier single
`imageFilename` field are migrated when decoded. Creator Capture makes no
network calls and does not write to Photos. Removing an item or project only
removes Creator Capture's private copies.

The app offers an optional iOS 27 on-device scene-note suggestion for the first
attached image. It requires an available vision-capable Foundation Model and
always remains editable. Sharing a media file opens the system share sheet;
Screenshot Scout can accept shared image and movie files, add them to its own
local library, and run its own local indexing. Each app keeps its own copy and
index. File handoff, camera, Photos picker, and model availability still need
supported-runtime review.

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

The project, shot list, multi-media import, previews, local storage, transfer,
and CSV export target iOS 17. On-device scene suggestions are gated to iOS 27.
A Mac build confirms compilation only; it does not verify device-specific
camera behavior, share-sheet discovery, import completion, Foundation Models
availability, or suggestion quality.
