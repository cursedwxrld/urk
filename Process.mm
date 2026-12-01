#include "Process.h"
#include <math.h>
#include <string.h>

static float clampf(float v, float a, float b) {
    return v < a ? a : (v > b ? b : v);
}
static float soft(float v) {
    float a = fabsf(v);
    if (a <= 0.995f) return v;
    return copysignf(0.995f + tanhf((a - 0.995f) * 1.2f) * 0.005f, v);
}

typedef struct {
    float maxEnv, parEnv, upEnv, densEnv, punchEnv;
    float presL, presR, subL, subR, bassL, bassR;
    float airL, airR;
} State;

static State S;

void urk_params_default(UrkaiParams *p) {
    memset(p, 0, sizeof(*p));
    p->micGain = 1.5f;
    p->superLoud = 0.35f;
    p->maximizer = 0.6f;
    p->parallelComp = 0.4f;
    p->presence = 0.3f;
    p->harmonic = 0.25f;
    p->subBoost = 0.2f;
    p->punch = 0.2f;
    p->tubeDrive = 0.15f;
    p->upwardComp = 0.3f;
    p->powerDrive = 0.2f;
    p->bassSlam = 0.15f;
    p->density = 0.2f;
    p->clipPush = 0.1f;
    p->outBoost = 1.8f;
    p->peakProtect = 0;
    p->enabled = 1;
}

