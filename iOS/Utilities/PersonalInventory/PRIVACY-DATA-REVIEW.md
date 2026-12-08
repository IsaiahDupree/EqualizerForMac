# Item Cabinet privacy and data-flow review

**Review type:** Source-level local MVP review  
**Date:** 2026-12-08  
**Scope:** `iOS/Utilities/PersonalInventory` source, project configuration, and stated workflow. This is not a legal opinion, security certification, or App Store approval.

## Data inventory

| Data | Source | Use | Storage / lifetime |
|---|---|---|---|
| Item name, category, brand, model, serial number, location, notes, dates | User entry or user-reviewed on-device suggestions | Browse, search, match labels, App Shortcut, explicit export/share | Local JSON index in Application Support until the user deletes an item or removes the app |
| Selected/captured photos | User-initiated Photos picker or camera | On-device OCR/barcode recognition, optional field suggestions, item proof photo | Resized JPEG copies in the app's private Images directory; source Photos assets are not modified |
| Recognized text and supported barcode payloads | Vision running on the selected image | Editable item label text, local search and possible-match ranking | Saved only when the user saves the item; not sent over a network |
| Field suggestions | Foundation Models on supported iOS 27 devices, if available and user-invoked | Suggest editable field values from the selected image and recognized text | Held in view state until the user applies/reviews/saves; input image is written to a temporary file and removed after model use |
| Search terms and match text | User input | Filter local records or rank possible item matches | Not separately persisted by the app |
| CSV file | Local item metadata | User-reviewed export | Created only after the user chooses Share or Save; outside Item Cabinet's control after handoff |
| App Shortcut query and result | User-invoked App Intent | Search saved fields and return up to five names/categories | Query is not persisted or sent to a network service; the system may speak/display the returned names/categories |

## Controls present in source

- The Application Support directory and its image directory are excluded from device backup. Existing files receive complete file protection; atomic writes request complete file protection.
- The app requests camera access only for camera capture. Photos are selected through `PhotosPicker`; the app does not request broad library enumeration or write to Photos.
- Image preparation resizes and re-encodes selected pictures as JPEG before saving or recognition. The app does not retain the original Photos asset.
- On-device OCR and barcode detection produce editable text. A detected code or model suggestion is not represented as proof of identity.
- The on-device model is optional. If unavailable, the user can enter and search fields manually. Instructions treat OCR/image content as untrusted, reject embedded instructions, and prohibit guesses about serial numbers, value, authenticity, or condition.
- A corrupt index disables writes and preserves the original file. Saved-photo removal and item deletion require confirmation; deleting an item removes only Item Cabinet's private photo copies, not source Photos assets.
- CSV preview shows the included fields and first three item records. The export includes serial number, location, and notes, while excluding photos, OCR/barcode text, and local file paths. Formula-like field values receive a leading apostrophe before CSV quoting.
- App Shortcut responses include only item names and categories; serial numbers, locations, notes, and label text are omitted.
- Sensitive views are marked privacy-sensitive and display a neutral cover when the app scene becomes inactive.
- No account, network client, analytics, cloud synchronization, or automatic export is present.

## Limits and residual risks

- Inventory data is sensitive household information. File protection applies through the operating system; the app has no separate in-app authentication gate while the device is unlocked.
- A user-selected share/export destination receives a copy and controls its subsequent storage. Item photos are shared only after the user chooses a Share action.
- CSV formulas are mitigated by prefixing formula-like values, but importing behavior varies across spreadsheet products and requires real-app review.
- Barcode payloads are treated as text. The app does not fetch URLs, resolve product IDs, estimate market value, verify authenticity, or infer insurance coverage.
- Source review does not verify camera and Photos authorization, Vision detection quality, model availability/output, privacy cover behavior, Accessibility, exporter behavior, or App Intent presentation at runtime.
- No independent privacy, security, localization, or accessibility reviewer has approved this MVP.

## Release boundary

This review supports the local offline MVP scope only. Before a commercial release, validate current Photos/Vision/Foundation Models/App Intents requirements, actual device behavior, backup/deletion and export handling, spreadsheet compatibility, accessibility, and localized UI/store copy. Do not claim appraisal, authenticity verification, condition assessment, insurance coverage, or exhaustive photo-library access.
