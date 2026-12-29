#pragma once
#include <math.h>
#include <stdbool.h>
#include <stdint.h>
#include <string.h>

static inline float SonanceRouteLevel(float level) {
    return !isfinite(level) || level <= 0 ? 0 : level >= 1 ? 1 : level;
}

// In-place, interleaved audio. Silence travels over the same link as music,
// so zero volume never looks like a disconnected source. Apply both channels
// equally and ramp positive changes for at most 5 ms at 48 kHz.
static inline void SonanceApplyRouteGain(float *samples, uint32_t frames, uint32_t channels,
                                         float previous, float level, bool muted) {
    float gain = muted ? 0 : SonanceRouteLevel(level);
    if (!gain) {
        memset(samples, 0, (size_t)frames * channels * sizeof(float));
        return;
    }
    float start = SonanceRouteLevel(previous);
    if (start == 1 && gain == 1) return;
    uint32_t ramp = frames < 240 ? frames : 240;
    for (uint32_t i = 0; i < frames; ++i) {
        float g = i < ramp ? start + (gain - start) * (float)(i + 1) / ramp : gain;
        for (uint32_t c = 0; c < channels; ++c) samples[i * channels + c] *= g;
    }
}
