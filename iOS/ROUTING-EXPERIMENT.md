# iOS 27 routing experiment

## Build 61 · Unable to Connect

The picker briefly checked Sonance EQ and then returned to iPhone Speaker
with **Unable to Connect**. This alert alone cannot distinguish a late
driver, a missing receiver, or a source that stopped playback. No device
trace accompanied the report. Keep Mobile 1.0 build 59 separate.

### What changed

- A TCP connection could wait behind the previous peer while the extension
  told iOS the route was ready. The native test held the real receiver busy
  for 1.05 seconds and reproduced that failure on the previous transport.
  The host now sends one acknowledgement byte when it accepts this socket.
  The sender checks it before reporting success or forwarding audio. A
  timeout discards the pending socket. The overall activation limit is
  three seconds. These are Sonance retry limits, independent of iOS timing.
  This handshake checks responsiveness only. It does not authenticate a
  peer. Use nonprivate test material and install both apps together.
- Following [Apple’s real-time sample delivery guidance](https://developer.apple.com/documentation/mediadevice/creating-a-media-device-extension#Stream-real-time-samples),
  the extension publishes its audio driver immediately when the system
  starts sample delivery. A failed connection no longer publishes a driver.
  Resuming delivery reuses the existing registration. A delayed sender stop
  cannot cross a resume, reselect or new activation. The host also checks
  its idle listener on return from the background and at Control Center.
- The editor separates **Waiting for audio** from **Receiving audio**.
  Zero-volume samples still count as audio. A connection by itself does
  not activate the hardware or change the output.

### Device check

1. Verify build 61 in the editor’s routing help and in Sonance EQ Route.
   Start on iPhone Speaker at low volume and pause the source. Open the
   editor, stop any local file, and wait for **EQ ready**.
2. Open Control Center over the editor, choose Sonance EQ, and press Play.
   Record which source app was active. Check the destination, Live levels,
   and audible EQ bypass on a nonprivate sample. Repeat from playing audio.
3. Deselect and reselect quickly, then retry after force-closing and reopening
   the editor. If the alert repeats, compare the extension log for a missing
   acknowledgement, driver registration error, delivery start, or deactivation
   before any samples. Compare with a second source on the same output.

The simulator exercises the editor, audio unit and local link. It cannot
establish physical picker behavior, Apple Music compatibility or sound on
the iPhone.

## Build 60 · Quiet playback and output changes after deselection

This is the iOS 27 routing experiment. Mobile 1.0 build 59 remains the
separate file player and AUv3 release.

A user reported quiet YouTube playback with the EQ on and off. Direct
iPhone Speaker playback sounded normal. After deselection the phone
alternated between the speaker and another output. The report isolates the
routing path. It doesn't identify the exact volume or iOS transition.

- Wait for the current peer's first stereo samples before activating the
  receiver's audio session. A connected socket alone leaves the hardware
  alone. After disconnect, stop the engine, remove the meter tap, deactivate
  the session and keep listening for a new selection. Only an active stream
  may trigger an output override or restart.
- Feed the stereo signal directly to the Sonance AU, skipping saved
  EffectDeck processing. Meter the AU output before hardware volume. Live
  Levels and Mini Meters now include the Sonance filters, preamp and bypass.
- Open the output icon to see Sonance volume and system volume. The extension
  reports the former over the existing link on connection and changes.
  A tagged 12-byte record carries the percentage or a mute flag. These
  records never enter the PCM ring or increment audio counts. An older
  sender leaves the Sonance value unknown. The phone provides the system
  volume slider. No volume is raised automatically.
- A warning appears at zero, mute, a route level of 20% or less, system
  volume at 10% or less, or sustained near-silence after EQ. Muted PCM
  preserves the stream. Disconnect releases the output.

### Physical retest

1. Start low. With the host open and a video playing, select Sonance EQ in
   Control Center. Check the destination and both levels in Sonance. Raise
   one control at a time in small steps. Check Live Levels and bypass.
2. Change route volume to zero and raise it. Repeat with mute. The output
   should stay selected, and the meter should recover with playback.
3. Select iPhone Speaker directly in Control Center. Watch for 10 seconds,
   then switch apps and return. The destination should stay put. Sonance's
   output controls should remain disabled until a fresh routed signal arrives.
4. Repeat with a connected accessory. A lost accessory during an active
   stream must still require explicit consent before playing on the phone.

## Build 58 · Volume, output and recovery

The receiver's routing sheet offers **Automatic** and **Use iPhone Speaker**.
They clear or set the temporary speaker override on the existing audio session.
The displayed device comes from the current hardware route. iOS controls
which accessory is active. Selecting a different named output in Control
Center can move the source away from Sonance EQ.

The extension now offers absolute volume and mute. The driver applies gain
before forwarding each stereo block. A muted block contains zeros and still
counts as received audio. Positive levels ramp over at most 240 frames. The
route remembers the last level, independent of the physical output volume.

During active delivery, losing the host starts a five-second reconnection
window. If the receiver stays gone, the extension releases its driver and
reports the session failure to iOS. Deselecting releases the connection
immediately. A new connection cannot play the previous one's queued samples
or report receiving until it has its own frames.

### Regression checks

Run the two native checks below and the following tests in EffeTuneLiveUITests
on an iOS 27 simulator. The simulator exercises the actual host, audio unit
and transport with a calibration signal from the test process. It has no
MediaDevice picker or physical accessory.

- `RouteLifecycleTests` covers force-close and reopen, rapid reselect,
  both output commands, and quarter level, zero, mute and recovery. A
  quarter-scale signal should fall by 12 dB and silence should reach the
  meter floor of −96 dBFS.
- `EffectDeckParitySmokeTests/testRoutedAudioFeedsMetersAndVisualizerWithoutAFile`
  backgrounds the host, changes the signal and checks the new frequency.
- `PhysicalOutputTests` checks the speaker fallback and conversion to
  different sample rates and channel layouts.

On a physical phone, check both a connected headset and a parked CarPlay
session at a low listening level. Confirm the named output and **Receiving
audio** while playing from SoundCloud. Switch to SoundCloud and back, then
reduce the route level to zero and raise it again. Deselect and reselect
Sonance in Control Center. Finally force-close Sonance for over five seconds,
reopen it, select the route again and confirm new sound and meter movement.
Record the source and output separately if iOS switches destinations.

## Build 57 · External audio outputs

The original picker failure and earlier experiments are recorded below.
The receiver now leaves Bluetooth stereo routing enabled without setting
a permanent speaker preference. A transient speaker override handles the
handset receiver or a loop back into the virtual route. Switching between
hardware formats keeps the signal at 48 kHz stereo through Sonance EQ and
Mini Meters. The final mixer adapts it to the output format. The rebuild
check compares the hardware with its previous format, independently of
the fixed input rate.

The offline Apple audio graph measured a 1 kHz test signal within 1.25 Hz
with a −6 dB EQ gain at 44.1 kHz stereo, 48 kHz mono, 48 kHz 5.1 and
96 kHz stereo. The route policy check covers speaker fallback and switching
accessories. Those checks do not establish physical accessory compatibility.

For a physical check, connect each accessory first, then check its name in
the routing sheet. Test a local file and a compatible source app separately.
For the source app, confirm both **Receiving audio** and the intended output
name. Verify an audible EQ change, switch to another accessory, and check
that the meters follow the source. Disconnect the accessory and confirm
that a routed stream stays muted on the phone until **Play on iPhone** or
a new external route. Record source rejection separately from output issues.
Do any CarPlay setup and checks while parked.

## Route installation and scope

The separate Sonance EQ Route installer bundles
the Media Device extension. The combined Sonance EQ app starts the receiver
on the EQ screen and includes a separate file player and AUv3 effect. Installing only
the player does not register the route. A separate [debug-only Route
Lab](RouteExperiment/README.md) contains additional unverified code and is not
integrated into Sonance EQ.

Apple requires the media-device-extension entitlement for both the extension
and its container app. Apple's current Media Device and AVSystemRouting guides
describe sending media from an iPhone to remote playback hardware. For real-time
audio, Apple's guide describes the system delivering samples to the extension
so it can stream them to that device; it does not document a same-iPhone return
path for effects or unrestricted capture from all source apps. The Apple
Developer Program Agreement defines a Media Device Extension as sending content
from the iPhone or iPad to another device. Section 3.3.7(L) says the app bundling
that extension should have the sole purpose of delivering and installing it.
This appears materially at odds with using the extension as a same-phone Sonance
EQ feature. Keep the experiment isolated and do not productize the route unless
Apple provides written guidance covering same-device processing and the
container app's purpose. A third-party demo does not establish approval or
App Store acceptance.

On 2026-12-28, Apple's developer portal allowed the Sonance Media Sharing
protocol to be registered and assigned to the separate route installer and
extension. Development profiles for both were generated and inspected, and
the installer and embedded extension built successfully with matching signed
`com.apple.developer.media-device-extension` entitlements. This is a signing
result only: the route installer was not installed or exercised, and Apple's
written guidance has not been obtained. Sarah's designated test iPhone was not
available in the device list. The local bridge and its peer authentication,
source compatibility, signal processing, and output path remain unverified.

- [Apple Media Device documentation](https://developer.apple.com/documentation/MediaDevice)
- [Routing and streaming media to remote devices](https://developer.apple.com/documentation/AVSystemRouting/routing-and-streaming-media-to-remote-devices)
- [Apple developer agreement](https://developer.apple.com/support/terms/apple-developer-program-license-agreement/)
- [EffectDeck source and implementation notes](https://github.com/satomasahiro2005/EffectDeck)

## Build 53 · 2026-12-29

On iOS 27.3, the owner's build 52 screenshots show Sonance EQ in the picker
and an unsupported-source alert for SoundCloud. In one session the extension
received 335,872 frames while the local socket reported connection refused
(errno 61) and zero frames sent. The editor had never opened the receiver.
Two other selections reverted to local playback. A delayed process exit
from a previous session also fired about half a second after a new delivery
started. These are distinct failures.

Build 53 starts the receiver from the editor and connects the editor's AUv3
to the mono/stereo output of the Effects chain. File playback takes exclusive
ownership until Stop, completion, or a switch back to routing. Multichannel
Effects output still uses the existing chain without the stereo AU. The route
button in the combined app shows instructions so the receiver avoids joining
the source's output context. The separate standalone file player keeps its
native output picker.

The extension waits up to 800 ms for a local connection before confirming
activation. A newer selection invalidates delayed work from the old session.
This check establishes socket availability only. It does not authenticate
the peer or guarantee that a source will support playback. Use nonprivate
test audio and start at a low volume.

From the main screen wait for **EQ ready**. In Control Center choose
**Sonance EQ** in Now Playing, then start or resume the source. Look for
**Receiving audio** in Sonance EQ. That label tracks incoming frames, which
can include silence. Compare the same passage with EQ enabled and bypassed
to verify audible processing. If iOS rejects a source, test a different one.

Both build 53 packages installed and launched on the requested iPhone 15.
The host, Sonance EQ audio unit and Sonance EQ Route media extension appeared
as separate running processes. The Mac connection test transferred 2,048
matching stereo frames across two sessions. Three simulator UI tests passed,
covering the routing instructions, a real cross-process sender and receiver
with silent frames, and file playback through the Effects handoff. The
simulator cannot exercise the system Media Device extension. These results
do not establish uninterrupted playback from SoundCloud.

## Build 52 checks on 2026-12-29

The previous adaptation inherited the upstream device UUID and port 47101.
The generated extension now publishes a distinct, stable Sonance device UUID
and model identifier. Both ends use 127.0.0.1 on port 47131. Keep the host
and route installer on matching builds. Build 51 still listens on 47101.
The new settings avoid a possible conflict with EffectDeck. A different port
does not authenticate the local peer.

Both signed apps passed strict code signature verification. On the Mac, the
generated sender and receiver transferred 1,024 matching stereo frames while
the upstream port was occupied. The check exercises the local transport only.
After generating the host project, run it from the repository root.

```sh
shared=iOS/Vendor/EffectDeck/Sources/Shared
binary="$(mktemp -t sonance-route-check)"
xcrun clang -fobjc-arc -fblocks -framework Foundation -I "$shared" \
  "$shared/LocalLink.m" "$shared/ETLinkCodec.c" \
  iOS/Tools/tests/VerifyRouteIsolation.m -o "$binary"
"$binary"
rm -f "$binary"

binary="$(mktemp -t sonance-route-lifetime)"
xcrun swiftc -j 1 iOS/HostConfig/RouteLifetime.swift \
  iOS/Tools/tests/VerifyRouteLifetime.swift -o "$binary"
"$binary"
rm -f "$binary"
```

## Installation and physical validation

On 2026-12-29 the first install attempt for Sonance EQ Route failed with
`MissingBundleExecutable` despite successful signing. Adding
`CFBundleExecutable = $(EXECUTABLE_NAME)` to the container's custom plist
and rebuilding resolved it. On the owner's explicitly requested iPhone 15
running iOS 27.3, both apps reported 1.0.0 (52) and launched successfully.
The process list showed separate extensions under `SonanceEQRoute.app`
and `EffectDeck.app`. The owner is testing the picker. Seeing a process
alone does not establish discovery or audio delivery.

Use a physical iPhone. The installed iOS 27.2 simulator SDK lacks
`MediaDevice.framework`. The designated routine test phone was unavailable
on 2026-12-29.

1. Xcode 27.2 with the iOS 27 SDK and matching route installer and extension
   profiles. Development signing was verified on 2026-12-29. Distribution
   eligibility and actual route activation remain unverified.
2. Sarah's iPhone 11, UDID `00008030-000359A13688802E`, connected, trusted,
   and running iOS 27. Verify its actual OS before testing; do not upgrade it
   or change its data as an assumed prerequisite.
3. With matching development builds, open the host and leave the file player
   stopped. Check Control Center for
   **Sonance EQ** alongside any other installed routes. Record discovery and
   activation separately. Use nonprivate test audio and check the extension,
   driver and link logs under `com.isaiahdupree.SonanceEQ.iOSPrototype`.
   Verify the output does not loop back into the input. Check interruptions,
   underruns, teardown and failure reporting. Peer authentication remains open.
4. Retain the device log, app and OS versions, output, sample, and observed
   result for each row. Compare audible filtered and bypassed playback, and
   measure latency and battery with a stated method. Never infer a pass from
   discovery alone.
5. After any future authorized device testing, uninstall the exact tested
   bundle ID from Sarah's phone and verify it is absent. Do not remove other
   apps or reset the phone.

## Compatibility matrix

Every row is untested. Add separate records for device model, OS, app version,
output and reproduction steps as runs are performed.

| Source or condition | Outcome | Evidence and caveats |
| --- | --- | --- |
| Apple Music | Not tested | |
| Spotify, including video/Canvas | Not tested | |
| YouTube Music | Not tested | |
| Podcasts | Not tested | |
| Safari audio and video | Not tested | |
| YouTube video | Not tested | |
| Wired headphones | Not tested | |
| Bluetooth headphones and reconnect | Not tested | |
| AirPlay output | Not tested | |
| Background and lock screen | Not tested | |
| Interruption and recovery | Not tested | |
| Latency and battery | Not tested | |

## CarPlay and system-audio routing diagnosis — 2026-11-27

There are two independent route legs, and the current design cannot claim a
working phone-to-EQ-to-CarPlay path:

1. **Ingress (source → EQ):** the Media Device extension can receive samples
   only after iOS activates its route and the source app sends audio to that
   route. Apple documents AVSystemRouting as an app-facing routing API. It is
   not an API for capturing arbitrary audio from other apps. In the supplied
   screenshot, SoundCloud explicitly rejects “EffectDeck Audio”; that session
   therefore has no source samples for Sonance to process.
2. **Egress (EQ → car):** `AudioIO.escapeVirtualDevice` detects when the host's
   own AVAudioSession is routed back to the Sonance virtual device and applies
   `overrideOutputAudioPort(.speaker)` to break the feedback loop. Apple
   documents that this override sends a `.playAndRecord` session to the built-in
   speaker. Consequently the current virtual-route design cannot deliver its
   processed signal to CarPlay while that escape is active. Removing the
   override without a different, independently selected output path risks the
   documented-in-code loop: virtual route → extension → DSP → host output →
   virtual route.

The local-file player is a separate, viable path: it owns the source audio,
processes it in Sonance, and configures an `.playback` audio session. It should
be tested with CarPlay as its selected output; this does not enable EQ of
SoundCloud or other apps. The AUv3 path likewise works only in an app that hosts
the Sonance Audio Unit.

Apple's iOS 27 AVSystemRouting guidance describes app playback to a remote
device and realtime samples delivered through a Media Device extension. It does
not describe using a same-iPhone virtual route as an unrestricted system-wide
audio tap followed by a second independent CarPlay output. The real-time
samples API is for a Media Device extension acting as a remote playback
endpoint; Apple documents receiving the mixed samples in an audio server driver
plug-in and transmitting them to that device. This is not a documented way to
take that stream back into the iPhone's AVAudioSession and select CarPlay as a
second output. The current Apple Developer Program terms also say an app
bundling this extension should have the sole purpose of delivering and
installing it, which conflicts with making the extension a feature inside a
general-purpose EQ app. Do not productize this topology unless Apple documents
and approves a specific design and app purpose.

The user-visible SoundCloud message (“does not support playing media with
‘EffectDeck Audio’”) is a source-app rejection, not an EQ setting or a CarPlay
route failure. In that state the extension receives no SoundCloud samples. The
supported Sonance-owned path to validate is local-file playback through the
currently active Bluetooth or CarPlay route. For audio from another app, use
only a source that actually supports a compatible AUv3 host/effect workflow.
The immediate, testable next step is to validate the owned local-file playback
path to CarPlay, while keeping route-ingress tests limited to source apps that
support Apple's route API. Record the actual active output and route-change
history; do not mark the route extension as passing until its entitlement and a
physical run are available.

On 2026-11-27, Xcode 27.2 built and installed combined host build 35
(0.2.0) on iPhone 15 `00008120-000465A20C52201E` running iOS 27.3, then
launched the host process. This verifies host build/sign/install only. The
device connection is `localNetwork`, not USB. `devicectl device info audio`
reports that this device does not support its Audio Output Device Selection
capability, so it did not provide the active Bluetooth/CarPlay route. The
physical endpoint comparison remains not run.

The targeted physical host UI test also remains unexecuted: its checked-in
manual provisioning profile targets `HostUITests`, while Xcode signs the
runner as `HostUITests.xctrunner`. Switching the target to automatic signing
then exposed that no Apple developer account is configured in this Xcode and
the wildcard profile does not contain the installed API-created development
certificate. The test stopped at signing and did not change the installed
build. Resolve the runner profile/account before claiming on-device UI test
coverage.

After the build-35 install, the standalone player help was updated to explain
that CarPlay/Bluetooth output works for audio played by Sonance, while a source
app's rejection of “EffectDeck Audio” means no source samples reached Sonance.
Xcode 27.2 rebuilt the combined host for `generic/platform=iOS` from the current
branch; the signed app's bundle ID is
`com.isaiahdupree.SonanceEQ.iOSPrototype`, version 0.2.0 (35), and
`codesign --verify --deep --strict` passed. The built `SonanceEQPlayer` framework
contains the updated CarPlay guidance. A build targeting the exact iPhone 15
timed out waiting for the device, and `devicectl` now reports it unavailable
with no USB iPhone in `system_profiler`; therefore this updated build has not
been installed. No new audio or UI test ran in this build pass. The signed
installable app is at
`/tmp/SonanceEQHostDeviceDerivedData/Build/Products/Debug-iphoneos/SonanceEQHost.app`.
