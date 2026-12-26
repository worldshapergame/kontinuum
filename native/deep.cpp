// Places without an end (docs/01-WORLD.md). A place is three whole numbers of 1024 bits, one step is 2^-895 m, and the cosmos is 2^129 m wide.
// The graphics chip never sees these numbers. For each picture this file gives it, for every band of sizes, where the eye is in a window of 32 bits, and what the land does
// there: how high the eye is above it and how it leans, exact however deep somebody has zoomed. It also keeps the strokes of the hand, and finds what a finger points at.
// C++ because numbers this long need products of 128 bits, which Goose does not have, and because it runs for every picture.
//
// The land is one rule: stone is where  height above the ball - all waves < 0.  Wave k is 2^k steps long. Strokes change it one after the other: carved away is the largest
// of both, added is the smallest. A stroke has its own waves, all that are shorter than a quarter of it. So carved stone is as rich as the rest, at every size.
#include "deep.h"
#include <math.h>
#include <stdlib.h>
#include <string.h>

typedef unsigned __int128 u128;
typedef uint64_t u64;
enum { LIMBS = 16, UNIT = 884, LONGEST = UNIT + 27, CUBE = UNIT + 32, BAND = 16, BANDS = 64, STATIC_BAND = 56, SLOTS = 64 };
static const double RADIUS = 1945600000.0;                          // of the moon, in units of 2^-11 m
static const double TOO_FAR = 2400;                                 // radii: from here the moon is smaller than a pixel, and shade.comp draws a point of light
static const double SUN_RADIUS = 1.4336e12, SUN_FAR = 3.0720e14;    // 700,000 km and 150 million km

struct Big { u64 w[LIMBS]; };                                       // two's complement
struct Vec { double x[3]; };

static inline double dot(const double *a, const double *b) { return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]; }
static inline double most(const double *a) { double m = fabs(a[0]); if (fabs(a[1]) > m) m = fabs(a[1]); return fabs(a[2]) > m ? fabs(a[2]) : m; }
static inline double length(const double *a) {                      // squares of these numbers do not fit into a double
    double m = most(a);
    if (m == 0) return 0;
    double x = a[0] / m, y = a[1] / m, z = a[2] / m;
    return m * sqrt(x * x + y * y + z * z);
}

// ── Long numbers ────────────────────────────────────────────────────────────────────────

static void add(Big &a, const Big &b) { u128 c = 0; for (int i = 0; i < LIMBS; i++) { c += (u128)a.w[i] + b.w[i]; a.w[i] = (u64)c; c >>= 64; } }
static void negate(Big &a) { u128 c = 1; for (int i = 0; i < LIMBS; i++) { c += (u64)~a.w[i]; a.w[i] = (u64)c; c >>= 64; } }
static void sub(Big &a, const Big &b) { u128 c = 1; for (int i = 0; i < LIMBS; i++) { c += (u128)a.w[i] + (u64)~b.w[i]; a.w[i] = (u64)c; c >>= 64; } }
static bool below_zero(const Big &a) { return a.w[LIMBS - 1] >> 63; }
static u64 bits64(const Big &a, int bit) {                          // 64 bits from this one on. Outside of the number: 0
    if (bit <= -64 || bit >= LIMBS * 64) return 0;
    if (bit < 0) return a.w[0] << -bit;
    int i = bit >> 6, s = bit & 63;
    u64 v = a.w[i] >> s;
    if (s && i + 1 < LIMBS) v |= a.w[i + 1] << (64 - s);
    return v;
}
static uint32_t bits32(const Big &a, int bit) { return (uint32_t)bits64(a, bit); }
static Big power(int bit) { Big a = {}; if (bit >= 0 && bit < LIMBS * 64) a.w[bit >> 6] = 1ull << (bit & 63); return a; }
static Big whole(double v) {                                        // the nearest whole number towards 0
    Big a = {};
    int e;
    double m = frexp(fabs(v), &e);                                  // v = m * 2^e
    if (m == 0 || !(fabs(v) < INFINITY)) return a;
    u64 n = (u64)ldexp(m, 63);                                      // v = n * 2^(e - 63)
    int s = e - 63;
    if (s <= -64) return a;
    if (s < 0) a.w[0] = n >> -s;
    else {
        int i = s >> 6, r = s & 63;
        if (i < LIMBS) a.w[i] = n << r;
        if (r && i + 1 < LIMBS) a.w[i + 1] = n >> (64 - r);
    }
    if (v < 0) negate(a);
    return a;
}
static double number(Big a) {
    bool minus = below_zero(a);
    if (minus) negate(a);
    int i = LIMBS - 1;
    while (i > 0 && !a.w[i]) i--;
    double v = i > 0 ? ldexp((double)a.w[i], 64 * i) + ldexp((double)a.w[i - 1], 64 * (i - 1)) : (double)a.w[0];
    return minus ? -v : v;
}
static double between(const Big &a, const Big &b) { Big d = a; sub(d, b); return number(d); }
static void cut_below(Big &a, int bit) {                            // a whole number of 2^bit
    for (int i = 0; i < LIMBS && i * 64 < bit; i++) a.w[i] = bit >= (i + 1) * 64 ? 0 : a.w[i] & ~0ull << (bit - i * 64);
}
static Big shifted_down(const Big &a, int bit) {                    // keeps the sign
    Big r;
    u64 fill = below_zero(a) ? ~0ull : 0;
    for (int i = 0; i < LIMBS; i++) {
        int at = bit + i * 64;
        r.w[i] = at >= LIMBS * 64 ? fill : bits64(a, at) | (at > (LIMBS - 1) * 64 && fill ? ~0ull << (LIMBS * 64 - at) : 0);
    }
    return r;
}

// ── The state ───────────────────────────────────────────────────────────────────────────

