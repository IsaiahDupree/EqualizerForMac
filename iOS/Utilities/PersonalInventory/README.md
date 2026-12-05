# Personal Inventory

Personal Inventory keeps a local catalog of equipment, instruments, tools, and
other belongings. A person can enter an item manually or attach multiple
selected or captured photos, including several in one Photos selection. Vision
reads visible label text on device. The editable form supports a name, category,
brand, model, serial number, storage location, and notes. Items can be browsed
by category and location and searched across their fields and recognized text.
An optional iOS 27 action uses a vision-capable on-device Foundation Model to
suggest fields from a selected image and OCR; the user chooses whether to apply
suggestions to empty fields and reviews them before saving.

The "Match a label" workflow lets someone select or capture a label image, read
its text with on-device Vision, edit the OCR, and inspect possible matches
ranked by exact word overlap with saved inventory fields and label text. It
shows which fields matched. The scanned label image is not saved by this flow,
and an overlap is a suggestion for the user to review, not identity proof.

The app stores metadata in an atomic JSON index and resized JPEG copies in its
private Application Support directory. Existing JSON records with one
`imageFilename` remain readable and migrate to the new photo list when saved.
The app makes no network calls and never writes to Photos. A user can share an
individual photo, item details, or a CSV of inventory metadata. CSV export
excludes OCR text and local file paths. Removing a photo or deleting an item
requires an explicit action and removes only Personal Inventory's private copy;
the item's editable recognized-text field remains independent of the source
photo. The app does not estimate value, authenticate collectibles, or assess
condition.

The App Shortcut “Find Saved Inventory Items” searches the local saved fields
when the user invokes it from Siri or Shortcuts. It returns up to five item
names and categories; it does not include serial numbers, locations, notes, or
recognized label text in the response. Inventory records are not automatically
indexed in Spotlight, and the intent does not send a query or record to a
network service.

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

The catalog, multi-photo import, local OCR, category/location browse filters,
label matching, camera capture, and export target iOS 17. Field suggestions
require iOS 27 and an available vision-capable system language model. Mac
compilation confirms source/API compatibility only; camera, picker, OCR
accuracy, share-sheet delivery, model availability, output quality, and the
Siri/Shortcuts system invocation need supported-runtime review.
