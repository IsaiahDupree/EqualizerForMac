# BriefStack privacy and data-flow review

Status: source review for the local MVP, 2026-12-08. This is not an App Store privacy label or a runtime security audit.

## Data the app handles

- Source documents the user explicitly selects in the system Files picker: PDF, TXT, or Markdown.
- The app's own imported copy, extracted text, title/source filename, import date, page count, character count, and the brief the user explicitly saves.
- Temporary in-memory draft text produced by the on-device Foundation Models framework or edited by the user.

## Where it goes

- Imported copies: `Application Support/PocketBrief/Sources/`.
- Extracted text: `Application Support/PocketBrief/ExtractedText/`.
- Library index and saved briefs: `Application Support/PocketBrief/library.json`.
- These app-managed paths request complete file protection and backup exclusion. If required storage controls fail, or the index is unreadable/unsupported, the app preserves the index and disables writes rather than replacing it with an empty library.
- When enabled by the user, Spotlight receives document IDs and titles only. Disabling title indexing deletes BriefStack's indexed entities. Spotlight state is local system search data and its runtime removal behavior still needs device verification.
- The optional widget receives only two booleans in the configured App Group: whether any document exists and whether the latest document has a saved brief. It does not receive titles, source text, or brief content.
- The Foundation Models framework processes the selected extracted text on device. BriefStack has no cloud model fallback, account, analytics, or app network client.
- Export actions pass only the current brief text to the system share sheet or Save to Files, after the user sees a preview. The source file and other records are not included.

## Access and user control

- The app has no background file crawling, Photos permission, camera capture, microphone, contacts, or location access.
- File selection begins with a user action. Access is coordinated with the document provider and the app copies the selected source into its own container.
- Generated output remains a draft until the user taps Save. Sharing/saving an export is a separate user action. Deletion requires confirmation and removes only BriefStack's copy after the index update.
- The app reports missing copied source/extracted-text files and keeps their library records visible for recovery.
- Content-bearing views request privacy-sensitive treatment and are covered while the app scene is inactive.

## Limits and open verification

- Source size cap: 64 MB; plain text: 1 MB; PDFs: 500 pages; extracted text: 60,000 characters.
- PDFs without selectable text are rejected. No OCR is performed.
- A generated brief can omit or misstate source details. It is explicitly labeled as a draft, includes source page markers where present, and needs user review.
- This review does not verify data protection while a real device is locked, file provider edge cases, system share destinations, Spotlight deletion, App Group provisioning, model behavior, accessibility, translations, or App Store declarations.
