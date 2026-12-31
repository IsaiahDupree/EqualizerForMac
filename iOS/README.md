# Sonance EQ for iOS

For automated AUv3 quality/continuity checks and a separate physical Bluetooth
acceptance run, see [Audio validation](AudioValidation/README.md). Run the digital
suite on a Mac with `bash iOS/Tools/test-audio-quality.sh`; a simulator pass does
not certify Bluetooth playback.

The full-feature parity work and iOS platform boundary are tracked in the
[iPhone parity roadmap](FULL-PARITY-ROADMAP.md).

Sonance EQ and the broader iOS utility portfolio are tracked in
[the utility app roadmap](UTILITY-APP-ROADMAP.md). The first separate utility
prototype, Screenshot Scout / Creator Library, is in
`iOS/Utilities/ScreenshotScout/`. It indexes user-selected images and videos
with local OCR, scene labels, and reviewable frame timestamps.
Sonance's file player also includes a selectable sleep timer while playback is
active.
Clear Record is a second separate utility prototype in
`iOS/Utilities/MeetingNotes/`. EverReach Capture now includes a native Share
extension path for one locally staged image at a time; its build and App Group
signing still need validation.
Track Study is a third standalone utility in `iOS/Utilities/TrackStudy/`; it
keeps a private multi-track file library, sorts by title/date and by first
detected key/tempo after analysis, and preserves per-track practice markers
and loops. It offers local playback and pitch-preserving speed control, and
gates Apple Music Understanding analysis behind iOS 27 SDK availability. It
can share a text practice plan without attaching audio. Batch import can be
stopped after the current file.

The standalone player target supports iOS 17 and later. The expanded Sonance EQ
host, which embeds the EffectDeck-derived effects chain, currently requires
iOS 27 because its ordered-effects UI uses SwiftUI reordering APIs introduced
in that release.

## Quick Picks on iPhone

1. Choose **More → Show audio player**, tap **Open Audio**, choose a mono or stereo file in Files and tap **Play**.
   If a file is already playing, go straight to the next step.
2. Tap **Vocal**, **Bass Boost** or **Flat**. Each pick enables the main EQ
   immediately and leaves playback running. **Presets** searches all twelve
   built-in sounds and saved presets. Choosing one closes the list.
3. Drag a point on the existing curve. **Edited** appears beside the preset
   name. Undo reverses a drag or returns to the previous preset and switch
   state. Saving a named copy is optional.

The switch controls Sonance’s file EQ. **EQ ready** means the switch is on
and playback has yet to start. **EQ paused** retains the curve. **EQ on**
requires a running player and engine, the main effect reporting bypass off,
and a fresh increase in its completed audio blocks. **Flat** can process
audio without changing the tone. **Checking audio** and **Check audio**
mean processing is unconfirmed. These checks cannot verify speaker output
or audio from other apps. **EQ off** keeps edits and bypasses the main EQ.
A separate output correction can stay active.

The combined host opens directly to the equalizer. The receiver starts here.
For the iOS 27 experiment, install the host and Sonance EQ Route together
at build 61. Open the editor and wait for **EQ ready**. From that screen,
select **Sonance EQ** in Control Center and press Play. **Waiting for audio**
means the app accepted the link. **Receiving audio** requires incoming frames
and a running output. See [routing checks](ROUTING-EXPERIMENT.md) for recovery.
Use **More → Live levels** or **More → Pop-out visualizer** to monitor audio
without leaving the current playback session. Headphone correction stays in
**More → Headphones**. The previous EffectDeck editor is no longer in More.

### Fine adjustments

The app includes the Mac app’s ten starting bands and the bundled 8,862-entry
headphone correction catalog. Choose a band from the dropdown or tap its point on the curve. Drag the
point left or right to change frequency and up or down to change gain.
**Filter mode** is always visible for the selected point. Choose Bell, Low Shelf,
High Shelf, Low Pass, High Pass, Notch, Band Pass or All Pass. Cut filters show
Slope in place of Q. Use the switch next to the band name to bypass just that
band. Its hollow dot remains selectable. Mid-Side and Linear-Phase FIR are
visible below the band controls without expanding a section.
Press **+** to create and select a flat 1 kHz bell, or **−** to remove the
selected band. The iPhone editor supports up to 32 bands. The sliders remain
available for fine adjustments and Q. Preamp controls the overall level. The
graph uses the selected file’s sample rate. VoiceOver reports the enabled-band
count and the selected filter’s type, frequency, and gain when that setting
applies, then points to the controls below for editing.

**Auto Headroom** estimates the largest filter-response boost in the active
curve, or in both Mid and Side when Mid-Side is enabled, then lowers preamp to
try to leave a 1 dB margin within the available preamp range. This frequency-
response estimate does not measure music, intersample peaks, or Bluetooth
output, and it is not a limiter.

