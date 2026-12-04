# Personal Inventory

Personal Inventory keeps a local catalog of equipment, instruments, tools, and
other belongings. A person can enter an item manually or attach a selected or
captured photo. Vision reads visible label text on device. The editable form
supports a name, category, brand, model, serial number, storage location, and
notes. An optional iOS 27 action uses a vision-capable on-device Foundation
Model to suggest fields from the image and OCR; the user chooses whether to
apply suggestions to empty fields and reviews them before saving.

The app stores metadata in an atomic JSON index and resized JPEG copies in its
private Application Support directory. It makes no network calls and never
writes to Photos. Search runs locally across item details and recognized label
text. A user can explicitly share one item, its photo, or a CSV of inventory
metadata. CSV export excludes OCR text and local file paths. Deleting an item
requires confirmation and removes only the app's private image copy. The app
does not estimate value, authenticate collectibles, or assess condition.

## Build

From the Software workspace root:

```sh
xcodegen generate --spec iOS/Utilities/PersonalInventory/project.yml --project iOS/Utilities/PersonalInventory
xcodebuild -project iOS/Utilities/PersonalInventory/PersonalInventory.xcodeproj -scheme PersonalInventory -destination 'generic/platform=iOS Simulator' -jobs 1 CODE_SIGNING_ALLOWED=NO build
```

Or build all local utility targets with:

```sh
bash iOS/build-utilities.sh
```

The catalog, local OCR, photo selection, camera capture, and export target iOS
17. Field suggestions require iOS 27 and an available vision-capable system
language model. Mac compilation confirms source/API compatibility only;
camera, picker, OCR accuracy, model availability, and output quality need
supported-runtime review.
