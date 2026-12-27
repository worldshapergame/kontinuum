// The endless world, see deep.h. A place is three whole numbers with as many digits as it needs: LIMBS x 64 bits at most, of which only the first `used` are looked at.
// One digit block more is taken as soon as the eye comes 64 doublings closer to something. So a place is never rounded, and there is no last level of detail before
// the numbers end, 10^1230 times below a metre. LIMBS is one number in this file: a mod can make it larger.
#include "deep.h"
#include "gpu.h"
#include <math.h>
#include <stdlib.h>
#include <string.h>

typedef uint64_t u64;
typedef unsigned __int128 u128;
typedef __int128 i128;
enum { WHOLE = 2, LIMBS = 66, TOP = LONGEST, SIZES = (LIMBS - WHOLE) * 64 + TOP + 1 };     // the first two blocks hold whole units, that is up to 10^34 m
static int used = WHOLE + 3;

// ── Numbers with many digits ────────────────────────────────────────────────────────────

struct Big { u64 w[LIMBS]; };                                       // w[0] is the largest block; two's complement
struct Place { Big x[3]; };
static int below() { return 64 * (used - WHOLE); }                  // so many binary digits after the point
static bool less0(const Big &a) { return a.w[0] >> 63; }
static void add(Big &a, const Big &b) { u64 c = 0; for (int i = used - 1; i >= 0; i--) { u128 s = (u128)a.w[i] + b.w[i] + c; a.w[i] = (u64)s; c = (u64)(s >> 64); } }
static void sub(Big &a, const Big &b) { u64 c = 1; for (int i = used - 1; i >= 0; i--) { u128 s = (u128)a.w[i] + ~b.w[i] + c; a.w[i] = (u64)s; c = (u64)(s >> 64); } }
static void turn(Big &a) { u64 c = 1; for (int i = used - 1; i >= 0; i--) { u128 s = (u128)~a.w[i] + c; a.w[i] = (u64)s; c = (u64)(s >> 64); } }
static void copy(Big &a, const Big &b) { memcpy(a.w, b.w, sizeof(u64) * (size_t)used); }
static void clear(Big &a) { memset(a.w, 0, sizeof a.w); }

// a += v x 2^at, where v is a whole number and `at` counts from the point.
static void add_whole(Big &a, u64 v, bool minus, int at) {
    int bit = at + below();
    if (bit < 0) { v = bit > -64 ? v >> -bit : 0; bit = 0; }
    if (!v || bit >= 64 * used) return;
    int i = used - 1 - bit / 64, s = bit % 64;
    u64 part[2] = { v << s, s ? v >> (64 - s) : 0 }, c = 0;
    for (int k = 0; i >= 0 && (k < 2 || c); i--, k++) {
        u64 p = k < 2 ? part[k] : 0;
        if (minus) { u128 d = (u128)a.w[i] - p - c; a.w[i] = (u64)d; c = (u64)(d >> 64) ? 1 : 0; }
        else { u128 d = (u128)a.w[i] + p + c; a.w[i] = (u64)d; c = (u64)(d >> 64); }
    }
}
static void add_double(Big &a, double v, int at) {                   // a += v x 2^at, exactly as far as the digits go
    if (v == 0 || !isfinite(v)) return;
    int e;
    double m = frexp(fabs(v), &e);
    add_whole(a, (u64)ldexp(m, 53), v < 0, e - 53 + at);
}
// The value as m x 2^e, with m between 0.5 and 1 (or below 0). 0: m is 0.
static double top_of(const Big &a, int *e) {
    Big t;
    const Big *p = &a;
    bool minus = less0(a);
    if (minus) { copy(t, a); turn(t); p = &t; }
    int i = 0;
    while (i < used && !p->w[i]) i++;
    if (i == used) { *e = -1000000; return 0; }
    int zeros = __builtin_clzll(p->w[i]);
    u64 high = p->w[i] << zeros | (zeros && i + 1 < used ? p->w[i + 1] >> (64 - zeros) : 0);
    *e = 64 * (WHOLE - i) - zeros;
    double m = ldexp((double)high, -64);
    return minus ? -m : m;
}
static double in_units(const Big &a, int e) {                        // a / 2^e. Too large for a number: endless
    int x;
    double m = top_of(a, &x);
    return m == 0 ? 0 : x - e > 1000 ? copysign(INFINITY, m) : ldexp(m, x - e);
}
static u64 bits_of(const Big &a, int at) {                           // the 64 binary digits from 2^at upwards
    int bit = at + below();
    if (bit <= -64) return 0;
    u64 sign = less0(a) ? ~0ull : 0;
    int i = used - 1 - (bit >> 6), s = bit & 63;
    u64 low = i >= used ? 0 : i < 0 ? sign : a.w[i], high = i - 1 >= used ? 0 : i - 1 < 0 ? sign : a.w[i - 1];
    return s ? low >> s | high << (64 - s) : low;
}
static void floor_to(Big &a, int e) {                                 // rounds down to a multiple of 2^e
    int bit = e + below();
    if (bit <= 0) return;
    int i = used - 1 - bit / 64;
    for (int k = used - 1; k > i && k >= 0; k--) a.w[k] = 0;
    if (i >= 0 && bit % 64) a.w[i] &= ~0ull << bit % 64;
}
static void between(const Place &a, const Place &b, Place &out) { for (int i = 0; i < 3; i++) { copy(out.x[i], a.x[i]); sub(out.x[i], b.x[i]); } }

// Products of fractions 0 ... 1 with m blocks each. The last block may be off by a few.
static void times(u64 *r, const u64 *a, const u64 *b, int m) {
    u64 t[LIMBS + 4];
    memset(t, 0, sizeof(u64) * (size_t)(m + 2));
    for (int i = m - 1; i >= 0; i--) {
        u64 c = 0;
        for (int j = m - 1 - i > m - 1 ? m - 1 : m - 1 - i + (i > 0); j >= 0; j--) {
            u128 s = (u128)a[i] * b[j] + t[i + j + 1] + c;
            t[i + j + 1] = (u64)s;
            c = (u64)(s >> 64);
        }
        t[i] = c;
    }
    memcpy(r, t, sizeof(u64) * (size_t)m);
}

