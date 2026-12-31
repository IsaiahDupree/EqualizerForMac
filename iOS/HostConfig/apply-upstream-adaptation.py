#!/usr/bin/env python3
"""Apply Sonance EQ identity and compatibility changes to the pinned host source tree."""
from pathlib import Path
import plistlib
import re
import shutil

root = Path(__file__).resolve().parents[1] / "Vendor" / "EffectDeck"
host_config = Path(__file__).resolve().parent
# Use the real PiP state for the editor's fallback. A selected meter is
# only a request and can remain selected even when iOS refused to open.
pip = root / "Sources/EffeTuneLive/Views/PiPVisualizer.swift"
pip_source = pip.read_text()
if "var sonanceVisible:" not in pip_source:
    pip_source = pip_source.replace(
        "    private var controller: AVPictureInPictureController?",
        "    private var controller: AVPictureInPictureController?\n"
        "    var sonanceVisible: Bool { controller?.isPictureInPictureActive == true }", 1)
    pip_source = pip_source.replace(
        "        Task { @MainActor in ETPiPVisualizer.shared.starting = false }",
        """        Task { @MainActor in
            let pip = ETPiPVisualizer.shared
            pip.starting = false
            if pip.selected == nil { pip.stop() }
        }""", 1)
if "var sonanceVisible:" not in pip_source or "if pip.selected == nil { pip.stop() }" not in pip_source:
    raise SystemExit("Could not expose Mini Meters presentation state")
# Only a deliberately selected visualizer should follow the user out of
# Sonance. Keep the original sample-buffer renderer, timer and tap cursor.
for before, after in (
    ("    @Published private(set) var selected: Int32?",
     """    @Published private(set) var selected: Int32? {
        didSet { controller?.canStartPictureInPictureAutomaticallyFromInline = selected != nil }
    }"""),
    ("            made.requiresLinearPlayback = true",
     """            made.requiresLinearPlayback = true
            made.canStartPictureInPictureAutomaticallyFromInline = selected != nil"""),
    ("            if pip.selected == nil { pip.stop() }",
     """            if pip.selected == nil { pip.stop() }
            else if let selected = pip.selected, pip.point == nil {
                // An automatic start can follow an earlier failed manual start.
                pip.start(point: selected)
            }"""),
    ("        if output.isReadyForMoreMediaData { output.enqueue(sample) }",
     """        if output.requiresFlushToResumeDecoding { output.flush() }
        if output.isReadyForMoreMediaData { output.enqueue(sample) }"""),
):
    if after not in pip_source:
        if pip_source.count(before) != 1:
            raise SystemExit(f"Cannot adapt Mini Meters for the app switch at {before}")
        pip_source = pip_source.replace(before, after, 1)
pip.write_text(pip_source)
shutil.copytree(
    host_config / "SonanceEQIcon.appiconset",
    root / "Sources/EffeTuneLive/Assets.xcassets/SonanceEQIcon.appiconset",
    dirs_exist_ok=True,
)
(root / "Sources/EffeTuneLive/Audio/ETRouteChangeHistory.swift").write_text(
    (host_config / "ETRouteChangeHistory.swift").read_text(encoding="utf-8"), encoding="utf-8")
(root / "Tests/Unit/ETRouteChangeHistoryTests.swift").write_text(
    (host_config / "ETRouteChangeHistoryTests.swift").read_text(encoding="utf-8"), encoding="utf-8")
# Keep both ends on a Sonance-only port. Do not fall back to EffectDeck's
# listener when the two apps are installed together.
route_port = 47131
changes = {
    root / "Sources/Shared/LocalLink.h": {
        '#define ET_LINK_PORT 47101': f'#define ET_LINK_PORT {route_port}',
    },
    root / "Sources/Shared/LocalLink.m": {
        '    int _fd;': '    _Atomic int _fd;',
        'os_log_create("ai.nemut.effetune", "link")':
        'os_log_create("com.isaiahdupree.SonanceEQ.iOSPrototype", "link")',
    },
    root / "Sources/Extension/EffeTuneDriver.m": {
        'CFSTR("ai.nemut.effetune.model")': 'CFSTR("com.isaiahdupree.SonanceEQ.iOSPrototype.model")',
        'os_log_create("ai.nemut.effetune", "driver")':
        'os_log_create("com.isaiahdupree.SonanceEQ.iOSPrototype", "driver")',
    },
    root / "Sources/Extension/Info.plist": {
        "<string>EffectDeck Audio</string>": "<string>Sonance EQ Audio</string>",
    },
    root / "Sources/Shared/ETNames.h": {
        '#define ET_NAME_STEM "EffectDeck"': '#define ET_NAME_STEM "Sonance EQ"',
        '#define ET_ROUTE_NAME "EffectDeck"': '#define ET_ROUTE_NAME "Sonance EQ"',
        '#define ET_DRIVER_NAME "EffectDeck"': '#define ET_DRIVER_NAME "Sonance EQ"',
        '#define ET_MANUFACTURER "nemut.ai"': '#define ET_MANUFACTURER "IsDp"',
    },
    root / "Sources/EffeTuneLive/Audio/AudioSessionRules.swift": {
        'static let nameStem = "EffectDeck"': 'static let nameStem = "Sonance EQ"',
    },
    root / "Sources/EffeTuneLive/Audio/NowPlayingMode.swift": {
        'static let title = "EffectDeck"': 'static let title = "Sonance EQ"',
    },
    root / "Sources/EffeTuneLive/Views/StatusReadings.swift": {
        '// **ConnectBanner と同じ字にする。**同じ「まだ音が来ていない」間に出る。':
        '// 受信側では、未選択と非対応プレイヤーを区別できない。ここでは\n'
        '        // 「No audio」を明示し、iOS が iPhone/CarPlay へ戻した場合の回復策も出す。',
        'return "Pick EffectDeck as the output in Control Center."':
        'return "No audio is reaching Sonance EQ. If the player says it does not support EffectDeck Audio or Sonance EQ Audio, it cannot send audio to that route. Choose CarPlay directly for car audio, or use a compatible player or local file for EQ. If audio switches back without that message, tap Help."',
        'return "Pick Sonance EQ as the output in Control Center."':
        'return "No audio is reaching Sonance EQ. If the player says it does not support EffectDeck Audio or Sonance EQ Audio, it cannot send audio to that route. Choose CarPlay directly for car audio, or use a compatible player or local file for EQ. If audio switches back without that message, tap Help."',
        'title: "Output is set to EffectDeck"':
        'title: "Output is set to Sonance EQ"',
        'var out = ["EffectDeck \\(version) diagnostics", device, ""]':
        'var out = ["Sonance EQ \\(version) diagnostics", device, ""]',
    },
    root / "Sources/EffeTuneLive/Views/BackupSection.swift": {
        'defaultFilename: "EffectDeck Presets"':
        'defaultFilename: "Sonance EQ Presets"',
    },
    root / "Sources/EffeTuneLive/Views/SettingsView.swift": {
        'Data on this device was erased. EffectDeck will erase its iCloud copy the next time it starts.':
        'Data on this device was erased. Sonance EQ will erase its iCloud copy the next time it starts.',
        'This app is a separate project by \\\n                 nemut.ai. It is not affiliated with, endorsed by, or supported by \\\n                 EffeTune or its author. \\\n                 [Privacy policy](https://effectdeck.nemut.ai/privacy)':
        'Sonance EQ includes components from the EffectDeck project by nemut.ai. \\\n                 It is a separate app and is not affiliated with, endorsed by, or supported by \\\n                 EffeTune or its author. \\\n                 [Privacy policy](https://isaiahdupree.github.io/sonance-apps/privacy/)',
        '            ETReportDestinationButton(title: "Ask on Discord", detail: "EffectDeck Base") {\n                URL(string: "https://fxdb.nemut.ai")\n            }\n            ETReportDestinationButton(title: "Ask on Twitter", detail: "@ainemut") {\n                URL(string: "https://twitter.com/ainemut")\n            }':
        '            // Sonance support is available from Report a problem above.',
        '                ETReportDestinationButton(title: "Open an issue", detail: "GitHub") {\n                    ETReportLink.github(ETDiagnostics.current(io: io, dsp: dsp, prefs: prefs).text)\n                }\n                ETReportDestinationButton(title: "Email", detail: "support@nemut.ai") {':
        '                ETReportDestinationButton(title: "Email", detail: "isaiahdupree33@gmail.com") {',
        'URL(string: "mailto:support@nemut.ai"': 'URL(string: "mailto:isaiahdupree33@gmail.com"',
        '+ "?subject=" + encode("EffectDeck")': '+ "?subject=" + encode("Sonance EQ support")',
    },
    root / "Sources/EffeTuneLive/Views/PipelineView.swift": {
        'Image(systemName: restartNeeded ? "exclamationmark.triangle.fill" : "airplayaudio")':
        'Image(systemName: (restartNeeded || routeFallback || routeReturnedFromSonanceEQ || routeChangeBurst) ? "exclamationmark.triangle.fill" : "airplayaudio")',
        '.foregroundStyle(restartNeeded ? AnyShapeStyle(Color.red) : AnyShapeStyle(.tint))':
        '.foregroundStyle(restartNeeded ? AnyShapeStyle(Color.red) : (routeFallback || routeReturnedFromSonanceEQ || routeChangeBurst) ? AnyShapeStyle(Color.orange) : AnyShapeStyle(.tint))',
        '.foregroundStyle(restartNeeded ? Color.red : Color.primary)':
        '.foregroundStyle(restartNeeded ? Color.red : (routeFallback || routeReturnedFromSonanceEQ || routeChangeBurst) ? Color.orange : Color.primary)',
    },
    root / "Sources/Extension/EffeTuneLiveExtension.swift": {
        # Discovery and driver publication use the same stable device identity.
        'static let deviceUUID = UUID(uuidString: "6E656D75-7400-4E00-A000-000000000001")!':
        'static let deviceUUID = UUID(uuidString: "B3AC3E06-976F-4182-9299-BA8B72D6D35C")!',
        'port: NWEndpoint.Port(rawValue: UInt16(ET_LINK_PORT)) ?? 47101':
        f'port: NWEndpoint.Port(rawValue: UInt16(ET_LINK_PORT)) ?? {route_port}',
        'Logger(subsystem: "ai.nemut.effetune", category: "extension")':
        'Logger(subsystem: "com.isaiahdupree.SonanceEQ.iOSPrototype", category: "extension")',
        'let kProtocolID = "media-device-protocol.ai.nemut.effetune"':
        'let kProtocolID = "media-device-protocol.com.isaiahdupree.SonanceEQ.iOSPrototype"',
        'import Foundation\nimport MediaDevice':
        'import Foundation\nimport ExtensionFoundation\nimport MediaDevice',
        '            self?.reportStatus()':
        '            Task { @MainActor [weak self] in self?.reportStatus() }',
    },
    root / "Sources/EffeTuneLive/DSP/ETShareInbox.swift": {
        'static let group = "group.ai.nemut.effetune"':
        'static let group = "group.com.isaiahdupree.SonanceEQ"',
    },
    root / "Sources/ShareExtension/ShareViewController.swift": {
        '.navigationTitle("EffectDeck")': '.navigationTitle("Sonance EQ")',
    },
    root / "Sources/EffeTuneLive/Views/ConnectionTipsView.swift": {
        '    let ja: Copy\n    var id: Int { issue }':
        '    let ja: Copy\n    var referenceURL: URL? = nil\n    var id: Int { issue }',
        '    var url: URL { URL(string: "https://github.com/satomasahiro2005/EffectDeck/issues/\\(issue)")! }':
        '    var url: URL { referenceURL ?? URL(string: "https://github.com/satomasahiro2005/EffectDeck/issues/\\(issue)")! }',
        '"Restart EffectDeck."': '"Restart Sonance EQ."',
        '"EffectDeckを再起動する"': '"Sonance EQを再起動する"',
        'cannot connect to EffectDeck': 'cannot connect to Sonance EQ',
        'connection to EffectDeck.': 'connection to Sonance EQ.',
        'EffectDeckに接続できない': 'Sonance EQに接続できない',
        'EffectDeckへの接続が拒否': 'Sonance EQへの接続が拒否',
        'Spotify, then connect to EffectDeck again.':
            'Spotify, then connect to Sonance EQ again.',
        'Spotifyを再起動してから、もう一度EffectDeckに接続してください。':
            'Spotifyを再起動してから、もう一度Sonance EQに接続してください。',
        'may disconnect EffectDeck': 'may disconnect Sonance EQ',
        'YouTube, then connect to EffectDeck again.':
            'YouTube, then connect to Sonance EQ again.',
        'to EffectDeck.': 'to Sonance EQ.',
        'EffectDeckとの接続が切れる': 'Sonance EQとの接続が切れる',
        'EffectDeckとの接続を解除': 'Sonance EQとの接続を解除',
        'もう一度EffectDeckに接続してください。':
            'もう一度Sonance EQに接続してください。',
        'static let linkLabel = (en: "Details (GitHub)", ja: "詳細（GitHub・英語）")':
            'static let linkLabel = (en: "Reference", ja: "参考情報")',
        '                        why: "YouTubeの再生状態によっては、iOSがSonance EQとの接続を解除することがあります。")),\n    ]\n}':
            '                        why: "YouTubeの再生状態によっては、iOSがSonance EQとの接続を解除することがあります。")),\n'
            '        ETTip(issue: 5,\n'
            '              en: .init(title: "A player says it does not support EffectDeck Audio or Sonance EQ Audio",\n'
            '                        act: "Choose CarPlay directly to restore car audio, or play a local file in Sonance EQ. For streaming EQ, use a player that supports the Sonance EQ route.",\n'
            '                        why: "A player must support Apple\'s AVSystemRouting API to send audio to the selected route. Sonance EQ cannot make another app accept an unsupported route, so iOS may return playback to iPhone or CarPlay."),\n'
            '              ja: .init(title: "プレイヤーに「EffectDeck Audio」または「Sonance EQ Audio」はサポートされていませんと表示される",\n'
            '                        act: "車の音声を戻すにはCarPlayを直接選ぶか、Sonance EQでローカルファイルを再生してください。ストリーミング音声は、Sonance EQルートに対応したプレイヤーをお使いください。",\n'
            '                        why: "iOSがこのルートへ音声を送るには、プレイヤー側がAppleのAVSystemRouting APIに対応している必要があります。非対応のプレイヤーからSonance EQが音声を取り出すことはできないため、iOSがiPhoneやCarPlayへ戻す場合があります。"),\n'
            '              referenceURL: URL(string: "https://developer.apple.com/documentation/MediaDevice/creating-a-media-device-extension")),\n    ]\n}',
    },
}
for path, replacements in changes.items():
    source = path.read_text()
    for old, new in replacements.items():
        if old in source:
            source = source.replace(old, new)
    pipeline_route_warning = (
        path.name == "PipelineView.swift"
        and "let routeWarning =" in source
        and "carAudioEQBounce" in source
        and 'Image(systemName: (restartNeeded || routeWarning) ? "exclamationmark.triangle.fill" : "airplayaudio")' in source
        and "routeWarning ? AnyShapeStyle(Color.orange)" in source
        and "routeWarning ? Color.orange" in source
    )
    for expected in replacements.values():
        if expected not in source and not pipeline_route_warning and not (
            path.name == "PipelineView.swift" and
            expected.replace("routeChangeBurst", "routeChangeBurst || carAudioSpeakerBounce") in source
        ):
            raise SystemExit(f"Expected upstream adaptation missing: {path}: {expected}")
    path.write_text(source)

# The system may reactivate the same process during the upstream two-second
# shutdown delay. Scope all delayed work to the current activation.
extension = root / "Sources/Extension/EffeTuneLiveExtension.swift"
ext_source = extension.read_text()


def replace_section(source, begin, end, replacement):
    start = source.index(begin)
    return source[:start] + replacement + source[source.index(end, start):]


# The route remembers the selected level in its own preferences so a new
# extension process cannot silently jump from a low level back to unity.
privacy = root / "Sources/Extension/PrivacyInfo.xcprivacy"
manifest = plistlib.loads(privacy.read_bytes())
access = manifest["NSPrivacyAccessedAPITypes"]
defaults = "NSPrivacyAccessedAPICategoryUserDefaults"
if not any(entry["NSPrivacyAccessedAPIType"] == defaults for entry in access):
    access.append({"NSPrivacyAccessedAPIType": defaults, "NSPrivacyAccessedAPITypeReasons": ["CA92.1"]})
    privacy.write_bytes(plistlib.dumps(manifest, sort_keys=False))

# The upstream device advertises no volume control. Its old mute path
# cleared the driver's buffer only AFTER it had been forwarded to the host.
driver = root / "Sources/Extension/EffeTuneDriver.m"
source = driver.read_text()
if 'SonanceApplyRouteGain(' not in source:
    source = replace_section(source, 'static float   gVolume', '// ----', '''#import "SonanceRouteGain.h"
static _Atomic(float) gVolume = 1.0f;
static _Atomic(bool) gMuted = false;
static _Atomic(float) gPreviousGain = 0;

''')
    source = replace_section(source, '        const float *interleaved = (const float *)ioMainBuffer;',
                             '    return noErr;', '''        float level = atomic_load_explicit(&gVolume, memory_order_relaxed);
        bool muted = atomic_load_explicit(&gMuted, memory_order_relaxed);
        float previous = atomic_exchange_explicit(&gPreviousGain, muted ? 0 : level, memory_order_relaxed);
        SonanceApplyRouteGain(ioMainBuffer, frames, kChannelCount, previous, level, muted);
        const float *planes[1] = { ioMainBuffer };
        h(planes, kChannelCount, frames,
          cycle ? cycle->mOutputTime.mHostTime : 0);
    }
''')
    source = source.replace('gVolume = v;', 'gVolume = SonanceRouteLevel(v);')
    driver.write_text(source)

