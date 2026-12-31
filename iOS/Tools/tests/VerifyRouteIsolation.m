// Exercise the generated host and extension transport with the upstream port busy.
#import "LocalLink.h"
#import "../../HostConfig/SonanceRouteGain.h"
#include <arpa/inet.h>
#include <poll.h>
#include <unistd.h>

static void require(BOOL ok, const char *message) {
    if (!ok) {
        fprintf(stderr, "%s\n", message);
        exit(1);
    }
}

static BOOL waitFor(BOOL (^condition)(void)) {
    for (int i = 0; i < 300; i++) {
        if (condition()) return YES;
        usleep(10000);
    }
    return NO;
}

int main(void) {
    @autoreleasepool {
        int upstream = socket(AF_INET, SOCK_STREAM, 0);
        struct sockaddr_in address = {
            .sin_family = AF_INET, .sin_port = htons(47101),
            .sin_addr.s_addr = htonl(INADDR_LOOPBACK)
        };
        require(upstream >= 0 && bind(upstream, (struct sockaddr *)&address, sizeof(address)) == 0
                && listen(upstream, 1) == 0, "Could not reserve the upstream port");
        ETLinkReceiver *receiver = ETLinkReceiver.shared;
        ETLinkSender *sender = ETLinkSender.shared;
        // A successful TCP connect can be queued behind a previous peer.
        // Hold the real receiver busy past the old 800 ms activation limit.
        require([receiver start], "Could not start receiver");
        int previousPeer = socket(AF_INET, SOCK_STREAM, 0);
        address.sin_port = htons(ET_LINK_PORT);
        require(previousPeer >= 0 && connect(previousPeer, (struct sockaddr *)&address, sizeof(address)) == 0
                && waitFor(^BOOL{ return receiver.hasPeer; }), "Could not hold previous peer");
        [sender start];
        const float queued[] = { 0.125f, -0.125f };
        ETLinkSenderPushInterleaved(queued, 1, 2);
        usleep(1050000);
        require(!sender.connected, "TCP backlog reported as an active Sonance receiver");
        require(sender.sentFrames == 0, "Audio sent to an unacknowledged receiver");
        close(previousPeer);
        require(waitFor(^BOOL{ return sender.connected && receiver.hasPeer; }),
                "No acknowledgement after previous peer left");
        require(receiver.receivedFrames == 0 && sender.sentFrames == 0,
                "Activation replayed audio from before the acknowledgement");
        [sender stop];
        [receiver stop];
        require(waitFor(^BOOL{ return !receiver.listening && !receiver.hasPeer; }),
                "Receiver failed to shut down");
        [sender start];
        usleep(90000);
        require(!sender.connected, "Route connected without a receiver");
        require([receiver start], "Sonance receiver could not listen independently");
        require(waitFor(^BOOL{ return sender.connected && receiver.hasPeer; }),
                "Sonance sender and receiver did not connect");

        require(receiver.sonanceRoutePercent == -1, "Unknown route level interpreted as mute");

        enum { frames = 1024 };
        float input[frames * 2], output[frames * 2];
        for (int i = 0; i < frames; i++) {
            input[2*i] = (i + 1) / 2048.0f;
            input[2*i + 1] = -input[2*i];
        }
        ETLinkSenderPushInterleaved(input, frames, 2);
        require(waitFor(^BOOL{ return receiver.receivedFrames == frames; }),
                "Audio transfer timed out");
        require([receiver readInterleaved:output frames:frames] == frames &&
                memcmp(input, output, sizeof(input)) == 0, "Stereo data did not match");
        [sender stop];
        require(waitFor(^BOOL{ return !sender.connected && !receiver.hasPeer; }),
                "Route did not release the first connection");
        [sender start];
        require(waitFor(^BOOL{ return sender.connected && receiver.hasPeer; }),
                "Route did not reconnect");
        uint64_t before = receiver.receivedFrames;
        input[0] = -0.5f;
        ETLinkSenderPushInterleaved(input, frames, 2);
        require(waitFor(^BOOL{ return receiver.receivedFrames == before + frames; }),
                "Audio did not resume after reconnect");
        require([receiver readInterleaved:output frames:frames] == frames &&
                memcmp(input, output, sizeof(input)) == 0, "Stale audio after reconnect");
        // Queue a full packet and deselect before it can be rendered.
        ETLinkSenderPushInterleaved(input, frames, 2);
        require(waitFor(^BOOL{ return receiver.sonancePeerFrames == frames * 2; }),
                "Pre-disconnect packet was not received");
        [sender stop];
        [sender start];
        require(waitFor(^BOOL{ return receiver.hasPeer && sender.connected && receiver.sonancePeerFrames == 0; }),
                "New selection retained old frame count");
        memset(output, 0xff, sizeof(output));
        require([receiver readInterleaved:output frames:frames] == 0, "Old packet replayed");
        for (int i = 0; i < frames * 2; ++i) require(output[i] == 0, "Old sample leaked");

        // This is the exact gain stage called before the driver's send.
        require(SonanceRouteLevel(NAN) == 0 && SonanceRouteLevel(-1) == 0 &&
                SonanceRouteLevel(2) == 1, "Unsafe gain");
        float packet[frames * 2];
        const float gains[] = {0.25, 0, 0.25, 0.25, 0.25, 1};
        float previous = 1;
        for (int step = 0; step < 6; ++step) {
            BOOL muted = step == 3;
            float target = muted ? 0 : gains[step];
            memcpy(packet, input, sizeof(packet));
            SonanceApplyRouteGain(packet, frames, 2, previous, gains[step], muted);
            previous = target;
            sender.sonanceRoutePercent = muted ? 101 : (int32_t)(100 * target);
            ETLinkSenderPushInterleaved(packet, frames, 2);
            require(waitFor(^BOOL{ return receiver.sonancePeerFrames == (step + 1) * frames; }),
                    "Volume or mute stopped delivery");
            require(receiver.sonanceRoutePercent == sender.sonanceRoutePercent, "Wrong route level");
            require([receiver readInterleaved:output frames:frames] == frames, "Missing frames");
            for (int i = target > 0 ? 480 : 0; i < frames * 2; ++i)
                require(output[i] == input[i] * target, "Incorrect gain after volume change");
        }
        // Simulate a host exit with no active writes, then start the real
        // receiver again while the sender is still trying to reach it.
        [receiver stop];
        require(waitFor(^BOOL{
            [sender sonanceCheckPeer];
            return !sender.connected && !receiver.listening;
        }), "Idle sender failed to detect receiver exit");
        require(receiver.sonanceRoutePercent == -1, "Stale route level after disconnect");
        require([receiver start], "Receiver could not reopen");
        require(waitFor(^BOOL{ return sender.connected && receiver.hasPeer; }),
                "Sender did not reconnect after receiver exit");
        ETLinkSenderPushInterleaved(input, frames, 2);
        require(waitFor(^BOOL{ return receiver.sonancePeerFrames == frames; }) &&
                [receiver readInterleaved:output frames:frames] == frames &&
                memcmp(input, output, sizeof(input)) == 0, "Restart failed to restore stereo audio");

        require(receiver.sonanceRoutePercent == 100, "No level after reconnect");
        struct pollfd monitor = { .fd = upstream, .events = POLLIN };
        require(poll(&monitor, 1, 0) == 0, "Unexpected connection to the upstream listener");
        [sender stop];
        [receiver stop];
        close(upstream);
        printf("Verified stereo, gain, mute, reselect and receiver restart on %d.\n", ET_LINK_PORT);
    }
    return 0;
}