// The length of a vector, exact to the last block but one: a guess, and then what is still missing, 50 digits more each time.
static void length_of(const Place &v, Big &r) {
    static u64 sum[2 * LIMBS], square[2 * LIMBS];
    Big a;
    int n = used;
    memset(sum, 0, sizeof(u64) * (size_t)(2 * n));
    auto squared = [&](const Big &x, u64 *to) {                       // to += x x x
        for (int i = n - 1; i >= 0; i--) {
            if (!x.w[i]) continue;
            u64 c = 0;
            for (int j = n - 1; j >= 0; j--) { u128 s = (u128)x.w[i] * x.w[j] + to[i + j + 1] + c; to[i + j + 1] = (u64)s; c = (u64)(s >> 64); }
            for (int k = i; c && k >= 0; k--) { u128 s = (u128)to[k] + c; to[k] = (u64)s; c = (u64)(s >> 64); }
        }
    };
    double guess = 0;
    int e = -1000000, x[3];
    double m[3];
    for (int i = 0; i < 3; i++) {
        copy(a, v.x[i]);
        if (less0(a)) turn(a);
        squared(a, sum);
        m[i] = top_of(a, &x[i]);
        if (m[i] != 0 && x[i] > e) e = x[i];
    }
    clear(r);
    if (e == -1000000) return;
    for (int i = 0; i < 3; i++) if (m[i] != 0 && x[i] - e > -600) { double t = ldexp(m[i], x[i] - e); guess += t * t; }
    guess = sqrt(guess);
    add_double(r, guess, e);
    for (int go = 0; go < 2 * n + 4; go++) {
        memset(square, 0, sizeof(u64) * (size_t)(2 * n));
        squared(r, square);
        u64 c = 1;                                                    // sum - square
        for (int i = 2 * n - 1; i >= 0; i--) { u128 s = (u128)sum[i] + ~square[i] + c; square[i] = (u64)s; c = (u64)(s >> 64); }
        bool minus = square[0] >> 63;
        if (minus) { c = 1; for (int i = 2 * n - 1; i >= 0; i--) { u128 s = (u128)~square[i] + c; square[i] = (u64)s; c = (u64)(s >> 64); } }
        int i = 0;
        while (i < 2 * n && !square[i]) i++;
        if (i == 2 * n) break;
        int zeros = __builtin_clzll(square[i]);
        u64 high = square[i] << zeros | (zeros && i + 1 < 2 * n ? square[i + 1] >> (64 - zeros) : 0);
        int at = 64 * (2 * WHOLE - i) - zeros;                         // sum - square = high x 2^(at - 64)
        double step = (double)high / guess * 0.5;
        if (at - 64 - e + 64 < -below()) break;                       // less than the last digit
        add_double(r, minus ? -step : step, at - 64 - e);
    }
}

// ── The rule of the ground ──────────────────────────────────────────────────────────────
// A ball of 950 km radius with waves on it from 64 km down without an end, each half as long as the one before. Waves of 1 mm and longer are those of Stage 0.