# Stop the previous sender before a new activation can reuse the socket.
# A link may be idle at zero volume, so also check for EOF without writing.
link_header = root / "Sources/Shared/LocalLink.h"
link = root / "Sources/Shared/LocalLink.m"
source = link.read_text()
if 'sonanceCheckPeer' not in source:
    source = source.replace('    BOOL _running;', '    _Atomic bool _running;')
    source = source.replace('    dispatch_async(_q, ^{ [self dropConnection]; });',
                            '    dispatch_sync(_q, ^{ [self dropConnection]; });')
    source = source.replace('- (void)dropConnection {', '''- (void)sonanceCheckPeer {
    dispatch_async(_q, ^{
        if (self->_fd < 0) return;
        char byte;
        ssize_t n = recv(self->_fd, &byte, 1, MSG_PEEK | MSG_DONTWAIT);
        if (n == 0 || (n < 0 && errno != EAGAIN && errno != EWOULDBLOCK && errno != EINTR))
            [self dropConnection];
    });
}

- (void)dropConnection {''', 1)
    # A new peer has its own sample boundary, even on a reselect between
    # two UI ticks. Never drain the previous peer's jitter buffer into it.
    source = source.replace('    int _peerFd;', '    _Atomic int _peerFd;')
    source = source.replace('    uint64_t _receivedAtAccept;', '    _Atomic uint64_t _peerStartSample;')
    source = source.replace('    _peerFd = c;',
                            '    _peerStartSample = atomic_load(&_w);\n    _peerFd = c;')
    source = source.replace('    _receivedAtAccept = _receivedFrames;', '')
    source = source.replace('- (BOOL)hasPeer   { return _peerFd >= 0; }', '''- (BOOL)hasPeer   { return _peerFd >= 0; }
- (uint64_t)sonancePeerFrames {
    if (_peerFd < 0) return 0;
    uint64_t base = _peerStartSample, w = atomic_load(&_w);
    return w > base ? (w - base) / 2 : 0;
}''')
    source = replace_section(source, '    uint64_t total = _receivedFrames, base = _receivedAtAccept;',
                             '    uint32_t got = ETLinkJitterRead', '''    uint64_t start = _peerStartSample;
    if (_peerFd < 0 || w <= start) {
        memset(out, 0, (size_t)frames * 2 * sizeof(float));
        _r = w;
        return 0;
    }
    if (r < start) r = start;
    uint64_t received = (w - start) / 2;
''')
    for expected in ('dispatch_sync(_q, ^{ [self dropConnection]', '_peerStartSample = atomic_load',
                     '- (uint64_t)sonancePeerFrames', '_Atomic int _peerFd;'):
        if expected not in source:
            raise SystemExit(f"Missing receiver adaptation: {expected}")
    link.write_text(source)
header = link_header.read_text()
if 'sonanceCheckPeer' not in header:
    header = header.replace('@interface ETLinkSender : NSObject',
                            '@interface ETLinkSender : NSObject\n- (void)sonanceCheckPeer;')
    header = header.replace('@interface ETLinkReceiver : NSObject',
                            '@interface ETLinkReceiver : NSObject\n@property (nonatomic, readonly) uint64_t sonancePeerFrames;')
    link_header.write_text(header)

# One-way level reports travel between audio packets on the existing link.
# The receiver can display the independent route gain, never change it. An
# older sender simply leaves the value unknown. No work on the audio thread.
def adapt_once(source, before, after):
    if after in source:
        return source
    if source.count(before) != 1:
        raise SystemExit(f"Cannot adapt Sonance at {before}")
    return source.replace(before, after, 1)


codec_header = root / "Sources/Shared/ETLinkCodec.h"
codec = root / "Sources/Shared/ETLinkCodec.c"
codec_header.write_text(adapt_once(codec_header.read_text(), '#define ET_LINK_MAGIC ',
    '#define SONANCE_LEVEL_MAGIC 0x534f4e4c564c3031ull\n#define ET_LINK_MAGIC '))
codec.write_text(adapt_once(codec.read_text(), '        if (magic != ET_LINK_MAGIC',
    """        // Separate 12-byte control record. Audio packets always have count > 0.
        if (magic == SONANCE_LEVEL_MAGIC && count <= 101) {
            if (onChunk) onChunk(ctx, buf + off + 8, 0);
            off += ET_LINK_HDR_BYTES;
            continue;
        }
        if (magic != ET_LINK_MAGIC"""))
header = adapt_once(link_header.read_text(), '- (void)sonanceCheckPeer;',
    """- (void)sonanceCheckPeer;
@property (atomic) int32_t sonanceRoutePercent; // 0...100, 101 muted""")
header = adapt_once(header, '@property (nonatomic, readonly) uint64_t sonancePeerFrames;',
    """@property (nonatomic, readonly) uint64_t sonancePeerFrames;
@property (atomic, readonly) int32_t sonanceRoutePercent; // -1 when unknown""")
header = adapt_once(header, '@interface ETLinkReceiver : NSObject',
                    '@interface ETLinkReceiver : NSObject\n- (void)sonanceCheckListener;')
link_header.write_text(header)
source = link.read_text()
for before, after in (
    ('    uint32_t _txSamples;', '    uint32_t _txSamples;\n    int32_t _reportedLevel;'),
    ('    _fd = fd;', '    _fd = fd;\n    _reportedLevel = -1;'),
    ('    uint32_t n;\n    while ((n = ETLinkEncodeNext',
     """    int32_t level = self.sonanceRoutePercent;
    if (level >= 0 && level <= 101 && level != _reportedLevel) {
        const uint64_t tag = SONANCE_LEVEL_MAGIC;
        memcpy(_txBuf, &tag, sizeof(tag));
        memcpy(_txBuf + 8, &level, sizeof(level));
        _txOff = _txSamples = 0;
        _txLen = ET_LINK_HDR_BYTES;
        _reportedLevel = level;
        if (![self flushPending]) return;
    }
    uint32_t n;
    while ((n = ETLinkEncodeNext"""),
    ('    _Atomic uint64_t _peerStartSample;',
     '    _Atomic uint64_t _peerStartSample;\n    _Atomic int32_t _peerLevel;'),
    ('    _peerStartSample = atomic_load(&_w);',
     '    _peerLevel = -1;\n    _peerStartSample = atomic_load(&_w);'),
    ('- (uint64_t)sonancePeerFrames {',
     '- (int32_t)sonanceRoutePercent { return _peerFd < 0 ? -1 : _peerLevel; }\n- (uint64_t)sonancePeerFrames {'),
    ('    [(__bridge ETLinkReceiver *)ctx writeSamples:payload count:count];',
     """    ETLinkReceiver *receiver = (__bridge ETLinkReceiver *)ctx;
    if (count == 0) {
        int32_t level;
        memcpy(&level, payload, sizeof(level));
        receiver->_peerLevel = level;
        return;
    }
    [receiver writeSamples:payload count:count];"""),
    ('        _ring = calloc(ET_LINK_SEND_RING_SAMPLES, sizeof(float));',
     '        _sonanceRoutePercent = -1;\n        _ring = calloc(ET_LINK_SEND_RING_SAMPLES, sizeof(float));'),
    # A successful connect() can sit in the kernel's backlog with no
    # receiver running. Require a one-byte reply on this socket before
    # reporting readiness or forwarding any audio. This is not authentication.
    ('#define TX_WAIT_NS ', '#define SONANCE_READY 0x61\n#define TX_WAIT_NS '),
    # An unserviced full listen queue must never block the serial sender
    # queue: stop() drains that queue synchronously on deselection.
    ('    if (connect(fd, (struct sockaddr *)&a, sizeof(a)) != 0) {',
     '''    int flags = fcntl(fd, F_GETFL, 0);
    if (flags < 0 || fcntl(fd, F_SETFL, flags | O_NONBLOCK) < 0 ||
        (connect(fd, (struct sockaddr *)&a, sizeof(a)) != 0 && errno != EINPROGRESS)) {'''),
    ('    int32_t _reportedLevel;', '    int32_t _reportedLevel;\n    uint64_t _ackDeadline;'),
    ('    ETLinkTimerWait,', '    ETLinkTimerConfirm,\n    ETLinkTimerWait,'),
    ('    ETLinkTimerMode mode = (_fd < 0) ? ETLinkTimerWait',
     '''    ETLinkTimerMode mode = (_fd < 0) ? ETLinkTimerWait
             : !_live ? ETLinkTimerConfirm'''),
    ('    if (mode == ETLinkTimerLive) {',
     '''    if (mode == ETLinkTimerConfirm) {
        dispatch_source_set_timer(t, dispatch_time(DISPATCH_TIME_NOW, 10 * NSEC_PER_MSEC),
                                  20 * NSEC_PER_MSEC, 2 * NSEC_PER_MSEC);
    } else if (mode == ETLinkTimerLive) {'''),
    ('        [self ensureConnected];\n        if (_fd < 0) return;',
     '''        [self ensureConnected];
        if (_fd < 0) return;
        _ackDeadline = clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW) + NSEC_PER_SEC;
    }
    if (!_live) {
        uint8_t reply;
        ssize_t n = recv(_fd, &reply, sizeof(reply), MSG_DONTWAIT);
        if (n < 0 && (errno == EAGAIN || errno == EWOULDBLOCK || errno == EINTR || errno == ENOTCONN)
            && clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW) < _ackDeadline) {
            [self retimePump];
            return;
        }
        if (n != 1 || reply != SONANCE_READY) {
            [self dropConnection];
            return;
        }
        _r = atomic_load(&_w); // discard samples from before this acknowledgement'''),
    ('    _peerLevel = -1;\n    _peerStartSample = atomic_load(&_w);',
     '''    int suppressPipe = 1;
    const uint8_t ready = SONANCE_READY;
    if (setsockopt(c, SOL_SOCKET, SO_NOSIGPIPE, &suppressPipe, sizeof(suppressPipe)) != 0
        || send(c, &ready, sizeof(ready), MSG_DONTWAIT) != sizeof(ready)) {
        close(c);
        if (_probeSrc) dispatch_source_set_timer(_probeSrc, dispatch_time(DISPATCH_TIME_NOW, RX_PROBE_NS),
                                                 RX_PROBE_NS, RX_PROBE_LEEWAY_NS);
        return;
    }
    _peerLevel = -1;
    _peerStartSample = atomic_load(&_w);'''),
    ('- (void)checkListener {', '''- (void)sonanceCheckListener {
    dispatch_async(_q, ^{ [self checkListener]; });
}

- (void)checkListener {'''),
    ('    int _listenFd;', '    _Atomic int _listenFd;'),
):
    source = adapt_once(source, before, after)
source = replace_section(source, '- (BOOL)connected {', '- (void)start {',
                         '- (BOOL)connected { return atomic_load_explicit(&_live, memory_order_acquire); }\n\n')
source = source.replace('    int fl = fcntl(fd, F_GETFL, 0);\n    fcntl(fd, F_SETFL, fl | O_NONBLOCK);\n    _fd = fd;',
                        '    _fd = fd;')
source = source.replace('ET connect 成功 port=%d', 'Sonance awaiting receiver reply on port=%d')
link.write_text(source)

ext_source = replace_section(ext_source, '            deviceType: .hifiSpeaker,', '            requiredNetworkEndpoints:', '''            deviceType: .hifiSpeaker,
            volumeControl: .absolute,
            canMute: true,
''')
ext_source = replace_section(ext_source, '    func setVolume(', '    func startSession(',
    '''    func setVolume(_ volume: Float, for device: MediaOutputDevice) {
        guard device.id == Self.deviceUUID, volume.isFinite else { return }
        let level = min(1, max(0, volume))
        EffeTuneDriver.shared.volume = level
        if level > 0 { EffeTuneDriver.shared.muted = false }
        UserDefaults.standard.set(level, forKey: Self.levelKey)
        reportRouteLevel()
    }

    func volume(for device: MediaOutputDevice) -> Float {
        UserDefaults.standard.object(forKey: Self.levelKey) as? Float ?? 1
    }

    func changeVolume(by increments: Int, for device: MediaOutputDevice) {
        setVolume(volume(for: device) + Float(increments) / 16, for: device)
    }

    func muteDevice(_ device: MediaOutputDevice) {
        guard device.id == Self.deviceUUID else { return }
        EffeTuneDriver.shared.muted = true
        reportRouteLevel()
    }

    func isDeviceMuted(_ device: MediaOutputDevice) -> Bool { EffeTuneDriver.shared.muted }

''')

ext_source = replace_section(ext_source, '    private static let quitGrace:', '    /// デバイスの id。',
    '''    private static let quitGrace: TimeInterval = 2
    private static let levelKey = "sonance.route.volume"
    private func reportRouteLevel() {
        let driver = EffeTuneDriver.shared
        ETLinkSender.shared.sonanceRoutePercent = driver.muted ? 101 : Int32((driver.volume * 100).rounded(.up))
    }

    private var receiverWatch: Task<Void, Never>?
    private var lifetime = RouteLifetime()
    private var shutdown: DispatchWorkItem?
    private var activation: Task<Void, Never>?
    private var published = false

    private func watchReceiver(_ session: MediaOutputSession) {
        receiverWatch?.cancel()
        let ticket = lifetime.generation
        _ = lifetime.receiverExpired(connected: true, now: ProcessInfo.processInfo.systemUptime)
        receiverWatch = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: .milliseconds(500)) } catch { return }
                guard let self, self.lifetime.generation == ticket, !Task.isCancelled else { return }
                let sender = ETLinkSender.shared
                sender.sonanceCheckPeer()
                if self.lifetime.receiverExpired(connected: sender.connected,
                                                 now: ProcessInfo.processInfo.systemUptime) {
                    log.error("Lost Sonance receiver during audio delivery")
                    self.retire(session)
                    self.routingManager.sessionFailed(session, error: MediaDeviceError(.connectionFailed))
                    return
                }
            }
        }
    }

    private func stopLink() {
        receiverWatch?.cancel()
        receiverWatch = nil
        activation?.cancel()
        activation = nil
        senderStopWork?.cancel()
        senderStopWork = nil
        reportTimer?.invalidate()
        reportTimer = nil
        EffeTuneDriver.shared.stopCapture()
        ETLinkSender.shared.stop()
    }

    private func retire(_ session: MediaOutputSession) {
        guard lifetime.end(session.id) else { return }
        stopLink()
        if published { EffeTuneDriver.shared.unpublish() }
        published = false
        let ticket = lifetime.generation
        let work = DispatchWorkItem { [weak self] in
            guard self?.lifetime.canShutDown(ticket) == true else { return }
            exit(0)
        }
        shutdown = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.quitGrace, execute: work)
    }

''')
ext_source = replace_section(ext_source, '    func activateDevice(', '    func connectUsingPairingCode(',
    '''    func activateDevice(_ device: MediaOutputDevice,
                        session: MediaOutputSession,
                        for deviceFeatures: MediaOutputDevice.Capabilities) {
        shutdown?.cancel()
        shutdown = nil
        // An overlapping selection needs its own acknowledgement. A stopped
        // session must not lend the next one its socket or pending audio.
        if lifetime.sessionID != nil { stopLink() }
        let ticket = lifetime.begin(session.id)
        EffeTuneDriver.shared.volume = volume(for: device)
        reportRouteLevel()
        let start = ProcessInfo.processInfo.systemUptime
        ETLinkSender.shared.start()
        activation = Task { @MainActor [weak self] in
            while let self, !Task.isCancelled {
                let elapsed = ProcessInfo.processInfo.systemUptime - start
                switch self.lifetime.activation(ticket, acknowledged: ETLinkSender.shared.connected,
                                                elapsed: elapsed) {
                case .superseded: return
                case .wait:
                    do { try await Task.sleep(for: .milliseconds(20)) } catch { return }
                case .ready:
                    log.notice("Sonance receiver acknowledged after \\(Int(elapsed * 1000)) ms")
                    self.routingManager.activatedDevice(device, session: session)
                    return
                case .expired:
                    log.error("No Sonance receiver acknowledgement before timeout")
                    self.retire(session)
                    self.routingManager.failedToActivateDevice(device, session: session,
                                                               error: MediaDeviceError(.connectionFailed))
                    return
                }
            }
        }
    }

''')
ext_source = replace_section(ext_source, '    func deactivateDevice(', '    func setVolume(',
    '''    func deactivateDevice(_ device: MediaOutputDevice, session: MediaOutputSession) {
        guard lifetime.sessionID == session.id else { return }
        log.notice("Sonance deactivated. Driver published: \\(self.published), delivery active: \\(self.lifetime.delivering)")
        retire(session)
    }

''')
ext_source = replace_section(ext_source, '    func startRealtimeSampleDelivery(',
                             '        senderStopWork?.cancel()', '''    func startRealtimeSampleDelivery(session: MediaOutputSession) {
        guard lifetime.setDelivery(true, for: session.id) else { return }
        // Apple's real-time delivery callback is the driver publication
        // point. Never register during a receiver timeout or twice on resume.
        if !published {
            let result = EffeTuneDriver.shared.publish(withDeviceUID: Self.deviceUUID.uuidString)
            guard result == noErr else {
                log.error("Driver registration failed with status \\(result)")
                retire(session)
                routingManager.sessionFailed(session, error: MediaDeviceError(.connectionFailed))
                return
            }
            published = true
        }
        log.notice("Sonance realtime delivery started")
        watchReceiver(session)
''')
ext_source = replace_section(ext_source, '    func stopRealtimeSampleDelivery(',
                             '        senderStopWork = work', '''    func stopRealtimeSampleDelivery(session: MediaOutputSession) {
        guard lifetime.setDelivery(false, for: session.id) else { return }
        receiverWatch?.cancel()
        reportTimer?.invalidate()
        reportTimer = nil
        EffeTuneDriver.shared.stopCapture()
        senderStopWork?.cancel()
        let ticket = lifetime.deliveryGeneration
        let work = DispatchWorkItem { [weak self] in
            guard self?.lifetime.canStopSender(ticket) == true else { return }
            ETLinkSender.shared.stop()
        }
''')
extension.write_text(ext_source)