Turn on **Mid-Side** to edit independent center (Mid) and stereo-width (Side)
curves. Both curves support the same filter shapes and up to 32 bands. The mode
is stored with the session or AUv3 host state and in exported Sonance presets.
Mono input uses the Mid curve because it has no Side channel. Mid-Side support
is implemented in source; its render, restore, and deadline checks still need
to pass on an Apple runtime.

Turn on **Linear-Phase FIR** to use the Mac app’s 2,048-tap linear-phase
correction in both the file player and AUv3 effect. This adds about 21.3 ms of
processing delay at 48 kHz; the matching bypass path keeps the same delay. The
filter and latency behavior still need Apple-runtime response and deadline
verification before release.

### Preset library

Open **Presets** to search and load a saved or built-in sound. **Save**,
**Import** and **Export** are at the top of the library. They require verified
Pro access, including during the seven-day audio trial. Replacing a saved EQ
and saving a headphone profile also require Pro. Loading remains available
from the library, including the preset browser after the audio trial ends.
The existing audio processing trial still applies.

**Save** stores the displayed curve and preamp under a name. Pro can import
multiple Sonance EQ files at once, export the current settings without saving a
copy first, export a
single Mac-compatible `.sonanceeq.json` preset, or back up the library in
one iOS preset collection. Imported presets keep their original band count,
with up to 32 filters including shelves, cuts, and the Mac filter shapes.
The preset keeps the filter values and enabled states. Bypass is a separate
playback control.

Use **Import** in the library to open AutoEq `ParametricEQ.txt` files
with bell and shelf filters or Wavelet / Equalizer APO `GraphicEQ:` curves. A
GraphicEQ curve is fitted to up to 32 parametric bell filters, gets estimated
headroom when the file has no preamp, and is labeled as an approximation during
import. Go to **More → Headphones → Output Correction** and assign a saved preset to the current output. Sonance keeps a
copy of the preset for that output and restores the assignment and its on/off
setting after relaunch. Corrections apply after your EQ to files played in
Sonance. Use **Apply Correction** to compare that stage independently of
the main EQ switch. The Current Output section also displays the active audio
session's sample rate, output channel count and I/O buffer duration when iOS
reports valid values; these are refreshed after playback activation and route
changes, and are not the source file's format.

The Headphone Profile Assistant applies a profile directly to the equalizer.
Use **Undo** to restore the previous curve.

### Headphones, Bluetooth, USB and CarPlay

Connect the accessory before starting playback. Tap the audio output icon
to see the route that iOS currently reports. Opening this view leaves file
playback running.

- **Playing a file in Sonance** uses the output selected in Control Center.
  You can change accessories there. If playback pauses during a change,
  check the destination and tap Play.
- **Playing from a different app** requires that app to send audio to
  Sonance EQ. Select Sonance EQ in Control Center and check for **Receiving
  audio** and the accessory name. Tap the output icon in Sonance to use
  **Automatic** for the output iOS chooses, or **Use iPhone Speaker** for
  a temporary speaker override. The sheet shows the actual destination.
  Changing the named device in Control Center may send the source directly
  to that device and bypass Sonance.
- **Turning the route volume down** adjusts the incoming stereo signal.
  At zero, the meters should go quiet while the connection remains active.
  Raising the volume restores audio. The physical output also has its own
  volume. Sonance never writes the system volume.
- **Switching apps** leaves the receiver running. Force-quitting stops EQ.
  Reopen Sonance, select it again in Control Center if needed, and resume.
  After deselecting, the visualizer waits for new audio.
- If a routed stream moves from an accessory back to the phone, Sonance
  mutes its mixer. Connect another output or tap **Play on iPhone**.

The receiver runs the EQ and meters at the link's 48 kHz stereo format.
The main mixer converts to the output device format. Tests with an offline
mixer cover rate and channel conversion. Pairing, hardware latency and
CarPlay handoff still require a physical check.

### Player visualizers

1. Choose **Sonance EQ** as the output in Control Center. Start playback in
   the source app, then check for **Receiving audio** in Sonance.
2. Choose **More → Pop-out visualizer** and switch back to the source app.
   EffectDeck's Mini Meters reads the live stereo tap directly and renders
   the system Picture in Picture window independently of the editor.
3. To stop the visualizer, choose **More → Close pop-out visualizer**. Switching
   to local file playback also releases the routed meters.

The draggable window stays in Sonance until iOS presents Picture in Picture.
Use its Picture in Picture button to retry a delayed start. The request stays
enabled through an app switch. Only the system window can appear over another
app. If iOS declines Picture in Picture, the in-app window remains available.
The meters require audio arriving on the route. They cannot read playback
from an app that rejects it.