struct Stroke { Big a[3]; int64_t w[3]; double along[3], far, r; int sign, top; };     // a ball of radius r that went from a along w (2^62 long) for `far` steps. sign: 1 adds, -1 carves. top: its longest wave
enum { MOST_STROKES = 16384, SHAPES = 4096, SHAPE_SLOTS = 16 };
struct Shape { float u[3], bend; float w[3], f; float t0, low, high, r; int32_t e, top; float sign, soft; };
struct Seen {                                                       // what was given to the chip for one camera
    Big at[3];
    int band, last, scale;
    double f, far;                                                  // of the land at the eye: below 0 is inside of the stone. far: |f|, in steps
    double ball[2][3];                                              // from the middle of the moon and of the sun to the eye, in radii
    int shapes, first;
};
static struct {
    Big eye[3], middle[3], sun[3];
    Seen here, seen[SLOTS];                                         // here: where the eye is now
    int newest;
    bool moved;
    float size[LONGEST + 1];                                        // height of wave k / 2^k
    double sum[LONGEST + 1], lean[LONGEST + 1][3];                  // at the newest eye: all waves up to k, in steps. The slope of all waves longer than k
    uint32_t cell[LONGEST + 1][3];
    double part[LONGEST + 1][3];
    int least;                                                      // the shortest wave in these lists
    double ball_f;                                                  // the untouched land at the eye
    Stroke strokes[MOST_STROKES];
    int count;
    struct Near { int i; double q[3], along, f, far; } near[SHAPES];     // the strokes that matter here. q: from the nearest point of its line to the eye
    int nears;
    bool near_full;
    struct { int level, slot; Big corner[3]; } still[256];          // the nodes from the whole cosmos down to the moon and the sun
    int stills;
    uint32_t still_nodes[1024][4];
    int still_used;
} d;

// ── The waves ───────────────────────────────────────────────────────────────────────────

static inline uint32_t dice(uint32_t x, uint32_t y, uint32_t z, uint32_t k) {           // chance() in shaders/relief.glsl, before it becomes a fraction
    uint32_t h = x * 0x8da6b343u ^ y * 0xd8163841u ^ z * 0xcb1ab31fu ^ k * 0x9e3779b9u;
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 13;
    return h & 0xffffu;
}
static float size_of(int bit) {                                     // height of a wave / its length
    int k = bit - UNIT;
    if (k >= 22) return 0.012f;                                     // longer than 2 km: flatter
    if (k >= 1) return 0.05f;
    // Below a millimetre the same land goes on for ever, wave after wave. If each were as steep as the ones above, their slopes would add up without a limit and the ground
    // would stand on its head some hundred steps deeper. So they get gentler, very slowly. And some sizes are rough and some are calm, so that no depth looks like the last one.
    auto rough = [](int at) { return dice((uint32_t)at, 5u, 9u, 1234u) / 65535.0; };
    double x = -k / 5.0, i = floor(x), f = x - i, mood = rough((int)i) * (1 - f) + rough((int)i + 1) * f;
    return (float)(0.044 / sqrt(1 - k / 100.0) * (0.35 + 1.3 * mood));
}
struct Wave { double slope[3], height; };                           // height / 2^k
static inline Wave wave(const uint32_t *c, const double *f, int bit) {
    uint32_t k = (uint32_t)(bit - UNIT);
    double v[8], u[3], du[3];
    for (int i = 0; i < 8; i++) v[i] = dice(c[0] + (i & 1), c[1] + (i >> 1 & 1), c[2] + (i >> 2), k) * (2.0 / 65535) - 1;
    for (int i = 0; i < 3; i++) { u[i] = f[i] * f[i] * (3 - 2 * f[i]); du[i] = 6 * f[i] * (1 - f[i]); }
    double k1 = v[1] - v[0], k2 = v[2] - v[0], k3 = v[4] - v[0], k4 = v[0] - v[1] - v[2] + v[3], k5 = v[0] - v[2] - v[4] + v[6], k6 = v[0] - v[1] - v[4] + v[5],
           k7 = -v[0] + v[1] + v[2] - v[3] + v[4] - v[5] - v[6] + v[7], s = d.size[bit];
    return { { du[0] * (k1 + k4 * u[1] + k6 * u[2] + k7 * u[1] * u[2]) * s, du[1] * (k2 + k5 * u[2] + k4 * u[0] + k7 * u[2] * u[0]) * s, du[2] * (k3 + k6 * u[0] + k5 * u[1] + k7 * u[0] * u[1]) * s },
             (v[0] + k1 * u[0] + k2 * u[1] + k3 * u[2] + k4 * u[0] * u[1] + k5 * u[1] * u[2] + k6 * u[2] * u[0] + k7 * u[0] * u[1] * u[2]) * s };
}