static const double RADIUS = 1945600000.0, HALF = 2147483648.0;      // units of Stage 0. The middle of the planet lies at HALF, HALF, HALF
// Slopes of endless many waves add up slowly. So that the ground is equally rough at every zoom, waves get a little steeper: by as much as slopes grow on average (1.3246 is
// the mean square of the slope of one wave, 1.0732 that of the ground after the first 27).
static const double GROWTH = 0.0022207;
static double steep(int k) {
    if (k > LONGEST) return 0;
    if (k >= FLAT_FROM) return 0.012f;
    if (k > 0) return 0.05f;
    static const double mood[16] = { 1.0, 1.0, 0.9, 0.8, 0.75, 0.8, 1.0, 1.25, 1.35, 1.2, 1.0, 0.85, 0.8, 0.95, 1.15, 1.15 };      // some sizes are rougher than others, as in real stone
    return (float)(0.05 * exp2(-GROWTH * k) * mood[-k & 15]);
}
static uint32_t hash_of(uint32_t x, uint32_t y, uint32_t z, uint32_t k) {
    uint32_t h = x * 0x8da6b343u ^ y * 0xd8163841u ^ z * 0xcb1ab31fu ^ k * 0x9e3779b9u;
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 13;
    return h & 0xffffu;
}
struct Corners { double v[8]; };                                       // the eight values around a place, as in `wave` of the shaders: a, k1 ... k7
static void corners(const uint32_t *c, uint32_t k, int64_t *q) {
    int64_t v[8];
    for (int i = 0; i < 8; i++) v[i] = (((int64_t)hash_of(c[0] + (i & 1), c[1] + (i >> 1 & 1), c[2] + (i >> 2), k) * 2 - 65535) * ((int64_t)1 << 40)) / 65535;
    int64_t a = v[0], b = v[1], e = v[2], g = v[3], h = v[4], i = v[5], j = v[6], l = v[7];
    q[0] = a; q[1] = b - a; q[2] = e - a; q[3] = h - a; q[4] = a - b - e + g; q[5] = a - e - h + j; q[6] = a - b - h + i; q[7] = -a + b + e - g + h - i - j + l;
}
static double slope_of(const int64_t *q, const double *f, double *s) { // of a wave of length and height 1: s its slope, and its height
    double u[3], d[3], k[8];
    for (int i = 0; i < 3; i++) { u[i] = f[i] * f[i] * (3 - 2 * f[i]); d[i] = 6 * f[i] * (1 - f[i]); }
    for (int i = 0; i < 8; i++) k[i] = ldexp((double)q[i], -40);
    s[0] = d[0] * (k[1] + k[4] * u[1] + k[6] * u[2] + k[7] * u[1] * u[2]);
    s[1] = d[1] * (k[2] + k[5] * u[2] + k[4] * u[0] + k[7] * u[2] * u[0]);
    s[2] = d[2] * (k[3] + k[6] * u[0] + k[5] * u[1] + k[7] * u[0] * u[1]);
    return k[0] + k[1] * u[0] + k[2] * u[1] + k[3] * u[2] + k[4] * u[0] * u[1] + k[5] * u[1] * u[2] + k[6] * u[2] * u[0] + k[7] * u[0] * u[1] * u[2];
}
// Takes the height of wave k at p from `r`, exactly down to 2^last, and adds its slope to s.
static void take_wave(Big &r, const Place &p, int k, int last, double *s) {
    int m = (k - last + 8) / 64 + 2;
    if (m < 2) m = 2;
    u64 f[3][LIMBS + 2], u[3][LIMBS + 2], two[LIMBS + 2], three[LIMBS + 2];
    uint32_t c[3];
    double g[3], slope[3];
    for (int i = 0; i < 3; i++) {
        c[i] = (uint32_t)bits_of(p.x[i], k);
        for (int j = 0; j < m; j++) f[i][j] = bits_of(p.x[i], k - 64 * (j + 1));
        g[i] = ldexp((double)f[i][0], -64);
        times(two, f[i], f[i], m);
        times(three, two, f[i], m);
        u64 up = 0, down = 0;                                          // 3 f^2 - 2 f^3
        i128 carry = 0;
        (void)up; (void)down;
        for (int j = m - 1; j >= 0; j--) { carry += (i128)((u128)two[j] * 3) - (i128)((u128)three[j] * 2); u[i][j] = (u64)carry; carry >>= 64; }
        if (carry) for (int j = 0; j < m; j++) u[i][j] = ~0ull;         // rounded up to 1
    }
    int64_t q[8];
    corners(c, (uint32_t)k, q);
    slope_of(q, g, slope);
    double a = steep(k);
    for (int i = 0; i < 3; i++) s[i] += slope[i] * a;
    int e;
    int64_t much = (int64_t)ldexp(frexp(a, &e), 24);                    // the height is a float: exactly much x 2^(e - 24)
    // sum = q0 + q1 ux + ..., with two blocks before the point
    u64 sum[LIMBS + 4];
    memset(sum, 0, sizeof(u64) * (size_t)(m + 2));
    auto plus = [&](const u64 *x, int64_t by) {                          // sum += by x x, x a fraction. No x: 1
        bool minus = by < 0;
        u64 b = minus ? (u64)-by : (u64)by, part[LIMBS + 4], c = 0;
        memset(part, 0, sizeof(u64) * 2);
        if (x) for (int j = m - 1; j >= 0; j--) { u128 t = (u128)x[j] * b + c; part[j + 2] = (u64)t; c = (u64)(t >> 64); } else { memset(part, 0, sizeof(u64) * (size_t)(m + 2)); c = b; }
        part[1] = c;
        c = minus ? 1 : 0;
        for (int j = m + 1; j >= 0; j--) { u128 t = (u128)sum[j] + (minus ? ~part[j] : part[j]) + c; sum[j] = (u64)t; c = (u64)(t >> 64); }
    };
    u64 xy[LIMBS + 2], yz[LIMBS + 2], zx[LIMBS + 2], all[LIMBS + 2];
    times(xy, u[0], u[1], m); times(yz, u[1], u[2], m); times(zx, u[2], u[0], m); times(all, xy, u[2], m);
    plus(NULL, q[0]); plus(u[0], q[1]); plus(u[1], q[2]); plus(u[2], q[3]); plus(xy, q[4]); plus(yz, q[5]); plus(zx, q[6]); plus(all, q[7]);
    bool minus = sum[0] >> 63;
    if (minus) { u64 c = 1; for (int j = m + 1; j >= 0; j--) { u128 t = (u128)~sum[j] + c; sum[j] = (u64)t; c = (u64)(t >> 64); } }
    u64 c1 = 0;
    for (int j = m + 1; j >= 0; j--) { u128 t = (u128)sum[j] * (u64)much + c1; sum[j] = (u64)t; c1 = (u64)(t >> 64); }
    int at = k - 40 + e - 24;                                            // the weight of the block before the point
    for (int j = m + 1; j >= 0; j--) add_whole(r, sum[j], !minus, at + 64 * (1 - j));
}

// ── The eye, and the surfaces around it ─────────────────────────────────────────────────

static Place eye, body, pivot, touch, middle, sun_at, ground, ahead;     // middle: of the planet. touch: where the hand is. ground, ahead: the stone below it, and what lies before it
static const double SUN_FAR = 1.496e11 * 2048, SUN_WIDE = 1554944255988.0;      // units of Stage 0: as far away and as large as our own sun (2^40.5, that is 9 % wider)
static const double SUN_WAY[3] = { -0.7771231633525171, 0.4404935008722163, 0.44949423207680417 };
static double up[3], round_1;                                            // round_1: 1 / the way to the middle, units of Stage 0

// Waves at one place: for every k, how much all waves longer than 2^k change the way to the ground there, with all digits, and their slope. So the eye knows for every size how far it
// is from a surface that only has waves longer than that.
struct Sums {
    Place at;
    int digits, last, from, till;                                        // blocks that were used, and digits down to 2^last. The sums are there for k = from ... till. Waves longer than 2^TOP do not exist
    long cost;
    u64 far[SIZES][LIMBS];
    double s[SIZES][3];
};
static Sums sums[3], *anchor, *building, *here = &sums[2];               // here: at the eye. anchor: near it
static void take_sum(const Sums &c, int k, Big &r) { int n = c.digits < used ? c.digits : used; memcpy(r.w, c.far[TOP - k], sizeof(u64) * (size_t)n); if (n < used) memset(r.w + n, 0, sizeof(u64) * (size_t)(used - n)); }
static void next_wave(Sums &c, const Place &p) {                          // one size further
    Big r;
    int k = c.till;
    take_sum(c, k, r);
    double *s = c.s[TOP - k + 1];
    memcpy(s, c.s[TOP - k], sizeof c.s[0]);
    if (k > TOP - SIZES + 1) take_wave(r, p, k, c.last, s);                // r is minus their height
    memcpy(c.far[TOP - k + 1], r.w, sizeof(u64) * (size_t)used);
    c.till = k - 1;
}

// What a ray can meet: the smooth ball of the planet, or one very large piece of a stroke, both with waves on them.
struct Surface { Big far; int from, stroke, piece; double toward[3], across, along, len; };       // far: without waves. from: its longest wave. toward: away from the surface without waves
enum { SURFACES = 24 };
static Surface around[SURFACES];                                         // the first is the ground
static int surfaces;

