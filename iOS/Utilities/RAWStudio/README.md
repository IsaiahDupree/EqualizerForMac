# RAW Studio

RAW Studio is a local RAW-photo development utility for supported DNG and camera RAW files. The person imports a photo from Files or opens a DNG shared by Creator Capture, adjusts the rendered RAW image, and explicitly exports a new JPEG.

## Core workflow

- Import a RAW image through the system document picker.
- Limit each imported source file to 512 MB before copying it into the app container.
- Keep a protected, backup-excluded app copy of the original RAW file.
- Use `CIRAWFilter` to render a private preview and expose exposure, shadow lift, and per-file supported detail, contrast, and luminance-noise controls.
- Use Core Image RAW decoder version 9 when the selected file reports support; otherwise use the decoder selected by the system.
- Save each image's adjustment values locally and reset them to that file's original decoder defaults.
- Export the developed image as a new full-resolution JPEG through the system file exporter.
- Delete only RAW Studio's private copy after the user's confirmation; the imported original is unchanged.

The app declares support for DNG document handoff and imports a user-selected file as its own protected local copy. The app does not take photographs, write to Photos, access another app's library, or send image data to an app-owned server. RAW decoding may depend on the file's camera format, device capability, and Apple system decoder resources. A successful Mac build verifies API compilation only; preview quality, supported camera files, device memory use, full-resolution export, and document handoff require runtime review on supported hardware.

## Local data

Original RAW files and the JSON edit index are stored in the app's Application Support directory with complete file protection and backup exclusion. The adjustment values are metadata only. JPEG output is created only when the person chooses Export and selects a destination.

## Build

From the Software workspace root:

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
