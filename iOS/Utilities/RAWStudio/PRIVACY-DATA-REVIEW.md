# DNG Desk source-level privacy and data-flow review

Reviewed: 2026-12-08

This review describes the local implementation. It does not establish runtime behavior, operating-system enforcement, or an App Store privacy declaration.

## Inputs and local processing

- A person selects one RAW image using the system file importer, or opens a DNG document handed to DNG Desk. The app uses the security-scoped URL only for that action and coordinates a read before copying.
- The app checks the source size, then copies in 1 MiB chunks with a second hard limit of 512 MiB. It stores only a private app-container copy; it does not write to or delete the selected source. Cancellation stops after the active copy or decode step because Core Image decoding is not interrupted mid-call.
- `CIRAWFilter` inspects and develops the private copy on device. The library records the original filename, title, import date, file size, pixel dimensions, decoder indicator, supported-control flags, and adjustment values. It stores no account, location, or contact fields.
- The preview is rendered at reduced scale and only the currently selected preview is held by the store. JPEG export is rendered at full scale after an in-app review of the preview, dimensions, and active adjustments; the system file exporter asks the person to choose a destination.

## Storage, export, and deletion

- The private RAW copies and `library.json` live under the app's Application Support directory. The app requests complete file protection and backup exclusion for its managed directory and files. If protection or backup-exclusion setup fails, existing content is preserved and library changes are disabled with a visible warning. Actual locked-device and backup behavior still needs device verification.
- JPEG output is a separate file. The source RAW and its private library copy are not overwritten by development or export. The implementation does not send image data to an app-owned server and contains no analytics or network client.
- Delete actions, including list swipe deletion, require confirmation. DNG Desk updates its catalog before removing its own copy. If cleanup fails, it reports that the private copy may remain. The selected source URL is never passed to a delete operation.
- The app covers its content while the scene is inactive and marks content privacy-sensitive for system snapshots.

## Permissions and capability boundaries

- No Photos, camera, microphone, location, HealthKit, account, or network permission is requested. The system file picker mediates access to user-selected files; supported formats and provider behavior depend on iOS and the source file.
- RAW decoding is not universal. The UI reports decode and missing-copy failures without replacing the source. RAW 9 is selected only when `CIRAWFilter` reports a supported RAW 9 decoder version; this does not guarantee every file or device can be decoded or processed at the same speed.
- Import is capped at 512 MiB per file. That bounds the copied input, not peak decoder memory or the size of a full-resolution JPEG. Device memory, thermal behavior, export color/metadata handling, and large-file responsiveness remain runtime review items.
- The app uses complete file protection and backup-exclusion requests, not custom encryption. UI privacy covers and local protection do not establish protection against a compromised device or external file-provider behavior.

## Review and remaining gates

Source inspection found no app-owned network, analytics, advertising, or third-party AI path in this target. The documented Simulator build proves compilation against the selected SDK only. Before release, verify representative RAW formats and providers on supported devices, storage protection while locked, backup behavior, color/export quality, peak memory, cancellation timing, accessibility and Dynamic Type layout, localized photography terms, and the applicable App Store privacy declarations.