// The same height with as many digits as somebody deep below needs. A fraction is n words long, the highest first at [n - 1]. All of them are from 0 to 1.
static void times(int n, const u64 *a, const u64 *b, u64 *out) {
    u64 all[2 * LIMBS] = {};
    for (int i = 0; i < n; i++) {
        u128 c = 0;
        for (int j = 0; j < n; j++) { c += (u128)a[i] * b[j] + all[i + j]; all[i + j] = (u64)c; c >>= 64; }
        all[i + n] = (u64)c;
    }
    memcpy(out, all + n, (size_t)n * 8);
}
static int compare(int n, const u64 *a, const u64 *b) { for (int i = n - 1; i >= 0; i--) if (a[i] != b[i]) return a[i] < b[i] ? -1 : 1; return 0; }
static void plus(int n, u64 *a, const u64 *b) { u128 c = 0; for (int i = 0; i < n; i++) { c += (u128)a[i] + b[i]; a[i] = (u64)c; c >>= 64; } }
static void minus(int n, u64 *a, const u64 *b) { u128 c = 1; for (int i = 0; i < n; i++) { c += (u128)a[i] + (u64)~b[i]; a[i] = (u64)c; c >>= 64; } }
static void mix(int n, u64 *a, const u64 *b, const u64 *t) {        // a + (b - a) t
    u64 gap[LIMBS];
    bool up = compare(n, a, b) <= 0;
    memcpy(gap, up ? b : a, (size_t)n * 8);
    minus(n, gap, up ? a : b);
    times(n, gap, t, gap);
    if (up) plus(n, a, gap); else minus(n, a, gap);
}
// Adds wave `bit` at place p to `sum`, which counts in 2^unit steps.
static void add_height(Big &sum, const Big *p, int bit, int unit) {
    int n = (bit - unit + 24 + 63) / 64;
    if (n > LIMBS) n = LIMBS;
    if (n < 1) n = 1;
    u64 u[3][LIMBS];
    uint32_t c[3];
    for (int i = 0; i < 3; i++) {
        u64 f[LIMBS], g[LIMBS];
        for (int j = 0; j < n; j++) f[j] = bits64(p[i], bit - 64 * (n - j));
        c[i] = bits32(p[i], bit);
        times(n, f, f, u[i]);
        for (int j = 0; j < n; j++) g[j] = ~(f[j] >> 1 | (j + 1 < n ? f[j + 1] << 63 : 0));             // 3/4 - f/2: a quarter of 3 - 2f
        g[n - 1] -= 1ull << 62;
        times(n, u[i], g, u[i]);
        for (int j = n - 1; j >= 0; j--) u[i][j] = u[i][j] << 2 | (j ? u[i][j - 1] >> 62 : 0);
    }
    u64 v[4][LIMBS] = {};
    for (int i = 0; i < 4; i++) {                                   // corners are 16 bits long, so the first step needs no long product
        uint32_t a = dice(c[0], c[1] + (i & 1), c[2] + (i >> 1), (uint32_t)(bit - UNIT)), b = dice(c[0] + 1, c[1] + (i & 1), c[2] + (i >> 1), (uint32_t)(bit - UNIT));
        u64 gap = a < b ? b - a : a - b, step[LIMBS];
        u128 carry = 0;
        for (int j = 0; j < n; j++) { carry += (u128)u[0][j] * gap; step[j] = (u64)carry; carry >>= 64; }
        for (int j = 0; j < n; j++) step[j] = step[j] >> 16 | (j + 1 < n ? step[j + 1] : (u64)carry) << 48;
        v[i][n - 1] = (u64)a << 48;
        if (a < b) plus(n, v[i], step); else minus(n, v[i], step);
    }
    mix(n, v[0], v[1], u[1]); mix(n, v[2], v[3], u[1]); mix(n, v[0], v[2], u[2]);
    // v is (height / size + 1) / 2 * 65535 / 65536
    u64 half[LIMBS] = {};
    half[n - 1] = 0x7fff800000000000ull;
    bool low = compare(n, v[0], half) < 0;
    u64 m[LIMBS];
    memcpy(m, low ? half : v[0], (size_t)n * 8);
    minus(n, m, low ? v[0] : half);
    u64 size = (u64)ldexp(2.0 * (double)d.size[bit] * (65536.0 / 65535.0), 64);
    u128 carry = 0;
    for (int j = 0; j < n; j++) { carry += (u128)m[j] * size; if (j) m[j - 1] = (u64)carry; else {} carry >>= 64; if (j == n - 1) m[j] = (u64)carry; }
    // m is now one word too low: it was divided by 2^64 while it was multiplied
    Big r = {};
    int down = 64 * n - (bit - unit);                               // of the n words, so many bits are behind the point
    for (int j = 0; j < LIMBS; j++) {
        int at = down + 64 * j;
        u64 x = 0;
        int i = at >> 6, s = at & 63;
        if (i < n) x = m[i] >> s | (s && i + 1 < n ? m[i + 1] << (64 - s) : 0);
        r.w[j] = x;
    }
    if (low) negate(r);
    add(sum, r);
}

// |q| - r, exact to 2^unit steps. q and r are whole numbers of that size.
static Big ball_height(const Big *q, const Big &r) {
    Big y;
    double guess;
    u64 square[2 * LIMBS] = {};
    double v[3];
    for (int i = 0; i < 3; i++) {
        Big a = q[i];
        v[i] = number(a);
        if (below_zero(a)) negate(a);
        u128 over = 0;
        u64 one[2 * LIMBS] = {};
        for (int j = 0; j < LIMBS; j++) {
            if (!a.w[j]) continue;
            u128 c = 0;
            for (int k = 0; k < LIMBS; k++) { c += (u128)a.w[j] * a.w[k] + one[j + k]; one[j + k] = (u64)c; c >>= 64; }
            one[j + LIMBS] = (u64)c;
        }
        for (int j = 0; j < 2 * LIMBS; j++) { over += (u128)square[j] + one[j]; square[j] = (u64)over; over >>= 64; }
    }
    guess = length(v);
    y = whole(guess);
    for (int go = 0; go < 60; go++) {                               // each round brings 50 more bits
        u64 mine[2 * LIMBS] = {};
        for (int j = 0; j < LIMBS; j++) {
            if (!y.w[j]) continue;
            u128 c = 0;
            for (int k = 0; k < LIMBS; k++) { c += (u128)y.w[j] * y.w[k] + mine[j + k]; mine[j + k] = (u64)c; c >>= 64; }
            mine[j + LIMBS] = (u64)c;
        }
        bool more = compare(2 * LIMBS, square, mine) >= 0;
        u64 rest[2 * LIMBS];
        memcpy(rest, more ? square : mine, sizeof rest);
        minus(2 * LIMBS, rest, more ? mine : square);
        int i = 2 * LIMBS - 1;
        while (i > 0 && !rest[i]) i--;
        // rest / (2 guess), without a number that is too large for a double
        int e;
        double g = frexp(guess, &e), top = (double)rest[i] + (i ? ldexp((double)rest[i - 1], -64) : 0), step = ldexp(top / (2 * g), 64 * i - e);
        if (step < 0.75) break;
        Big s = whole(step < 1 ? 1 : step);
        if (more) add(y, s); else sub(y, s);
    }
    sub(y, r);
    return y;
}

// ── What the chip gets ──────────────────────────────────────────────────────────────────

static void put(int64_t offset, const void *from, int64_t n) { k_write(DEEP, offset, (Bytes){ (uint8_t *)from, n }); }

static double soft_of(double r) { return 0.12 * r; }                // so wide is the rounded edge where a stroke meets the rest
static double join(double a, double b, double soft) {               // the smaller one, with a rounded edge
    double h = soft - fabs(a - b);
    double m = a < b ? a : b;
    return h > 0 ? m - h * h / (4 * soft) : m;
}

