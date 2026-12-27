// Thousands of strokes: the short way (native/deep.cpp keeps where each one was a moment ago) against the exact one, and how long a picture takes the processor. For tests/run.py.
#include "../native/places.h"
#include "../native/deep.h"
#include "../native/gpu.h"
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <vector>

extern "C" {
void k_deep_start(const double *to_sun, double far, double wide);
void k_place_local(int32_t id, double x, double y, double z);
void k_place_go(int32_t id, const double *by, int32_t e);
void k_place_same(int32_t to, int32_t from);
int32_t k_look(int32_t id);
int32_t k_look_fixed(int32_t id, int32_t e0);
void k_look_exact(bool yes);
void k_scene(int32_t slot);
void k_cuts_done(void);
void k_pixel(double size);
double k_near(int32_t of_sun);
double k_cast(const double *d, double pixel, int32_t strokes, double *n);
double k_ground(double x, double y, double z, double ux, double uy, double uz);
int32_t k_stroke(int32_t kind, double size, int32_t a, int32_t b, int32_t joined);
int32_t k_strokes(void);
}
static std::vector<char> memory[32];
void *gpu_mapped(int at) { if (memory[at].empty()) memory[at].resize(at == SHEETS ? 4 * sizeof(Sheet) * STROKES : 64 * sizeof(Scene)); return memory[at].data(); }
void trouble(const char *, ...) {}

static double dice(void) { return drand48() * 2 - 1; }
static double now(void) { timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return (double)t.tv_sec * 1e3 + (double)t.tv_nsec * 1e-6; }
enum { EYE = 1, HAND = 5, HAND_TO = 6 };
static double worst_way = 0, worst_far = 0;            // how far the two ways are apart: directions, and heights in units or as a share of the height
static int compared = 0;

static void compare(int e) {
    static std::vector<Sheet> kept(STROKES);
    const Sheet *s = (const Sheet *)gpu_mapped(SHEETS);
    k_scene(0);
    int many = k_strokes();
    memcpy(kept.data(), s, sizeof(Sheet) * (size_t)many);
    k_look_exact(true); k_look_fixed(EYE, e); k_scene(0); k_look_exact(false);
    for (int m = 0; m < many; m++) {
        const Sheet &a = kept[(size_t)m], &b = s[m];
        if (!(b.size > -60) || !isfinite(b.n[0])) continue;                              // far too small to be seen
        double way = 0, far = fabs(ldexp(a.v, a.e_v) - ldexp(b.v, b.e_v)), high = fabs(ldexp(b.v, b.e_v)), radius = exp2(b.size);
        for (int i = 0; i < 3; i++) way = fmax(way, fabs(a.n[i] - b.n[i]));
        if (high + radius > 1) worst_way = fmax(worst_way, way * fmin(1, (high + radius)));
        worst_far = fmax(worst_far, far / fmax(1, high));
        compared++;
    }
}

int main(void) {
    int wrong = 0;
    double up[3] = { 0.3, 0.8, 0.52 }, sun[3], l = 0;
    for (double x : up) l += x * x;
    for (double &x : up) x /= sqrt(l);
    l = 0;
    for (int i = 0; i < 3; i++) { sun[i] = up[i] * 0.58 + (i == 0 ? 0.5 : i == 1 ? -0.3 : 0.2); l += sun[i] * sun[i]; }
    for (double &x : sun) x /= sqrt(l);
    k_deep_start(sun, 149597870700.0 * 2048, 695700000.0 * 2048);
    k_pixel(0.00083);
    const double R = 1945600000.0, high = R + k_ground(up[0] * R, up[1] * R, up[2] * R, up[0], up[1], up[2]) + 3400;
    k_place_local(EYE, up[0] * high, up[1] * high, up[2] * high);
    int e = k_look(EYE);
    auto stroke = [&](double away, double size) {                                        // both in units of 2^e
        double to[3], by[3];
        for (int i = 0; i < 3; i++) { to[i] = dice() * away; by[i] = dice() * size * 2; }
        k_place_same(HAND, EYE); k_place_go(HAND, to, e);
        k_place_same(HAND_TO, HAND); k_place_go(HAND_TO, by, e);
        k_stroke(1 + (k_strokes() & 1), log2(size) + e, HAND, HAND_TO, 0);
        k_cuts_done();
    };
    // A person carves everywhere on the way into a grain, walks there, and goes out again.
    double down[3] = { -up[0] + 0.2, -up[1], -up[2] - 0.1 };
    l = 0;
    for (double x : down) l += x * x;
    for (double &x : down) x /= sqrt(l);
    int deepest = 0;
    for (int go = 0; go < 700; go++) {
        double n[3], far = k_cast(down, 0.00083, -1, n), by[3];
        if (!(far > 0)) far = fmax(fabs(k_near(0)), 100);
        const double way = go < 300 ? 0.045 * far : go < 400 ? 0 : -0.06 * far;
        for (int i = 0; i < 3; i++) by[i] = down[i] * way + dice() * 0.004 * far;
        k_place_go(EYE, by, e);
        e = k_look(EYE);
        if (e < deepest) deepest = e;
        if (k_strokes() < 3000) for (int k = 0; k < 6; k++) stroke(4 * far, far * exp2(-3 + 2 * dice()));
        if (go % 7 == 3) { e = k_look(EYE); compare(e); }
    }
    printf("%d strokes, down to 2^%d and out again, seen from %d places: the short way and the exact one differ by %.2g in the direction and by %.2g units, or that share of the way\n", k_strokes(), deepest, 100, worst_way, worst_far);
    if (worst_way > 1e-5 || worst_far > 1e-3 || compared < 100000) { printf("WRONG: the short way is not exact enough\n"); wrong++; }
    // As many as there is room for, all around somebody who walks.
    while (k_strokes() < STROKES) stroke(20000, 200 + 100 * dice());
    double sum = 0;
    for (int go = 0; go < 200; go++) {
        const double by[3] = { 20, 5, -13 };
        k_place_go(EYE, by, e);
        double t = now();
        e = k_look(EYE); k_scene(go & 3);
        sum += now() - t;
    }
    printf("%d strokes: %.2f ms of the processor for a picture\n", k_strokes(), sum / 200);
    if (sum / 200 > 6) { printf("WRONG: too slow\n"); wrong++; }                          // it was 11 to 14 before
    return wrong;
}
