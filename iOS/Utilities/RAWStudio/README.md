# DNG Desk

DNG Desk is a local RAW-photo development utility for supported DNG and camera RAW files. The person imports a photo from Files or opens a DNG shared by Creator Capture, adjusts the rendered RAW image, and explicitly exports a new JPEG.

## Local MVP workflow

- Import a RAW image through the system document picker.
- Limit each imported source file to 512 MiB and copy it in coordinated 1 MiB chunks, enforcing the limit during copying as well as before it.
- Keep a protected, backup-excluded app copy of the original RAW file. Storage-protection failures preserve the catalog and put the library in read-only mode.
- Use `CIRAWFilter` to render a private preview and expose exposure, shadow lift, and per-file supported local contrast, edge sharpness, and luminance-noise controls.
- Try RAW 9 when Core Image lists it. If rendering fails, try the system decoder and a supported RAW 8 decoder on fresh filters. Save the working decoder with the photo for subsequent edits and exports.
- Display the dimensions of the oriented JPEG, including files that store a portrait photo in landscape sensor coordinates.
- Save each image's adjustment values locally and reset them to that file's original decoder defaults.
- Show the current preview, dimensions, and active adjustments for review before rendering a new full-resolution JPEG through the system file exporter.
- Delete only DNG Desk's private copy after confirmation; swipe deletion also asks for confirmation. The imported original is unchanged.
- Stop an import after the current copy or Core Image decode step. Core Image decoding itself is not interrupted mid-operation.
- Cover library content while the app is inactive, use system Dynamic Type styles, and expose slider values to VoiceOver.

The app declares support for DNG document handoff and imports a user-selected file as its own protected local copy. The app does not take photographs, write to Photos, access another app's library, or send image data to an app-owned server. RAW decoding may depend on the file's camera format, device capability, and Apple system decoder resources. A successful Mac build verifies API compilation only; preview quality, supported camera files, device memory use, full-resolution export, document handoff, locked-device behavior, accessibility layout, and file-provider behavior still require runtime review on supported hardware.

## Local data

Original RAW files and the JSON edit index are stored in the app's Application Support directory. The app requests complete file protection and backup exclusion on its managed directory, index, and RAW copies. If those storage attributes cannot be applied, the app keeps the data and disables further changes. The adjustment values are metadata only. JPEG output is created only after the person reviews the current edit and selects a destination. See [`PRIVACY-DATA-REVIEW.md`](PRIVACY-DATA-REVIEW.md) for the source-level data-flow review.

## Build

From the Software workspace root, compile only for the generic Simulator target:

```sh
xcodegen generate --spec iOS/Utilities/RAWStudio/project.yml --project iOS/Utilities/RAWStudio
xcodebuild -project iOS/Utilities/RAWStudio/RAWStudio.xcodeproj \
  -scheme RAWStudio -destination 'generic/platform=iOS Simulator' \
  -jobs 1 CODE_SIGNING_ALLOWED=NO build
```

Build all local iOS utility targets with:

```sh
bash iOS/build-utilities.sh
```

Apple references: [CIRAWFilter](https://developer.apple.com/documentation/coreimage/cirawfilter), [RAW 9 and Core Image improvements, WWDC26](https://developer.apple.com/videos/play/wwdc2026/305/), [CIRAWFilter exposure](https://developer.apple.com/documentation/coreimage/cirawfilter/exposure).

## Rendering regression check

Run from this utility directory on an Apple silicon Mac. Set `SIM` to the UDID of a booted iOS 27 Simulator and install DNG Desk on it first. Use real supported portrait and landscape files for the input paths.

```sh
work="$(xcrun simctl get_app_container "$SIM" com.isaiahdupree.rawstudio data)/tmp"
xcrun --sdk iphonesimulator swiftc -j1 -target arm64-apple-ios27.0-simulator \
  -sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" \
  Sources/RAWStudioModels.swift Tests/VerifyRAWRendering.swift -o "$work/TestRaw"
cp "$PORTRAIT_DNG" "$work/portrait.dng"
cp "$LANDSCAPE_DNG" "$work/landscape.dng"
xcrun simctl spawn "$SIM" "$work/TestRaw" "$work/portrait.dng" "$work/landscape.dng"
```

The check decodes preview and export JPEGs, verifies an exposure change, compares the exported dimensions with the displayed dimensions, and exercises reopening without a saved decoder. It leaves file picking, sharing, and physical-device behavior for separate testing.