static void process_pair(float *L, float *R, const UrkaiParams *p) {
    float l = *L * p->micGain;
    float r = *R * p->micGain;

    if (p->presence > 0.01f) {
        float a = 0.22f;
        S.presL = S.presL * (1 - a) + l * a;
        S.presR = S.presR * (1 - a) + r * a;
        l = l + (l - S.presL) * p->presence * 3.f;
        r = r + (r - S.presR) * p->presence * 3.f;
    }

    if (p->parallelComp > 0.005f) {
        float sq = (l * l + r * r) * 0.5f;
        if (sq > S.parEnv) S.parEnv = 0.12f * S.parEnv + 0.88f * sq;
        else S.parEnv = 0.997f * S.parEnv + 0.003f * sq;
        float rms = sqrtf(fmaxf(S.parEnv, 1e-18f));
        float envDb = 20.f * log10f(rms + 1e-9f);
        float gr = 1.f;
        if (envDb > -28.f) {
            float over = envDb + 28.f;
            gr = powf(10.f, ((0.1f - 1.f) * over) / 20.f);
        }
        float wet = p->parallelComp;
        l = l * (1 - wet) + (l * gr * 28.f) * wet;
        r = r * (1 - wet) + (r * gr * 28.f) * wet;
    }

    if (p->harmonic > 0.005f) {
        float drive = 1.f + p->harmonic * 32.f;
        float nm = 1.f / tanhf(drive);
        float sL = tanhf(l * drive) * nm;
        float sR = tanhf(r * drive) * nm;
        l = l * (1 - p->harmonic * 0.85f) + sL * (p->harmonic * 0.85f);
        r = r * (1 - p->harmonic * 0.85f) + sR * (p->harmonic * 0.85f);
    }

    if (p->subBoost > 0.005f) {
        float a = 0.08f;
        S.subL = S.subL * (1 - a) + l * a;
        S.subR = S.subR * (1 - a) + r * a;
        l += tanhf(S.subL * 4.f) * 0.7f * p->subBoost * 6.f;
        r += tanhf(S.subR * 4.f) * 0.7f * p->subBoost * 6.f;
    }

    if (p->punch > 0.005f) {
        float mono = (fabsf(l) + fabsf(r)) * 0.5f;
        if (mono > S.punchEnv) S.punchEnv = 0.4f * S.punchEnv + 0.6f * mono;
        else S.punchEnv = 0.95f * S.punchEnv + 0.05f * mono;
        float delta = fmaxf(0.f, mono - S.punchEnv);
        float g = 1.f + delta * p->punch * 18.f;
        l *= g; r *= g;
    }

    if (p->tubeDrive > 0.005f) {
        float drive = 1.f + p->tubeDrive * 8.f;
        float nm = 1.f / tanhf(drive);
        l = tanhf(l * drive) * nm * (0.6f + p->tubeDrive * 0.4f);
        r = tanhf(r * drive) * nm * (0.6f + p->tubeDrive * 0.4f);
    }

    if (p->upwardComp > 0.005f) {
        float sq = (l * l + r * r) * 0.5f;
        if (sq > S.upEnv) S.upEnv = 0.3f * S.upEnv + 0.7f * sq;
        else S.upEnv = 0.99f * S.upEnv + 0.01f * sq;
        float rms = sqrtf(fmaxf(S.upEnv, 1e-18f));
        float envDb = 20.f * log10f(rms + 1e-9f);
        float up = 1.f;
        if (envDb < -20.f) {
            float under = -20.f - envDb;
            up = powf(10.f, fminf(under * 0.6f, 18.f) / 20.f);
        }
        float wet = p->upwardComp;
        l = l * (1 - wet) + l * up * wet;
        r = r * (1 - wet) + r * up * wet;
    }

    if (p->powerDrive > 0.005f) {
        float d1 = 1.f + p->powerDrive * 6.f;
        float d2 = 1.f + p->powerDrive * 12.f;
        float sL = tanhf(tanhf(l * d1) * (0.7f + p->powerDrive * 0.4f) * d2) * 1.2f;
        float sR = tanhf(tanhf(r * d1) * (0.7f + p->powerDrive * 0.4f) * d2) * 1.2f;
        l = l * (1 - p->powerDrive * 0.8f) + sL * (p->powerDrive * 0.8f);
        r = r * (1 - p->powerDrive * 0.8f) + sR * (p->powerDrive * 0.8f);
    }

    if (p->bassSlam > 0.005f) {
        float a = 0.06f;
        S.bassL = S.bassL * (1 - a) + l * a;
        S.bassR = S.bassR * (1 - a) + r * a;
        l += tanhf(S.bassL * 5.f) * 0.8f * p->bassSlam * 4.5f;
        r += tanhf(S.bassR * 5.f) * 0.8f * p->bassSlam * 4.5f;
    }

    if (p->density > 0.005f) {
        float satL = tanhf(l * (1.f + p->density * 4.f)) * 1.3f;
        float satR = tanhf(r * (1.f + p->density * 4.f)) * 1.3f;
        l = l * (1 - p->density * 0.7f) + satL * (p->density * 0.7f);
        r = r * (1 - p->density * 0.7f) + satR * (p->density * 0.7f);
    }

    if (p->clipPush > 0.005f) {
        float g = 1.f + p->clipPush * 6.f;
        l *= g; r *= g;
    }

    if (p->superLoud > 0.002f) {
        float boost = 1.f + p->superLoud * 48.f;
        float xL = l * boost, xR = r * boost;
        if (fabsf(xL) >= 0.5f) xL = copysignf(0.5f + tanhf((fabsf(xL) - 0.5f) * 1.4f) * 0.7f, xL);
        if (fabsf(xR) >= 0.5f) xR = copysignf(0.5f + tanhf((fabsf(xR) - 0.5f) * 1.4f) * 0.7f, xR);
        l = xL; r = xR;
    }

    if (p->maximizer > 0.01f) {
        float mono = (fabsf(l) + fabsf(r)) * 0.5f;
        if (mono > S.maxEnv) S.maxEnv = 0.2f * S.maxEnv + 0.8f * mono;
        else S.maxEnv = 0.992f * S.maxEnv + 0.008f * mono;
        float env = fmaxf(S.maxEnv, 1e-6f);
        float maxGain = clampf(0.88f / env, 0.15f, 24.f);
        float wet = p->maximizer;
        l = l * (1 - wet) + l * maxGain * wet;
        r = r * (1 - wet) + r * maxGain * wet;
    }

    l *= p->outBoost;
    r *= p->outBoost;

    if (p->peakProtect) {
        float peak = fmaxf(fabsf(l), fabsf(r));
        if (peak > 0.98f) {
            float s = 0.98f / peak;
            l *= s; r *= s;
        }
    }

    *L = clampf(soft(l), -1.f, 1.f);
    *R = clampf(soft(r), -1.f, 1.f);
}

void urk_process_planar(float *L, float *R, int frames, const UrkaiParams *p) {
    if (!p || !p->enabled || !L) return;
    for (int i = 0; i < frames; i++) {
        float l = L[i];
        float r = R ? R[i] : l;
        process_pair(&l, &r, p);
        L[i] = l;
        if (R) R[i] = r;
    }
}

void urk_process(float *interleaved, int frames, int channels, const UrkaiParams *p) {
    if (!interleaved || !p || !p->enabled || frames <= 0) return;
    if (channels < 1) channels = 1;
    for (int i = 0; i < frames; i++) {
        float l = interleaved[i * channels];
        float r = (channels > 1) ? interleaved[i * channels + 1] : l;
        process_pair(&l, &r, p);
        interleaved[i * channels] = l;
        if (channels > 1) interleaved[i * channels + 1] = r;
    }
}