Open **More → Live levels** for spectrum, waveform and stereo peaks. In
routing build 60, both routed audio and file playback are measured after
the EQ, before system volume. Tap the output icon while receiving audio
to see the Sonance route level and the system volume. Change the Sonance
level in Control Center. Start low and raise one control at a time.
The file view also reports
the EQ effect's worst measured render time and buffer deadline overruns. These
counters cover Sonance's render work after its input is pulled; they do not
measure other effects or the complete host chain. The custom AUv3 editor has a
Live view for the signal provided by its host.

The audio player is hidden by default. Choose **More → Show audio player** to
place it above the scrolling equalizer, or **More → Hide audio player** to hide
it again. While a file
is playing or paused, scrub the position slider to seek within the file. While
playing, use **More → Playback options → Open Picture in Picture** on supported devices to see the EQ
curve and playback progress in a resizable window. Use **More → Pop-out visualizer**
instead to float the spectrum and waveform. Its play and pause controls operate the
file in Sonance. Tap the return-to-app button to edit the curve.

The same installed AUv3 effect processes the preview and appears independently
in compatible hosts. Search for **Sonance EQ** in the host’s effects list. The
host can open the same touch editor or present standard parameter controls.
The host saves the plug-in’s settings with its session and manages playback. The
effect supports planar Float32 mono and stereo from 8 to 192 kHz. Host control
changes ramp during processing. Sample-accurate automation is outside this
prototype’s scope.

**Presets** offers everyday starting curves for workout,
focus and late-night listening alongside speech profiles for podcasts,
audiobooks, interviews and dialogue. Selecting a profile replaces the current
EQ and preamp and turns off bypass; save your existing curve first if you want
to keep it. Built-in presets estimate peak response and lower preamp for
headroom. Late Night changes tone only; it does not compress audio, cap playback
level, or replace the device volume control. Speech curves are tonal EQ
adjustments, not voice isolation or noise removal.
**More → Headphones → Headphone Profile Assistant** previews its generated response curve and
preamp headroom before saving or applying the profile. These preferences are
editable starting points, not measured corrections for a headphone model. The
standalone player's settings apply to its Files playback. In a compatible
AUv3 host, choose **Presets → Speech Listening** in the Sonance effect to use
the same curves. Host settings are separate from the standalone player.

Open **More → Headphones → Headphone Correction Library** to search the offline AutoEq
and attributed supplemental database shared with the Mac app. Tapping a model
loads its measured parametric curve and safety preamp into the main EQ. Use a
result's actions menu to assign it directly to the current playback output. The
correction remains a separate stage after the main EQ and is saved per output
route. These profiles are measurement-based starting points; fit and listening
conditions vary.

Sonance also provides Siri and Shortcuts actions to enable or disable EQ
bypass for the standalone Files player. Those actions preserve the current
curve and do not control audio in another app. Apple App Shortcuts make the
actions available through Siri, Spotlight, and the Shortcuts app; no external
service or account is involved.

## Closing and reopening

Sonance saves frequency, gain, Q, preamp, bypass, and the selected band on the
device when you finish a drag or slider edit. Going to the Home Screen also
saves the current EQ. Build 2 loads the EQ settings from build 1 when upgrading.

- Switching apps or locking the screen during Files playback uses iOS background
  audio. Stop playback in Sonance when you’re done.
- A system interruption pauses at the current position. Sonance follows the
  system's resume recommendation on iOS 27 and the interruption-end option on
  earlier iOS versions. Removing the active Bluetooth or car output also pauses at the
  current position. Playback resumes automatically only if the same output
  ID returns. Otherwise tap Play to continue from the saved position on
  the current route. A user pause or Stop is never automatically resumed.
- Force-quitting Sonance stops its own player. Reopening restores your EQ and
  opens the local player with an empty file selection. Choose a file and press
  Play to start a new playback session.
- An AUv3 host controls playback and stores its own effect settings. Opening or
  closing the Sonance screen leaves control of a hosted effect with the host.
- iOS does not let Sonance apply its player processing to every other app's
  audio. For other audio sources, use Sonance's AUv3 effect in a compatible host;
  support and routing depend on that host and the active output.

## Build and verify

To build, install and launch Sonance EQ on the assigned stationary iPhone 11
over USB, run `bash iOS/Tools/install-on-test-iphone.sh`. The script defaults
to UDID `00008030-000359A13688802E`, checks Xcode readiness and that exact device
ID first, verifies the built bundle ID, and requires at least 4 GiB free on the
DerivedData volume before compiling. DerivedData and
logs default to `/tmp/SonanceEQHostDeviceDerivedData` on the Mac's local APFS
volume; set `SONANCE_IPHONE_DERIVED_DATA` to another local APFS path when
needed. Avoid NTFS or external DerivedData volumes, which caused Xcode build
planning to stall on this setup.
Use `SONANCE_BUILD_MIN_FREE_KB` only to change the explicit free-space floor.
Complete Xcode's first-use setup in Xcode itself before running it; the script
never accepts the license.

