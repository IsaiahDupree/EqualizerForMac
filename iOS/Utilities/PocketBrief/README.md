# Pocket Brief

Pocket Brief is a local-first document workbench. It imports user-selected PDFs with selectable text and plain-text or Markdown files, keeps a private app copy, and can draft a concise brief with Apple's on-device Foundation Models framework when that model is available.

## Core workflow

- Import one or more PDF, TXT, or Markdown files through the system document picker.
- Keep the original and extracted text in app-private, backup-excluded storage. Each file is limited to 64 MB and extracted text to 60,000 characters.
- Extract selectable PDF text with page markers or decode UTF-8/UTF-16 text locally. Image-only scanned PDFs are identified and rejected; OCR is not included in this first version.
- Generate a structured overview, key points, open questions, and explicitly stated actions with Apple's on-device model. Long documents are summarized in bounded sections.
- Edit and save the generated brief, search the local library by title or saved brief, and export a plain-text copy on request.
- Optionally expose document titles to Spotlight and App Intents so a selected document can be opened from system search or an App Shortcut. Turning title indexing off removes the app's Spotlight entities; source text and saved briefs are never indexed.
- Add the optional small or medium Pocket Brief widget. It shows only whether a document and a saved brief exist; it shares those two booleans through an App Group and never puts document titles or text in the widget. Its links open Import or the latest document inside Pocket Brief.
- Delete the app's private copy only after a separate confirmation. The originally selected source file remains unchanged.

The app has no account, network client, cloud model, or analytics. Model availability is checked before generation. Generated briefs are labeled as drafts for user review; the source remains available beside the draft. The app and its widget extension use the `group.com.isaiahdupree.pocketbrief` App Group. The generic Simulator build confirms both targets compile and share the configured entitlement; App Group provisioning and on-device widget refresh/deep-link behavior remain unverified.

## Build

From the Software workspace root:

```sh
xcodegen generate --spec iOS/Utilities/PocketBrief/project.yml --project iOS/Utilities/PocketBrief
xcodebuild -project iOS/Utilities/PocketBrief/PocketBrief.xcodeproj \
  -scheme PocketBrief -destination 'generic/platform=iOS Simulator' \
  -jobs 1 CODE_SIGNING_ALLOWED=NO build
```

The build verifies compilation only. It does not launch a simulator or verify App Group provisioning, widget refresh/deep-link behavior, Foundation Models availability, extraction on varied PDFs, summary quality, or file-picker runtime behavior on an iPhone.

Apple references: [Foundation Models](https://developer.apple.com/documentation/foundationmodels), [Generating content and performing tasks](https://developer.apple.com/documentation/foundationmodels/generating-content-and-performing-tasks-with-foundation-models), [App Intents](https://developer.apple.com/documentation/appintents), [Making app entities available in Spotlight](https://developer.apple.com/documentation/appintents/making-app-entities-available-in-spotlight), [WidgetKit](https://developer.apple.com/documentation/widgetkit), [WidgetKit foundations WWDC26](https://developer.apple.com/videos/play/wwdc2026/277/), [PDFKit](https://developer.apple.com/documentation/pdfkit), [SwiftUI fileImporter](https://developer.apple.com/documentation/swiftui/view/fileimporter(ispresented:allowedcontenttypes:allowsmultipleselection:ondismiss:result:)).