// The stroke seen from the eye at p: q, how far along its line, and its own land there, without the waves.
static double from_stroke(const Stroke &s, const Big *p, double *q, double *along, double *beyond) {
    double v[3];
    for (int i = 0; i < 3; i++) v[i] = between(p[i], s.a[i]);
    double h = dot(v, s.along), on = h < 0 ? 0 : h > s.far ? s.far : h;
    for (int i = 0; i < 3; i++) q[i] = v[i] - s.along[i] * on;
    *along = on;
    *beyond = h - on;
    return length(q) - s.r;
}
static double exact_stroke(const Stroke &s, const Big *p, int unit, const Big &waves) {         // the same with waves, however little is left
    Big v[3], h = {};
    for (int i = 0; i < 3; i++) { v[i] = p[i]; sub(v[i], s.a[i]); }
    if (s.far > 0) {
        for (int i = 0; i < 3; i++) {                               // v * w, both with a sign
            Big a = v[i], r = {};
            bool low = below_zero(a) != (s.w[i] < 0);
            if (below_zero(a)) negate(a);
            u64 w = (u64)(s.w[i] < 0 ? -s.w[i] : s.w[i]);
            u128 c = 0;
            for (int j = 0; j < LIMBS; j++) { c += (u128)a.w[j] * w; r.w[j] = (u64)c; c >>= 64; }
            if (low) negate(r);
            add(h, r);
        }
        h = shifted_down(h, 62);
        double on = number(h);
        if (below_zero(h)) h = Big{};
        else if (on > s.far) h = whole(s.far);
        for (int i = 0; i < 3; i++) {
            Big a = h, r = {};
            u64 w = (u64)(s.w[i] < 0 ? -s.w[i] : s.w[i]);
            u128 c = 0;
            for (int j = 0; j < LIMBS; j++) { c += (u128)a.w[j] * w; r.w[j] = (u64)c; c >>= 64; }
            r = shifted_down(r, 62);
            if (s.w[i] < 0) add(v[i], r); else sub(v[i], r);
        }
    }
    for (int i = 0; i < 3; i++) v[i] = shifted_down(v[i], unit);
    Big out = ball_height(v, shifted_down(whole(s.r), unit));
    if (s.sign < 0) negate(out);
    sub(out, waves);
    return ldexp(number(out), unit);
}

// Everything about the land at place p. `unit`: exact to 2^unit steps.
static double look(const Big *p, int unit) {
    d.least = unit + 4 < 1 ? 1 : unit + 4;
    double q[3];
    for (int i = 0; i < 3; i++) q[i] = between(p[i], d.middle[i]);
    double r = ldexp(RADIUS, UNIT), high = length(q) - r;
    double all = 0;
    if (d.least > LONGEST) d.least = LONGEST;
    for (int k = d.least; k <= LONGEST; k++) {
        for (int i = 0; i < 3; i++) { d.cell[k][i] = bits32(p[i], k); d.part[k][i] = (double)bits64(p[i], k - 64) * 0x1p-64; if (d.part[k][i] >= 1) d.part[k][i] = 1 - 0x1p-53; }
        Wave w = wave(d.cell[k], d.part[k], k);
        all += ldexp(w.height, k);
        d.sum[k] = all;
        for (int i = 0; i < 3; i++) d.lean[k][i] = w.slope[i];
    }
    double lean[3] = { 0, 0, 0 };
    for (int k = LONGEST; k >= d.least; k--) for (int i = 0; i < 3; i++) { double own = d.lean[k][i]; d.lean[k][i] = lean[i]; lean[i] += own; }

    // Which strokes matter? Those that are not far smaller than a pixel. For some of them, and for the land, a double has too few digits.
    d.nears = 0;
    d.near_full = false;
    bool exact_land = fabs(high) < r * 0.5 && fabs(high - all) < r * 0x1p-20;
    int exact[64], exacts = 0;
    for (int i = 0; i < d.count; i++) {
        const Stroke &s = d.strokes[i];
        double v[3], along, beyond, f = from_stroke(s, p, v, &along, &beyond);
        if (f > s.r * 4000) continue;                               // smaller than half a pixel
        if (d.nears == SHAPES) { d.near_full = true; break; }
        auto &n = d.near[d.nears];
        n.i = i; memcpy(n.q, v, sizeof v); n.along = along; n.far = beyond;
        n.f = s.sign * f - (s.top >= d.least ? d.sum[s.top > LONGEST ? LONGEST : s.top] : 0);
        if (fabs(n.f) < 0x1p-24 * s.r && exacts < 64) exact[exacts++] = d.nears;
        d.nears++;
    }
    d.ball_f = high - all;
    if (exact_land || exacts) {
        Big sum = {};
        for (int k = d.least; k <= LONGEST; k++) {
            add_height(sum, p, k, unit);
            for (int e = 0; e < exacts; e++) {
                auto &n = d.near[exact[e]];
                const Stroke &s = d.strokes[n.i];
                if ((s.top < d.least ? d.least : s.top > LONGEST ? LONGEST : s.top) == k) n.f = exact_stroke(s, p, unit, s.top < d.least ? Big{} : sum);
            }
        }
        if (exact_land) {
            Big v[3];
            for (int i = 0; i < 3; i++) { v[i] = p[i]; sub(v[i], d.middle[i]); v[i] = shifted_down(v[i], unit); }
            Big h = ball_height(v, shifted_down(whole(r), unit));
            sub(h, sum);
            d.ball_f = ldexp(number(h), unit);
        }
    }
    double f = d.ball_f;
    for (int i = 0; i < d.nears; i++) {
        const Stroke &s = d.strokes[d.near[i].i];
        f = s.sign > 0 ? join(f, d.near[i].f, soft_of(s.r)) : -join(-f, -d.near[i].f, soft_of(s.r));
    }
    return f;
}

static int floor_log2(double v) { int e; frexp(v, &e); return e - 1; }
static float bounded(double v) { return v > 1e30 ? 1e30f : v < -1e30 ? -1e30f : (float)v; }

// Works out everything about the place where the eye is now, if it has moved.
static void refresh(void) {
    if (!d.moved) return;
    d.moved = false;
    Seen &s = d.here;
    // How near is the stone? That decides how many digits are needed, and which size of numbers comes first.
    double f = 0, far = 0;
    int unit = s.scale - 20;
    for (int go = 0; go < 80; go++) {
        if (unit < 0) unit = 0;
        f = look(d.eye, unit);
        far = fabs(f);
        if (far > ldexp(1, unit + 22) || unit == 0) break;
        unit -= 24;
    }
    if (far < 4096) far = 4096;
    s.band = (floor_log2(far) - 12) / BAND;
    if (s.band < 0) s.band = 0;
    if (s.band > BANDS - 1) s.band = BANDS - 1;
    s.scale = floor_log2(far) - 12;
    s.far = far;
    for (int i = 0; i < 3; i++) { s.at[i] = d.eye[i]; cut_below(s.at[i], s.band * BAND); }
    s.f = look(s.at, s.band * BAND - 24 < 0 ? 0 : s.band * BAND - 24);
    for (int i = 0; i < 3; i++) { s.ball[0][i] = between(s.at[i], d.middle[i]) / ldexp(RADIUS, UNIT); s.ball[1][i] = between(s.at[i], d.sun[i]) / ldexp(SUN_RADIUS, UNIT); }
}