static void digits_for(int e) {                                          // enough blocks for numbers down to 2^e
    int n = WHOLE + (e < 0 ? -e : 0) / 64 + 2;
    if (n > LIMBS) n = LIMBS;
    while (used > n) { used--; for (int i = 0; i < 3; i++) eye.x[i].w[used] = 0; }      // the others keep their digits: nobody writes behind `used`
    while (used < n) { for (int i = 0; i < 3; i++) eye.x[i].w[used] = 0; used++; }
}
static void digits_at_least(int e) { const int n = WHOLE + (e < 0 ? -e : 0) / 64 + 2; if (used < n && n <= LIMBS) digits_for(e); }
struct Fewer {                                                           // for a while, only digits down to 2^e matter
    int before = used;
    explicit Fewer(int e) { int n = WHOLE + (e < 0 ? -e : 0) / 64 + 2; if (n < used) used = n; }
    ~Fewer() { used = before; }
};
static double gone[3];                                                    // from the anchor to the eye, in 2^gone_in
static int gone_in;

// Thousands of waves lie between a mountain and a grain that the eye has zoomed into, and nobody can count them all in each picture. So they are counted once at a place near the eye,
// a few in each picture, and long waves are straight between there and the eye. Only the shortest 30 to 60 are counted at the eye itself.
enum { STRAIGHT = 40, WORTH = 100 };                                       // waves so many sizes above the unit of the first band may come from the anchor. With fewer sizes than WORTH it is not worth it
static void stand_here(int unit) {                                        // begins again. unit: 2^unit is the unit of the first band
    digits_for(unit - 72);
    here->last = unit - 8;
    surfaces = 0;
    int from = TOP;
    if (anchor) {
        Place v;
        between(eye, anchor->at, v);
        double m[3], most = 0;
        int e[3];
        gone_in = -1000000;
        for (int i = 0; i < 3; i++) { m[i] = top_of(v.x[i], &e[i]); if (m[i] != 0 && e[i] > gone_in) gone_in = e[i]; }
        for (int i = 0; i < 3; i++) { gone[i] = m[i] == 0 || e[i] - gone_in < -1000 ? 0 : ldexp(m[i], e[i] - gone_in); most += gone[i] * gone[i]; }
        // How far is a wave of 2^k from straight over this way? So little that it is less than a millionth of the way to the stone
        int k = most == 0 ? unit + STRAIGHT : 2 * gone_in + (int)ceil(log2(most)) - unit + 2;
        if (k < unit + STRAIGHT) k = unit + STRAIGHT;
        if (k < anchor->till) k = anchor->till;
        if (k < TOP) from = k;
    }
    here->digits = used; here->from = here->till = from;
    Big r;
    if (from == TOP) { clear(r); memset(here->s[0], 0, sizeof here->s[0]); }
    else {
        const double *s = anchor->s[TOP - from];
        take_sum(*anchor, from, r);
        add_double(r, -(s[0] * gone[0] + s[1] * gone[1] + s[2] * gone[2]), gone_in);
        memcpy(here->s[TOP - from], s, sizeof here->s[0]);
    }
    memcpy(here->far[TOP - from], r.w, sizeof(u64) * (size_t)used);

    Place v;
    between(eye, middle, v);
    Surface &ground = around[surfaces++];
    ground.from = TOP; ground.stroke = -1;
    length_of(v, ground.far);
    int e;
    double far = top_of(ground.far, &e);
    round_1 = far > 0 ? ldexp(1 / far, -e) : 0;
    for (int i = 0; i < 3; i++) up[i] = far > 0 ? in_units(v.x[i], e) / far : i == 1;
    add_double(ground.far, -RADIUS, 0);
}
static void waves_down_to(int k, Big &r, double *s) {                      // all that are longer than 2^k, at the eye
    if (k >= TOP) { clear(r); s[0] = s[1] = s[2] = 0; return; }
    if (k > here->from) {
        const double *a = anchor->s[TOP - k];
        take_sum(*anchor, k, r);
        add_double(r, -(a[0] * gone[0] + a[1] * gone[1] + a[2] * gone[2]), gone_in);
        memcpy(s, a, sizeof anchor->s[0]);
        return;
    }
    if (here->till > k) {
        int fewer = used;
        used = here->digits;
        while (here->till > k) next_wave(*here, eye);
        used = fewer;
    }
    take_sum(*here, k, r);
    memcpy(s, here->s[TOP - k], sizeof here->s[0]);
}
struct Lean { double s[3], high; };                                      // slope of those waves of a surface that are longer than 2^k, and how far the eye is above them, in 2^k
static Lean waves_from(int from, int k, const Big *far) {                  // all waves between 2^from and 2^k
    Lean l;
    Big r;
    waves_down_to(k, r, l.s);
    Fewer digits(k - 128);
    if (from < TOP) { Big o; double s[3]; { waves_down_to(from > k ? from : k, o, s); } sub(r, o); for (int i = 0; i < 3; i++) l.s[i] -= s[i]; }
    if (far) add(r, *far);
    l.high = in_units(r, k);
    return l;
}
static Lean lean(const Surface &f, int k) { return waves_from(f.from, k, &f.far); }

// In each picture, a part of the work for the next anchor. unit: of the first band now.
static void build_anchor(int unit) {
    if (!building) {
        if (TOP - unit < WORTH || (anchor && here->from <= unit + STRAIGHT + 8)) return;
        building = anchor == &sums[0] ? &sums[1] : &sums[0];
        building->digits = used; building->last = unit - 72; building->from = building->till = TOP;
        for (int i = 0; i < 3; i++) { copy(building->at.x[i], eye.x[i]); memset(building->at.x[i].w + used, 0, sizeof(u64) * (size_t)(LIMBS - used)); }
        memset(building->far[0], 0, sizeof building->far[0]); memset(building->s[0], 0, sizeof building->s[0]);
    }
    const int before = used;
    used = building->digits;
    double cost = 0;
    while (building->till > unit + STRAIGHT && building->till > building->last + 72 && cost < 300) {
        const double m = (building->till - building->last) / 64 + 3;
        next_wave(*building, building->at);
        cost += 1 + 0.007 * m * m;                                       // about so many microseconds
    }
    used = before;
    if (building->till <= unit + STRAIGHT || building->till <= building->last + 72) { anchor = building; building = nullptr; }
}

// ── What the hand did ───────────────────────────────────────────────────────────────────
// A stroke is a ball that is pulled along a line of points. All points lie on a grid of an eighth of its size, counted from the first one. So a point costs a few bits in the
// file, and what you see is exactly what is saved. Its surface is rough like the ground: it has the same waves, but only those shorter than a quarter of its radius.