# Keep upstream logic tests aligned with the app's brand while preserving the
# same route-name, case-folding, containment, and user-copy assertions.
test_changes = {
    root / "Tests/Unit/FeedbackLoopTests.swift": {
        'XCTAssertTrue(ETAudioSessionRules.isOwnDevice(portName: "EffectDeck"))':
        'XCTAssertTrue(ETAudioSessionRules.isOwnDevice(portName: ETAudioSessionRules.nameStem))',
        '        XCTAssertTrue(ETAudioSessionRules.isOwnDevice(portName: "effectdeck"))\n'
        '        XCTAssertTrue(ETAudioSessionRules.isOwnDevice(portName: "EFFECTDECK"))\n'
        '        XCTAssertTrue(ETAudioSessionRules.isOwnDevice(portName: "eFfEcTdEcK"))':
        '        let stem = ETAudioSessionRules.nameStem\n'
        '        let mixedCase = String(stem.enumerated().map { index, character in\n'
        '            index.isMultiple(of: 2) ? String(character).lowercased() : String(character).uppercased()\n'
        '        }.joined())\n'
        '        XCTAssertTrue(ETAudioSessionRules.isOwnDevice(portName: stem.lowercased()))\n'
        '        XCTAssertTrue(ETAudioSessionRules.isOwnDevice(portName: stem.uppercased()))\n'
        '        XCTAssertTrue(ETAudioSessionRules.isOwnDevice(portName: mixedCase))',
        '        XCTAssertTrue(ETAudioSessionRules.isOwnDevice(portName: "EffectDeck (2)"))\n'
        '        XCTAssertTrue(ETAudioSessionRules.isOwnDevice(portName: "iPhone → EffectDeck"))\n'
        '        XCTAssertTrue(ETAudioSessionRules.isOwnDevice(portName: "My EffectDeck Bridge"))':
        '        let stem = ETAudioSessionRules.nameStem\n'
        '        XCTAssertTrue(ETAudioSessionRules.isOwnDevice(portName: "\\(stem) (2)"))\n'
        '        XCTAssertTrue(ETAudioSessionRules.isOwnDevice(portName: "iPhone → \\(stem)"))\n'
        '        XCTAssertTrue(ETAudioSessionRules.isOwnDevice(portName: "My \\(stem) Bridge"))',
    },
    root / "Tests/Unit/NowPlayingModeTests.swift": {
        'XCTAssertEqual(ETNowPlayingText.title, "EffectDeck")':
        'XCTAssertEqual(ETNowPlayingText.title, "Sonance EQ")',
    },
    root / "Tests/Unit/OutputDeviceTests.swift": {
        '        XCTAssertNil(ETOutputDevice.pick([spk, dev(.other, "EffectDeck")]))\n'
        '        XCTAssertNil(ETOutputDevice.pick([dev(.other, "effectdeck")]))\n'
        '        XCTAssertNil(ETOutputDevice.pick([dev(.other, "EffectDeck"), bt]))':
        '        let ownRoute = ETAudioSessionRules.nameStem\n'
        '        XCTAssertNil(ETOutputDevice.pick([spk, dev(.other, ownRoute)]))\n'
        '        XCTAssertNil(ETOutputDevice.pick([dev(.other, ownRoute.lowercased())]))\n'
        '        XCTAssertNil(ETOutputDevice.pick([dev(.other, ownRoute), bt]))',
    },
    root / "Tests/Unit/StatusReadingsTests.swift": {
        '"Pick EffectDeck as the output in Control Center."':
        '"No audio is reaching Sonance EQ. If the player says it does not support EffectDeck Audio or Sonance EQ Audio, it cannot send audio to that route. Choose CarPlay directly for car audio, or use a compatible player or local file for EQ. If audio switches back without that message, tap Help."',
        '"Output is set to EffectDeck"':
        '"Output is set to Sonance EQ"',
        'EffectDeck 2.9.0 (5) diagnostics':
        'Sonance EQ 2.9.0 (5) diagnostics',
    },
}
for path, replacements in test_changes.items():
    source = path.read_text()
    for old, new in replacements.items():
        if old in source:
            source = source.replace(old, new)
        if new not in source:
            raise SystemExit(f"Expected branded test adaptation missing: {path}: {new}")
    path.write_text(source)

# These are structural insertions: their old text remains a substring of the
# inserted text, so keep them separate from global replacements and guard each
# with a unique new-source marker to make repeated project generation safe.
pipeline = root / "Sources/EffeTuneLive/Views/PipelineView.swift"
source = pipeline.read_text()
source = source.replace(
    'Audio left Sonance EQ for \\(currentRoute)',
    'Audio left the EQ route for \\(currentRoute)')
source = source.replace(
    'iOS moved audio away from Sonance EQ to \\(currentRoute). Playback is now outside the EQ chain. If SoundCloud says Sonance EQ Audio is unsupported, keep CarPlay selected; that player cannot send audio to this route. With a compatible source, select Sonance EQ once in Control Center and resume. iOS controls route selection, so Sonance EQ cannot force the route.',
    'iOS moved audio away from the EQ route to \\(currentRoute). Playback is now outside the EQ chain. If the player says EffectDeck Audio or Sonance EQ Audio is unsupported, keep CarPlay selected; that player cannot send audio to this route. With a compatible source, select the EQ route once in Control Center and resume. iOS controls route selection, so Sonance EQ cannot force the route.')
route_title = '        if routeReturnedFromSonanceEQ { return "Audio left the EQ route for \\(currentRoute)" }'
source = source.replace(route_title + '\n' + route_title, route_title)
route_instruction = (
    '        if routeReturnedFromSonanceEQ {\n'
    '            return "iOS moved playback from Sonance EQ to this output; that handoff alone does not mean the EQ is faulty. If the player says EffectDeck Audio or Sonance EQ Audio is unsupported, stop retrying that route. Keep CarPlay selected for car audio (EQ is bypassed), or use a compatible player / local file for EQ. Sonance EQ cannot override iOS route selection."\n'
    '        }')
existing_route_instruction = (
    '        if routeReturnedFromSonanceEQ {\n'
    '            return "Playback is now outside the EQ chain. If the player says EffectDeck Audio or Sonance EQ Audio is unsupported, it rejected the route. Keep CarPlay selected for car audio (EQ is bypassed), or use a compatible player / local file for EQ. Re-selecting the route cannot fix an unsupported source; iOS controls route selection."\n'
    '        }')
source = source.replace(existing_route_instruction, route_instruction)
source = source.replace(route_instruction + '\n' + route_instruction, route_instruction)
source = source.replace(
    '            let transition = lastRouteChange.isEmpty ? "Current output: \\(currentRoute)." : "Last route change: \\(lastRouteChange)."\n'
    '            return "\\(transition) Playback is now outside the EQ chain. If the player says EffectDeck Audio or Sonance EQ Audio is unsupported, it rejected the route; keep CarPlay selected for car audio or use a compatible player / local file in Sonance EQ. Re-selecting the route cannot fix an unsupported source. iOS controls route selection, so Sonance EQ cannot force the route."',
    '            return "Playback is now outside the EQ chain. If the player says EffectDeck Audio or Sonance EQ Audio is unsupported, it rejected the route. Keep CarPlay selected for car audio (EQ is bypassed), or use a compatible player / local file for EQ. Re-selecting the route cannot fix an unsupported source; iOS controls route selection."')
source = source.replace(
    '            return "iOS changed the audio route several times in 30 seconds. Last change: \\(lastRouteChange). Leave the current route selected instead of repeatedly switching. If SoundCloud says this route is unsupported, use CarPlay directly or play a local file in Sonance EQ."',
    '            return "iOS changed the audio route several times in 30 seconds. Leave the current route selected instead of repeatedly switching. For car audio, choose CarPlay directly (EQ is bypassed); for EQ, use a compatible player or local file."')
source = source.replace(
    '            return "iOS changed the audio route several times in 30 seconds. Leave the current route selected instead of repeatedly switching. For car audio, choose CarPlay directly (EQ is bypassed); for EQ, use a compatible player or local file."',
    '            return "iOS changed the audio route several times in 30 seconds. Last change: \\(lastRouteChange). Stop toggling between routes. For car audio, leave CarPlay selected (EQ is bypassed); for EQ, use a compatible player or local file."')
old_route_return = (
    '        if routeReturnedFromSonanceEQ {\n'
    '            return "iOS moved audio away from the EQ route to \\(currentRoute). Playback is now outside the EQ chain. If the player says EffectDeck Audio or Sonance EQ Audio is unsupported, keep CarPlay selected; that player cannot send audio to this route. With a compatible source, select the EQ route once in Control Center and resume. iOS controls route selection, so Sonance EQ cannot force the route."\n'
    '        }\n')
source = source.replace(old_route_return, '')

# Preserve a single route-rejection transition, even when it does not repeat
# enough times to trip the burst detector. This is diagnostic only: iOS owns
# output selection and an incompatible source app cannot be forced onto it.
audio_io = root / "Sources/EffeTuneLive/Audio/AudioIO.swift"
audio_source = audio_io.read_text()
if '@Published var routeReturnedFromSonanceEQ = false' not in audio_source:
    audio_source = audio_source.replace(
        '    @Published var routeFallback = false\n',
        '    @Published var routeFallback = false\n'
        '    /// iOS moved playback away from our route after it had been selected.\n'
        '    @Published var routeReturnedFromSonanceEQ = false\n', 1)
if 'previousWasOwnDevice: Bool' not in audio_source:
    audio_source = audio_source.replace(
        '                let previousIdentity = previousRoute?.outputs\n'
        '                    .map { "\\($0.portType.rawValue):\\($0.uid)" }\n'
        '                    .joined(separator: "|")\n',
        '                let previousIdentity = previousRoute?.outputs\n'
        '                    .map { "\\($0.portType.rawValue):\\($0.uid)" }\n'
        '                    .joined(separator: "|")\n'
        '                let previousRouteName = previousRoute?.outputs\n'
        '                    .map(\\.portName)\n'
        '                    .joined(separator: ", ")\n'
        '                let previousWasOwnDevice = previousRoute?.outputs.contains {\n'
        '                    ETAudioSessionRules.isOwnDevice(portName: $0.portName) ||\n'
        '                        $0.portName.localizedCaseInsensitiveContains("EffectDeck")\n'
        '                } ?? false\n', 1)
    audio_source = audio_source.replace(
        '                    self?.refreshRoute(reason: reason, previousIdentity: previousIdentity)\n',
        '                    self?.refreshRoute(reason: reason, previousIdentity: previousIdentity,\n'
        '                                       previousWasOwnDevice: previousWasOwnDevice,\n'
        '                                       previousRouteName: previousRouteName)\n', 1)
audio_source = audio_source.replace(
    '                let previousWasOwnDevice = previousRoute?.outputs.contains {\n'
    '                    ETAudioSessionRules.isOwnDevice(portName: $0.portName)\n'
    '                } ?? false\n',
    '                let previousWasOwnDevice = previousRoute?.outputs.contains {\n'
    '                    ETAudioSessionRules.isOwnDevice(portName: $0.portName) ||\n'
    '                        $0.portName.localizedCaseInsensitiveContains("EffectDeck")\n'
    '                } ?? false\n', 1)
audio_source = audio_source.replace(
    '    private func refreshRoute(reason: UInt = 99, previousIdentity: String? = nil) {',
    '    private func refreshRoute(reason: UInt = 99, previousIdentity: String? = nil,\n'
    '                              previousWasOwnDevice: Bool = false,\n'
    '                              previousRouteName: String? = nil) {', 1)
if 'routeReturnedFromSonanceEQ = true' not in audio_source:
    audio_source = audio_source.replace(
        '        let nowRoute = outs.isEmpty ? "no output" : names\n',
        '        let nowEQRoute = outs.contains {\n'
        '            ETAudioSessionRules.isOwnDevice(portName: $0.portName) ||\n'
        '                $0.portName.localizedCaseInsensitiveContains("EffectDeck")\n'
        '        }\n'
        '        if nowEQRoute {\n'
        '            routeReturnedFromSonanceEQ = false\n'
        '        } else if reason != 99 && previousWasOwnDevice {\n'
        '            routeReturnedFromSonanceEQ = true\n'
        '        }\n'
        '        let nowLoopback = outs.contains { ETAudioSessionRules.isOwnDevice(portName: $0.portName) }\n'
        '        let nowRoute = outs.isEmpty ? "no output" : names\n', 1)
    audio_source = audio_source.replace(
        '        let nowLoopback = outs.contains { ETAudioSessionRules.isOwnDevice(portName: $0.portName) }\n'
        '        if loopback != nowLoopback { loopback = nowLoopback }',
        '        if loopback != nowLoopback { loopback = nowLoopback }', 1)
audio_io.write_text(audio_source)

if '@State private var outputRoute = "—"' not in source:
    source = source.replace(
        '    @State private var restartNeeded = false\n',
        '    @State private var restartNeeded = false\n    @State private var outputRoute = "—"\n', 1)
if '@State private var routeFallback = false' not in source:
    source = source.replace(
        '    @State private var outputRoute = "—"\n',
        '    @State private var outputRoute = "—"\n    @State private var routeFallback = false\n', 1)
if '@State private var routeReturnedFromSonanceEQ = false' not in source:
    source = source.replace('    @State private var routeFallback = false\n',
                            '    @State private var routeFallback = false\n    @State private var routeReturnedFromSonanceEQ = false\n', 1)
if '@State private var carAudioActive = false' not in source:
    source = source.replace(
        '    @State private var routeFallback = false\n',
        '    @State private var routeFallback = false\n    @State private var carAudioActive = false\n', 1)
if '@State private var lastRouteChange = ""' not in source:
    source = source.replace(
        '    @State private var routeFallback = false\n',
        '    @State private var routeFallback = false\n    @State private var lastRouteChange = ""\n', 1)
if '@State private var routeChangeBurst = false' not in source:
    source = source.replace(
        '    @State private var lastRouteChange = ""\n',
        '    @State private var lastRouteChange = ""\n    @State private var routeChangeBurst = false\n', 1)

if 'outputRoute = io.outputRoute' not in source:
    source = source.replace('            restartNeeded = io.restartNeeded\n',
                            '            restartNeeded = io.restartNeeded\n            outputRoute = io.outputRoute\n', 1)
if 'routeFallback = io.routeFallback' not in source:
    source = source.replace('            outputRoute = io.outputRoute\n',
                            '            outputRoute = io.outputRoute\n            routeFallback = io.routeFallback\n', 1)
if 'routeReturnedFromSonanceEQ = io.routeReturnedFromSonanceEQ' not in source:
    source = source.replace('            routeFallback = io.routeFallback\n',
                            '            routeFallback = io.routeFallback\n            routeReturnedFromSonanceEQ = io.routeReturnedFromSonanceEQ\n', 1)
if 'carAudioActive = io.carAudioActive' not in source:
    source = source.replace('            routeFallback = io.routeFallback\n',
                            '            routeFallback = io.routeFallback\n            carAudioActive = io.carAudioActive\n', 1)
if 'lastRouteChange = io.lastRouteChange' not in source:
    source = source.replace('            routeFallback = io.routeFallback\n',
                            '            routeFallback = io.routeFallback\n            lastRouteChange = io.lastRouteChange\n', 1)
if 'routeChangeBurst = io.routeChangeBurst' not in source:
    source = source.replace('            lastRouteChange = io.lastRouteChange\n',
                            '            lastRouteChange = io.lastRouteChange\n            routeChangeBurst = io.routeChangeBurst\n', 1)

if '.onReceive(io.$outputRoute)' not in source:
    source = source.replace('        .onReceive(io.$restartNeeded) { restartNeeded = $0 }\n',
                            '        .onReceive(io.$restartNeeded) { restartNeeded = $0 }\n        .onReceive(io.$outputRoute) { outputRoute = $0 }\n', 1)