extern "C" void k_eye_put(int32_t slot) {                           // tells the chip about the eye, as camera number `slot`
    slot &= SLOTS - 1;
    refresh();
    d.newest = slot;
    Seen &s = d.seen[slot];
    s = d.here;
    double to[3];
    for (int i = 0; i < 3; i++) to[i] = between(s.at[i], d.middle[i]);
    double reach = length(s.ball[0]) < TOO_FAR ? length(to) * 1.001 + 2 * ldexp(RADIUS, UNIT) : 0;                // 0: it is smaller than a pixel
    s.last = STATIC_BAND > s.band ? STATIC_BAND : s.band;
    while (s.last < BANDS - 1 && ldexp(1, s.last * BAND + 27) < reach) s.last++;

    // The windows: each band counts in steps of 2^(16 b). Its window is 2^32 wide, and the eye is always in the third quarter. All bits below the 30th are the true ones.
    static uint32_t out[DEEP_SLOT / 4];
    Big start[3];
    for (int i = 0; i < 3; i++) start[i] = s.at[i];
    int from = s.band, to_band = s.last + 1 < BANDS ? s.last + 1 : BANDS - 1;
    for (int b = from; b <= to_band; b++) {
        uint32_t *o = out + b * 16;
        for (int i = 0; i < 3; i++) {
            auto window = [&](int band) { uint32_t low = bits32(start[i], band * BAND); return low + ((2u - (low >> 30)) << 30); };
            uint32_t eye = window(b);
            // `over`: what has to be added to a place in the window to get the true one, 64 bits of it
            u64 truth = bits64(start[i], b * BAND), over = truth - eye;
            o[i] = eye;
            o[4 + i] = (uint32_t)(over >> 16) + (b + 1 < BANDS ? window(b + 1) - bits32(start[i], (b + 1) * BAND) : 0);
            o[8 + i] = (uint32_t)over;
            o[12 + i] = (uint32_t)(over >> 32);
        }
        float ball = bounded(ldexp(RADIUS, UNIT - b * BAND)), fb = bounded(ldexp(d.ball_f, -b * BAND));
        double way = length(to);
        float bend = (float)ldexp(1 / ldexp(way, -b * BAND < -1000 ? -1000 : -b * BAND), 0);
        if (!(bend < 1e30f)) bend = 1e30f;
        memcpy(o + 3, &ball, 4); memcpy(o + 7, &fb, 4); memcpy(o + 11, &bend, 4);
        o[15] = (uint32_t)d.nears;
    }
    put(DEEP_AT + (int64_t)slot * DEEP_SLOT + from * 64, out + from * 16, (to_band - from + 1) * 64);
    static float waves[LONGEST + 1][4];
    for (int k = d.least; k <= LONGEST; k++) { for (int i = 0; i < 3; i++) waves[k][i] = (float)d.lean[k][i]; waves[k][3] = (float)ldexp(d.sum[k], -k); }
    put(DEEP_AT + (int64_t)slot * DEEP_SLOT + BANDS * 64 + (int64_t)d.least * 16, waves[d.least], (LONGEST - d.least + 1) * 16);

    // The bands above the moon hold only a few nodes that never change: which of them are around the eye?
    static uint32_t top[96];
    for (int b = from > STATIC_BAND ? from : STATIC_BAND; b <= to_band; b++) {
        memset(top, 0, sizeof top);
        int level = b * BAND + 30;
        for (int n = 0; n < d.stills; n++) {
            if (d.still[n].level != level) continue;
            uint32_t bit = 0;
            bool here = true;
            for (int i = 0; i < 3; i++) {
                Big a = s.at[i];
                cut_below(a, level);
                double off = ldexp(between(d.still[n].corner[i], a), -level);
                if (off < -1.5 || off > 1.5) { here = false; break; }
                bit |= (uint32_t)(2 + (int)off) << (2 * i);
            }
            if (!here) continue;
            top[bit] = (uint32_t)d.still[n].slot;
            top[80 + (bit >> 5)] |= 1u << (bit & 31);
        }
        put(DEEP_AT + (int64_t)slot * DEEP_SLOT + BANDS * 64 + (LONGEST + 1) * 16 + (b - STATIC_BAND) * 384, top, sizeof top);
    }

    // The strokes, each in its own size of numbers.
    static Shape shapes[SHAPES];
    s.shapes = d.nears;
    s.first = (slot % SHAPE_SLOTS) * SHAPES;
    for (int i = 0; i < d.nears; i++) {
        const auto &n = d.near[i];
        const Stroke &t = d.strokes[n.i];
        Shape &o = shapes[i];
        double way = length(n.q), least = t.r * 0x1p-20;
        if (way < least) way = least;
        o.e = floor_log2(way > t.r ? way : t.r);
        for (int k = 0; k < 3; k++) { o.u[k] = (float)(n.q[k] / way); o.w[k] = (float)t.along[k]; }
        o.bend = (float)(ldexp(1, o.e) / way);
        o.f = bounded(ldexp(n.f, -s.scale));
        o.t0 = bounded(ldexp(n.far, -o.e)); o.low = bounded(ldexp(-n.along, -o.e)); o.high = bounded(ldexp(t.far - n.along, -o.e));
        o.r = (float)ldexp(t.r, -o.e);
        o.top = t.top > LONGEST ? LONGEST : t.top < d.least - 1 ? d.least - 1 : t.top;
        o.sign = (float)t.sign;
        o.soft = (float)ldexp(soft_of(t.r), -o.e);
    }
    if (d.nears) k_write(SHAPES_AT, (int64_t)s.first * (int64_t)sizeof(Shape), (Bytes){ (uint8_t *)shapes, (int64_t)d.nears * (int64_t)sizeof(Shape) });
}