struct Stroke {
    int op, size;                                                        // the radius is 2^(size / 4) units of Stage 0
    int digits;                                                          // blocks of `home`, three times
    u64 *home;                                                           // the first point
    int32_t (*points)[3];                                                // all points, in grid steps from the first
    int many, room;
    double reach;                                                        // so far away from `home` is the farthest point, in radii
};
static Stroke *strokes;
static int stroke_count, stroke_room, points_all;
static int grid_of(int size) { return (size >> 2) - 3; }
static double thick(int size) { return exp2((size & 3) * 0.25); }         // the radius in 2^(size >> 2) units
static int cut_of(int op, int size) { return op == OP_GLOW ? -(1 << 20) : (size >> 2) - 2 & ~3; }      // the longest wave on it. Every fourth wave is a possible end. A sun is smooth

static Stroke &new_stroke(int op, int size, const Place &home) {
    if (stroke_count == stroke_room) { stroke_room = stroke_room ? stroke_room * 2 : 64; strokes = (Stroke *)realloc(strokes, sizeof(Stroke) * (size_t)stroke_room); }
    Stroke &s = strokes[stroke_count++];
    memset(&s, 0, sizeof s);
    s.op = op; s.size = size;
    int n = used;
    while (n > 1 && !home.x[0].w[n - 1] && !home.x[1].w[n - 1] && !home.x[2].w[n - 1]) n--;
    s.digits = n;
    s.home = (u64 *)malloc(sizeof(u64) * 3 * (size_t)n);
    for (int i = 0; i < 3; i++) memcpy(s.home + i * n, home.x[i].w, sizeof(u64) * (size_t)n);
    return s;
}
static void from_home(const Stroke &s, const Place &p, Place &v) {         // v = p - home
    int n = s.digits < used ? s.digits : used;
    Big h;
    for (int i = 0; i < 3; i++) {
        memcpy(h.w, s.home + i * s.digits, sizeof(u64) * (size_t)n); memset(h.w + n, 0, sizeof(u64) * (size_t)(used - n));
        copy(v.x[i], p.x[i]); sub(v.x[i], h);
    }
}
static void add_point(Stroke &s, const int32_t *p) {
    if (s.many == s.room) { s.room = s.room ? s.room * 2 : 4; s.points = (int32_t(*)[3])realloc(s.points, sizeof *s.points * (size_t)s.room); }
    memcpy(s.points[s.many++], p, sizeof *s.points);
    double far = sqrt((double)p[0] * p[0] + (double)p[1] * p[1] + (double)p[2] * p[2]) / (8 * thick(s.size));
    if (far > s.reach) s.reach = far;
    points_all++;
}

static double dot3(const double *a, const double *b) { return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]; }
static const double WIDE = 1.75 * (1 << (WINDOW - 1));                    // from the middle of a window to its corners, in units
static const double HUGE_FROM = 1 << 25;                                  // units. The surface of larger pieces is worked out from the eye, in each picture
enum Reach { AWAY, AROUND, HERE };                                        // the piece does not touch the window, the whole window lies inside it, or its surface goes through