if '.onReceive(io.$routeFallback)' not in source:
    source = source.replace('        .onReceive(io.$outputRoute) { outputRoute = $0 }\n',
                            '        .onReceive(io.$outputRoute) { outputRoute = $0 }\n        .onReceive(io.$routeFallback) { routeFallback = $0 }\n', 1)
if '.onReceive(io.$routeReturnedFromSonanceEQ)' not in source:
    source = source.replace('        .onReceive(io.$routeFallback) { routeFallback = $0 }\n',
                            '        .onReceive(io.$routeFallback) { routeFallback = $0 }\n'
                            '        .onReceive(io.$routeReturnedFromSonanceEQ) { routeReturnedFromSonanceEQ = $0 }\n', 1)
if '.onReceive(io.$carAudioActive)' not in source:
    source = source.replace('        .onReceive(io.$routeFallback) { routeFallback = $0 }\n',
                            '        .onReceive(io.$routeFallback) { routeFallback = $0 }\n        .onReceive(io.$carAudioActive) { carAudioActive = $0 }\n', 1)
if '.onReceive(io.$lastRouteChange)' not in source:
    source = source.replace('        .onReceive(io.$routeFallback) { routeFallback = $0 }\n',
                            '        .onReceive(io.$routeFallback) { routeFallback = $0 }\n        .onReceive(io.$lastRouteChange) { lastRouteChange = $0 }\n', 1)
if '.onReceive(io.$routeChangeBurst)' not in source:
    source = source.replace('        .onReceive(io.$lastRouteChange) { lastRouteChange = $0 }\n',
                            '        .onReceive(io.$lastRouteChange) { lastRouteChange = $0 }\n        .onReceive(io.$routeChangeBurst) { routeChangeBurst = $0 }\n', 1)

banner_call = 'ConnectBanner(restartNeeded: restartNeeded, currentRoute: outputRoute, routeFallback: routeFallback, routeReturnedFromSonanceEQ: routeReturnedFromSonanceEQ, carAudioActive: carAudioActive, routeChangeBurst: routeChangeBurst, lastRouteChange: lastRouteChange, openTips: { presentSheet(.tips) })'
source = source.replace(
    'ConnectBanner(restartNeeded: restartNeeded, currentRoute: outputRoute, routeFallback: routeFallback, carAudioActive: carAudioActive, routeChangeBurst: routeChangeBurst, lastRouteChange: lastRouteChange, openTips: { presentSheet(.tips) })',
    banner_call)
source = source.replace(
    '} else if !hasPeer || routeChangeBurst {',
    '} else if !hasPeer || routeChangeBurst || routeReturnedFromSonanceEQ {')
source = source.replace(
    '} else if !hasPeer || routeChangeBurst || routeReturnedFromSonanceEQ {',
    '} else if ETRouteStatusPresentation.shouldDisplayBanner(\n'
    '                hasPeer: hasPeer,\n'
    '                routeFallback: routeFallback,\n'
    '                routeReturnedFromSonanceEQ: routeReturnedFromSonanceEQ,\n'
    '                carAudioActive: carAudioActive,\n'
    '                routeChangeBurst: routeChangeBurst) {')
source = source.replace('ConnectBanner(restartNeeded: restartNeeded, openTips: { presentSheet(.tips) })', banner_call)
source = source.replace('ConnectBanner(restartNeeded: restartNeeded, currentRoute: outputRoute, openTips: { presentSheet(.tips) })', banner_call)
source = source.replace('ConnectBanner(restartNeeded: restartNeeded, currentRoute: outputRoute, routeFallback: routeFallback, openTips: { presentSheet(.tips) })', banner_call)
source = source.replace('ConnectBanner(restartNeeded: restartNeeded, currentRoute: outputRoute, routeFallback: routeFallback, lastRouteChange: lastRouteChange, openTips: { presentSheet(.tips) })', banner_call)
source = source.replace('ConnectBanner(restartNeeded: restartNeeded, currentRoute: outputRoute, routeFallback: routeFallback, routeChangeBurst: routeChangeBurst, lastRouteChange: lastRouteChange, openTips: { presentSheet(.tips) })', banner_call)
if banner_call not in source and 'carAudioSpeakerBounce: carAudioSpeakerBounce' not in source:
    raise SystemExit(f"Expected route-aware banner call missing: {pipeline}")

if '    let currentRoute: String' not in source:
    source = source.replace('    let restartNeeded: Bool\n',
                            '    let restartNeeded: Bool\n    let currentRoute: String\n', 1)
if '    let routeFallback: Bool' not in source:
    source = source.replace('    let currentRoute: String\n',
                            '    let currentRoute: String\n    let routeFallback: Bool\n', 1)
if '    let routeReturnedFromSonanceEQ: Bool' not in source:
    source = source.replace('    let routeFallback: Bool\n',
                            '    let routeFallback: Bool\n    let routeReturnedFromSonanceEQ: Bool\n', 1)
if '    let carAudioActive: Bool' not in source:
    source = source.replace('    let routeFallback: Bool\n',
                            '    let routeFallback: Bool\n    let carAudioActive: Bool\n', 1)
if '    let lastRouteChange: String' not in source:
    source = source.replace('    let routeFallback: Bool\n',
                            '    let routeFallback: Bool\n    let lastRouteChange: String\n', 1)
if '    let routeChangeBurst: Bool' not in source:
    source = source.replace('    let routeFallback: Bool\n',
                            '    let routeFallback: Bool\n    let routeChangeBurst: Bool\n', 1)
if 'Text("Current output seen by Sonance EQ:' not in source:
    needle = ('                    Text(instruction)\n'
              '                        .etFont(size: 12)\n'
              '                        .foregroundStyle(.secondary)\n'
              '                        .fixedSize(horizontal: false, vertical: true)')
    addition = (needle + '\n'
                '                    if !currentRoute.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, currentRoute != "—" {\n'
                '                        Text("Current output seen by Sonance EQ: \\(currentRoute)")\n'
                '                            .etFont(size: 11)\n'
                '                            .foregroundStyle(.secondary)\n'
                '                            .fixedSize(horizontal: false, vertical: true)\n'
                '                    }')
    if needle not in source:
        raise SystemExit(f"Expected route status insertion point missing: {pipeline}")
    source = source.replace(needle, addition, 1)
if 'Text("Recent route changes:' not in source:
    needle = ('                        Text("Current output seen by Sonance EQ: \\(currentRoute)")\n'
              '                            .etFont(size: 11)\n'
              '                            .foregroundStyle(.secondary)\n'
              '                            .fixedSize(horizontal: false, vertical: true)\n'
              '                    }')
    addition = (needle + '\n'
                '                    if !lastRouteChange.isEmpty {\n'
                '                        Text("Recent route changes:\\n\\(lastRouteChange)")\n'
                '                            .etFont(size: 11)\n'
                '                            .foregroundStyle(.secondary)\n'
                '                            .fixedSize(horizontal: false, vertical: true)\n'
                '                    }')
    if needle not in source:
        raise SystemExit(f"Expected route transition insertion point missing: {pipeline}")
    source = source.replace(needle, addition, 1)

if 'ETRouteDiagnosticReport.make(' not in source:
    needle = ('                        Text("Recent route changes:\\n\\(lastRouteChange)")\n'
              '                            .etFont(size: 11)\n'
              '                            .foregroundStyle(.secondary)\n'
              '                            .fixedSize(horizontal: false, vertical: true)\n'
              '                    }')
    addition = (needle + '\n'
                '                    ShareLink(item: ETRouteDiagnosticReport.make(\n'
                '                        appVersion: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "Unknown",\n'
                '                        build: Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "Unknown",\n'
                '                        osVersion: UIDevice.current.systemVersion,\n'
                '                        currentOutput: currentRoute,\n'
                '                        routeFallback: routeFallback,\n'
                '                        routeReturnedFromSonanceEQ: routeReturnedFromSonanceEQ,\n'
                '                        carAudioActive: carAudioActive,\n'
                '                        routeChangeBurst: routeChangeBurst,\n'
                '                        carAudioSpeakerBounce: carAudioSpeakerBounce,\n'
                '                        carAudioEQBounce: carAudioEQBounce,\n'
                '                        recentChanges: lastRouteChange)) {\n'
                '                        Label("Share route report", systemImage: "square.and.arrow.up")\n'
                '                            .etFont(size: 12, weight: .semibold)\n'
                '                    }\n'
                '                    .buttonStyle(.bordered)\n'
                '                    .accessibilityIdentifier("shareRouteReport")')
    if needle not in source:
        raise SystemExit(f"Expected route report insertion point missing: {pipeline}")
    source = source.replace(needle, addition, 1)

# Make an observed return to the built-in speaker explicit. Car audio is a
# valid direct output and gets a separate informational status. The
# route picker itself remains owned by iOS Control Center; this is diagnosis,
# not a private or silent route-selection attempt.
if 'return routeFallback ? "Output is on \\(currentRoute)"' not in source:
    source = source.replace(
        '        restartNeeded ? "\\(UIDevice.current.model) Restart Required" : "No audio yet"',
        '        if restartNeeded { return "\\(UIDevice.current.model) Restart Required" }\n'
        '        return routeFallback ? "Output is on \\(currentRoute)" : "No audio yet"', 1)
if 'if routeChangeBurst { return "Audio route keeps changing" }' not in source:
    source = source.replace(
        '        return routeFallback ? "Output is on \\(currentRoute)" : "No audio yet"',
        '        if routeChangeBurst { return "Audio route keeps changing" }\n'
        '        return routeFallback ? "Output is on \\(currentRoute)" : "No audio yet"', 1)
if 'if routeReturnedFromSonanceEQ { return "Audio left the EQ route for \\(currentRoute)" }' not in source:
    source = source.replace(
        '        if routeChangeBurst { return "Audio route keeps changing" }',
        '        if routeReturnedFromSonanceEQ { return "Audio left the EQ route for \\(currentRoute)" }\n'
        '        if routeChangeBurst { return "Audio route keeps changing" }', 1)
source = source.replace(
    '(restartNeeded || routeFallback || routeChangeBurst) ? "exclamationmark.triangle.fill" : "airplayaudio"',
    '(restartNeeded || routeFallback || routeReturnedFromSonanceEQ || routeChangeBurst) ? "exclamationmark.triangle.fill" : "airplayaudio"')
source = source.replace(
    '(routeFallback || routeChangeBurst) ? AnyShapeStyle(Color.orange) : AnyShapeStyle(.tint)',
    '(routeFallback || routeReturnedFromSonanceEQ || routeChangeBurst) ? AnyShapeStyle(Color.orange) : AnyShapeStyle(.tint)')
source = source.replace(
    '(routeFallback || routeChangeBurst) ? Color.orange : Color.primary',
    '(routeFallback || routeReturnedFromSonanceEQ || routeChangeBurst) ? Color.orange : Color.primary')
source = source.replace(
    'if routeReturnedFromSonanceEQ { return "Audio left Sonance EQ for \\(currentRoute)" }',
    'if routeReturnedFromSonanceEQ { return "Audio left the EQ route for \\(currentRoute)" }')
source = source.replace(
    'iOS moved audio away from Sonance EQ to \\(currentRoute). Playback is now outside the EQ chain. If SoundCloud says Sonance EQ Audio is unsupported, keep CarPlay selected; that player cannot send audio to this route. With a compatible source, select Sonance EQ once in Control Center and resume. iOS controls route selection, so Sonance EQ cannot force the route.',
    'iOS moved audio away from the EQ route to \\(currentRoute). Playback is now outside the EQ chain. If the player says EffectDeck Audio or Sonance EQ Audio is unsupported, keep CarPlay selected; that player cannot send audio to this route. With a compatible source, select the EQ route once in Control Center and resume. iOS controls route selection, so Sonance EQ cannot force the route.')
if 'if carAudioActive { return "Output is routed to car audio" }' not in source:
    source = source.replace(
        '        return routeFallback ? "Output is on \\(currentRoute)" : "No audio yet"',
        '        if carAudioActive { return "Output is routed to car audio" }\n'
        '        return routeFallback ? "Output is on \\(currentRoute)" : "No audio yet"', 1)
if 'private var instruction: String {\n        restartNeeded\n' in source:
    source = source.replace(
        '            } else if !hasPeer {\n                ConnectBanner(',
        '            } else if ETRouteStatusPresentation.shouldDisplayBanner(\n'
        '                hasPeer: hasPeer,\n'
        '                routeFallback: routeFallback,\n'
        '                routeReturnedFromSonanceEQ: routeReturnedFromSonanceEQ,\n'
        '                carAudioActive: carAudioActive,\n'
        '                routeChangeBurst: routeChangeBurst) {\n'
        '                ConnectBanner(', 1)
    old_instructions = (
        '        restartNeeded\n'
        '            ? "Restart once after this update, then pick EffectDeck in Control Center."\n'
        '            : "Pick EffectDeck as the output in Control Center."',
        '        restartNeeded\n'
        '            ? "Restart once after this update, then pick Sonance EQ in Control Center."\n'
        '            : "Pick Sonance EQ as the output in Control Center."',
        '        restartNeeded\n'
        '            ? "Restart once after this update, then pick Sonance EQ in Control Center. Install Sonance EQ Route if it is not listed."\n'
        '            : "Pick Sonance EQ in Control Center. If audio switches to iPhone or CarPlay, select Sonance EQ again and resume playback. A player that says this route is unsupported cannot send audio here; use CarPlay directly or a supported player."',
        '        restartNeeded\n'
        '            ? "Restart once after this update, then pick Sonance EQ in Control Center."\n'
        '            : "Pick Sonance EQ as the output in Control Center. Install Sonance EQ Route if it is not listed. If the player says this route is unsupported, choose CarPlay directly or play a local file in Sonance EQ. If audio switches back without that message, tap Help."')
    new_instruction = (
        '        if restartNeeded {\n'
        '            return "Restart once after this update, then pick Sonance EQ in Control Center. Install Sonance EQ Route if it is not listed."\n'
        '        }\n'
        '        if routeFallback {\n'
        '            return "No source audio has reached Sonance EQ. Current output: \\(currentRoute). If the player rejected Sonance EQ Audio, stop retrying that route; use CarPlay directly or play a local file. Otherwise select Sonance EQ once in Control Center and resume."\n'
        '        }\n'
        '        if carAudioActive {\n'
        '            return "The current output is \\(currentRoute). Playback on this route bypasses Sonance EQ unless the source supports and selects the Sonance EQ route. If SoundCloud rejects it, keep CarPlay selected or use a compatible source."\n'
        '        }\n'
        '        return "Pick Sonance EQ in Control Center. If the player says this route is unsupported, use CarPlay directly or a compatible player."')
    for old_instruction in old_instructions:
        if old_instruction in source:
            source = source.replace(old_instruction, new_instruction, 1)
            break
    if 'if routeFallback {' not in source:
        raise SystemExit(f"Could not install route fallback diagnosis in {pipeline}")