// What the picture needs to know about a camera. See `Eye` in src/rays.goose.
extern "C" double k_eye_info(int32_t slot, int32_t what) {       // slot -1: where the eye is now
    if (slot < 0) refresh();
    const Seen &s = slot < 0 ? d.here : d.seen[slot & (SLOTS - 1)];
    switch (what) {
        case 0: return s.band;
        case 1: return s.last;
        case 2: return s.scale;
        case 3: return ldexp(s.far, -(UNIT + 11));                  // metres to the stone
        case 4: case 5: case 6: return s.ball[0][what - 4];
        case 7: case 8: case 9: return s.ball[1][what - 7];
        case 10: return s.shapes;
        case 11: return s.first;
        case 12: return ldexp(s.f, -(UNIT + 11));
        case 13: return ldexp(1, s.scale - s.band * BAND);
    }
    return 0;
}
// From camera `now` to camera `before`, in the size of the picture `now`. axis 3: how much larger the numbers of the picture before are.
extern "C" double k_eye_gone(int32_t now, int32_t before, int32_t axis) {
    const Seen &a = d.seen[now & (SLOTS - 1)], &b = d.seen[before & (SLOTS - 1)];
    if (axis == 3) { int n = b.scale - a.scale; return ldexp(1, n > 60 ? 60 : n < -60 ? -60 : n); }
    double v = ldexp(between(b.at[axis], a.at[axis]), -a.scale);
    return v > 1e30 ? 1e30 : v < -1e30 ? -1e30 : v;
}

// ── The eye ─────────────────────────────────────────────────────────────────────────────

static double steps(double metres) { return ldexp(metres, UNIT + 11); }

extern "C" void k_eye_units(double x, double y, double z) {         // units of 2^-11 m from the middle of the moon, as in Stage 0
    double v[3] = { x, y, z };
    for (int i = 0; i < 3; i++) { d.eye[i] = d.middle[i]; add(d.eye[i], whole(ldexp(v[i], UNIT))); }
    d.moved = true;
}
extern "C" void k_eye_move(double x, double y, double z) {          // metres. The eye never leaves the cosmos
    double v[3] = { x, y, z };
    d.moved = true;
    for (int i = 0; i < 3; i++) {
        double here = between(d.eye[i], d.middle[i]), there = here + steps(v[i]), edge = ldexp(1, 1022);
        if (there > edge || there < -edge) continue;
        add(d.eye[i], whole(steps(v[i])));
    }
}
extern "C" double k_eye_from_middle(int32_t axis) { return ldexp(between(d.eye[axis], d.middle[axis]), -(UNIT + 11)); }       // metres
extern "C" double k_land_here(void) { refresh(); return ldexp(d.here.f, -(UNIT + 11)); }                 // metres above the land, now
extern "C" double k_eye_to_sun(int32_t axis) { return ldexp(between(d.sun[axis], d.eye[axis]), -(UNIT + 11)); }

// The ground on a line: through a place near the ball (units of 2^-11 m from its middle), in direction u. Gives back how many units from there it is, by halving the way. guess: somewhere near it.
// As in Stage 0, only waves from two units on, and no strokes. For a person who walks, and for the tests.
extern "C" double k_ground(double x, double y, double z, double ux, double uy, double uz, double guess, double about) {
    const double at[3] = { x, y, z }, u[3] = { ux, uy, uz };
    auto over = [&](double h) {
        double p[3], all = 0;
        for (int i = 0; i < 3; i++) p[i] = at[i] + u[i] * h;
        for (int k = 1; k <= LONGEST - UNIT; k++) {
            uint32_t c[3];
            double f[3];
            for (int i = 0; i < 3; i++) { double v = ldexp(p[i], -k), g = floor(v); c[i] = (uint32_t)(int64_t)g + (0x80000000u >> k); f[i] = v - g; }
            all += ldexp(wave(c, f, UNIT + k).height, k);
        }
        return length(p) - RADIUS > all;
    };
    double low = guess - about, high = guess + about;
    while (over(low)) low -= about *= 2;
    while (!over(high)) high += about *= 2;
    while (high - low > 0x1p-6) { double m = 0.5 * (low + high); if (over(m)) high = m; else low = m; }
    return high;
}

// ── What is where ───────────────────────────────────────────────────────────────────────

static inline double grown(const double *u, double bend, const double *x) {             // |q + x| - |q|, for u = q / |q| and bend = 1 / |q|
    double m = most(x);
    if (m == 0) return 0;
    double y[3] = { x[0] / m, x[1] / m, x[2] / m }, b = bend * m, a = 2 * dot(u, y) + b * dot(y, y), in = 1 + b * a;
    return m * a / (1 + sqrt(in > 0 ? in : 0));
}
// The land at x steps from the eye, with all waves from 2^fine steps on. The same rule as in shaders/make.comp.
static double land(const double *x, int fine) {
    const Seen &s = d.here;
    double r = length(x);
    int longest = (r > 0 ? floor_log2(r) : 0) + 30;
    if (fine < d.least) fine = d.least;
    if (fine > LONGEST) fine = LONGEST;
    if (longest > LONGEST) longest = LONGEST;
    if (longest < fine) longest = fine;
    static double height[LONGEST + 1];
    double all = 0;
    for (int k = fine; k <= longest; k++) {
        uint32_t c[3];
        double f[3];
        for (int i = 0; i < 3; i++) { double v = d.part[k][i] + ldexp(x[i], -k), g = floor(v); c[i] = d.cell[k][i] + (uint32_t)(int64_t)g; f[i] = v - g; }
        all += ldexp(wave(c, f, k).height, k);
        height[k] = all;
    }
    double before = fine > d.least ? d.sum[fine - 1] : 0, way = length(s.ball[0]), u[3] = { s.ball[0][0] / way, s.ball[0][1] / way, s.ball[0][2] / way };
    double f = d.ball_f + d.sum[longest] - before + grown(u, 1 / (way * ldexp(RADIUS, UNIT)), x) - dot(d.lean[longest], x) - all;
    for (int i = 0; i < d.nears; i++) {
        const auto &n = d.near[i];
        const Stroke &t = d.strokes[n.i];
        double h = dot(t.along, x) + n.far, low = -n.along, high = t.far - n.along, y[3], q = length(n.q);
        h = h < low ? low : h > high ? high : h;
        for (int k = 0; k < 3; k++) y[k] = x[k] - t.along[k] * h;
        double v[3] = { n.q[0], n.q[1], n.q[2] };
        if (q > 0) for (int k = 0; k < 3; k++) v[k] /= q;
        double g = n.f + t.sign * (q > 0 ? grown(v, 1 / q, y) : length(y));
        int top = t.top > LONGEST ? LONGEST : t.top;
        if (top >= fine) {
            int cut = top < longest ? top : longest;
            g += d.sum[cut] - before - height[cut];
            if (top > longest) for (int k = 0; k < 3; k++) g -= (d.lean[longest][k] - d.lean[top][k]) * x[k];
        } else if (top >= d.least) g += d.sum[top];
        f = t.sign > 0 ? join(f, g, soft_of(t.r)) : -join(-f, -g, soft_of(t.r));
    }
    return f;
}
extern "C" double k_land(double x, double y, double z, double fine) {                    // metres from the eye; metres above the land. fine: the shortest wave that counts
    refresh();
    double v[3] = { steps(x), steps(y), steps(z) };
    return ldexp(land(v, floor_log2(steps(fine))), -(UNIT + 11));
}
// How far is the stone in this direction (a unit vector)? Metres, from the eye. Below 0: there is none. pixel: how large one is at 1 m.
extern "C" double k_pick(double x, double y, double z, double pixel) {
    refresh();
    const Seen &s = d.here;
    double u[3] = { x, y, z }, near = s.far, t = near * 0.05, was = 0, limit = (length(s.ball[0]) + 1.1) * ldexp(RADIUS, UNIT);
    // From space: begin where the way meets the moon
    double b = dot(s.ball[0], u), c = dot(s.ball[0], s.ball[0]) - 1.02 * 1.02;
    if (c > 0) {
        if (length(s.ball[0]) > 1e6) return -1;
        double in = b * b - c;
        if (in < 0 || b > 0) return -1;
        double first = (-b - sqrt(in)) * ldexp(RADIUS, UNIT);
        if (first > t) t = first;
    }
    double v[3];
    bool inside = s.f < 0;
    for (int i = 0; i < 400 && t < limit; i++) {
        for (int k = 0; k < 3; k++) v[k] = u[k] * t;
        double f = land(v, floor_log2(pixel * t) + 1);
        if (inside && f > 0) inside = false;
        if (!inside && f < 0) {
            double low = was, high = t;
            for (int j = 0; j < 40 && high - low > 1e-5 * pixel * high; j++) {
                double m = 0.5 * (low + high);
                for (int k = 0; k < 3; k++) v[k] = u[k] * m;
                if (land(v, floor_log2(pixel * m) + 1) < 0) high = m; else low = m;
            }
            return ldexp(high, -(UNIT + 11));
        }
        was = t;
        double step = 0.6 * fabs(f), least = 0.7 * pixel * t;
        t += step > least ? step : least;
    }
    return -1;
}