// Piece j of a stroke goes from point j - 1 to point j, piece 0 is only the ball around the first point. v: a place, seen from the first point.
struct Axis { double n[3], len; const int32_t *a, *b; };                  // len: grid steps
static Axis axis_of(const Stroke &s, int j) {
    Axis x;
    x.a = s.points[j ? j - 1 : 0]; x.b = s.points[j];
    double b[3];
    for (int i = 0; i < 3; i++) b[i] = (double)x.b[i] - x.a[i];
    x.len = sqrt(dot3(b, b));
    for (int i = 0; i < 3; i++) x.n[i] = x.len > 0 ? b[i] / x.len : i == 2;
    return x;
}
// Roughly, in radii: how far is v outside of the piece?
static double rough_far(const Stroke &s, const Axis &x, const Place &v, double *a, double *along) {
    const double r = thick(s.size);
    for (int i = 0; i < 3; i++) a[i] = in_units(v.x[i], s.size >> 2) - x.a[i] * 0.125;
    double e = dot3(a, x.n), l = x.len * 0.125, beyond = e < 0 ? e : e > l ? e - l : 0;
    for (int i = 0; i < 3; i++) a[i] -= x.n[i] * (e - beyond);
    *along = e;
    return sqrt(dot3(a, a)) - r;
}
static float small(double x) { return (float)(x > 1e30 ? 1e30 : x < -1e30 ? -1e30 : x); }
// What the chip gets, for a window with units of 2^unit. from: the middle of the window, seen from the first point.
static Reach piece_of(const Stroke &s, int j, const Place &from, int unit, Piece &out) {
    const double r = ldexp(thick(s.size), (s.size >> 2) - unit);
    const Axis x = axis_of(s, j);
    double a[3], e;
    double far = rough_far(s, x, from, a, &e) * r / thick(s.size);
    if (!(far < WIDE + 0.04 * r)) return AWAY;                            // its waves are together at most 0.034 radii high
    if (far < -WIDE - 0.04 * r) return AROUND;
    const double k = ldexp(1, (s.size >> 2) - unit), l = x.len * 0.125 * k;
    double q[3], on = 0;
    for (int i = 0; i < 3; i++) { q[i] = in_units(from.x[i], unit) - x.a[i] * ldexp(1, grid_of(s.size) - unit) - x.n[i] * e * k; on += q[i] * q[i]; }
    on = sqrt(on);
    for (int i = 0; i < 3; i++) { out.a[i] = small(q[i]); out.b[i] = (float)x.n[i]; }
    { double m = e < 0 ? e * k : e * k > l ? e * k - l : 0; on = sqrt(on * on + m * m); }
    out.a[3] = small(on - r); out.b[3] = small(e * k); out.c[0] = small(l); out.c[1] = small(r);
    int cut = cut_of(s.op, s.size) - unit;                                // which waves it has: up to 2^cut units. Huge ones say it elsewhere
    cut = cut < -64 ? -64 : cut > 40 ? 40 : cut;
    uint32_t what = (uint32_t)s.op | (r > HUGE_FROM ? 4u : 0u) | (uint32_t)(cut + 64) << 8;
    memcpy(&out.c[2], &what, 4);
    out.c[3] = 0;
    return HERE;
}
// How much farther a point is from a piece than the middle of the window, or for huge pieces, than the eye. x: from there. Without waves. As in shaders/stone/bands.glsl:
// a: the way from the axis to there, b: along the axis, b[3]: how far along it that is, c[0]: how long it is. Before and behind it the way to its end counts.
static double piece_more(const Piece &p, const double *x, double *away) {
    double e = p.b[0] * x[0] + p.b[1] * x[1] + p.b[2] * x[2], low = p.b[3], high = low - p.c[0], on = fmin(low, 0) + fmax(high, 0);
    double more = (low < 0 && low + e < 0) || (high > 0 && high + e > 0) ? e : fmin(low + e, 0) + fmax(high + e, 0) - on, side[3], sum = 0, here = on * on;
    for (int i = 0; i < 3; i++) { side[i] = x[i] - p.b[i] * e; away[i] = p.a[i] + side[i] + p.b[i] * (on + more); sum += away[i] * away[i]; here += (double)p.a[i] * p.a[i]; }
    sum = sqrt(sum); here = sqrt(here);
    double d = (2 * (p.a[0] * side[0] + p.a[1] * side[1] + p.a[2] * side[2]) + dot3(side, side) + more * (2 * on + more)) / fmax(sum + here, 1e-30);
    for (int i = 0; i < 3; i++) away[i] = sum > 0 ? away[i] / sum : i == 2;
    return d;
}
static void times_whole(Big &a, int64_t by) {                            // a x by
    bool minus = less0(a);
    if (minus) turn(a);
    u64 c = 0, b = (u64)(by < 0 ? -by : by);
    for (int k = used - 1; k >= 0; k--) { u128 t = (u128)a.w[k] * b + c; a.w[k] = (u64)t; c = (u64)(t >> 64); }
    if (minus != (by < 0)) turn(a);
}
// The surface of a huge piece as the eye sees it, with all digits.
static Surface &huge_surface(int stroke, int j) {
    const Stroke &s = strokes[stroke];
    Surface &f = around[surfaces++];
    f.from = cut_of(s.op, s.size); f.stroke = stroke; f.piece = j;
    const Axis x = axis_of(s, j);
    Place v;
    from_home(s, eye, v);
    for (int i = 0; i < 3; i++) add_whole(v.x[i], (u64)llabs((long long)x.a[i]), x.a[i] > 0, grid_of(s.size));
    Big dot, t;
    clear(dot);
    int64_t b[3], bb = 0;
    for (int i = 0; i < 3; i++) { b[i] = (int64_t)x.b[i] - x.a[i]; bb += b[i] * b[i]; copy(t, v.x[i]); times_whole(t, b[i]); add(dot, t); }
    f.along = bb ? in_units(dot, s.size >> 2) / x.len : in_units(v.x[2], s.size >> 2);               // in 2^(size >> 2)
    f.len = x.len * 0.125;
    if (bb) {                                                             // to the nearest point of the line
        if (f.along < 0) clear(dot);
        else if (f.along > f.len) { clear(dot); add_whole(dot, (u64)bb, false, grid_of(s.size)); }
        bool minus = less0(dot);
        if (minus) turn(dot);
        u64 rest = 0;
        for (int k = 0; k < used; k++) { u128 q = (u128)rest << 64 | dot.w[k]; dot.w[k] = (u64)(q / (u64)bb); rest = (u64)(q % (u64)bb); }
        if (minus) turn(dot);
        for (int i = 0; i < 3; i++) { copy(t, dot); times_whole(t, b[i]); sub(v.x[i], t); }
    }
    length_of(v, f.far);
    int e;
    double far = top_of(f.far, &e);
    for (int i = 0; i < 3; i++) f.toward[i] = far > 0 ? in_units(v.x[i], e) / far : i == 1;
    f.across = ldexp(far, e - (s.size >> 2));
    Big r;
    clear(r);
    add_double(r, thick(s.size), s.size >> 2);
    sub(f.far, r);
    return f;
}

#include "windows.inc"

// ── For Goose ───────────────────────────────────────────────────────────────────────────

extern "C" uint8_t *k_mapped(int32_t buffer);                             // gpu.c
enum { AT_BANDS = 7, AT_PIECES = 8, PARTS = 4, PAST = 8, FAR_ROOM = 1024 };
static Place past[PAST];                                                  // the eye of the last pictures
static const double NEAR = 1024, FAR = 700000;                              // between these the way to the nearest stone lies, in units of the first band
enum { DEEPEST = -((LIMBS - WHOLE - 4) * 64) / 8 };                        // the last band before the numbers end