if 'ETRouteStatusPresentation.make(' not in source:
    if 'Recent changes: \\(lastRouteChange)' not in source:
        source = source.replace(
            '        if routeFallback {\n',
            '        if routeChangeBurst {\n'
            '            return "iOS changed the audio route several times in 30 seconds. Recent changes: \\(lastRouteChange). Stop toggling between routes. For car audio, leave CarPlay selected (EQ is bypassed); for EQ, use a compatible player or local file."\n'
            '        }\n'
            '        if routeFallback {\n', 1)
        if 'Recent changes: \\(lastRouteChange)' not in source:
            raise SystemExit(f"Could not install route burst explanation in {pipeline}")
    if 'iOS moved playback from Sonance EQ to this output' not in source:
        source = source.replace(
            '        if routeChangeBurst {\n',
            '        if routeReturnedFromSonanceEQ {\n'
            '            return "iOS moved playback from Sonance EQ to this output; that handoff alone does not mean the EQ is faulty. If the player says EffectDeck Audio or Sonance EQ Audio is unsupported, stop retrying that route. Keep CarPlay selected for car audio (EQ is bypassed), or use a compatible player / local file for EQ. Sonance EQ cannot override iOS route selection."\n'
            '        }\n'
            '        if routeChangeBurst {\n', 1)
        if 'iOS moved playback from Sonance EQ to this output' not in source:
            raise SystemExit(f"Could not install single route-return diagnosis in {pipeline}")
    if 'Playback on this route bypasses Sonance EQ' not in source:
        source = source.replace(
        '            return "No source audio has reached Sonance EQ. Its current output is \\(currentRoute). Select Sonance EQ in Control Center and resume. If SoundCloud says this route is unsupported, use CarPlay directly or play a local file in Sonance EQ."',
        '            return "No source audio has reached Sonance EQ. Current output: \\(currentRoute). If the player rejected Sonance EQ Audio, stop retrying that route; use CarPlay directly or play a local file. Otherwise select Sonance EQ once in Control Center and resume."', 1)
    source = source.replace(
        '            return "No source audio has reached Sonance EQ. Current output: \\(currentRoute). If the player rejected Sonance EQ Audio, stop retrying that route; use CarPlay directly or play a local file. Otherwise select Sonance EQ once in Control Center and resume."\n'
        '        }\n'
        '        return "Pick Sonance EQ in Control Center. If the player says this route is unsupported, use CarPlay directly or a compatible player."',
        '            return "No source audio has reached Sonance EQ. Its current output is \\(currentRoute). Select Sonance EQ in Control Center and resume. If SoundCloud says this route is unsupported, use CarPlay directly or play a local file in Sonance EQ."\n'
        '        }\n'
        '        if carAudioActive {\n'
        '            return "The current output is \\(currentRoute). Playback on this route bypasses Sonance EQ unless the source supports and selects the Sonance EQ route. If SoundCloud rejects it, keep CarPlay selected or use a compatible source."\n'
        '        }\n'
        '        return "Pick Sonance EQ in Control Center. If the player says this route is unsupported, use CarPlay directly or a compatible player."', 1)
    source = source.replace(
        'return routeFallback ? "Output is on \\(currentRoute)" : "No audio yet"',
        'return routeFallback ? "Output is on \\(currentRoute)" : "No audio reached Sonance EQ"')
    source = source.replace(
        'return "Pick Sonance EQ in Control Center. If the player says this route is unsupported, use CarPlay directly or a compatible player."',
        'return "The current source has not sent audio to Sonance EQ. iOS and the source app decide whether this route is supported; Sonance EQ can report the route but cannot force it or read another app’s rejection alert. If SoundCloud says EffectDeck Audio is unsupported, stop retrying that route: keep CarPlay selected for car audio (EQ is bypassed), or play a local file in Sonance EQ. For a source that supports system routing, select Sonance EQ once in Control Center."')
    source = source.replace(
        'No source audio has reached Sonance EQ. Its current output is \\(currentRoute). Select Sonance EQ in Control Center and resume. If SoundCloud says this route is unsupported, use CarPlay directly or play a local file in Sonance EQ.',
        'No source audio has reached Sonance EQ. Current output: \\(currentRoute). If the player rejected Sonance EQ Audio, stop retrying that route; use CarPlay directly or play a local file. Otherwise select Sonance EQ once in Control Center and resume.')
    source = source.replace(
        'iOS changed the audio route several times in 30 seconds. The last change was: \\(lastRouteChange). Select Sonance EQ once in Control Center. If the player says this route is unsupported, it cannot send audio to Sonance EQ; use CarPlay directly or play a local file in Sonance EQ.',
        'iOS changed the audio route several times in 30 seconds. Recent changes: \\(lastRouteChange). Leave the current route selected instead of repeatedly switching. If SoundCloud says this route is unsupported, use CarPlay directly or play a local file in Sonance EQ.')
    source = source.replace(
        '    /// iOS returned playback to the built-in speaker or car-audio route while no source link is active.',
        '    /// iOS returned playback to the built-in speaker while no source link is active.')
pipeline.write_text(source)

audio_io = root / "Sources/EffeTuneLive/Audio/AudioIO.swift"
source = audio_io.read_text()
source = source.replace(
    '    /// iOS returned playback to the built-in speaker or car-audio route while no source link is active.',
    '    /// iOS returned playback to the built-in speaker while no source link is active.')
if "@Published var routeFallback = false" not in source:
    source = source.replace(
        '    @Published var outputRoute: String = "—"\n',
        '    @Published var outputRoute: String = "—"\n'
        '    /// iOS returned playback to the built-in speaker while no source link is active.\n'
        '    @Published var routeFallback = false\n', 1)
old_fallback = (
    '        let nowRouteIsFallback = outs.contains {\n'
    '            $0.portType == .builtInSpeaker || $0.portType == .carAudio\n'
    '        }\n'
    '        if routeFallback != nowRouteIsFallback { routeFallback = nowRouteIsFallback }\n')
if old_fallback in source:
    source = source.replace(
        old_fallback,
        '        let nowRouteIsFallback = outs.contains { $0.portType == .builtInSpeaker }\n'
        '        if routeFallback != nowRouteIsFallback { routeFallback = nowRouteIsFallback }\n'
        '        let nowRouteIsCarAudio = outs.contains { $0.portType == .carAudio }\n'
        '        if carAudioActive != nowRouteIsCarAudio { carAudioActive = nowRouteIsCarAudio }\n', 1)
if "let nowRouteIsFallback" not in source:
    source = source.replace(
        '        let nowRoute = outs.isEmpty ? "no output" : names\n',
        '        let nowRoute = outs.isEmpty ? "no output" : names\n'
        '        let nowRouteIsFallback = outs.contains { $0.portType == .builtInSpeaker }\n'
        '        if routeFallback != nowRouteIsFallback { routeFallback = nowRouteIsFallback }\n'
        '        let nowRouteIsCarAudio = outs.contains { $0.portType == .carAudio }\n'
        '        if carAudioActive != nowRouteIsCarAudio { carAudioActive = nowRouteIsCarAudio }\n', 1)
if "let nowRouteIsCarAudio" not in source:
    source = source.replace(
        '        let nowRouteIsFallback = outs.contains { $0.portType == .builtInSpeaker }\n'
        '        if routeFallback != nowRouteIsFallback { routeFallback = nowRouteIsFallback }\n',
        '        let nowRouteIsFallback = outs.contains { $0.portType == .builtInSpeaker }\n'
        '        if routeFallback != nowRouteIsFallback { routeFallback = nowRouteIsFallback }\n'
        '        let nowRouteIsCarAudio = outs.contains { $0.portType == .carAudio }\n'
        '        if carAudioActive != nowRouteIsCarAudio { carAudioActive = nowRouteIsCarAudio }\n', 1)
if "@Published var carAudioActive = false" not in source:
    source = source.replace(
        '    @Published var routeFallback = false\n',
        '    @Published var routeFallback = false\n'
        '    /// The active output is car audio; playback on it bypasses this host.\n'
        '    @Published var carAudioActive = false\n', 1)
if "@Published var lastRouteChange = \"\"" not in source:
    source = source.replace(
        '    @Published var routeFallback = false\n',
        '    @Published var routeFallback = false\n'
        '    /// Last AVAudioSession output transition observed while the source link is missing.\n'
        '    @Published var lastRouteChange = ""\n', 1)
if "@Published var routeChangeBurst = false" not in source:
    source = source.replace(
        '    @Published var lastRouteChange = ""\n',
        '    @Published var lastRouteChange = ""\n'
        '    /// True after at least three route transitions arrive within 30 seconds.\n'
        '    @Published var routeChangeBurst = false\n'
        '    private var routeChangeTimes: [TimeInterval] = []\n', 1)
if 'private var routeChangeHistory = ETRouteChangeHistory()' not in source:
    source = source.replace(
        '    @Published var lastRouteChange = ""\n',
        '    @Published var lastRouteChange = ""\n'
        '    private var routeChangeHistory = ETRouteChangeHistory()\n', 1)
if 'static func routeChangeReasonName' not in source:
    source = source.replace(
        '    /// 出力先の見直し。route / outputRoute / loopback は同じ 1 回の問い合わせから作る。\n',
        '    private static func routeChangeReasonName(_ reason: UInt) -> String {\n'
        '        switch reason {\n'
        '        case 0: return "unknown reason"\n'
        '        case 1: return "new device available"\n'
        '        case 2: return "old device unavailable"\n'
        '        case 3: return "audio category changed"\n'
        '        case 4: return "output override"\n'
        '        case 6: return "wake from sleep"\n'
        '        case 7: return "no suitable route"\n'
        '        case 8: return "route configuration changed"\n'
        '        default: return "system reason \\(reason)"\n'
        '        }\n'
        '    }\n\n'
        '    /// 出力先の見直し。route / outputRoute / loopback は同じ 1 回の問い合わせから作る。\n', 1)
if 'routeChangeTimes = routeChangeTimes.filter' not in source:
    source = source.replace(
        '        if route != nowRoute {\n',
        '        if route != nowRoute {\n'
        '            if reason != 99 && route != "—" {\n'
        '                let now = ProcessInfo.processInfo.systemUptime\n'
        '                routeChangeTimes = routeChangeTimes.filter { now - $0 <= 30 }\n'
        '                routeChangeTimes.append(now)\n'
        '                routeChangeBurst = routeChangeTimes.count >= 3\n'
        '                let reasonName = Self.routeChangeReasonName(reason)\n'
        '                lastRouteChange = "\\(route) → \\(nowRoute) (\\(reasonName))"\n'
        '            }\n', 1)
if 'let currentUptime = ProcessInfo.processInfo.systemUptime' not in source:
    source = source.replace(
        '        let nowOutput = names.isEmpty ? "—" : names\n',
        '        let currentUptime = ProcessInfo.processInfo.systemUptime\n'
        '        routeChangeTimes = routeChangeTimes.filter { currentUptime - $0 <= 30 }\n'
        '        let recentRouteChanges = routeChangeTimes.count >= 3\n'
        '        if routeChangeBurst != recentRouteChanges { routeChangeBurst = recentRouteChanges }\n'
        '        let nowOutput = names.isEmpty ? "—" : names\n', 1)
# Identify route endpoints by port type and UID, not just the localized port
# name. Also use the previousRoute snapshot from the notification: the regular
# route refresh can observe a change before the notification handler runs.
if 'private var lastRouteIdentity = ""' not in source:
    source = source.replace(
        '    private var routeChangeTimes: [TimeInterval] = []\n',
        '    private var routeChangeTimes: [TimeInterval] = []\n'
        '    /// Names are for display; UIDs and port types identify actual route endpoints.\n'
        '    private var lastRouteIdentity = ""\n', 1)
if 'previousIdentity: String?' not in source:
    source = source.replace(
        '                let reason = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt ?? 99\n'
        '                Task { @MainActor in self?.refreshRoute(reason: reason) }',
        '                let reason = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt ?? 99\n'
        '                let previousRoute = note.userInfo?[AVAudioSessionRouteChangePreviousRouteKey]\n'
        '                    as? AVAudioSessionRouteDescription\n'
        '                let previousIdentity = previousRoute?.outputs\n'
        '                    .map { "\\($0.portType.rawValue):\\($0.uid)" }\n'
        '                    .joined(separator: "|")\n'
        '                let previousRouteName = previousRoute?.outputs\n'
        '                    .map(\\.portName)\n'
        '                    .joined(separator: ", ")\n'
        '                let previousWasOwnDevice = previousRoute?.outputs.contains {\n'
        '                    ETAudioSessionRules.isOwnDevice(portName: $0.portName) ||\n'
        '                        $0.portName.localizedCaseInsensitiveContains("EffectDeck")\n'
        '                } ?? false\n'
        '                Task { @MainActor in\n'
        '                    self?.refreshRoute(reason: reason, previousIdentity: previousIdentity,\n'
        '                                       previousWasOwnDevice: previousWasOwnDevice,\n'
        '                                       previousRouteName: previousRouteName)\n'
        '                }', 1)
source = source.replace(
    '    private func refreshRoute(reason: UInt = 99) {',
    '    private func refreshRoute(reason: UInt = 99, previousIdentity: String? = nil,\n'
    '                              previousWasOwnDevice: Bool = false,\n'
    '                              previousRouteName: String? = nil) {', 1)
if 'let identity = outs.map' not in source:
    source = source.replace(
        '        let names = outs.map(\\.portName).joined(separator: ", ")\n',
        '        let names = outs.map(\\.portName).joined(separator: ", ")\n'
        '        let identity = outs.map { "\\($0.portType.rawValue):\\($0.uid)" }.joined(separator: "|")\n', 1)
old_route_change_block = (
    '        if route != nowRoute {\n'
    '            if reason != 99 && route != "—" {\n'
    '                let now = ProcessInfo.processInfo.systemUptime\n'
    '                routeChangeTimes = routeChangeTimes.filter { now - $0 <= 30 }\n'
    '                routeChangeTimes.append(now)\n'
    '                routeChangeBurst = routeChangeTimes.count >= 3\n'
    '                let reasonName = Self.routeChangeReasonName(reason)\n'
    '                lastRouteChange = "\\(route) → \\(nowRoute) (\\(reasonName))"\n'
    '            }\n')
new_route_change_block = (
    '        let changedByNotification = previousIdentity.map { $0 != identity }\n'
    '            ?? (!lastRouteIdentity.isEmpty && identity != lastRouteIdentity)\n'
    '        if reason != 99 && changedByNotification {\n'
    '            let now = ProcessInfo.processInfo.systemUptime\n'
    '            let reasonName = Self.routeChangeReasonName(reason)\n'
    '            // Use the route snapshot from the notification. A periodic refresh may\n'
    '            // already have updated `route` before this handler is scheduled.\n'
    '            let fromRoute = previousRouteName.flatMap { $0.isEmpty ? nil : $0 } ?? route\n'
    '            routeChangeHistory.record(from: fromRoute, to: nowRoute, reason: reasonName, at: now)\n'
    '            routeChangeBurst = routeChangeHistory.isBurst\n'
    '            lastRouteChange = routeChangeHistory.summary\n'
    '        }\n'
    '        if identity != lastRouteIdentity || route != nowRoute {\n')
if old_route_change_block in source:
    source = source.replace(old_route_change_block, new_route_change_block, 1)
source = source.replace('    private var routeChangeTimes: [TimeInterval] = []\n', '')
source = source.replace(
    '        routeChangeTimes = routeChangeTimes.filter { currentUptime - $0 <= 30 }\n'
    '        let recentRouteChanges = routeChangeTimes.count >= 3\n'
    '        if routeChangeBurst != recentRouteChanges { routeChangeBurst = recentRouteChanges }\n',
    '        routeChangeHistory.expire(at: currentUptime)\n'
    '        let recentRouteChanges = routeChangeHistory.isBurst\n'
    '        if routeChangeBurst != recentRouteChanges { routeChangeBurst = recentRouteChanges }\n'
    '        if lastRouteChange != routeChangeHistory.summary { lastRouteChange = routeChangeHistory.summary }\n')
if 'lastRouteIdentity = identity' not in source:
    source = source.replace('            route = nowRoute\n',
                            '            route = nowRoute\n            lastRouteIdentity = identity\n', 1)
if "@Published var routeFallback = false" not in source or "let nowRouteIsFallback" not in source:
    raise SystemExit(f"Expected route fallback observer missing: {audio_io}")
if "@Published var carAudioActive = false" not in source or "let nowRouteIsCarAudio" not in source:
    raise SystemExit(f"Expected car-audio route observer missing: {audio_io}")
if "@Published var lastRouteChange = \"\"" not in source or 'routeChangeHistory.record(from: fromRoute' not in source:
    raise SystemExit(f"Expected route transition diagnostic missing: {audio_io}")
if "@Published var routeChangeBurst = false" not in source or 'routeChangeHistory.isBurst' not in source:
    raise SystemExit(f"Expected route flap detector missing: {audio_io}")
audio_io.write_text(source)

# Start the receiver in the Sonance editor. Preserve the probe path.
host_app = root / "Sources/EffeTuneLive/EffeTuneLiveApp.swift"
source = host_app.read_text()
if "import SonanceEQPlayer" not in source:
    source = source.replace("import UIKit\n", "import UIKit\nimport SonanceEQPlayer\n", 1)
old_root = (
    '            Group {\n'
    '                // -ETProbe 1 のときは並べ替えの切り分け用の画面\n'
    '                // （ReorderProbeView.swift の頭）。\n'
    '                if ETScreenshotSeed.probe {\n'
    '                    ETReorderProbeView()\n'
    '                } else {\n'
    '                    PipelineView()\n'
    '                }\n'
    '            }')
new_root = """            if ETScreenshotSeed.probe {
                ETReorderProbeView()
            } else {
                SonanceAccessGate { access, onUpgrade in
                    SonanceRouteHost(showProUpgrade: !access.hasPro, onUpgrade: onUpgrade)
                }
            }"""
if old_root in source:
    source = source.replace(old_root, new_root, 1)
elif 'TabView(selection: $selectedTab)' in source or 'SonancePlayerView(showProUpgrade:' in source:
    # Also upgrade previously generated, tab-based working trees.
    start = source.index('            if ETScreenshotSeed.probe {')
    end = source.index('\n        }\n    }\n}', start)
    source = source[:start] + new_root + source[end:]
source = source.replace('    @State private var selectedTab = "player"\n', '', 1)
source = source.replace('    @State private var showingEffects = false\n', '', 1)
if new_root not in source or "selectedTab" in source:
    raise SystemExit(f"Could not generate the combined Sonance and EffectDeck root: {host_app}")
host_app.write_text(source)

# The legacy picker route is still labeled EffectDeck on devices that already
# have that route installed. Treat either product label as the same EQ route
# for diagnosis, but only Sonance's own endpoint counts as an audio loopback.
audio_io = root / "Sources/EffeTuneLive/Audio/AudioIO.swift"
audio_source = audio_io.read_text()
if 'func setSonancePlayerActive' not in audio_source:
    audio_source = audio_source.replace(
        '    private func followPeer() {\n',
        '    private var sonancePlayerActive = true\n'
        '    func setSonancePlayerActive(_ active: Bool) {\n'
        '        guard sonancePlayerActive != active else { return }\n'
        '        sonancePlayerActive = active\n'
        '        if active { if running || engine.isRunning { stop(keepListening: true) } }\n'
        '        else { followPeer() }\n'
        '    }\n'
        '    private func followPeer() {\n'
        '        guard !sonancePlayerActive else { return }\n', 1)
    audio_source = audio_source.replace(
        '            object: nil, queue: .main) { [weak self] _ in\n'
        '                Task { @MainActor in self?.engineConfigurationChanged() }',
        '            object: nil, queue: .main) { [weak self] note in\n'
        '                guard let changedEngine = note.object as? AVAudioEngine else { return }\n'
        '                Task { @MainActor in\n'
        '                    guard let self, changedEngine === self.engine else { return }\n'
        '                    self.engineConfigurationChanged()\n'
        '                }', 1)
