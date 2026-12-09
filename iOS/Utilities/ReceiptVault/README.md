# Gear Archive

Gear Archive is a local receipt and gear-record library. Add a gear item with
its merchant, purchase details, serial number, notes, and an optional warranty
end date. The end date is a user-entered record; Gear Archive does not infer a
term, determine coverage, or schedule a reminder.

## Local MVP workflow

1. Select a receipt or manual image in Photos, take a photo, or select a PDF
   through the Files document picker.
2. Read printed text with Vision on this device. A PDF may contain up to 50
   pages and 40 MB; OCR runs across the pages and the first page is shown in
   the record. The original PDF is retained as a separate private attachment.
3. Review and edit the gear item, serial number, merchant, purchase date,
   amount, currency, other purchased items, notes, and optional warranty date.
4. Search those fields and OCR text locally. An optional iOS 27 Foundation
   Models action suggests merchant, item, serial, date, amount, currency, and
   line items from OCR. Suggestions are editable, can be canceled, and save
   only when the person chooses Save.
5. Preview the exact receipt text or CSV before Share or Save to Files. Export
   the original PDF as a separate explicit action.

The on-device model can be unavailable by device, language, or system state.
Manual entry remains available. OCR and model suggestions may be wrong; the
person reviews all saved details. Camera access is requested only when the
camera action is chosen. Photos are selected through the system picker rather
than granting the app broad library access.

## Storage and privacy

The app keeps a JSON index, resized image previews, original PDFs, and OCR text
inside its Application Support container. Files request complete file
protection and exclusion from device backup. If Gear Archive cannot confirm
those protections, it disables changes and preserves the existing library. A
damaged index is not overwritten. Missing image/PDF files are reported while
the saved metadata remains readable where possible.

Gear Archive has no network service, analytics, cloud model provider, account,
or automatic email/message scanning. Selected document access ends after the
app reads the file. The Find Gear Receipts App Intent searches the local index
and opens the in-app results without speaking or displaying receipt details
through Siri. When invoked through Siri, the query is still provided through
Apple's system App Intents/Siri flow and follows the user's Apple privacy
settings.

CSV contains merchant, gear item, serial number, purchase date, amount,
currency, purchased items, warranty date, and notes. It excludes OCR text,
images, PDFs, and private file paths; formula-like values receive a safety
prefix for spreadsheet opening. Per-record text exports exclude OCR text and
attachments. The original PDF has its own Save to Files action. Delete requires
confirmation and removes only Gear Archive's copies after the index update.

Backup exclusion means records will not be restored from a device backup.
Users should export copies they need elsewhere; exports are not encrypted by
Gear Archive after they leave its container.

## Build

From the Software workspace root:

    bash iOS/MarketMap/build-portfolio-apps.sh --project ReceiptVault

The command generates the Xcode project and compiles for the generic iOS
Simulator destination with one build job and code signing disabled. It does
not run tests, launch a simulator, install on an iPhone, sign for distribution,
publish, deploy, or start a cloud build.

The baseline app target is iOS 17. Optional Foundation Models suggestions
require the iOS 27 SDK/runtime and an available system model. The current local
build compiled with the iOS 27.2 Simulator SDK. Device-only review remains for
camera and Photos picker flows, Vision accuracy, multi-page PDF import/export,
file protection while locked, Siri/App Shortcut navigation, Foundation Models
availability/output, VoiceOver, localization, and App Store privacy/review.
The UI is English-only; en-US/en-GB and de-DE remain the first localization
wave from the research brief.
