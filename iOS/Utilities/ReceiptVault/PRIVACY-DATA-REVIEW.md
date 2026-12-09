# Gear Archive privacy and data-flow review

**Review type:** source review for the local MVP. Runtime behavior has not been
tested on an iPhone.

## Collection and processing

| Input | Entry point | Processing and storage |
|---|---|---|
| Receipt image | Photos picker or in-app camera | Normalized to a resized JPEG; Vision text recognition runs locally. The person reviews fields before save. |
| Receipt/manual PDF | User-started system document picker | Security-scoped access is held only while reading. Files above 40 MB or 50 pages are rejected. Vision renders and recognizes each page locally; the first page is stored as a preview and the original PDF is retained separately. |
| User-entered details | Gear Archive editor | Merchant, gear name, serial, purchase details, notes, and selected warranty date are stored in the local JSON index. |
| Optional field suggestions | Explicit button in the editor | Foundation Models receives only the locally recognized text. Suggestions remain editable and are not written until Save. OCR is treated as untrusted content in the model instructions. |
| Siri/App Intent search | User invokes Find Gear Receipts | The query searches local record fields and OCR. The intent opens the app with the query and does not speak or display receipt details through Siri. Siri/App Intents receive the user's query through Apple's system flow; users' Apple settings govern that interaction. |

No code in this app adds analytics, account sync, cloud storage, URLSession
requests, or background scanning of email, messages, or the Photos library.

## Local files

- `Application Support/ReceiptVault/receipts.json`: record metadata and OCR.
- `Application Support/ReceiptVault/Images/`: resized JPEGs and first-page PDF previews.
- `Application Support/ReceiptVault/Documents/`: original selected PDFs.
- Index, directories, and attachments request complete file protection and backup exclusion.
- Filename validation confines attachments to the app-managed image/document directories.
- If protection cannot be set, writes stop. An unreadable index is preserved rather than replaced with an empty one. Missing attachment files are surfaced without dropping record metadata.

Because backup is excluded, reinstall/device restore does not recover this
library. This behavior is disclosed in the README and should remain visible in
future onboarding/privacy copy.

## Export and deletion

- CSV preview displays the exact export before Share or Save. It contains selected metadata, applies CSV quoting, and prefixes values that could be interpreted as spreadsheet formulas.
- Per-record text preview displays the exact metadata before Share or Save. It omits OCR source text, image previews, original PDFs, and local paths.
- Original PDF export is a separate user action and includes the whole original document. Gear Archive does not attach it automatically to the metadata export.
- Deletion requires confirmation, writes the updated index first, then removes the app's image/PDF copies. A failed index update preserves the record.
- Exports leave the protected app container and are governed by the receiving destination; Gear Archive does not control their later storage or encryption.

## Runtime and release gates

The generic iOS Simulator build establishes compilation only. Confirm file
protection on a locked device, file-provider security-scoped reads, Photo and
camera permissions, Vision output and PDF memory/latency, system export
destinations, Siri search handoff, Foundation Models availability and quality,
VoiceOver/Dynamic Type, translations, and store privacy disclosures before any
release. No tests, simulator launch, iPhone install, publication, or deployment
were performed for this review.