old_route_observer = (
    '                let previousWasOwnDevice = previousRoute?.outputs.contains {\n'
    '                    ETAudioSessionRules.isOwnDevice(portName: $0.portName) ||\n'
    '                        $0.portName.localizedCaseInsensitiveContains("EffectDeck")\n'
    '                } ?? false\n'
    '                Task { @MainActor in\n'
    '                    self?.refreshRoute(reason: reason, previousIdentity: previousIdentity,\n'
    '                                       previousWasOwnDevice: previousWasOwnDevice,\n'
    '                                       previousRouteName: previousRouteName)\n'
    '                }')
new_route_observer = (
    '                let previousWasOwnDevice = previousRoute?.outputs.contains {\n'
    '                    ETAudioSessionRules.isOwnDevice(portName: $0.portName) ||\n'
    '                        $0.portName.localizedCaseInsensitiveContains("EffectDeck")\n'
    '                } ?? false\n'
    '                // Capture the destination while handling this notification. Deferring the\n'
    '                // read into a MainActor task can observe a later route after a fast\n'
    '                // CarPlay ↔ iPhone handoff and lose the intermediate transition.\n'
    '                let observedRoute = AVAudioSession.sharedInstance().currentRoute\n'
    '                let observedIdentity = observedRoute.outputs\n'
    '                    .map { "\\($0.portType.rawValue):\\($0.uid)" }\n'
    '                    .joined(separator: "|")\n'
    '                let observedRouteName = observedRoute.outputs\n'
    '                    .map(\\.portName)\n'
    '                    .joined(separator: ", ")\n'
    '                let observedIsEQRoute = observedRoute.outputs.contains {\n'
    '                    ETAudioSessionRules.isOwnDevice(portName: $0.portName) ||\n'
    '                        $0.portName.localizedCaseInsensitiveContains("EffectDeck")\n'
    '                }\n'
    '                Task { @MainActor in\n'
    '                    self?.refreshRoute(reason: reason, previousIdentity: previousIdentity,\n'
    '                                       previousWasOwnDevice: previousWasOwnDevice,\n'
    '                                       previousRouteName: previousRouteName,\n'
    '                                       observedIdentity: observedIdentity,\n'
    '                                       observedRouteName: observedRouteName,\n'
    '                                       observedIsEQRoute: observedIsEQRoute)\n'
    '                }')
if old_route_observer in audio_source:
    audio_source = audio_source.replace(old_route_observer, new_route_observer, 1)
audio_source = audio_source.replace(
    '                let observedRouteName = observedRoute.outputs\n'
    '                    .map(\\.portName)\n'
    '                    .joined(separator: ", ")\n'
    '                Task { @MainActor in\n',
    '                let observedRouteName = observedRoute.outputs\n'
    '                    .map(\\.portName)\n'
    '                    .joined(separator: ", ")\n'
    '                let observedIsEQRoute = observedRoute.outputs.contains {\n'
    '                    ETAudioSessionRules.isOwnDevice(portName: $0.portName) ||\n'
    '                        $0.portName.localizedCaseInsensitiveContains("EffectDeck")\n'
    '                }\n'
    '                Task { @MainActor in\n', 1)
audio_source = audio_source.replace(
    '                                       observedRouteName: observedRouteName)\n',
    '                                       observedRouteName: observedRouteName,\n'
    '                                       observedIsEQRoute: observedIsEQRoute)\n', 1)
if 'let observedRoute = AVAudioSession.sharedInstance().currentRoute' not in audio_source:
    raise SystemExit(f"Could not add route-notification snapshot capture: {audio_io}")
audio_source = audio_source.replace(
    '    private func refreshRoute(reason: UInt = 99, previousIdentity: String? = nil,\n'
    '                              previousWasOwnDevice: Bool = false,\n'
    '                              previousRouteName: String? = nil) {',
    '    private func refreshRoute(reason: UInt = 99, previousIdentity: String? = nil,\n'
    '                              previousWasOwnDevice: Bool = false,\n'
    '                              previousRouteName: String? = nil,\n'
    '                              observedIdentity: String? = nil,\n'
    '                              observedRouteName: String? = nil,\n'
    '                              observedIsEQRoute: Bool? = nil) {')
audio_source = audio_source.replace(
    '                              observedRouteName: String? = nil) {',
    '                              observedRouteName: String? = nil,\n'
    '                              observedIsEQRoute: Bool? = nil) {', 1)
audio_source = audio_source.replace(
    '        let changedByNotification = previousIdentity.map { $0 != identity }\n'
    '            ?? (!lastRouteIdentity.isEmpty && identity != lastRouteIdentity)\n',
    '        let eventIdentity = observedIdentity ?? identity\n'
    '        let eventRouteName = observedRouteName.flatMap { $0.isEmpty ? nil : $0 } ?? nowRoute\n'
    '        let changedByNotification = previousIdentity.map { $0 != eventIdentity }\n'
    '            ?? (!lastRouteIdentity.isEmpty && eventIdentity != lastRouteIdentity)\n')
audio_source = audio_source.replace(
    '            routeChangeHistory.record(from: fromRoute, to: nowRoute, reason: reasonName, at: now)\n',
    '            routeChangeHistory.record(from: fromRoute, to: eventRouteName, reason: reasonName, at: now)\n')
if 'let eventIdentity = observedIdentity ?? identity' not in audio_source:
    raise SystemExit(f"Could not use the route-notification snapshot in route history: {audio_io}")
old_route_state = (
    '        let nowLoopback = outs.contains { ETAudioSessionRules.isOwnDevice(portName: $0.portName) }\n'
    '        if nowLoopback {\n'
    '            routeReturnedFromSonanceEQ = false\n'
    '        } else if reason != 99 && previousWasOwnDevice {\n'
    '            routeReturnedFromSonanceEQ = true\n'
    '        }\n'
    '        let nowRoute = outs.isEmpty ? "no output" : names\n')
new_route_state = (
    '        let nowEQRoute = outs.contains {\n'
    '            ETAudioSessionRules.isOwnDevice(portName: $0.portName) ||\n'
    '                $0.portName.localizedCaseInsensitiveContains("EffectDeck")\n'
    '        }\n'
    '        let eventIsEQRoute = observedIsEQRoute ?? nowEQRoute\n'
    '        if eventIsEQRoute {\n'
    '            routeReturnedFromSonanceEQ = false\n'
    '        } else if reason != 99 && previousWasOwnDevice {\n'
    '            routeReturnedFromSonanceEQ = true\n'
    '        }\n'
    '        let nowLoopback = outs.contains { ETAudioSessionRules.isOwnDevice(portName: $0.portName) }\n'
    '        let nowRoute = outs.isEmpty ? "no output" : names\n')
if old_route_state in audio_source:
    audio_source = audio_source.replace(old_route_state, new_route_state, 1)
audio_source = audio_source.replace(
    '        if nowEQRoute {\n',
    '        let eventIsEQRoute = observedIsEQRoute ?? nowEQRoute\n'
    '        if eventIsEQRoute {\n', 1)
if 'let eventIsEQRoute = observedIsEQRoute ?? nowEQRoute' not in audio_source:
    raise SystemExit(f"Could not tie route return detection to the notification snapshot: {audio_io}")
audio_io.write_text(audio_source)

pipeline = root / "Sources/EffeTuneLive/Views/PipelineView.swift"
pipeline_source = pipeline.read_text()
pipeline_source = pipeline_source.replace(
    'Audio left Sonance EQ for \\(currentRoute)',
    'Audio left the EQ route for \\(currentRoute)')
pipeline_source = pipeline_source.replace(
    'iOS moved audio away from Sonance EQ to \\(currentRoute). Playback is now outside the EQ chain. If SoundCloud says Sonance EQ Audio is unsupported, keep CarPlay selected; that player cannot send audio to this route. With a compatible source, select Sonance EQ once in Control Center and resume. iOS controls route selection, so Sonance EQ cannot force the route.',
    'iOS moved audio away from the EQ route to \\(currentRoute). Playback is now outside the EQ chain. If the player says EffectDeck Audio or Sonance EQ Audio is unsupported, keep CarPlay selected; that player cannot send audio to this route. With a compatible source, select the EQ route once in Control Center and resume. iOS controls route selection, so Sonance EQ cannot force the route.')
# Keep the adaptation deterministic when starting from the pinned upstream
# archive. These declarations can be introduced in different phases above as
# older EffectDeck source versions are adapted.
if '@Published var routeReturnedFromSonanceEQ = false' not in audio_source:
    audio_source = audio_source.replace(
        '    @Published var routeFallback = false\n',
        '    @Published var routeFallback = false\n'
        '    /// iOS moved playback away from our route after it had been selected.\n'
        '    @Published var routeReturnedFromSonanceEQ = false\n', 1)
if '@Published var carAudioActive = false' not in audio_source:
    audio_source = audio_source.replace(
        '    @Published var routeReturnedFromSonanceEQ = false\n',
        '    @Published var routeReturnedFromSonanceEQ = false\n'
        '    /// The active output is car audio; playback on it bypasses this host.\n'
        '    @Published var carAudioActive = false\n', 1)
audio_source = audio_source.replace(
    '    @Published var routeFallback = false\n'
    '    /// Last AVAudioSession output transition observed while the source link is missing.\n'
    '    @Published var lastRouteChange = ""\n'
    '    private var routeChangeHistory = ETRouteChangeHistory()\n'
    '    /// True after at least three route transitions arrive within 30 seconds.\n'
    '    @Published var routeChangeBurst = false\n'
    '    /// Names are for display; UIDs and port types identify actual route endpoints.\n'
    '    private var lastRouteIdentity = ""\n',
    '    @Published var routeFallback = false\n'
    '    /// iOS moved playback away from our route after it had been selected.\n'
    '    @Published var routeReturnedFromSonanceEQ = false\n'
    '    /// The active output is car audio; playback on it bypasses this host.\n'
    '    @Published var carAudioActive = false\n'
    '    /// Last AVAudioSession output transition observed while the source link is missing.\n'
    '    @Published var lastRouteChange = ""\n'
    '    /// Bounded route evidence, separated from AVAudioSession so its window rules are testable.\n'
    '    private var routeChangeHistory = ETRouteChangeHistory()\n'
    '    /// True after at least three route transitions arrive within 30 seconds.\n'
    '    @Published var routeChangeBurst = false\n'
    '    /// Names are for display; UIDs and port types identify actual route endpoints.\n'
    '    private var lastRouteIdentity = ""\n')
audio_source = audio_source.replace(
    '    /// The active output is car audio; playback on it bypasses this host.\n'
    '    @Published var carAudioActive = false\n', '')
audio_source = audio_source.replace(
    '    @Published var routeReturnedFromSonanceEQ = false\n',
    '    @Published var routeReturnedFromSonanceEQ = false\n'
    '    /// The active output is car audio; playback on it bypasses this host.\n'
    '    @Published var carAudioActive = false\n', 1)
if '/// Bounded route evidence, separated from AVAudioSession so its window rules are testable.' not in audio_source:
    audio_source = audio_source.replace(
        '    private var routeChangeHistory = ETRouteChangeHistory()\n',
        '    /// Bounded route evidence, separated from AVAudioSession so its window rules are testable.\n'
        '    private var routeChangeHistory = ETRouteChangeHistory()\n', 1)
if '@Published var carAudioSpeakerBounce = false' not in audio_source:
    audio_source = audio_source.replace(
        '    @Published var routeChangeBurst = false\n',
        '    @Published var routeChangeBurst = false\n'
        '    /// Repeated transitions specifically between CarPlay and the iPhone speaker.\n'
        '    @Published var carAudioSpeakerBounce = false\n', 1)
if '@Published var carAudioEQBounce = false' not in audio_source:
    audio_source = audio_source.replace(
        '    @Published var carAudioSpeakerBounce = false\n',
        '    @Published var carAudioSpeakerBounce = false\n'
        '    /// Repeated transitions specifically between CarPlay and the Sonance EQ route.\n'
        '    @Published var carAudioEQBounce = false\n', 1)
if 'previousIsBuiltInSpeaker' not in audio_source:
    audio_source = audio_source.replace(
        '                let previousWasOwnDevice = previousRoute?.outputs.contains {\n'
        '                    ETAudioSessionRules.isOwnDevice(portName: $0.portName) ||\n'
        '                        $0.portName.localizedCaseInsensitiveContains("EffectDeck")\n'
        '                } ?? false\n',
        '                let previousWasOwnDevice = previousRoute?.outputs.contains {\n'
        '                    ETAudioSessionRules.isOwnDevice(portName: $0.portName) ||\n'
        '                        $0.portName.localizedCaseInsensitiveContains("EffectDeck")\n'
        '                } ?? false\n'
        '                let previousIsCarAudio = previousRoute?.outputs.contains { $0.portType == .carAudio } ?? false\n'
        '                let previousIsBuiltInSpeaker = previousRoute?.outputs.contains { $0.portType == .builtInSpeaker } ?? false\n', 1)
    audio_source = audio_source.replace(
        '                let observedIsEQRoute = observedRoute.outputs.contains {\n'
        '                    ETAudioSessionRules.isOwnDevice(portName: $0.portName) ||\n'
        '                        $0.portName.localizedCaseInsensitiveContains("EffectDeck")\n'
        '                }\n',
        '                let observedIsEQRoute = observedRoute.outputs.contains {\n'
        '                    ETAudioSessionRules.isOwnDevice(portName: $0.portName) ||\n'
        '                        $0.portName.localizedCaseInsensitiveContains("EffectDeck")\n'
        '                }\n'
        '                let observedIsCarAudio = observedRoute.outputs.contains { $0.portType == .carAudio }\n'
        '                let observedIsBuiltInSpeaker = observedRoute.outputs.contains { $0.portType == .builtInSpeaker }\n', 1)
    audio_source = audio_source.replace(
        '                                       observedIsEQRoute: observedIsEQRoute)\n',
        '                                       observedIsEQRoute: observedIsEQRoute,\n'
        '                                       previousIsCarAudio: previousIsCarAudio,\n'
        '                                       previousIsBuiltInSpeaker: previousIsBuiltInSpeaker,\n'
        '                                       observedIsCarAudio: observedIsCarAudio,\n'
        '                                       observedIsBuiltInSpeaker: observedIsBuiltInSpeaker)\n', 1)
    audio_source = audio_source.replace(
        '                              observedIsEQRoute: Bool? = nil) {',
        '                              observedIsEQRoute: Bool? = nil,\n'
        '                              previousIsCarAudio: Bool = false,\n'
        '                              previousIsBuiltInSpeaker: Bool = false,\n'
        '                              observedIsCarAudio: Bool? = nil,\n'
        '                              observedIsBuiltInSpeaker: Bool? = nil) {', 1)
    audio_source = audio_source.replace(
        '            routeChangeHistory.record(from: fromRoute, to: eventRouteName, reason: reasonName, at: now)\n'
        '            routeChangeBurst = routeChangeHistory.isBurst\n',
        '            routeChangeHistory.record(from: fromRoute, to: eventRouteName, reason: reasonName, at: now,\n'
        '                                      fromIsCarAudio: previousIsCarAudio,\n'
        '                                      toIsCarAudio: observedIsCarAudio ?? outs.contains { $0.portType == .carAudio },\n'
        '                                      fromIsBuiltInSpeaker: previousIsBuiltInSpeaker,\n'
        '                                      toIsBuiltInSpeaker: observedIsBuiltInSpeaker ?? outs.contains { $0.portType == .builtInSpeaker },\n'
        '                                      fromIsEQRoute: previousWasOwnDevice, toIsEQRoute: eventIsEQRoute)\n'
        '            routeChangeBurst = routeChangeHistory.isBurst\n'
        '            carAudioSpeakerBounce = routeChangeHistory.isCarAudioSpeakerBounce\n', 1)
    audio_source = audio_source.replace(
        '        if routeChangeBurst != recentRouteChanges { routeChangeBurst = recentRouteChanges }\n',
        '        if routeChangeBurst != recentRouteChanges { routeChangeBurst = recentRouteChanges }\n'
        '        let carAudioBounce = routeChangeHistory.isCarAudioSpeakerBounce\n'
        '        if carAudioSpeakerBounce != carAudioBounce { carAudioSpeakerBounce = carAudioBounce }\n'
        '        let carAudioEQBounce = routeChangeHistory.isCarAudioEQBounce\n'
        '        if self.carAudioEQBounce != carAudioEQBounce { self.carAudioEQBounce = carAudioEQBounce }\n', 1)
audio_source = audio_source.replace(
    '    private var routeChangeHistory = ETRouteChangeHistory()\n',
    '    private var routeChangeHistory = ETRouteChangeHistory(\n'
    '        restoring: UserDefaults.standard.data(forKey: ETRouteChangeHistory.storageKey),\n'
    '        at: ProcessInfo.processInfo.systemUptime)\n')