Build all locally available Swift utility targets from their tracked XcodeGen
specs with one bounded Simulator build command:

```sh
bash iOS/build-utilities.sh
```

This builds Sonance EQ, Screenshot Scout, Track Study, and Clear Record for a
generic iOS Simulator. It does not run tests, sign for a phone, install an app,
or deploy anything. EverReach Capture lives in its separate repository; its
Expo JavaScript export and native workspace have separate commands in that
repository's `docs/IOS_SCREENSHOT_CAPTURE.md`.

```sh
xcodegen generate --spec iOS/project.yml --project iOS
xcodebuild -project iOS/SonanceEQ.xcodeproj -scheme SonanceEQiOS \
  -destination 'platform=iOS Simulator,id=<simulator-udid>' \
  -jobs 1 -parallel-testing-enabled NO test
```

For a device build, use a development team that can provision
`com.isaiahdupree.SonanceEQ.iOSPrototype` and its `.AudioUnit` extension.
The prototype has its own bundle identifiers. The existing Mac app and its
StoreKit products use the production identifiers.

On a Mac with Xcode, `bash iOS/Tools/verify-speech-listening.sh` runs a bounded
offline check of the actual speech profile filters with Accelerate. It checks
filter behavior; it does not replace iPhone, AUv3 host, or listening tests.

The initial validation used Xcode 26.0.1 and iOS Simulator 26.0. The simulator
discovered the installed extension, measured the expected mono and stereo
filter response, verified live bypass and host state restoration, and played
a file through the app. The app and extension also built for arm64 iOS.

Build 2 passed the settings relaunch, independent AUv3 host, and Files
playback Home Screen and force-quit cases on iOS Simulator 26.0. The iPhone
build declares Apple's background audio mode. Lock-screen and headphone
checks still require the designated physical iPhone.

Build 3 passed the simulator tests for touch selection and dragging, the
floating transport, rendering the curve and progress into video frames, and
loading the custom AUv3 editor. The app and extension built for arm64 iOS.
Verify Picture in Picture and Sonance EQ's effects screen on a supported
physical device.

Build 4 passed 15 simulator tests. These cover preset persistence and batch
import, A/B auditioning, shelf and cut response in AUv3, and measured
post-EQ playback levels. The app and extension built for arm64 iOS.

Build 5 passed 18 simulator tests. The band dropdown tracks the selected
point, newly created and deleted bands survive relaunch, and the AUv3 host
restores the band count and filter values. The original ten bands retain
their AUv3 parameter addresses.

Build 6 compiled the arm64 iPhone app and its simulator test bundles. A local
offline render verified AutoEq import and measured the two EQ stages with
each bypassed independently. The simulator service was unavailable for the
UI run, and physical output switching and Sonance EQ host playback still need
a device check.

The UI lifecycle suite changes the EQ, goes to the Home Screen, and terminates
and relaunches Sonance to verify restored settings. An independent test host
measures its EQ output before and after Sonance terminates. To include the
active background playback case, put a 30-second mono or stereo WAV named
`Sonance Background Verification.wav` at the top level of **On My iPhone** or
**On My iPad** in Files on the test device.

The Debug simulator UI test generates its own 60-second PCM test tone inside
the app bundle and selects it only when launched with the test argument. Release
builds do not generate or load that fixture. Physical iPhone playback testing
continues to use the Files-based procedure above.

## iOS 27 routing

[Apple’s Media Device documentation](https://developer.apple.com/documentation/MediaDevice)
and [AVSystemRouting’s remote-device guide](https://developer.apple.com/documentation/AVSystemRouting/routing-and-streaming-media-to-remote-devices)
describe sending media from an iPhone to remote playback hardware. Real-time
audio samples are delivered to the extension for streaming to that device; the
public docs do not describe a same-iPhone return path for an effects app. Both
the extension and its container app require the media-device-extension
entitlement. The [Apple Developer Program Agreement](https://developer.apple.com/support/terms/apple-developer-program-license-agreement/)
defines this extension around sending media to another device and says the
bundling app should exist solely to deliver and install the extension. That
appears at odds with using it as a feature in Sonance EQ. A third-party demo or
listing does not establish Apple's permission or future App Store acceptance.

The [experimental route installer](ROUTING-EXPERIMENT.md) is separate from
the host app. Build 52 appeared in the iPhone picker but failed to deliver
audio to the host. Build 53 starts the receiver on the main EQ screen.
Processed playback on an iPhone still needs verification.
Keep the experiment separate pending written Apple guidance on same-device
processing and the app's permitted purpose. Sonance's current cross-app path
uses a compatible AUv3 host.