static void see_band(int b, Window *&w) {
    w = &window_of(b);
    meet_huge(*w);
}
static int furthest() {                                                   // the band that holds the planet and the sun
    double far = 0;
    Place v;
    for (int i = 0; i < 2; i++) {
        between(i ? sun_at : middle, eye, v);
        for (int j = 0; j < 3; j++) far = fmax(far, fabs(in_units(v.x[j], 0)));
    }
    return (int)ceil((log2(far * 1.8 + SUN_WIDE) - 19.9 - FIRST_UNIT) / 8);
}
static Window *in_view[BANDS + 8];                                        // the windows of the bands, from the farthest to the nearest
static int farthest_band, nearest_band;
// Finds the first band, and how far the eye is from the stone (clear_far, clear_way).
static bool look_around() {
    if (!pieces) pieces = (Piece *)k_mapped(AT_PIECES);
    if (!pieces) return false;
    if (roots_new) { for (Window &w : windows) w.live = false; roots_new = false; }
    const int last_band = furthest();
    int b, most;
    double c, away[3];
    if (first_band > last_band) first_band = last_band;
again:
    most = first_band + BANDS - 8 < last_band ? first_band + BANDS - 8 : last_band;
    stand_here(unit_of(first_band));
    const int bottom = here->from < TOP ? first_band : first_band - 3;
    for (b = most; ; b--) {                                                // from the farthest to the nearest
        if (b < bottom) { first_band = b; goto again; }                   // the numbers have too few digits for that, or long waves are not straight enough
        see_band(b, in_view[most - b]);
        if (b > first_band) continue;
        first_band = b;
        c = field_here(*in_view[most - b], away);
        if (fabs(c) >= NEAR || b <= DEEPEST) break;
    }
    if (fabs(c) > FAR && first_band < last_band) {                         // the eye went away from the stone
        double up_by = floor((log2(fabs(c)) - 10) / 8);
        if (up_by > 2 || first_band + 2 > most) { first_band = first_band + up_by > last_band ? last_band : first_band + (int)up_by; goto again; }
        while (first_band < most && fabs(c) > FAR) { first_band++; c = field_here(*in_view[most - first_band], away); }
    }
    clear_far = c;
    memcpy(clear_way, away, sizeof clear_way);
    farthest_band = most; nearest_band = b;
    return true;
}
static int works;
static bool hand_here;
static double moved[3];
static void keep(Place &to, const Place &p) { for (int i = 0; i < 3; i++) { copy(to.x[i], p.x[i]); memset(to.x[i].w + used, 0, sizeof(u64) * (size_t)(LIMBS - used)); } }
int32_t k_aim(int32_t camera) {
    picture++;
    Band *bands = (Band *)k_mapped(AT_BANDS);
    if (!bands || !look_around()) return 0;
    camera &= PARTS - 1;
    bands += camera * BANDS;
    const int most = farthest_band;
    prepared = fabs(clear_far) < 6 * NEAR && first_band > DEEPEST ? 1 : 0;       // the next finer band will be needed soon
    if (prepared && first_band == nearest_band) see_band(first_band - 1, in_view[most - first_band + 1]);
    band_count = most - first_band + 1;
    works = 0; hand_here = false;
    int far_used = PIECES + camera * FAR_ROOM, far_end = far_used + FAR_ROOM;
    for (int b = first_band - prepared; b <= most; b++) {
        Window &w = *in_view[most - b];
        fill_band(w, bands[b & (BANDS - 1)], pieces, far_used, far_end);
        works += w.work != WORK_NONE;
        hand_here = hand_here || w.pieces > w.before;
        w.work = WORK_NONE;
        w.before = w.pieces;
    }
    shown_stroke = stroke_count - 1; shown_point = stroke_count ? strokes[stroke_count - 1].many : 0;
    build_anchor(unit_of(first_band));
    Place way;
    between(eye, past[(picture + PAST - 1) % PAST], way);
    for (int i = 0; i < 3; i++) moved[i] = in_units(way.x[i], unit_of(first_band));
    keep(past[picture % PAST], eye);
    return band_count;
}
// Moves the eye straight away from the stone, or toward it, until it is between 2^low and 2^high units of Stage 0 away. Gives back how far it is then, as k_log_clear.
double k_eye_keep(double low, double high) {
    for (int go = 0; go < 8; go++) {
        if (!look_around()) break;
        const int unit = unit_of(first_band);
        const double l = clear_far > 0 ? log2(clear_far) + unit : -1e9;
        if (l >= low - 0.003 && l <= high + 0.003) break;
        const double to = ldexp(exp2((l < low ? low : high) - floor(low)), 0), e = floor(low) - unit;      // in units of the first band: to x 2^e
        if (e > 900) break;
        const double by = ldexp(to, (int)e) - clear_far;
        for (int i = 0; i < 3; i++) add_double(eye.x[i], clear_way[i] * by, unit);
    }
    return k_log_clear();
}
// Along the ball of the planet: `far` x 2^e units into a direction that lies flat there. up: where up was before, and is after it.
void k_eye_round(double x, double y, double z, double far, int32_t e) {
    Place v;
    between(eye, middle, v);
    Big r;
    length_of(v, r);
    int x2;
    const double m = top_of(r, &x2), way[3] = { x, y, z };
    if (m == 0 || !(far > 0)) return;
    double u[3];
    for (int i = 0; i < 3; i++) u[i] = in_units(v.x[i], x2) / m;
    const double angle = far * exp2((double)e - x2) / m;                    // very small when the eye is deep in a grain
    if (angle < 1e-3) { for (int i = 0; i < 3; i++) { add_double(eye.x[i], way[i] * far, e); add_double(eye.x[i], -u[i] * far * angle * 0.5, e); } return; }
    const double c = cos(fmod(angle, 2 * M_PI)), s = sin(fmod(angle, 2 * M_PI));
    double n[3], l = 0;
    for (int i = 0; i < 3; i++) { n[i] = u[i] * c + way[i] * s; l += n[i] * n[i]; }
    for (int i = 0; i < 3; i++) { copy(eye.x[i], middle.x[i]); add_double(eye.x[i], n[i] / sqrt(l) * m, x2); }
}
int32_t k_first_band(void) { return first_band; }
int32_t k_prepared(void) { return prepared; }
double k_log_clear(void) { return clear_far > 0 ? log2(clear_far) + unit_of(first_band) : -1e9; }
double k_log_inside(void) { return clear_far < 0 ? log2(-clear_far) + unit_of(first_band) : -1e9; }
static Vec3 vec(const double *v) { return { v[0], v[1], v[2] }; }
Vec3 k_moved(void) { return vec(moved); }
bool k_hand_here(void) { return hand_here; }
int32_t k_works(void) { return works; }
Vec3 k_up(void) { return vec(up); }
Vec3 k_away(void) { return vec(clear_way); }
void k_forget_trees(void) { roots_new = true; }
int32_t k_digits(void) { return below(); }
int32_t k_strokes(void) { return stroke_count; }
int32_t k_points(void) { return points_all; }