if '        routeChangeBurst = routeChangeHistory.isBurst\n        carAudioSpeakerBounce = routeChangeHistory.isCarAudioSpeakerBounce\n' not in audio_source:
    audio_source = audio_source.replace(
        '        // 帰還ループの判定は Swift の写し（AudioSessionRules.swift）で見ている。\n',
        '        routeChangeBurst = routeChangeHistory.isBurst\n'
        '        carAudioSpeakerBounce = routeChangeHistory.isCarAudioSpeakerBounce\n'
        '        carAudioEQBounce = routeChangeHistory.isCarAudioEQBounce\n'
        '        lastRouteChange = routeChangeHistory.summary\n'
        '        // 帰還ループの判定は Swift の写し（AudioSessionRules.swift）で見ている。\n', 1)
if 'UserDefaults.standard.set(data, forKey: ETRouteChangeHistory.storageKey)' not in audio_source:
    audio_source = audio_source.replace(
        '                                      toIsBuiltInSpeaker: observedIsBuiltInSpeaker ?? outs.contains { $0.portType == .builtInSpeaker })\n',
        '                                      toIsBuiltInSpeaker: observedIsBuiltInSpeaker ?? outs.contains { $0.portType == .builtInSpeaker })\n'
        '            if let data = routeChangeHistory.encoded {\n'
        '                UserDefaults.standard.set(data, forKey: ETRouteChangeHistory.storageKey)\n'
        '            }\n', 1)
# Record the exact CarPlay ↔ EQ endpoint pair even when the broader speaker
# detector was already generated by an earlier adaptation pass.
audio_source = audio_source.replace(
    '                                      toIsBuiltInSpeaker: observedIsBuiltInSpeaker ?? outs.contains { $0.portType == .builtInSpeaker })',
    '                                      toIsBuiltInSpeaker: observedIsBuiltInSpeaker ?? outs.contains { $0.portType == .builtInSpeaker },\n'
    '                                      fromIsEQRoute: previousWasOwnDevice, toIsEQRoute: eventIsEQRoute)')
audio_source = audio_source.replace(
    '            carAudioSpeakerBounce = routeChangeHistory.isCarAudioSpeakerBounce\n',
    '            carAudioSpeakerBounce = routeChangeHistory.isCarAudioSpeakerBounce\n'
    '            carAudioEQBounce = routeChangeHistory.isCarAudioEQBounce\n')
audio_source = audio_source.replace(
    '        carAudioSpeakerBounce = routeChangeHistory.isCarAudioSpeakerBounce\n',
    '        carAudioSpeakerBounce = routeChangeHistory.isCarAudioSpeakerBounce\n'
    '        carAudioEQBounce = routeChangeHistory.isCarAudioEQBounce\n')
audio_source = audio_source.replace(
    '        if carAudioSpeakerBounce != carAudioBounce { carAudioSpeakerBounce = carAudioBounce }\n',
    '        if carAudioSpeakerBounce != carAudioBounce { carAudioSpeakerBounce = carAudioBounce }\n'
    '        let carAudioEQBounce = routeChangeHistory.isCarAudioEQBounce\n'
    '        if self.carAudioEQBounce != carAudioEQBounce { self.carAudioEQBounce = carAudioEQBounce }\n')
audio_source = re.sub(r'(?m)^\s*carAudioEQBounce = routeChangeHistory\.isCarAudioEQBounce\n', '', audio_source)
audio_source = re.sub(
    r'(?m)^(\s*)carAudioSpeakerBounce = routeChangeHistory\.isCarAudioSpeakerBounce\n',
    lambda match: match.group(0) + match.group(1) + 'carAudioEQBounce = routeChangeHistory.isCarAudioEQBounce\n',
    audio_source)
audio_source = re.sub(
    r'(?m)^\s*let carAudioEQBounce = routeChangeHistory\.isCarAudioEQBounce\n'
    r'\s*if self\.carAudioEQBounce != carAudioEQBounce \{ self\.carAudioEQBounce = carAudioEQBounce \}\n',
    '', audio_source)
audio_source = re.sub(
    r'(?m)^(\s*if carAudioSpeakerBounce != carAudioBounce \{ carAudioSpeakerBounce = carAudioBounce \}\n)',
    lambda match: match.group(1) + match.group(1).split('if')[0] +
        'let carAudioEQBounce = routeChangeHistory.isCarAudioEQBounce\n' +
        match.group(1).split('if')[0] +
        'if self.carAudioEQBounce != carAudioEQBounce { self.carAudioEQBounce = carAudioEQBounce }\n',
    audio_source)
route_history_declaration = (
    '    private var routeChangeHistory = ETRouteChangeHistory(\n'
    '        restoring: UserDefaults.standard.data(forKey: ETRouteChangeHistory.storageKey),\n'
    '        at: ProcessInfo.processInfo.systemUptime)\n')
first_history = audio_source.find(route_history_declaration)
if first_history >= 0:
    prefix = audio_source[:first_history + len(route_history_declaration)]
    suffix = audio_source[first_history + len(route_history_declaration):]
    audio_source = prefix + suffix.replace(route_history_declaration, '')
route_history_comment = '    /// Bounded route evidence, separated from AVAudioSession so its window rules are testable.\n'
first_comment = audio_source.find(route_history_comment)
if first_comment >= 0:
    prefix = audio_source[:first_comment + len(route_history_comment)]
    suffix = audio_source[first_comment + len(route_history_comment):]
    audio_source = prefix + suffix.replace(route_history_comment, '')
audio_source = audio_source.replace(
    route_history_declaration + route_history_comment,
    route_history_comment + route_history_declaration)
route_history_persist = (
    '            if let data = routeChangeHistory.encoded {\n'
    '                UserDefaults.standard.set(data, forKey: ETRouteChangeHistory.storageKey)\n'
    '            }\n')
first_persist = audio_source.find(route_history_persist)
if first_persist >= 0:
    prefix = audio_source[:first_persist + len(route_history_persist)]
    suffix = audio_source[first_persist + len(route_history_persist):]
    audio_source = prefix + suffix.replace(route_history_persist, '')
# Feed the stereo Sonance EQ before adapting to the physical output.
if 'var sonanceEQ: AVAudioUnit?' not in audio_source:
    audio_source = audio_source.replace(
        '    private var node: AVAudioSourceNode?',
        '    private var node: AVAudioSourceNode?\n    var sonanceEQ: AVAudioUnit?', 1)
    audio_source = audio_source.replace(
        '        engine.connect(src, to: engine.mainMixerNode, format: fmt)',
        '''        if let unit = sonanceEQ, channels <= 2 {
            engine.attach(unit)
            engine.connect(src, to: unit, format: fmt)
            engine.connect(unit, to: engine.mainMixerNode, format: fmt)
        } else {
            engine.connect(src, to: engine.mainMixerNode, format: fmt)
        }''', 1)
    audio_source = audio_source.replace(
        '        node.map { engine.detach($0) }',
        '        node.map { engine.detach($0) }\n'
        '        if let unit = sonanceEQ, unit.engine === engine { engine.detach(unit) }', 1)
    audio_source = audio_source.replace(
        '        lifecycle.startAttempted',
        '        guard !sonancePlayerActive else { return }\n'
        '        lifecycle.startAttempted', 1)
    audio_source = audio_source.replace(
        '        if active { if running || engine.isRunning { stop(keepListening: true) } }',
        '        if active { stop() }', 1)
    audio_source = audio_source.replace(
        'Logger(subsystem: "ai.nemut.effetune", category: "audio")',
        'Logger(subsystem: "com.isaiahdupree.SonanceEQ.iOSPrototype", category: "audio")')
# Process the fixed-rate stereo link before the hardware mixer's format
# conversion. Hardware route rebuilds compare two hardware snapshots.
if 'SonanceOutput.connect(' not in audio_source:
    audio_source = replace_section(audio_source, '            // .playAndRecord ', '            pinInputToBuiltInMic(session)',
                  '''            try session.setCategory(.playAndRecord, mode: .default, options: SonanceOutput.options)
            try? session.setPreferredSampleRate(SonanceOutput.sampleRate)
            try? session.setPreferredIOBufferDuration(prefs.latency.bufferDuration)
            try session.setActive(true)
''')
    audio_source = replace_section(audio_source, '        let sr = ETAudioSessionRules.effectiveSampleRate(session.sampleRate)',
                  '        let state = RenderState(',
                  '''        hardwareRate = session.sampleRate
        hardwareChannels = ETAudioSessionRules.processingChannels(forOutputChannels: session.outputNumberOfChannels)
        let sr = SonanceOutput.sampleRate
        let factor = Int(prefs.processingRate.factor)
        let channels = SonanceOutput.channels
''')
    audio_source = replace_section(audio_source, '        let fmt = AVAudioFormat(standardFormatWithSampleRate: sr,',
                  '        let src = AVAudioSourceNode', '')
    audio_source = replace_section(audio_source, '        if let unit = sonanceEQ, channels <= 2 {', '        node = src',
                  '''        SonanceOutput.connect(src, effect: sonanceEQ, to: engine)
        engine.mainMixerNode.outputVolume = waitingForOutput ? 0 : 1
''')
    audio_source = replace_section(audio_source, '    private func configureMultichannelOutput(', '    private func escapeVirtualDevice(', '')
    audio_source = audio_source.replace('    private var sonancePlayerActive = true',
        '''    private var hardwareRate: Double?
    private var hardwareChannels: Int?
    private var handoff = SonanceOutputHandoff()
    var waitingForOutput: Bool { handoff.waitingForOutput }

    func playOnPhone() {
        handoff.usePhone()
        if running { engine.mainMixerNode.outputVolume = 1 }
    }

    private var sonancePlayerActive = true''', 1)
    audio_source = audio_source.replace('        let cur = sess.currentRoute',
        r'''        let cur = sess.currentRoute
        if !sonancePlayerActive {
            let wasWaiting = waitingForOutput
            let ports = cur.outputs.filter {
                !ETAudioSessionRules.isOwnDevice(portName: $0.portName)
            }.map(\.portType)
            handoff.observe(ports, receiving: ETLinkReceiver.shared.hasPeer)
            if running && wasWaiting != waitingForOutput {
                engine.mainMixerNode.outputVolume = waitingForOutput ? 0 : 1
            }
        }''', 1)
    for before, after in (
        ('        let built = render?.sampleRate', '        let built = hardwareRate'),
        ('built: render?.channels,', 'built: hardwareChannels,'),
        ('        if let route, route.inputs.contains(where: { $0.portType == .builtInMic }) { return }',
         '''        let active = route ?? session.currentRoute
        guard active.inputs.contains(where: { $0.portType == .bluetoothHFP }),
              !active.outputs.contains(where: { $0.portType == .carAudio }) else { return }'''),
        ('        switch escape.decide(onVirtual: onVirtual, onSpeaker: onSpeaker, now: now) {',
         r'''        // Only redirect a self-loop or the handset earpiece. An override
        // expires on route change, unlike the persistent defaultToSpeaker flag.
        let receiver = SonanceOutput.requiresSpeaker(outs.map(\.portType))
        switch escape.decide(onVirtual: onVirtual || receiver, onSpeaker: onSpeaker, now: now) {'''),
        ('        try? AVAudioSession.sharedInstance().setActive(false)\n        if !keepListening { ETLinkReceiver.shared.stop() }',
         '''        if !keepListening {
            handoff.usePhone()
            try? AVAudioSession.sharedInstance().setActive(false)
            ETLinkReceiver.shared.stop()
        }'''),
    ):
        if audio_source.count(before) != 1:
            raise SystemExit(f"Cannot adapt Sonance physical output at {before}")
        audio_source = audio_source.replace(before, after, 1)
# An idle listener must never compete with the source app for the speaker.
# Stop on peer loss even when iOS delivers a configuration-change or a
# delayed interruption-ended callback before the next display tick.
if 'func releaseSonanceOutput()' not in audio_source:
    audio_source = replace_section(audio_source, '    private func followPeer() {',
        '        guard lifecycle.shouldStart(',
        '''    private(set) var ownsSonanceOutput = false
    private var sonanceTapInstalled = false
    private var hasSonanceStream: Bool {
        !sonancePlayerActive && ETLinkReceiver.shared.sonancePeerFrames > 0
    }

    private func releaseSonanceOutput() {
        guard ownsSonanceOutput || running || engine.isRunning else { return }
        stop(keepListening: true)
        handoff.usePhone()
        guard ownsSonanceOutput else { return }
        do {
            try AVAudioSession.sharedInstance().setActive(false)
            ownsSonanceOutput = false
        } catch {
            log.error("Could not release Sonance audio session: \\(error.localizedDescription)")
        }
    }

    private func followPeer() {
        guard !sonancePlayerActive else { return }
        let link = ETLinkReceiver.shared
        if !link.listening { _ = link.start() }
        guard hasSonanceStream else {
            releaseSonanceOutput()
            return
        }
''')
    audio_source = replace_section(audio_source, '            try session.setActive(true)\n            pinInputToBuiltInMic(session)',
        '            let outs = session.currentRoute.outputs',
        '''            try session.setActive(true)
            ownsSonanceOutput = true
            guard hasSonanceStream else { releaseSonanceOutput(); return }
            pinInputToBuiltInMic(session)
            // Never clear the user's selected output during a graph rebuild.
            // Resolve the handset receiver / self-loop before sampling the hardware.
            escapeVirtualDevice(session, route: session.currentRoute)

''')
    for before, after in (
        ('        if active { stop() }', '''        if active {
            releaseSonanceOutput()
            ETLinkReceiver.shared.stop()
        }'''),
        ('        guard !sonancePlayerActive else { return }\n        lifecycle.startAttempted',
         '        guard hasSonanceStream else { releaseSonanceOutput(); return }\n        lifecycle.startAttempted'),
        ('            try? AVAudioSession.sharedInstance().setActive(false)\n            ETLinkReceiver.shared.stop()',
         '''            if ownsSonanceOutput {
                try? AVAudioSession.sharedInstance().setActive(false)
                ownsSonanceOutput = false
            }
            ETLinkReceiver.shared.stop()'''),
        ('        if !sonancePlayerActive {\n            let wasWaiting',
         '''        if !sonancePlayerActive && !hasSonanceStream { releaseSonanceOutput() }
        if hasSonanceStream {
            let wasWaiting'''),
        ('        if running { escapeVirtualDevice(sess, route: cur) }',
         '        if running && hasSonanceStream { escapeVirtualDevice(sess, route: cur) }'),
        ('        if running { pinInputToBuiltInMic(sess, route: cur) }',
         '        if running && hasSonanceStream { pinInputToBuiltInMic(sess, route: cur) }'),
        ('        let src = AVAudioSourceNode {',
         '''        // Legacy EffectDeck chains can contain a second volume or EQ.
        // In Sonance the AU below is the only processor on the routed signal.
        let directToSonance = sonanceEQ != nil
        let src = AVAudioSourceNode {'''),
        ('            if awake, let main = ETPipeline_MainBus() {',
         '            if !directToSonance, awake, let main = ETPipeline_MainBus() {'),
        ('            ETPreviewTone_Render(p, UInt32(n), UInt32(channels), state.sampleRate)',
         '            if !directToSonance { ETPreviewTone_Render(p, UInt32(n), UInt32(channels), state.sampleRate) }'),
        ('                ETMeterTap_Write(Int32(ET_METER_TAP_OUTPUT), nil, UInt32(channels), UInt32(n))',
         '                if !directToSonance { ETMeterTap_Write(Int32(ET_METER_TAP_OUTPUT), nil, UInt32(channels), UInt32(n)) }'),
        ('            ETMeterTap_Write(Int32(ET_METER_TAP_OUTPUT), p, UInt32(channels), UInt32(n))',
         '            if !directToSonance { ETMeterTap_Write(Int32(ET_METER_TAP_OUTPUT), p, UInt32(channels), UInt32(n)) }'),
        ('        SonanceOutput.connect(src, effect: sonanceEQ, to: engine)',
         '''        SonanceOutput.connect(src, effect: sonanceEQ, to: engine)
        if let unit = sonanceEQ {
            do {
                try SonanceRouteTap.install(on: unit)
                sonanceTapInstalled = true
            } catch {
                log.error("Could not install Sonance meter: \\(error.localizedDescription)")
            }
        }'''),
        ('        if let unit = sonanceEQ, unit.engine === engine { engine.detach(unit) }',
         '''        if let unit = sonanceEQ, unit.engine === engine {
            if sonanceTapInstalled { unit.removeTap(onBus: 0) }
            sonanceTapInstalled = false
            engine.detach(unit)
        }'''),
    ):
        audio_source = adapt_once(audio_source, before, after)

# AVAudioPCMBuffer exposes separate channel pointers. Avoid packing or
# allocating audio in the callback and retain the single Mini Meters ring.
meter_header = root / "Sources/Shared/ETMeterTap.h"
meter = root / "Sources/Shared/ETMeterTap.c"
meter_header.write_text(adapt_once(meter_header.read_text(), 'void ETMeterTap_Write(',
    '''void SonanceMeterWriteStereo(int32_t point, const float *left, const float *right, uint32_t frames);
void ETMeterTap_Write('''))
meter_source = meter.read_text()
if 'void SonanceMeterWriteStereo(' not in meter_source:
    meter_source = replace_section(meter_source, '    if (point < 0', '    for (uint32_t i = 0;',
    '''    if (channels == 0) return;
    SonanceMeterWriteStereo(point, planar, planar && channels > 1 ? planar + frames : planar, frames);
}

void SonanceMeterWriteStereo(int32_t point, const float *left, const float *right, uint32_t frames)
{
    if (point < 0 || atomic_load_explicit(&gPoint, memory_order_relaxed) != point) return;
    const uint64_t w = atomic_load_explicit(&gWrite, memory_order_relaxed);
''')
    meter.write_text(meter_source)
