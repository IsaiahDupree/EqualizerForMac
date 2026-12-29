// Exercise the generated host and extension transport with the upstream port busy.
#import "LocalLink.h"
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
        [sender start];
        usleep(90000);
        require(!sender.connected, "Route connected without a receiver");
        require([receiver start], "Sonance receiver could not listen independently");
        require(waitFor(^BOOL{ return sender.connected && receiver.hasPeer; }),
                "Sonance sender and receiver did not connect");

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
        struct pollfd monitor = { .fd = upstream, .events = POLLIN };
        require(poll(&monitor, 1, 0) == 0, "Unexpected connection to the upstream listener");
        [sender stop];
        [receiver stop];
        close(upstream);
        printf("Received %d matching stereo frames across two sessions on %d with no connection to 47101.\n",
               2 * frames, ET_LINK_PORT);
    }
    return 0;
}
