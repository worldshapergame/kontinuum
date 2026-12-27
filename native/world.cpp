// The kosmos on the processor: places without an end, the rule of the stone with as many digits as a place needs, and the strokes of the hand (docs/01-WORLD.md).
// Goose says what to do (src/world.goose). For each picture this file works out a table for the graphics chip: a chain of cubes around the eye, each 65,536 times as
// large as the one before, and how high the eye is above the long waves of the ground. So the chip never sees a large number, and nothing shakes, however small or
// far things are. In C++, because these are sums of many digits in a loop that runs for every picture.
#include "world.h"
#include <algorithm>
#include <cstdio>
#include <cstring>

namespace world {

// ── The rule. The same numbers as in shaders/relief.glsl ────────────────────────────────

const double RADIUS = 1945600000.0;                                 // of the planet: 950 km. One unit is 2^-11 m
const int64_t MIDDLE = 1ll << 31;                                   // of the planet, on each axis
const int64_t CORNER = 3ll << 31;                                   // the tree begins this far before 0. So its first node is 2^34 units (8,400 km) wide with the planet in the middle
const int WHOLE = 34;
const int LONGEST = 27;                                             // the longest wave: 2^27 units = 64 km
const double SUN_RADIUS = 6.957e8 * 2048, SUN_FAR = 1.496e11 * 2048;
const double TO_SUN[3] = { 0.99623, 0.07812, 0.03800 };             // from the planet. All above 0: so one cube holds both

// How high a wave is, as a part of its length. Down to a millimetre it is the stone of Stage 0. Below that it goes on without an end, and it changes on the way: every
// twelve halvings the stone gets rougher and smoother again, so that zooming in always shows something else.
double steep(int K) {
    if (K >= 22) return 0.012;                                      // waves longer than 2 km are flatter
    if (K >= 1) return 0.05;
    static const double CHANGE[12] = { 1.0, 1.1, 1.3, 1.5, 1.35, 1.1, 0.8, 0.6, 0.5, 0.55, 0.7, 0.85 };
    return 0.05 * CHANGE[(1 - K) % 12];
}
double left_below(int K) {                                          // all waves shorter than 2^K together, at most, in units of 2^K
    double sum = 0, part = 0.5;
    for (int i = 1; i < 40; i++, part *= 0.5) sum += (K - i > LONGEST ? 0 : steep(K - i)) * part;
    return sum;
}
static int chance(const uint32_t c[3], int K) {                     // 0 to 65535, doubled and moved: -65535 to 65535
    uint32_t h = c[0] * 0x8da6b343u ^ c[1] * 0xd8163841u ^ c[2] * 0xcb1ab31fu ^ (uint32_t)K * 0x9e3779b9u;
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 13;
    return (int)(h & 0xffffu) * 2 - 65535;
}
struct Corners { double k[8]; };                                    // the wave as a sum: k0 + k1 x + k2 y + k3 z + k4 xy + k5 yz + k6 zx + k7 xyz. Whole numbers
static Corners corners(const Place &p, int K) {
    uint32_t c[3];
    for (int i = 0; i < 3; i++) c[i] = (uint32_t)p.x[i].bits(K);
    double v[8];
    for (int i = 0; i < 8; i++) { uint32_t d[3] = { c[0] + (i & 1), c[1] + (i >> 1 & 1), c[2] + (uint32_t)(i >> 2) }; v[i] = chance(d, K); }
    double a = v[0], b = v[1], e = v[2], g = v[3], h = v[4], i = v[5], j = v[6], l = v[7];
    return { { a, b - a, e - a, h - a, a - b - e + g, a - e - h + j, a - b - h + i, -a + b + e - g + h - i - j + l } };
}
struct Wave { double height, lean[3], bend[6]; };                   // height in 2^K; how it leans; how the lean changes, for each 2^K: xx yy zz xy yz zx
static Wave wave(const Place &p, int K, bool bends) {
    Corners c = corners(p, K);
    const double *k = c.k;
    double f[3], u[3], d[3], s = steep(K) / 65535.0;
    for (int i = 0; i < 3; i++) {
        f[i] = (double)p.x[i].bits(K - 64) * 0x1p-64;
        u[i] = f[i] * f[i] * (3 - 2 * f[i]);
        d[i] = 6 * f[i] * (1 - f[i]);
    }
    double x = u[0], y = u[1], z = u[2], gx = k[1] + k[4] * y + k[6] * z + k[7] * y * z, gy = k[2] + k[5] * z + k[4] * x + k[7] * z * x, gz = k[3] + k[6] * x + k[5] * y + k[7] * x * y;
    Wave w = { (k[0] + k[1] * x + k[2] * y + k[3] * z + k[4] * x * y + k[5] * y * z + k[6] * z * x + k[7] * x * y * z) * s, { gx * d[0] * s, gy * d[1] * s, gz * d[2] * s }, {} };
    if (bends) {
        w.bend[0] = gx * (6 - 12 * f[0]) * s; w.bend[1] = gy * (6 - 12 * f[1]) * s; w.bend[2] = gz * (6 - 12 * f[2]) * s;
        w.bend[3] = (k[4] + k[7] * z) * d[0] * d[1] * s; w.bend[4] = (k[5] + k[7] * x) * d[1] * d[2] * s; w.bend[5] = (k[6] + k[7] * y) * d[2] * d[0] * s;
    }
    return w;
}
// The height of one wave, exact to 2^digits units.
static Big wave_exact(const Place &p, int K, int digits) {
    Corners c = corners(p, K);
    Big u[3];
    int to = digits - K - 8;
    for (int i = 0; i < 3; i++) {
        Big f = (p.x[i] - p.x[i].cut(K)).times2(-K).cut(to);
        u[i] = ((f * f).cut(to) * (Big::whole(3) - f.times2(1))).cut(to);
    }
    auto n = [&](int i) { return Big::whole((int64_t)c.k[i]); };
    Big xy = (u[0] * u[1]).cut(to), yz = (u[1] * u[2]).cut(to), zx = (u[2] * u[0]).cut(to);
    Big sum = n(0) + n(1) * u[0] + n(2) * u[1] + n(3) * u[2] + n(4) * xy + n(5) * yz + n(6) * zx + n(7) * (xy * u[2]).cut(to);
    return (sum * Big::of(steep(K) / 65535.0)).times2(K).cut(digits);
}

// ── Balls: the planet and the sun ───────────────────────────────────────────────────────

struct Ball { double up[3], far, above; };                          // from its middle to the place: direction, how far; and how high above its smooth surface, both in 2^U
static Place sun_middle() {
    Place p;
    for (int i = 0; i < 3; i++) p.x[i] = Big::whole(MIDDLE + (int64_t)(TO_SUN[i] * SUN_FAR));
    return p;
}
static Ball ball(const Place &p, const Place &middle, double radius, int U, Big *exact) {
    Big v[3], sum;
    int e = 31;
    for (int i = 0; i < 3; i++) { v[i] = p.x[i] - middle.x[i]; e = std::max(e, v[i].high() * 64); sum = sum + v[i] * v[i]; }
    while (e > 31 && std::fabs(v[0].num(e)) + std::fabs(v[1].num(e)) + std::fabs(v[2].num(e)) < 0.5) e--;
    double x[3], r = std::ldexp(radius, -e);
    for (int i = 0; i < 3; i++) x[i] = v[i].num(e);
    double far = std::sqrt(x[0] * x[0] + x[1] * x[1] + x[2] * x[2]);
    Big R = Big::of(radius), more = sum - R * R, a = Big::of(far - r, e).cut(U - 20);
    for (int i = 0; i < 60; i++) {                                  // a (a + 2 R) = |v|^2 - R^2. Each round finds some 50 digits more
        double better = (more - a * (a + R.times2(1))).num(e + U) / (2 * (a + R).num(e));
        a = (a + Big::of(better, U)).cut(U - 20);
        if (std::fabs(better) < 0.001) break;
    }
    if (exact) *exact = a;
    return { { x[0] / far, x[1] / far, x[2] / far }, std::ldexp(far, std::min(e - U, 1100)), a.num(U) };
}

// ── What the processor knows about one place ────────────────────────────────────────────

const int EXACT = 40;                                               // waves longer than 2^40 of the unit need more digits than a double has. They are kept from a place near by

struct Anchor {
    bool fine = false;
    int U = 0, from = 0;                                            // sum[K - from]: waves K and longer together, exact
    Place at;
    std::vector<Big> sum;
    std::vector<Wave> waves;
} anchor;

static void set_anchor(const Place &p, int U) {
    anchor.fine = true; anchor.U = U; anchor.at = p; anchor.from = U + EXACT - 12;
    int n = std::max(LONGEST + 1 - anchor.from, 0);
    anchor.sum.assign((size_t)n + 1, Big());
    anchor.waves.resize((size_t)n);
    for (int i = n - 1; i >= 0; i--) {
        anchor.waves[(size_t)i] = wave(p, anchor.from + i, true);
        anchor.sum[(size_t)i] = anchor.sum[(size_t)i + 1] + wave_exact(p, anchor.from + i, U - 30);
    }
}

struct Here {                                                       // j counts waves from 2^U on: wave j is 2^(U + j) units long
    int U = 0, many = 0;                                            // how many there are
    double above = 0;                                               // above the ground with all waves down to 2^U, in 2^U
    std::vector<double> below;                                      // [j]: waves 0 to j - 1 together, in 2^U
    std::vector<double> lean;                                       // [3 j]: how waves j and longer lean together
    Ball planet, sun;
    Big long_part;                                                  // the exact waves together
    std::vector<double> moved;                                      // [j]: what the waves from EXACT to j - 1 changed from the anchor to here, in 2^U
} here;
static const Place *here_at; static long here_is = -1, changes;     // which place `here` is about

struct Slot { Place at; int U = 0; long is = 0; };
static Slot slots[96];                                              // 0 to 63: the eyes of pictures. The others are free
static Slot &slot(int i) { return slots[i >= 0 && i < 96 ? i : 0]; }

static const Here &know(int i) {
    Slot &s = slot(i);
    if (here_is == s.is && here_at == &s.at && here.U == s.U) return here;
    here_is = s.is; here_at = &s.at;
    int U = s.U, n = std::max(LONGEST + 1 - U, 0);
    here.U = U; here.many = n;
    here.below.assign((size_t)n + 1, 0);
    here.lean.assign(3 * (size_t)n + 3, 0);
    static const Place middle = { { Big::whole(MIDDLE), Big::whole(MIDDLE), Big::whole(MIDDLE) } }, sun = sun_middle();
    Big above;
    here.planet = ball(s.at, middle, RADIUS, U, &above);
    here.sun = ball(s.at, sun, SUN_RADIUS, U, nullptr);
    double d[3] = { 0, 0, 0 };
    here.moved.assign((size_t)n + 1, 0);
    here.long_part = Big();
    if (n > EXACT) {
        double far = 0;
        for (int k = 0; k < 3; k++) { d[k] = anchor.fine ? (s.at.x[k] - anchor.at.x[k]).num(U) : 1e300; far = std::max(far, std::fabs(d[k])); }
        if (far > 0x1p17 || anchor.from > U + EXACT) { set_anchor(s.at, U); d[0] = d[1] = d[2] = 0; }
        here.long_part = anchor.sum[(size_t)(U + EXACT - anchor.from)];
    }
    std::vector<double> value((size_t)n);
    for (int j = n - 1; j >= 0; j--) {
        int K = U + j;
        double lean[3];
        if (j < EXACT) {
            Wave w = wave(s.at, K, false);
            value[(size_t)j] = std::ldexp(w.height, j);
            for (int k = 0; k < 3; k++) lean[k] = w.lean[k];
        } else {
            const Wave &w = anchor.waves[(size_t)(K - anchor.from)];
            const double *b = w.bend;
            double q[3] = { std::ldexp(d[0], -j), std::ldexp(d[1], -j), std::ldexp(d[2], -j) };
            lean[0] = b[0] * q[0] + b[3] * q[1] + b[5] * q[2]; lean[1] = b[3] * q[0] + b[1] * q[1] + b[4] * q[2]; lean[2] = b[5] * q[0] + b[4] * q[1] + b[2] * q[2];
            double more = 0;
            for (int k = 0; k < 3; k++) { more += (w.lean[k] + 0.5 * lean[k]) * d[k]; lean[k] += w.lean[k]; }
            here.moved[(size_t)j + 1] = more;
            value[(size_t)j] = std::ldexp(w.height, j) + more;
        }
        for (int k = 0; k < 3; k++) here.lean[3 * (size_t)j + (size_t)k] = here.lean[3 * (size_t)j + 3 + (size_t)k] + lean[k];
    }
    for (int j = 0; j < n; j++) { here.below[(size_t)j + 1] = here.below[(size_t)j] + value[(size_t)j]; here.moved[(size_t)j + 1] += here.moved[(size_t)j]; }
    here.above = n > EXACT ? (above - here.long_part).num(U) - here.moved[(size_t)n] - here.below[EXACT] : here.planet.above - here.below[(size_t)n];
    return here;
}
// Waves 2^U and longer, up to 2^K, together at this place, taken from `from` (exact), in 2^U.
static double without_waves(const Here &h, const Big &from, int K) {
    int top = std::min(K + 1 - h.U, h.many);
    if (top <= 0) return from.num(h.U);
    if (top <= EXACT) return from.num(h.U) - h.below[(size_t)top];
    Big part = h.long_part - anchor.sum[(size_t)(h.U + top - anchor.from)];
    return (from - part).num(h.U) - h.moved[(size_t)top] - h.below[EXACT];
}

// ── Strokes ─────────────────────────────────────────────────────────────────────────────

struct Cut {                                                        // one piece of a stroke: everything nearer than r to the line from a to b
    Place a, b;
    int size;                                                       // r = 2^(size / 4) units
    bool add, starts;
    double from[3], to[3];                                          // a and b from the near place, in its unit
};
static std::vector<Cut> cuts;
static struct { Place at; int U = 0; int slot = 0; bool fine = false; size_t sent = 0; } near_by;
static double radius_of(int size, int U) {
    static const double PART[4] = { 1.0, 1.1892071150027210667, 1.4142135623730950488, 1.6817928305074290861 };
    int whole = size >= 0 ? size / 4 : -((3 - size) / 4);
    return std::ldexp(PART[size - whole * 4], whole - U);
}
static int relief_of(int size) { return (size >= 0 ? size / 4 : -((3 - size) / 4)) - 2; }      // the longest wave on its surface: a quarter of the radius, so 2 to 3 % of it

struct Side { double off, n[3], axis[3], round; bool flat; };        // off: how far outside of the smooth piece. round: 1 / radius of its curve
static Side side(const double x[3], const double a[3], const double b[3], double r) {
    double ba[3], xa[3], q[3], l = 0, h = 0;
    for (int k = 0; k < 3; k++) { ba[k] = b[k] - a[k]; xa[k] = x[k] - a[k]; l += ba[k] * ba[k]; h += ba[k] * xa[k]; }
    h = l > 0 ? h / l : 0;
    Side s;
    s.flat = h > 0 && h < 1;
    h = std::min(std::max(h, 0.0), 1.0);
    double far = 0;
    for (int k = 0; k < 3; k++) { q[k] = xa[k] - ba[k] * h; far += q[k] * q[k]; }
    far = std::sqrt(far);
    for (int k = 0; k < 3; k++) { s.n[k] = far > 0 ? q[k] / far : k == 0; s.axis[k] = l > 0 ? ba[k] / std::sqrt(l) : 0; }
    s.off = far - r;
    s.round = 1 / std::max(far, 1e-300);
    return s;
}
// How far outside of the smooth piece, exactly: a number of its square is (|v|^2 - r^2) and only that is taken apart.
static Big off_exact(const Place &p, const Cut &c, bool flat, bool at_b, int U) {
    Big v[3], d[3], vv, vd, dd;
    for (int k = 0; k < 3; k++) {
        v[k] = p.x[k] - (at_b ? c.b : c.a).x[k]; d[k] = c.b.x[k] - c.a.x[k];
        vv = vv + v[k] * v[k]; vd = vd + v[k] * d[k]; dd = dd + d[k] * d[k];
    }
    double r = radius_of(c.size, 0);
    int e = 0;
    std::frexp(r, &e);                                              // r is about 2^e
    Big R = Big::of(radius_of(c.size, e), e), RR = R * R;
    // Without the axis: x (x + 2 R) = vv - RR. Beside the middle of the piece: the same, but vv - vd^2 / dd stands for vv.
    Big more = flat ? (vv - RR) * dd - vd * vd : vv - RR;
    Big a;
    double d2 = flat ? dd.num(2 * e) : 1;
    for (int i = 0; i < 60; i++) {
        Big left = a * (a + R.times2(1));
        double better = (more - (flat ? left * dd : left)).num(flat ? 3 * e + U : e + U) / (2 * (a + R).num(e) * d2);
        a = (a + Big::of(better, U)).cut(U - 20);
        if (std::fabs(better) < 0.001) break;
    }
    return a;
}

// ── For the graphics chip ───────────────────────────────────────────────────────────────

const int CUBES = 64, ROWS = 46, NEARS = 32, STEP = 16, BLOCK = 64;
struct Cube { uint32_t eye[4], low[4], high[4]; float up[4], to_sun[4], sky[4], cuts[4]; int32_t more[4], other[4]; float rows[ROWS][4], sizes[ROWS][4]; };
struct Near { float n[4], axis[4]; float round; int32_t off_2, round_2, id; };       // n[3]: how far away its surface is, times 2^off_2
struct GpuCut { float a[4], b[3]; int32_t how; };                   // all in units of 2^(part of how)
static_assert(sizeof(Cube) == 1616 && sizeof(Near) == 48 && sizeof(GpuCut) == 32, "the same layout as in shaders/common.glsl and shaders/cuts.glsl");
enum { AT_CUBES = 7, AT_CUTS = 14, AT_NEARS = 15, SLOTS = 4 };

// Four copies of: all pieces, then one ball around every 64 of them.
static int64_t cut_room() { int64_t size = 0; gpu_shared(AT_CUTS, &size); return size / (int64_t)sizeof(GpuCut) / SLOTS / (BLOCK + 1) * BLOCK; }
static float tame(double v) { return (float)std::max(-1e37, std::min(1e37, v)); }
static void pack(GpuCut &g, const double a[3], const double b[3], double r, int how) {
    double most = r;
    for (int k = 0; k < 3; k++) most = std::max(most, std::max(std::fabs(a[k]), std::fabs(b[k])));
    int e;
    std::frexp(most, &e);
    for (int k = 0; k < 3; k++) { g.a[k] = (float)std::ldexp(a[k], -e); g.b[k] = (float)std::ldexp(b[k], -e); }
    g.a[3] = (float)std::ldexp(r, -e);
    g.how = how | (std::max(-8000, std::min(8000, e)) + 8192) << 17;
}

// The strokes go to the chip as distances from a place near the eye. When the eye is far from it, or its unit is another one, they are worked out again, into the next of
// four places in memory: pictures that are still on their way read the old one.
static struct { double low[3], high[3]; } around[1024];             // what a block of 64 pieces fills, from the near place
static void send_cuts(const Slot &s) {
    int64_t size = 0;
    GpuCut *to = (GpuCut *)gpu_shared(AT_CUTS, &size);
    size_t room = std::min((size_t)cut_room(), sizeof around / sizeof *around * BLOCK);
    double far = 0;
    if (near_by.fine) for (int k = 0; k < 3; k++) far = std::max(far, std::fabs((s.at.x[k] - near_by.at.x[k]).num(s.U)));
    if (!near_by.fine || far > 0x1p18 || std::abs(near_by.U - s.U) > 6) {
        near_by.at = s.at; near_by.U = s.U; near_by.fine = true; near_by.sent = 0;
        near_by.slot = (near_by.slot + 1) % SLOTS;
        for (Cut &c : cuts) for (int k = 0; k < 3; k++) { c.from[k] = (c.a.x[k] - near_by.at.x[k]).num(near_by.U); c.to[k] = (c.b.x[k] - near_by.at.x[k]).num(near_by.U); }
    }
    if (!to) return;
    to += (size_t)near_by.slot * (room / BLOCK * (BLOCK + 1));
    if (near_by.sent < cuts.size()) near_by.sent -= near_by.sent % BLOCK;               // the ball around a block needs all of it
    while (near_by.sent < cuts.size() && near_by.sent < room) {
        const Cut &c = cuts[near_by.sent];
        double r = radius_of(c.size, near_by.U), zero[3] = { 0, 0, 0 };
        int kind = side(zero, c.from, c.to, r).off < 0 ? 1 : 2;     // when it is so large, seen from here, that only its near surface matters, and that is not near (cuts.glsl)
        pack(to[near_by.sent], c.from, c.to, r, (c.add ? 1 : 0) | kind << 1 | (std::max(std::min(relief_of(c.size), 8000), -8000) + 8192) << 3);
        size_t block = near_by.sent / BLOCK;
        auto &box = around[block];
        for (int k = 0; k < 3; k++) {
            double low = std::min(c.from[k], c.to[k]) - r * 1.04, high = std::max(c.from[k], c.to[k]) + r * 1.04;
            box.low[k] = near_by.sent % BLOCK ? std::min(box.low[k], low) : low; box.high[k] = near_by.sent % BLOCK ? std::max(box.high[k], high) : high;
        }
        near_by.sent++;
        if (near_by.sent % BLOCK == 0 || near_by.sent == cuts.size() || near_by.sent == room) {
            double middle[3], wide = 0;
            for (int k = 0; k < 3; k++) { middle[k] = (box.low[k] + box.high[k]) / 2; wide += (box.high[k] - box.low[k]) * (box.high[k] - box.low[k]) / 4; }
            pack(to[room + block], middle, middle, std::sqrt(wide) * 1.0001, 0);
        }
    }
}

static double highest;                                              // units above the smooth ball: the top of the highest added stone
static int fresh_from, fresh_to;                                    // pieces that the next picture sees for the first time
static void halves(double v, float &part, int32_t &two) { int e; part = (float)std::frexp(v, &e); two = v == 0 ? 0 : e; }
struct Close { double off; int id; Side side; };                    // `off`: with its relief
// How far outside of a piece this place is. x: the place, from the near one.
static double off_of(const Slot &s, const Here &h, const Cut &c, const double x[3], Side &out) {
    double r = radius_of(c.size, near_by.U);
    out = side(x, c.from, c.to, r);
    int up = near_by.U - s.U;
    int top = std::min(relief_of(c.size) + 1 - s.U, h.many);
    double rough = std::ldexp(out.off, up) - (top > 0 ? h.below[(size_t)top] : 0);
    out.round = std::ldexp(out.round, -up);
    if (std::ldexp(r, up) < 0x1p36 || std::fabs(rough) > std::ldexp(r, up - 30)) return rough;          // enough digits
    double t = 0, l = 0;                                            // which end is it, if it is not beside the middle
    for (int k = 0; k < 3; k++) { t += (x[k] - c.from[k]) * (c.to[k] - c.from[k]); l += (c.to[k] - c.from[k]) * (c.to[k] - c.from[k]); }
    return without_waves(h, off_exact(s.at, c, out.flat, l > 0 && t >= l, s.U), relief_of(c.size));
}

static void table(int eye) {
    int64_t size = 0;
    Cube *all = (Cube *)gpu_shared(AT_CUBES, &size);
    if (!all || size < (int64_t)sizeof(Cube) * CUBES * (eye + 1)) return;
    const Slot &s = slot(eye);
    send_cuts(s);
    const Here &h = know(eye);
    int count = std::min(CUBES, std::max(1, (WHOLE - 30 - s.U + STEP - 1) / STEP + 1));   // in the last one the whole tree lies in one cell
    double H = std::ldexp(left_below(LONGEST + 1), LONGEST + 1) * 1.02, R = RADIUS;      // nothing is higher than this, but strokes may be
    H = std::max(H, highest);
    double far = std::ldexp(h.planet.far, s.U), shell = (std::ldexp(h.planet.above, s.U) - H) * (far + R + H) / (far * far);
    static std::vector<Cube> made;                                  // written in one go: memory of the chip is slow to write here and there
    made.resize((size_t)count);
    for (int f = 0; f < count; f++) {
        Cube &c = made[(size_t)f];
        int U = s.U + STEP * f, down = -STEP * f;
        for (int k = 0; k < 3; k++) {
            Big at = s.at.x[k] + Big::whole(CORNER);
            uint64_t corner = at.bits(30 + U) - 1;                  // the eye is in the second cell of four
            c.eye[k] = (uint32_t)(at.bits(U) & 0x3fffffffu) + 0x40000000u;
            c.low[k] = (uint32_t)corner; c.high[k] = (uint32_t)(corner >> 32);
            c.up[k] = (float)h.planet.up[k]; c.to_sun[k] = (float)-h.sun.up[k];
            c.cuts[k] = tame((near_by.at.x[k] - s.at.x[k]).num(U));
        }
        c.eye[3] = (uint32_t)U; c.low[3] = c.high[3] = 0;
        c.up[3] = (float)std::ldexp(1 / h.planet.far, STEP * f);
        c.to_sun[3] = (float)std::min(1.0, std::ldexp(SUN_RADIUS, -s.U) / h.sun.far);
        c.sky[0] = (float)std::min(1.0, std::ldexp(RADIUS, -s.U) / h.planet.far); c.sky[1] = (float)shell; c.sky[2] = (float)((R + H) / far * ((R + H) / far)); c.sky[3] = 0;
        c.cuts[3] = (float)(near_by.U - U);
        c.more[0] = (int32_t)((int64_t)near_by.slot * (cut_room() / BLOCK * (BLOCK + 1))); c.more[1] = (int32_t)near_by.sent; c.more[2] = count; c.more[3] = std::min(LONGEST - U, ROWS - 1);
        c.other[0] = (int32_t)cut_room(); c.other[1] = c.other[2] = c.other[3] = 0;
        for (int k = 0; k < ROWS; k++) {
            size_t j = (size_t)std::min(k + STEP * f, h.many);
            for (int i = 0; i < 3; i++) c.rows[k][i] = (float)h.lean[3 * j + (size_t)i];
            c.rows[k][3] = tame(std::ldexp(h.above + h.below[j], down));
            c.sizes[k][0] = k + U > LONGEST ? 0 : (float)std::ldexp(steep(k + U), k);
            c.sizes[k][1] = (float)std::ldexp(left_below(k + U), k);
            c.sizes[k][2] = tame(std::ldexp(h.below[j], down));
            c.sizes[k][3] = 0;
        }
    }
    // Strokes that are large, seen from here, and whose surface is close: near the eye the chip counts from their surface, not from their middle.
    int64_t near_size = 0;
    Near *nears = (Near *)gpu_shared(AT_NEARS, &near_size);
    if (nears && near_size >= (int64_t)sizeof(Near) * NEARS * (eye + 1)) {
        static std::vector<Close> close;
        close.clear();
        double x[3];
        for (int k = 0; k < 3; k++) x[k] = (s.at.x[k] - near_by.at.x[k]).num(near_by.U);
        for (size_t i = 0; i < near_by.sent; i++) {
            const Cut &c = cuts[i];
            double r = radius_of(c.size, s.U);
            if (r < 0x1p20) continue;
            Side q = side(x, c.from, c.to, radius_of(c.size, near_by.U));
            if (std::fabs(std::ldexp(q.off, near_by.U - s.U)) > r * 0.06) continue;
            Close one = { 0, (int)i, q };
            one.off = off_of(s, h, c, x, one.side);
            close.push_back(one);
        }
        std::sort(close.begin(), close.end(), [](const Close &a, const Close &b) { return std::fabs(a.off) < std::fabs(b.off); });
        int n = std::min((int)close.size(), (int)NEARS);
        for (int i = 0; i < n; i++) {
            const Close &q = close[(size_t)i];
            Near one;
            for (int k = 0; k < 3; k++) { one.n[k] = (float)q.side.n[k]; one.axis[k] = (float)q.side.axis[k]; }
            one.axis[3] = q.side.flat ? 1 : 0;
            halves(q.off, one.n[3], one.off_2); halves(q.side.round, one.round, one.round_2);
            one.id = q.id;
            memcpy(nears + eye * NEARS + i, &one, sizeof one);
        }
        for (Cube &c : made) c.other[3] = n;
    }
    for (Cube &c : made) { c.other[1] = fresh_from; c.other[2] = fresh_to; }
    memcpy(all + eye * CUBES, made.data(), sizeof(Cube) * (size_t)count);
}


// ── The stone at one place, with all strokes ────────────────────────────────────────────

bool look_at_all;                                                   // for the tests: the slow way, piece by piece
// How far outside of the stone, in 2^U (below 0: inside), and the direction away from it.
static double above(int i, double away[3], size_t until) {
    const Slot &s = slot(i);
    const Here &h = know(i);
    double d = h.above;
    for (int k = 0; k < 3; k++) away[k] = h.planet.up[k] - h.lean[(size_t)k];
    if (near_by.fine && !cuts.empty()) {
        double x[3];
        for (int k = 0; k < 3; k++) x[k] = (s.at.x[k] - near_by.at.x[k]).num(near_by.U);
        const size_t n = std::min(cuts.size(), until), sent = std::min(near_by.sent, sizeof around / sizeof *around * BLOCK);
        for (size_t c = 0; c < n; c++) {
            // A block of 64 pieces that is farther away than the nearest stone known so far changes nothing, whether it adds or carves. Without this the work would grow with every stroke.
            if (c % BLOCK == 0 && c + BLOCK <= std::min(n, sent) && !look_at_all) {
                double far = 0;
                for (int k = 0; k < 3; k++) { double o = std::max(std::max(around[c / BLOCK].low[k] - x[k], x[k] - around[c / BLOCK].high[k]), 0.0); far += o * o; }
                if (std::ldexp(std::sqrt(far), near_by.U - s.U) > std::fabs(d) + 1) { c += BLOCK - 1; continue; }
            }
            Side q;
            double v = off_of(s, h, cuts[c], x, q);
            bool wins = cuts[c].add ? v < d : -v > d;
            if (!wins) continue;
            d = cuts[c].add ? v : -v;
            for (int k = 0; k < 3; k++) away[k] = cuts[c].add ? q.n[k] : -q.n[k];
        }
    }
    double l = std::sqrt(away[0] * away[0] + away[1] * away[1] + away[2] * away[2]);
    for (int k = 0; k < 3; k++) away[k] /= l;
    return d;
}

static std::vector<Place> dropped;                                  // points of the last piece that lie so nearly on its line that they were left out

// ── For native/file.cpp ─────────────────────────────────────────────────────────────────

int grid_of(int size) { return relief_of(size) - 1; }               // an eighth to a sixteenth of the radius
size_t pieces() { return cuts.size(); }
Piece piece(size_t i) { const Cut &c = cuts[i]; return { c.a, c.b, c.size, c.add, c.starts }; }
static void place_piece(Cut &c);
void add_piece(const Piece &p) {
    Cut c{};
    c.a = p.a; c.b = p.b; c.size = p.size; c.add = p.add; c.starts = p.starts;
    place_piece(c);
    cuts.push_back(c);
}
static void place_piece(Cut &c) {
    if (near_by.fine) for (int k = 0; k < 3; k++) { c.from[k] = (c.a.x[k] - near_by.at.x[k]).num(near_by.U); c.to[k] = (c.b.x[k] - near_by.at.x[k]).num(near_by.U); }
    if (c.add) {
        static const Place middle = { { Big::whole(MIDDLE), Big::whole(MIDDLE), Big::whole(MIDDLE) } };
        for (const Place *e : { &c.a, &c.b }) highest = std::max(highest, ball(*e, middle, RADIUS, 0, nullptr).above + radius_of(c.size, 0) * 1.1 + 2);
    }
}
void clear_pieces() { cuts.clear(); dropped.clear(); near_by.fine = false; near_by.sent = 0; highest = 0; fresh_from = fresh_to = 0; }
Place &free_place(int i) { return slot(i).at; }
void place_changed(int i) { slot(i).is = ++changes; }
int unit_of(int i) { return slot(i).U; }
void set_unit(int i, int U) { slot(i).U = U; slot(i).is = ++changes; }

}  // namespace world