static Place &mark_of(int what) { Place *all[8] = { &eye, &body, &pivot, &touch, &middle, &sun_at, &ground, &ahead }; return *all[what < 0 || what > 7 ? 0 : what]; }
static void forget_kept();
void k_begin_again(void) {
    forget_kept();
    for (int i = 0; i < stroke_count; i++) { free(strokes[i].home); free(strokes[i].points); }
    stroke_count = points_all = 0;
    used = WHOLE + 3;
    for (int i = 0; i < 3; i++) for (int j = 0; j < 8; j++) clear(mark_of(j).x[i]);
    for (int i = 0; i < 3; i++) { add_double(middle.x[i], HALF, 0); add_double(sun_at.x[i], HALF + SUN_FAR * SUN_WAY[i], 0); }
    keep(eye, middle);
    first_band = 1000;
    roots_new = true;
    anchor = building = nullptr;
    const int32_t zero[3] = { 0, 0, 0 };
    add_point(new_stroke(OP_GLOW, (int)lround(log2(SUN_WIDE) * 4), sun_at), zero);       // the sun is the first stroke
}
void k_eye_put(double x, double y, double z) { double v[3] = { x, y, z }; for (int i = 0; i < 3; i++) { clear(eye.x[i]); copy(eye.x[i], middle.x[i]); add_double(eye.x[i], v[i], 0); } }
void k_eye_go(double x, double y, double z, int32_t e) { add_double(eye.x[0], x, e); add_double(eye.x[1], y, e); add_double(eye.x[2], z, e); }
void k_eye_toward(int32_t what, double share) {
    const Place &to = mark_of(what);
    int e;
    double m = frexp(share, &e);
    const int64_t by = (int64_t)ldexp(m, 30);                              // the share is by x 2^(e - 30)
    for (int i = 0; i < 3; i++) {
        Big v, t;
        copy(v, to.x[i]); sub(v, eye.x[i]);
        times_whole(v, by);
        bool minus = less0(v);
        if (minus) turn(v);
        const int down = 30 - e, blocks = down >> 6, bits = down & 63;
        clear(t);
        for (int k = used - 1; k >= 0; k--) {
            int from = k - blocks;
            if (down < 0 || from < 0) continue;
            t.w[k] = bits ? v.w[from] >> bits | (from ? v.w[from - 1] << (64 - bits) : 0) : v.w[from];
        }
        if (minus) turn(t);
        add(eye.x[i], t);
    }
}
void k_eye_up(double clear_by, int32_t e) {
    for (int go = 0; go < 24; go++) {
        stand_here(e - 16);
        double off = clear_by;
        for (int k = here->from; k >= e - 24; k--) { const Lean l = lean(around[0], k); off = clear_by - ldexp(l.high, k - e); if (fabs(l.high) > 64) break; }
        for (int i = 0; i < 3; i++) add_double(eye.x[i], up[i] * off, e);
        if (fabs(off) < 1e-4) return;
    }
}
void k_mark(int32_t what, int32_t ago, double x, double y, double z, int32_t e) {
    Place p;
    keep(p, ago < 0 || ago >= PAST ? eye : past[(picture - ago) % PAST]);
    add_double(p.x[0], x, e); add_double(p.x[1], y, e); add_double(p.x[2], z, e);
    keep(mark_of(what), p);
}
static double way_to(int what, double *v) {                                // log2 of how far
    Place d;
    int e[3], most = -1000000;
    between(mark_of(what), eye, d);
    double m[3], sum = 0;
    for (int i = 0; i < 3; i++) { m[i] = top_of(d.x[i], &e[i]); if (m[i] != 0 && e[i] > most) most = e[i]; }
    v[0] = v[1] = 0; v[2] = 1;
    if (most == -1000000) return -1e9;
    for (int i = 0; i < 3; i++) { v[i] = e[i] - most < -1000 ? 0 : ldexp(m[i], e[i] - most); sum += v[i] * v[i]; }
    sum = sqrt(sum);
    for (int i = 0; i < 3; i++) v[i] /= sum;
    return log2(sum) + most;
}
Vec3 k_to_mark(int32_t what) { double v[3]; way_to(what, v); return vec(v); }
double k_log_far(int32_t what) { double v[3]; return way_to(what, v); }

void k_stroke(int32_t op, int32_t size) {
    const int32_t zero[3] = { 0, 0, 0 };
    Place home;                                                            // on its own grid: so it needs few digits, in the file, too
    digits_at_least(grid_of(size) - 8);
    for (int i = 0; i < 3; i++) { copy(home.x[i], touch.x[i]); add_whole(home.x[i], 1, false, grid_of(size) - 1); floor_to(home.x[i], grid_of(size)); }
    add_point(new_stroke(op, size, home), zero);
}
bool k_stroke_on(void) {
    if (stroke_count < 2) return false;
    Stroke &s = strokes[stroke_count - 1];
    Place v;
    from_home(s, touch, v);
    double to[3];
    for (int i = 0; i < 3; i++) { to[i] = in_units(v.x[i], grid_of(s.size)); if (!(fabs(to[i]) < 1e9)) return false; }
    bool grew = false;
    for (int go = 0; go < 5; go++) {
        const int32_t *last = s.points[s.many - 1], *before = s.points[s.many > 1 ? s.many - 2 : 0];
        double way[3], step[3], off = 0;
        for (int i = 0; i < 3; i++) { way[i] = to[i] - last[i]; step[i] = last[i] - before[i]; }
        const double far = dot3(way, way);
        if (far < 4) return grew;                                          // not even a quarter of its radius away
        // One more step like the last one costs almost nothing in the file. So it is taken whenever it lies on the way, exact to one step of the grid, an eighth of the radius
        const double along = dot3(step, way) / far;
        for (int i = 0; i < 3; i++) off = fmax(off, fabs(step[i] - way[i] * fmin(along, 1)));
        int32_t p[3];
        if (s.many > 1 && along > 0 && off <= 1 && go < 4) for (int i = 0; i < 3; i++) p[i] = last[i] + (int32_t)step[i];
        else if (s.many > 1 && far < 16 && dot3(step, step) > far && along * far > 0.8 * sqrt(far * dot3(step, step))) return grew;      // it will soon be there
        else for (int i = 0; i < 3; i++) p[i] = (int32_t)lround(to[i]);
        add_point(s, p);
        grew = true;
    }
    return grew;
}
double k_stroke_off(int32_t what) {
    if (stroke_count < 2) return 1e9;
    const Stroke &s = strokes[stroke_count - 1];
    Place v;
    from_home(s, mark_of(what), v);
    double at[3], best = 1e18;
    for (int i = 0; i < 3; i++) { at[i] = in_units(v.x[i], grid_of(s.size)); if (!(fabs(at[i]) < 1e9)) return 1e9; }
    for (int n = s.many - 1; n >= 0 && n >= s.many - 200; n--) {           // the line from the point before to this one
        const int32_t *a = s.points[n > 0 ? n - 1 : 0], *b = s.points[n];
        double ab[3], ap[3];
        for (int i = 0; i < 3; i++) { ab[i] = (double)b[i] - a[i]; ap[i] = at[i] - a[i]; }
        const double long2 = dot3(ab, ab), along = long2 > 0 ? fmax(0, fmin(1, dot3(ab, ap) / long2)) : 0;
        for (int i = 0; i < 3; i++) ap[i] -= ab[i] * along;
        best = fmin(best, dot3(ap, ap));
    }
    return sqrt(best) / (8 * thick(s.size));
}

#include "keep.inc"
