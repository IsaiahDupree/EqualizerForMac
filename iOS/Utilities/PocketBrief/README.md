# BriefStack

BriefStack is a local-first document workbench. It imports user-selected PDFs with selectable text and plain-text or Markdown files, keeps a private app copy, and can draft a concise brief with Apple's on-device Foundation Models framework when that model is available.

## Core workflow

- Import one or more PDF, TXT, or Markdown files through the system document picker.
- Keep the original and extracted text in app-private, complete-file-protection storage excluded from device backups. Files are capped at 64 MB; text inputs at 1 MB, PDFs at 500 pages, and extracted content at 60,000 characters.
- Extract selectable PDF text with page markers or decode UTF-8/UTF-16 text locally. Image-only scanned PDFs are identified and rejected; OCR is not included in this first version.
- Generate a structured overview, key points, open questions, and explicitly stated actions with Apple's on-device model. Long documents are summarized in bounded sections with cancellation checks. Output remains an unsaved draft until the user saves it.
- Edit and save the generated brief, search the local library by title or saved brief, and preview the exact brief before sharing or saving a plain-text export.
- Optionally expose document titles to Spotlight and selected-document App Intents. Turning title indexing off removes the app's Spotlight entities; source text and saved briefs are never indexed. The separate “open latest” shortcut does not include a title in its response.
- Add the optional small or medium BriefStack widget. It shows only whether a document and a saved brief exist; it shares those two booleans through an App Group and never puts document titles or text in the widget. Its links open Import or the latest document inside BriefStack.
- Delete the app's private copy only after a separate confirmation. The originally selected source file remains unchanged. A damaged library index is preserved and made read-only; missing private attachments are called out without removing their records.

The app has no account, network client, cloud model, analytics, OCR, camera, microphone, or background file access. It only reads files the user chooses in the system picker. Model availability is checked before generation; model output is a draft and must be explicitly saved. The app and its widget extension use the `group.com.isaiahdupree.pocketbrief` App Group. The widget shares two booleans only (document exists, brief exists), never titles or content. The generic Simulator build confirms both targets compile and share the configured entitlement; App Group provisioning and on-device widget refresh/deep-link behavior remain unverified.

The current interface is English-only. Native-speaker localization, accessibility checks with assistive technologies, model-language quality, and App Store privacy/review decisions are release gates. Foundation Models availability and behavior depend on supported hardware, OS state, and model availability.

## Build

From the Software workspace root:

```sh
xcodegen generate --spec iOS/Utilities/PocketBrief/project.yml --project iOS/Utilities/PocketBrief
xcodebuild -project iOS/Utilities/PocketBrief/PocketBrief.xcodeproj \
  -scheme PocketBrief -destination 'generic/platform=iOS Simulator' \
  -jobs 1 CODE_SIGNING_ALLOWED=NO build
```

The build verifies compilation only. It does not launch a simulator, run tests, install to an iPhone, or verify App Group provisioning, widget refresh/deep-link behavior, Foundation Models availability or output quality, extraction across varied documents, accessibility, localization, or file-picker behavior on a device.

Apple references: [Foundation Models](https://developer.apple.com/documentation/foundationmodels), [Generating content and performing tasks](https://developer.apple.com/documentation/foundationmodels/generating-content-and-performing-tasks-with-foundation-models), [App Intents](https://developer.apple.com/documentation/appintents), [Making app entities available in Spotlight](https://developer.apple.com/documentation/appintents/making-app-entities-available-in-spotlight), [WidgetKit](https://developer.apple.com/documentation/widgetkit), [WidgetKit foundations WWDC26](https://developer.apple.com/videos/play/wwdc2026/277/), [PDFKit](https://developer.apple.com/documentation/pdfkit), [SwiftUI fileImporter](https://developer.apple.com/documentation/swiftui/view/fileimporter(ispresented:allowedcontenttypes:allowsmultipleselection:ondismiss:result:)).