// ── What Goose sees (src/world.goose). Places have numbers: 0 to 63 are the eyes of pictures, 64 to 95 are free ─────

using namespace world;
extern "C" {

// This high above the smooth planet, in units of 2^0.
void k_place_on_ball(int32_t i, const double up[3], double high) {
    for (int k = 0; k < 3; k++) slot(i).at.x[k] = Big::whole(MIDDLE) + Big::of(up[k] * (RADIUS + high));
    set_unit(i, 0);
}
void k_place_scale(int32_t i, int32_t from, double part) {          // from there to here, so much of the way stays
    Slot &s = slot(i);
    const Slot &f = slot(from);
    double v[3];
    for (int k = 0; k < 3; k++) { v[k] = (s.at.x[k] - f.at.x[k]).num(s.U); s.at.x[k] = (f.at.x[k] + Big::of(v[k] * part, s.U)).cut(s.U - 24); }
    s.is = ++changes;
}
void k_place_from_middle(int32_t i, const double v[3]) { for (int k = 0; k < 3; k++) slot(i).at.x[k] = Big::whole(MIDDLE + (int64_t)std::floor(v[k])); set_unit(i, 0); }
void k_place_copy(int32_t to, int32_t from) { Slot &t = slot(to); t.at = slot(from).at; t.U = slot(from).U; t.is = slot(from).is; }
void k_place_move(int32_t i, const double v[3]) { Slot &s = slot(i); for (int k = 0; k < 3; k++) s.at.x[k] = (s.at.x[k] + Big::of(v[k], s.U)).cut(s.U - 24); s.is = ++changes; }     // v in its unit
// Along the line `up`, up or down, to the ground without strokes. Gives back how far that was, in its unit.
double k_place_to_ground(int32_t i, const double up[3]) {
    double all = 0, way = 0, was = 0, grows = 1;                    // grows: how the height above the ground changes on the way
    for (int go = 0; go < 60; go++) {
        double high = know(i).above;
        if (std::fabs(high) < 0.01) break;
        if (way != 0 && (high - was) / way > 0.1) grows = (high - was) / way;
        way = -high / grows; was = high; all += way;
        double v[3] = { up[0] * way, up[1] * way, up[2] * way };
        k_place_move(i, v);
    }
    return all;
}
int32_t k_place_unit(int32_t i) { return slot(i).U; }
void k_place_set_unit(int32_t i, int32_t U) { set_unit(i, U); }
void k_place_whole(int32_t i) { Slot &s = slot(i); for (int k = 0; k < 3; k++) s.at.x[k] = s.at.x[k].cut(s.U); s.is = ++changes; }
void k_place_between(int32_t from, int32_t to, double out[3]) { for (int k = 0; k < 3; k++) out[k] = (slot(to).at.x[k] - slot(from).at.x[k]).num(slot(from).U); }      // in the unit of `from`
// 0 to 2: away from the planet. 3: how far from its middle, 4: above its smooth surface, 5: above the ground without strokes, all in its unit
void k_place_planet(int32_t i, double out[6]) { const Here &h = know(i); for (int k = 0; k < 3; k++) out[k] = h.planet.up[k]; out[3] = h.planet.far; out[4] = h.planet.above; out[5] = h.above; }
// The same height over a ground that only has waves longer than `wide`.
double k_place_over(int32_t i, double wide) {
    const Here &h = know(i);
    int j = wide <= 1 ? 0 : (int)std::ceil(std::log2(wide));
    return h.above + h.below[(size_t)std::min(j, h.many)];
}
double k_place_above(int32_t i, double away[3]) { return above(i, away, cuts.size()); }    // of everything, in its unit; and the way out
// Goes along the line d until it meets the stone as it was before stroke piece `until`. It begins near there: the picture knows roughly how far it is. False: it did not find it.
bool k_place_to_stone(int32_t i, const double d[3], int64_t until, double most) {
    double all = 0;
    for (int go = 0; go < 24; go++) {
        double away[3], high = above(i, away, until < 0 ? cuts.size() : (size_t)until), lean = -(away[0] * d[0] + away[1] * d[1] + away[2] * d[2]);
        if (std::fabs(high) < 2 || std::fabs(high) < 1e-3 * most) return true;
        double way = high / std::max(lean, 0.2), v[3];
        way = std::max(-0.5 * most, std::min(0.5 * most, way));
        all += way;
        if (std::fabs(all) > most) return false;
        for (int k = 0; k < 3; k++) v[k] = d[k] * way;
        k_place_move(i, v);
    }
    return false;
}
// 0 to 2: towards the sun. 3: how far its surface is, in its unit
void k_place_sun(int32_t i, double out[4]) { const Here &h = know(i); for (int k = 0; k < 3; k++) out[k] = -h.sun.up[k]; out[3] = h.sun.above; }
void k_place_table(int32_t eye) { table(eye); }

int64_t k_pieces(void) { return (int64_t)cuts.size(); }
bool k_piece_room(void) { return (int64_t)cuts.size() + 2 < cut_room(); }
// One more piece of a stroke, from one place to another. Its ends go to a grid as fine as an eighth of its radius: that is what the file keeps, and so what you see is what is kept.
void k_piece_add(int32_t from, int32_t to, int32_t size, bool add, bool starts) {
    Piece p{ slot(from).at, slot(to).at, size, add, starts };
    int g = grid_of(size);
    Big half = Big::whole(1).times2(g - 1);
    for (int k = 0; k < 3; k++) { p.a.x[k] = (p.a.x[k] + half).cut(g); p.b.x[k] = (p.b.x[k] + half).cut(g); }
    if (!starts && !cuts.empty() && cuts.back().size == size && cuts.back().add == add) {
        // It goes on where the last piece ended. When all points in between lie on one line, exact to a 16th of the radius, the last piece only gets longer: so a straight stroke is
        // one piece, however long the finger took, and the file and the chip have less to do.
        Cut &last = cuts.back();
        double r = radius_of(size, 0), from[3] = { 0, 0, 0 }, to[3];
        for (int k = 0; k < 3; k++) to[k] = (p.b.x[k] - last.a.x[k]).num();
        bool fits = to[0] * to[0] + to[1] * to[1] + to[2] * to[2] < 256 * r * r;
        dropped.push_back(last.b);
        for (const Place &d : dropped) {
            double x[3];
            for (int k = 0; k < 3; k++) x[k] = (d.x[k] - last.a.x[k]).num();
            fits = fits && side(x, from, to, r).off < -r * 15 / 16;
        }
        if (fits) { last.b = p.b; place_piece(last); near_by.sent = std::min(near_by.sent, cuts.size() - 1); return; }
        p.a = last.b;
    }
    dropped.clear();
    add_piece(p);
}
bool k_piece_whole(int64_t i, int32_t place) {                      // does this piece begin a stroke? And its end goes to a free place
    if (i < 0 || (size_t)i >= cuts.size()) return false;
    slot(place).at = cuts[(size_t)i].b; set_unit(place, cuts[(size_t)i].size / 4 - 11);
    return cuts[(size_t)i].starts;
}
void k_pieces_clear(void) { clear_pieces(); }
void k_pieces_fresh(int64_t from) { fresh_from = (int32_t)from; fresh_to = (int32_t)cuts.size(); }       // from here on, the next picture does not know them yet
double k_radius(int32_t size, int32_t U) { return radius_of(size, U); }

}