// ── Strokes ─────────────────────────────────────────────────────────────────────────────

extern "C" int32_t k_strokes(void) { return d.count; }
extern "C" bool k_strokes_full(void) { return d.near_full || d.count == MOST_STROKES; }
extern "C" void k_strokes_clear(void) { d.count = 0; d.moved = true; }
// A mark is a place that is kept: the start of the last stroke. Strokes are counted from it in eighths of their own radius, so what is saved is exactly what was made.
static Big mark[3];
extern "C" void k_mark_middle(void) { for (int i = 0; i < 3; i++) mark[i] = d.middle[i]; }
extern "C" double k_mark_from_eye(int32_t axis) { return ldexp(between(mark[axis], d.eye[axis]), -(UNIT + 11)); }
// The place x metres from the eye, in whole numbers of 2^bit steps from the mark: up to 1024 bits, as bytes (lowest first, two's complement, as few as possible).
extern "C" int32_t k_mark_way(int32_t axis, double x, int32_t bit, uint8_t *out, int32_t room) {
    refresh();
    Big a = d.here.at[axis];
    add(a, whole(steps(x)));
    sub(a, mark[axis]);
    if (bit > 0) add(a, power(bit - 1));                             // the nearest one
    a = shifted_down(a, bit);
    int n = LIMBS * 8;
    uint8_t *b = (uint8_t *)a.w, fill = below_zero(a) ? 255 : 0;
    while (n > 1 && b[n - 1] == fill && (b[n - 2] ^ fill) < 128) n--;
    if (n > room) return 0;
    memcpy(out, b, (size_t)n);
    return n;
}
extern "C" void k_mark_go(int32_t axis, int32_t bit, const uint8_t *from, int32_t n) {
    Big a;
    uint8_t *b = (uint8_t *)a.w;
    if (n < 1 || n > LIMBS * 8) return;
    memset(b, from[n - 1] & 128 ? 255 : 0, sizeof a);
    memcpy(b, from, (size_t)n);
    Big r = {};                                                     // shifted up
    for (int i = 0; i < LIMBS; i++) r.w[i] = bits64(a, i * 64 - bit);
    add(mark[axis], r);
}
// One piece of a stroke: a ball of radius (8 + size) / 8 * 2^bit steps goes from one place to another. Both are counted from the mark, in 2^(bit - 3) steps.
extern "C" bool k_stroke(int32_t sign, int32_t bit, int32_t size, const int32_t *from, const int32_t *to) {
    if (d.count == MOST_STROKES || bit < 8 || bit > UNIT + 40) return false;
    Stroke &s = d.strokes[d.count];
    double v[3];
    for (int i = 0; i < 3; i++) {
        s.a[i] = mark[i];
        add(s.a[i], whole(ldexp(from[i], bit - 3)));
        v[i] = (double)to[i] - from[i];
    }
    double far = sqrt(dot(v, v));
    s.far = trunc(ldexp(far, bit - 3));
    for (int i = 0; i < 3; i++) { double u = far > 0 ? v[i] / far : 0; s.w[i] = (int64_t)(u * 0x1p62); s.along[i] = (double)s.w[i] * 0x1p-62; }
    s.r = ldexp(8 + size, bit - 3);
    s.sign = sign < 0 ? -1 : 1;
    s.top = floor_log2(s.r) - 2;
    d.count++;
    d.moved = true;
    return true;
}
extern "C" double k_steps_in_metre(void) { return UNIT + 11; }      // as a power of 2

