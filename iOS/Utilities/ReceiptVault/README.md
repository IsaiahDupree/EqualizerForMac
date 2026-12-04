# Receipt Vault

Receipt Vault keeps receipt details and warranty dates in a local library. The
person selects an image from Photos or takes a receipt photo. Vision reads text
on device; the review form lets the person edit the merchant, purchase date,
total, currency, items, notes, and optional warranty end date before saving.
An optional iOS 27 action asks the available on-device Foundation Model to
suggest fields from the recognized text. Each suggestion remains editable and
is never saved until the person taps Save.

Saved receipt metadata is written to an atomic JSON index in the app's
Application Support directory. A resized JPEG copy is stored in the app's
private Images directory. The app uses no network service and has no cloud
model integration. iOS device-backup behavior follows the person's device
backup settings. A person can explicitly share receipt details or export a CSV
of the saved metadata. Exports omit OCR text and local image paths. Deleting a
receipt requires confirmation and removes only the private Receipt Vault copy.

The library searches merchant, purchase date text, total, currency, item text,
notes, and OCR locally. Warranty dates show an in-app remaining/expired status;
the app does not schedule reminders or verify coverage with a manufacturer.

## Build

From the Software workspace root, run:

    xcodegen generate --spec iOS/Utilities/ReceiptVault/project.yml --project iOS/Utilities/ReceiptVault
    xcodebuild -project iOS/Utilities/ReceiptVault/ReceiptVault.xcodeproj -scheme ReceiptVault -destination 'generic/platform=iOS Simulator' -jobs 1 CODE_SIGNING_ALLOWED=NO build

Or run the complete utility suite with:

    bash iOS/build-utilities.sh

The app targets iOS 17 for image selection, camera capture, local OCR, receipt
editing, warranty tracking, and export. On-device field suggestions require
iOS 27, Xcode 27, and an available system language model. A Mac build verifies
compilation only; camera, picker, OCR accuracy, model availability, and output
quality need runtime review on supported hardware.
