# Item Cabinet

Item Cabinet keeps a local catalog of equipment, instruments, tools, and
other belongings. A person can enter an item manually or attach multiple
selected or captured photos, including several in one Photos selection. Vision
reads visible label text and supported barcode payloads on device. The editable form supports a name, category,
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
private Application Support directory. It applies complete file protection and
excludes its private data directory from device backups. Existing JSON records
with one `imageFilename` remain readable and migrate to the new photo list when
saved. The app makes no network calls and never writes to Photos. A user can
share an individual photo or item details. CSV export first shows the included
fields and a preview of the first three records; the user can then share a CSV
file or save it to Files. CSV includes name, category, brand, model, serial
number, location, notes, and date added. It excludes photos, OCR text, and local
file paths, and prefixes formula-like text for safer spreadsheet opening.
Removing a saved photo or deleting an item requires explicit confirmation and
removes only Item Cabinet's private copy; the item's editable recognized-text
field remains independent of the source photo. The app does not estimate value,
authenticate collectibles, or assess condition.

The App Shortcut “Find Saved Inventory Items” searches the local saved fields
when the user invokes it from Siri or Shortcuts. It returns up to five item
names and categories; it does not include serial numbers, locations, notes, or
recognized label text in the response. Inventory records are not automatically
indexed in Spotlight, and the intent does not send a query or record to a
network service. Inventory views are marked privacy-sensitive and show a
neutral cover when the app scene becomes inactive.

## Localization

The current app UI is English; date values follow the device locale, and search
and label matching ignore case and diacritic differences. Store copy and the
mapped first-wave languages still need native-language review before release.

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

The catalog, multi-photo import, local OCR/barcode reading, category/location
browse filters, label matching, camera capture, and CSV export target iOS 17.
Field suggestions require iOS 27 and an available vision-capable system
language model. Mac compilation confirms source/API compatibility only; camera,
picker, OCR/barcode accuracy, share/save delivery, model availability, output
quality, and Siri/Shortcuts invocation need supported-runtime review.
Localization and human store-listing review remain release gates.