// What has changed since stroke `from`, for the chip: a ball around all of it, from the eye. what: 0 to 2: metres, 3: its radius with all edges.
extern "C" double k_changed(int32_t from, int32_t what) {
    refresh();
    const Seen &s = d.here;
    double low[3], high[3];
    for (int i = from; i < d.count; i++) {
        const Stroke &t = d.strokes[i];
        double all = t.r * 1.2 + soft_of(t.r);
        for (int k = 0; k < 3; k++) {
            double a = between(t.a[k], s.at[k]), b = a + t.along[k] * t.far, l = (a < b ? a : b) - all, h = (a > b ? a : b) + all;
            if (i == from || l < low[k]) low[k] = l;
            if (i == from || h > high[k]) high[k] = h;
        }
    }
    if (from >= d.count) return 0;
    if (what < 3) return ldexp(0.5 * (low[what] + high[what]), -(UNIT + 11));
    double half[3] = { 0.5 * (high[0] - low[0]), 0.5 * (high[1] - low[1]), 0.5 * (high[2] - low[2]) };
    return ldexp(most(half), -(UNIT + 11));                         // half the side of a cube that holds it
}
// The same cube for the chip: written into the slot of the newest camera. Gives back the band it lies in, or -1.
extern "C" int32_t k_changed_put(int32_t from) {
    const Seen &s = d.seen[d.newest];
    if (from >= d.count) return -1;
    double half = steps(k_changed(from, 3)), at[3];
    for (int i = 0; i < 3; i++) at[i] = steps(k_changed(from, i));
    double far = most(at) + half;
    int band = s.band;
    while (band < BANDS - 1 && ldexp(1, band * BAND + 27) < far) band++;
    if (band > s.last) return -1;
    float out[4];
    for (int i = 0; i < 3; i++) out[i] = (float)ldexp(at[i], -band * BAND);
    out[3] = (float)ldexp(half, -band * BAND) + 1;
    put(DEEP_AT + (int64_t)d.newest * DEEP_SLOT + DEEP_CHANGED, out, sizeof out);
    return band;
}

// ── A place in a file ───────────────────────────────────────────────────────────────────

extern "C" int32_t k_eye_save(uint8_t *out, int32_t room) {          // from the middle of the moon, only as many digits as the view needs: 2^-12 of the way to the stone
    refresh();
    int cut = d.here.scale, n = 0;
    if (room < 3) return 0;
    out[n++] = (uint8_t)cut; out[n++] = (uint8_t)(cut >> 8);
    for (int i = 0; i < 3; i++) {
        Big a = d.eye[i];
        sub(a, d.middle[i]);
        a = shifted_down(a, cut);
        uint8_t *b = (uint8_t *)a.w, fill = below_zero(a) ? 255 : 0;
        int m = LIMBS * 8;
        while (m > 1 && b[m - 1] == fill && (b[m - 2] ^ fill) < 128) m--;
        if (n + m + 1 > room) return 0;
        out[n++] = (uint8_t)m;
        memcpy(out + n, b, (size_t)m);
        n += m;
    }
    return n;
}
extern "C" bool k_eye_load(const uint8_t *from, int32_t n) {
    if (n < 5) return false;
    int cut = from[0] | from[1] << 8, at = 2;
    if (cut > 1000) return false;
    Big eye[3];
    for (int i = 0; i < 3; i++) {
        if (at >= n) return false;
        int m = from[at++];
        if (m < 1 || m > LIMBS * 8 || at + m > n) return false;
        Big a;
        memset(a.w, from[at + m - 1] & 128 ? 255 : 0, sizeof a);
        memcpy(a.w, from + at, (size_t)m);
        at += m;
        for (int k = 0; k < LIMBS; k++) eye[i].w[k] = bits64(a, k * 64 - cut);
        add(eye[i], d.middle[i]);
    }
    memcpy(d.eye, eye, sizeof eye);
    d.moved = true;
    return true;
}

// ── The beginning ───────────────────────────────────────────────────────────────────────

// The upper part of the one tree: from the cube of the cosmos down to the cubes of the moon and of the sun. Everything else in it is empty.
static void still_tree(void) {
    enum { LEAVES = 1 };                                            // more bodies: more leaves
    struct Leaf { Big corner[3]; int level; } leaf[LEAVES];
    for (int i = 0; i < 3; i++) leaf[0].corner[i] = power(1023);
    leaf[0].level = CUBE;
    d.stills = 1; d.still_used = 16;
    d.still[0].level = LIMBS * 64; d.still[0].slot = 0;
    for (int i = 0; i < 3; i++) d.still[0].corner[i] = Big{};
    for (int n = 0; n < d.stills; n++) {
        auto here = d.still[n];
        uint32_t *node = d.still_nodes[here.slot];
        int which[LEAVES + 1], bit[LEAVES + 1], many = 0;
        for (int l = 0; l < LEAVES; l++) {
            if (leaf[l].level >= here.level) continue;
            bool in = true;
            int b = 0;
            for (int i = 0; i < 3; i++) {
                if (here.level < LIMBS * 64) { Big a = leaf[l].corner[i]; cut_below(a, here.level); if (memcmp(&a, &here.corner[i], sizeof a)) in = false; }
                b |= (int)(bits32(leaf[l].corner[i], here.level - 2) & 3) << (2 * i);
            }
            for (int m = 0; m < many; m++) if (bit[m] == b) in = false;
            if (!in) continue;
            which[many] = l; bit[many++] = b;
        }
        if (!many) continue;                                         // the cube of the moon or the sun: made by the chip
        for (int i = 1; i < many; i++) for (int j = i; j > 0 && bit[j - 1] > bit[j]; j--) { int t = bit[j]; bit[j] = bit[j - 1]; bit[j - 1] = t; t = which[j]; which[j] = which[j - 1]; which[j - 1] = t; }
        node[2] = (uint32_t)d.still_used;
        node[3] = 0x3fffffu >> 1;
        for (int m = 0; m < many; m++) {
            node[bit[m] >> 5] |= 1u << (bit[m] & 31);
            auto &next = d.still[d.stills++];
            next.level = here.level - 2; next.slot = d.still_used++;
            for (int i = 0; i < 3; i++) { next.corner[i] = leaf[which[m]].corner[i]; cut_below(next.corner[i], next.level); }
        }
        d.still_used = (d.still_used + 3) & ~3;
    }
}

extern "C" bool k_deep_open(void) {                                  // once, after the memories were made
    for (int i = 0; i < 3; i++) { d.middle[i] = power(1023); add(d.middle[i], power(CUBE - 1)); d.eye[i] = d.middle[i]; }
    const double to[3] = { 0.61, 0.52, 0.598 };
    double l = length(to);
    for (int i = 0; i < 3; i++) { d.sun[i] = d.middle[i]; add(d.sun[i], whole(ldexp(SUN_FAR * to[i] / l, UNIT))); }
    for (int k = 0; k <= LONGEST; k++) d.size[k] = size_of(k);
    memset(d.still_nodes, 0, sizeof d.still_nodes);
    still_tree();
    if (d.still_used > 1024) return false;
    put(0, d.size, sizeof d.size);
    put(DEEP_STILL, d.still_nodes, sizeof d.still_nodes);
    d.here.scale = 600;
    d.moved = true;
    k_mark_middle();
    return true;
}