for required in ('SonanceOutput.connect(src, effect: sonanceEQ, to: engine)', 'engine.detach(unit)',
                 'options: SonanceOutput.options', 'let built = hardwareRate', 'built: hardwareChannels,',
                 'guard hasSonanceStream else { releaseSonanceOutput(); return }',
                 'if running && hasSonanceStream', 'SonanceRouteTap.install(on: unit)'):
    if required not in audio_source:
        raise SystemExit(f"Missing Sonance audio handoff: {required}")
audio_io.write_text(audio_source)

pipeline_source = pipeline_source.replace(
    '    @State private var routeFallback = false\n'
    '    @State private var lastRouteChange = ""\n'
    '    @State private var routeChangeBurst = false\n'
    '    @State private var carAudioActive = false\n'
    '    @State private var routeReturnedFromSonanceEQ = false\n',
    '    @State private var routeFallback = false\n'
    '    @State private var routeReturnedFromSonanceEQ = false\n'
    '    @State private var carAudioActive = false\n'
    '    @State private var lastRouteChange = ""\n'
    '    @State private var routeChangeBurst = false\n')
pipeline_source = pipeline_source.replace(
    '            routeFallback = io.routeFallback\n'
    '            lastRouteChange = io.lastRouteChange\n'
    '            routeChangeBurst = io.routeChangeBurst\n'
    '            carAudioActive = io.carAudioActive\n'
    '            routeReturnedFromSonanceEQ = io.routeReturnedFromSonanceEQ\n',
    '            routeFallback = io.routeFallback\n'
    '            routeReturnedFromSonanceEQ = io.routeReturnedFromSonanceEQ\n'
    '            carAudioActive = io.carAudioActive\n'
    '            lastRouteChange = io.lastRouteChange\n'
    '            routeChangeBurst = io.routeChangeBurst\n')
pipeline_source = pipeline_source.replace(
    '        .onReceive(io.$routeFallback) { routeFallback = $0 }\n'
    '        .onReceive(io.$lastRouteChange) { lastRouteChange = $0 }\n'
    '        .onReceive(io.$routeChangeBurst) { routeChangeBurst = $0 }\n'
    '        .onReceive(io.$carAudioActive) { carAudioActive = $0 }\n'
    '        .onReceive(io.$routeReturnedFromSonanceEQ) { routeReturnedFromSonanceEQ = $0 }\n',
    '        .onReceive(io.$routeFallback) { routeFallback = $0 }\n'
    '        .onReceive(io.$routeReturnedFromSonanceEQ) { routeReturnedFromSonanceEQ = $0 }\n'
    '        .onReceive(io.$carAudioActive) { carAudioActive = $0 }\n'
    '        .onReceive(io.$lastRouteChange) { lastRouteChange = $0 }\n'
    '        .onReceive(io.$routeChangeBurst) { routeChangeBurst = $0 }\n')
pipeline_source = pipeline_source.replace(
    '    let routeFallback: Bool\n'
    '    let routeChangeBurst: Bool\n'
    '    let lastRouteChange: String\n'
    '    let carAudioActive: Bool\n'
    '    let routeReturnedFromSonanceEQ: Bool\n',
    '    let routeFallback: Bool\n'
    '    let routeReturnedFromSonanceEQ: Bool\n'
    '    let carAudioActive: Bool\n'
    '    let routeChangeBurst: Bool\n'
    '    let lastRouteChange: String\n')
pipeline_source = pipeline_source.replace(
    '        if routeReturnedFromSonanceEQ { return "Audio left the EQ route for \\(currentRoute)" }\n'
    '        if routeChangeBurst { return "Audio route keeps changing" }',
    '        if routeChangeBurst { return "Audio route keeps changing" }\n'
    '        if routeReturnedFromSonanceEQ { return "Audio left the EQ route for \\(currentRoute)" }')
pipeline_source = pipeline_source.replace(
    '        if routeReturnedFromSonanceEQ {\n'
    '            return "iOS moved playback from Sonance EQ to this output; that handoff alone does not mean the EQ is faulty. If the player says EffectDeck Audio or Sonance EQ Audio is unsupported, stop retrying that route. Keep CarPlay selected for car audio (EQ is bypassed), or use a compatible player / local file for EQ. Sonance EQ cannot override iOS route selection."\n'
    '        }\n'
    '        if routeChangeBurst {\n'
    '            return "iOS changed the audio route several times in 30 seconds. Recent changes: \\(lastRouteChange). Stop toggling between routes. For car audio, leave CarPlay selected (EQ is bypassed); for EQ, use a compatible player or local file."\n'
    '        }',
    '        if routeChangeBurst {\n'
    '            return "iOS changed the audio route several times in 30 seconds. Recent changes: \\(lastRouteChange). Stop toggling between routes. For car audio, leave CarPlay selected (EQ is bypassed); for EQ, use a compatible player or local file."\n'
    '        }\n'
    '        if routeReturnedFromSonanceEQ {\n'
    '            return "iOS moved playback from Sonance EQ to this output; that handoff alone does not mean the EQ is faulty. If the player says EffectDeck Audio or Sonance EQ Audio is unsupported, stop retrying that route. Keep CarPlay selected for car audio (EQ is bypassed), or use a compatible player / local file for EQ. Sonance EQ cannot override iOS route selection."\n'
    '        }')
banner_start = pipeline_source.find('private struct ConnectBanner')
title_start = pipeline_source.find('    private var title: String {', banner_start)
existing_presentation_start = pipeline_source.find(
    '    private var presentation: ETRouteStatusPresentation {', banner_start)
body_start = pipeline_source.find('    var body: some View {', title_start)
if min(banner_start, title_start, body_start) < 0:
    raise SystemExit(f"Could not find the ConnectBanner presentation block: {pipeline}")
presentation_block = (
    '    private var presentation: ETRouteStatusPresentation {\n'
    '        ETRouteStatusPresentation.make(\n'
    '            restartNeeded: restartNeeded,\n'
    '            deviceName: UIDevice.current.model,\n'
    '            currentRoute: currentRoute,\n'
    '            routeFallback: routeFallback,\n'
    '            routeReturnedFromSonanceEQ: routeReturnedFromSonanceEQ,\n'
    '            carAudioActive: carAudioActive,\n'
    '            routeChangeBurst: routeChangeBurst,\n'
    '            lastRouteChange: lastRouteChange,\n'
    '            carAudioSpeakerBounce: carAudioSpeakerBounce,\n'
    '            carAudioEQBounce: carAudioEQBounce)\n'
    '    }\n\n'
    '    private var title: String { presentation.title }\n'
    '    private var instruction: String { presentation.instruction }\n\n')
presentation_start = existing_presentation_start if existing_presentation_start >= 0 else title_start
pipeline_source = pipeline_source[:presentation_start] + presentation_block + pipeline_source[body_start:]
if '@State private var carAudioSpeakerBounce = false' not in pipeline_source:
    pipeline_source = pipeline_source.replace(
        '    @State private var routeChangeBurst = false\n',
        '    @State private var routeChangeBurst = false\n'
        '    @State private var carAudioSpeakerBounce = false\n', 1)
if '@State private var carAudioEQBounce = false' not in pipeline_source:
    pipeline_source = pipeline_source.replace(
        '    @State private var carAudioSpeakerBounce = false\n',
        '    @State private var carAudioSpeakerBounce = false\n'
        '    @State private var carAudioEQBounce = false\n', 1)
if '            carAudioSpeakerBounce = io.carAudioSpeakerBounce' not in pipeline_source:
    pipeline_source = pipeline_source.replace(
        '            routeChangeBurst = io.routeChangeBurst\n',
        '            routeChangeBurst = io.routeChangeBurst\n'
        '            carAudioSpeakerBounce = io.carAudioSpeakerBounce\n', 1)
if '            carAudioEQBounce = io.carAudioEQBounce' not in pipeline_source:
    pipeline_source = pipeline_source.replace(
        '            carAudioSpeakerBounce = io.carAudioSpeakerBounce\n',
        '            carAudioSpeakerBounce = io.carAudioSpeakerBounce\n'
        '            carAudioEQBounce = io.carAudioEQBounce\n', 1)
if '.onReceive(io.$carAudioSpeakerBounce)' not in pipeline_source:
    pipeline_source = pipeline_source.replace(
        '        .onReceive(io.$routeChangeBurst) { routeChangeBurst = $0 }\n',
        '        .onReceive(io.$routeChangeBurst) { routeChangeBurst = $0 }\n'
        '        .onReceive(io.$carAudioSpeakerBounce) { carAudioSpeakerBounce = $0 }\n', 1)
if '.onReceive(io.$carAudioEQBounce)' not in pipeline_source:
    pipeline_source = pipeline_source.replace(
        '        .onReceive(io.$carAudioSpeakerBounce) { carAudioSpeakerBounce = $0 }\n',
        '        .onReceive(io.$carAudioSpeakerBounce) { carAudioSpeakerBounce = $0 }\n'
        '        .onReceive(io.$carAudioEQBounce) { carAudioEQBounce = $0 }\n', 1)
pipeline_source = pipeline_source.replace(
    '                routeChangeBurst: routeChangeBurst) {\n'
    '                ConnectBanner(restartNeeded: restartNeeded, currentRoute: outputRoute, routeFallback: routeFallback, routeReturnedFromSonanceEQ: routeReturnedFromSonanceEQ, carAudioActive: carAudioActive, routeChangeBurst: routeChangeBurst, lastRouteChange: lastRouteChange, openTips: { presentSheet(.tips) })',
    '                routeChangeBurst: routeChangeBurst,\n'
    '                carAudioSpeakerBounce: carAudioSpeakerBounce,\n'
    '                carAudioEQBounce: carAudioEQBounce) {\n'
    '                ConnectBanner(restartNeeded: restartNeeded, currentRoute: outputRoute, routeFallback: routeFallback, routeReturnedFromSonanceEQ: routeReturnedFromSonanceEQ, carAudioActive: carAudioActive, routeChangeBurst: routeChangeBurst, carAudioSpeakerBounce: carAudioSpeakerBounce, carAudioEQBounce: carAudioEQBounce, lastRouteChange: lastRouteChange, openTips: { presentSheet(.tips) })')
pipeline_source = pipeline_source.replace(
    '    let routeChangeBurst: Bool\n'
    '    let lastRouteChange: String\n',
    '    let routeChangeBurst: Bool\n'
    '    let carAudioSpeakerBounce: Bool\n'
    '    let carAudioEQBounce: Bool\n'
    '    let lastRouteChange: String\n', 1)
if '    let carAudioEQBounce: Bool' not in pipeline_source:
    pipeline_source = pipeline_source.replace(
        '    let carAudioSpeakerBounce: Bool\n',
        '    let carAudioSpeakerBounce: Bool\n'
        '    let carAudioEQBounce: Bool\n', 1)
pipeline_source = pipeline_source.replace(
    '            routeChangeBurst: routeChangeBurst,\n'
    '            lastRouteChange: lastRouteChange)',
    '            routeChangeBurst: routeChangeBurst,\n'
    '            lastRouteChange: lastRouteChange,\n'
    '            carAudioSpeakerBounce: carAudioSpeakerBounce,\n'
    '            carAudioEQBounce: carAudioEQBounce)', 1)
pipeline_source = pipeline_source.replace(
    'routeFallback || routeReturnedFromSonanceEQ || routeChangeBurst)',
    'routeFallback || routeReturnedFromSonanceEQ || routeChangeBurst || carAudioSpeakerBounce || carAudioEQBounce)')
pipeline_source = pipeline_source.replace(
    'routeFallback || routeReturnedFromSonanceEQ || routeChangeBurst) ? AnyShapeStyle(Color.orange)',
    'routeFallback || routeReturnedFromSonanceEQ || routeChangeBurst || carAudioSpeakerBounce || carAudioEQBounce) ? AnyShapeStyle(Color.orange)')
pipeline_source = pipeline_source.replace(
    'routeFallback || routeReturnedFromSonanceEQ || routeChangeBurst) ? Color.orange',
    'routeFallback || routeReturnedFromSonanceEQ || routeChangeBurst || carAudioSpeakerBounce || carAudioEQBounce) ? Color.orange')
pipeline_source = pipeline_source.replace(
    'carAudioSpeakerBounce: carAudioSpeakerBounce)',
    'carAudioSpeakerBounce: carAudioSpeakerBounce, carAudioEQBounce: carAudioEQBounce)')
pipeline_source = pipeline_source.replace(
    'carAudioSpeakerBounce: carAudioSpeakerBounce, lastRouteChange:',
    'carAudioSpeakerBounce: carAudioSpeakerBounce, carAudioEQBounce: carAudioEQBounce, lastRouteChange:')
pipeline_source = pipeline_source.replace(
    '            carAudioSpeakerBounce = io.carAudioSpeakerBounce\n'
    '            carAudioSpeakerBounce = io.carAudioSpeakerBounce\n',
    '            carAudioSpeakerBounce = io.carAudioSpeakerBounce\n')
pipeline_source = pipeline_source.replace(
    '        .onReceive(io.$carAudioSpeakerBounce) { carAudioSpeakerBounce = $0 }\n'
    '        .onReceive(io.$carAudioSpeakerBounce) { carAudioSpeakerBounce = $0 }\n',
    '        .onReceive(io.$carAudioSpeakerBounce) { carAudioSpeakerBounce = $0 }\n')
if 'var openLocalPlayer: () -> Void = {}' not in pipeline_source:
    pipeline_source = pipeline_source.replace(
        'struct PipelineView: View {\n',
        'struct PipelineView: View {\n'
        '    /// Switch to the built-in file player when a source cannot use the EQ route.\n'
        '    var openLocalPlayer: () -> Void = {}\n', 1)
pipeline_source = pipeline_source.replace(
    'lastRouteChange: lastRouteChange, openTips: { presentSheet(.tips) })',
    'lastRouteChange: lastRouteChange, openTips: { presentSheet(.tips) }, openLocalPlayer: openLocalPlayer)')
if '    let openLocalPlayer: () -> Void' not in pipeline_source:
    pipeline_source = pipeline_source.replace(
        '    let openTips: () -> Void\n',
        '    let openTips: () -> Void\n'
        '    let openLocalPlayer: () -> Void\n', 1)
if '    let noAudioAvailable: Bool' not in pipeline_source:
    pipeline_source = pipeline_source.replace(
        '    let restartNeeded: Bool\n',
        '    let restartNeeded: Bool\n'
        '    let noAudioAvailable: Bool\n', 1)
pipeline_source = pipeline_source.replace(
    'ConnectBanner(restartNeeded: restartNeeded, currentRoute:',
    'ConnectBanner(restartNeeded: restartNeeded, noAudioAvailable: !hasPeer, currentRoute:')
pipeline_source = pipeline_source.replace(
    '                    restartNeeded: restartNeeded,\n'
    '                    routeFallback: routeFallback,',
    '                    restartNeeded: restartNeeded,\n'
    '                    noAudioAvailable: noAudioAvailable,\n'
    '                    routeFallback: routeFallback,')
if 'noAudioAvailable: noAudioAvailable,' not in pipeline_source:
    pipeline_source = re.sub(
        r'(ETRouteStatusPresentation\.shouldOfferLocalPlayerRecovery\(\s*'
        r'restartNeeded: restartNeeded,\n)',
        r'\1                        noAudioAvailable: noAudioAvailable,\n',
        pipeline_source,
        count=1)
if 'Button(action: openLocalPlayer)' not in pipeline_source:
    pipeline_source = pipeline_source.replace(
        '                .accessibilityLabel(restartNeeded ? "Restart required, issue 12" : "Known limitations")\n',
        '                .accessibilityLabel(restartNeeded ? "Restart required, issue 12" : "Known limitations")\n'
        '\n'
        '                if ETRouteStatusPresentation.shouldOfferLocalPlayerRecovery(\n'
        '                    restartNeeded: restartNeeded,\n'
            '                    noAudioAvailable: !hasPeer,\n'
        '                    routeFallback: routeFallback,\n'
        '                    routeReturnedFromSonanceEQ: routeReturnedFromSonanceEQ,\n'
        '                    carAudioActive: carAudioActive,\n'
        '                    routeChangeBurst: routeChangeBurst,\n'
        '                    carAudioSpeakerBounce: carAudioSpeakerBounce,\n'
        '                    carAudioEQBounce: carAudioEQBounce) {\n'
        '                    Button(action: openLocalPlayer) {\n'
        '                        Label("Open Player", systemImage: "music.note")\n'
        '                            .etFont(size: 13, weight: .semibold)\n'
        '                            .padding(.horizontal, 6)\n'
        '                            .padding(.vertical, 7)\n'
        '                    }\n'
        '                    .buttonStyle(.borderedProminent)\n'
        '                    .accessibilityLabel("Open Sonance EQ local audio player")\n'
        '                }\n', 1)
pipeline.write_text(pipeline_source)
