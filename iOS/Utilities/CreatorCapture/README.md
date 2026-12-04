# Creator Capture

Creator Capture is a local project-and-shot-list utility. A person creates a
shoot project, writes a brief, adds individual shot reminders, then captures a
photo with the system camera or attaches one image selected from Photos. Each
shot has editable notes, a capture status, a private JPEG copy, and an explicit
share action. The shot list can be shared as CSV. An optional iOS 27 action
suggests a short, editable scene note with the available vision-capable
Foundation Model.

Project metadata is stored in an atomic JSON index under Application Support.
Image copies are resized to at most 3072 pixels on the longest side and stored
in the app's private Images directory. The app makes no network calls and does
not write to Photos. Removing a shot or project requires an explicit action
and removes only Creator Capture's private copies; the source Photos item stays
unchanged. Device backup behavior follows the person's iOS backup settings.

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

The core project, shot list, camera/photo import, local storage, and sharing
target iOS 17. On-device image suggestions are gated to iOS 27 and an available
vision-capable system language model. A Mac build confirms compilation only;
camera behavior, Photo picker behavior, device-specific capture quality, model
availability, and suggestion quality still need supported-runtime review.
