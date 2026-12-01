#pragma once
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct {
    float micGain;        // 1.0 = unity
    float superLoud;      // 0..1
    float maximizer;      // 0..1
    float parallelComp;   // 0..1
    float presence;       // 0..1
    float harmonic;       // 0..1
    float subBoost;       // 0..1
    float punch;          // 0..1
    float tubeDrive;      // 0..1
    float upwardComp;     // 0..1
    float powerDrive;     // 0..1
    float bassSlam;       // 0..1
    float density;        // 0..1
    float clipPush;       // 0..1
    float outBoost;       // 1.0 = unity
    int   peakProtect;    // 1 = on
    int   enabled;        // 1 = process
} UrkaiParams;

void urk_params_default(UrkaiParams *p);
void urk_process(float *interleaved, int frames, int channels, const UrkaiParams *p);
void urk_process_planar(float *L, float *R, int frames, const UrkaiParams *p);

#ifdef __cplusplus
}
#endif
