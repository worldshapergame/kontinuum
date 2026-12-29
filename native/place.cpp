// Stage 1: long numbers, and the rule of the world worked out exactly where the eye is. See place.h, and shaders/kosmos/rule.glsl for the other half on the graphics chip.
//
// Why it is needed: the ground is a sum of waves from 64 km down, without an end. When one looks at a place that is 10^-30 m wide, the long waves must be known to 10^-34 m, and no number of
// the graphics chip can do that. So the processor works out, for one place near the eye (the anchor), how high every wave is there, how it leans, and how far each surface is away.
// The chip then only adds what changes from the anchor to its cell, and that is small.
#include "place.h"
#include "gpu.h"
#include <math.h>
#include <stdlib.h>

typedef unsigned __int128 u128;
typedef __int128 i128;

// ── Long numbers ──

enum { BELOW = 64, WORDS = BELOW + 8, LOWEST = -64 * BELOW };
struct Long { uint64_t w[WORDS]; };                                 // two's complement. w[BELOW] holds the whole units
struct Spot { Long at[3]; };

static inline bool below_zero(const Long &a) { return a.w[WORDS - 1] >> 63; }
static inline int word_of(int bit) { int i = (bit - LOWEST) >> 6; return i < 0 ? 0 : i >= WORDS ? WORDS : i; }
static void negate(Long &a) { uint64_t carry = 1; for (int i = 0; i < WORDS; i++) { a.w[i] = ~a.w[i] + carry; carry = carry && !a.w[i]; } }
static void add(Long &a, const Long &b, int from = 0) { uint64_t c = 0; for (int i = from; i < WORDS; i++) { u128 s = (u128)a.w[i] + b.w[i] + c; a.w[i] = (uint64_t)s; c = (uint64_t)(s >> 64); } }
static void sub(Long &a, const Long &b, int from = 0) { uint64_t c = 0; for (int i = from; i < WORDS; i++) { u128 s = (u128)a.w[i] - b.w[i] - c; a.w[i] = (uint64_t)s; c = (uint64_t)(s >> 64) & 1; } }
static void add_words(Long &a, const uint64_t *v, int many, int at, bool minus) {       // a += or -= v, whose first word lies at word `at`
    uint64_t c = 0;
    for (int i = at; i < WORDS && (i - at < many || c); i++) {
        if (i < 0) continue;
        uint64_t x = i - at < many ? v[i - at] : 0;
        u128 s = minus ? (u128)a.w[i] - x - c : (u128)a.w[i] + x + c;
        a.w[i] = (uint64_t)s;
        c = (uint64_t)(s >> 64) & 1;
    }
}
static void add_at(Long &a, i128 v, int bit) {                      // a += v * 2^bit
    bool minus = v < 0;
    u128 m = minus ? -(u128)v : (u128)v;
    int from = bit - LOWEST, at = from >> 6, off = from & 63;       // `>>` rounds down, also below the lowest word
    uint64_t part[3] = { (uint64_t)m << off, off ? (uint64_t)(m >> (64 - off)) : (uint64_t)(m >> 64), off ? (uint64_t)(m >> 64) >> (64 - off) : 0 };
    if (off) part[1] = (uint64_t)(m >> (64 - off));
    int skip = at < 0 ? -at : 0;
    if (skip >= 3) return;
    add_words(a, part + skip, 3 - skip, at + skip, minus);
}
static void add_double(Long &a, double v, int e) {                  // a += v * 2^e
    if (v == 0 || !isfinite(v)) return;
    int q;
    double m = frexp(v, &q);
    add_at(a, (i128)(int64_t)ldexp(m, 53), q - 53 + e);
}
static double size_of(const Long &a, int e) {                       // |a| / 2^e, for a that is not below zero
    int i = WORDS - 1;
    while (i > 0 && !a.w[i]) i--;
    double v = (double)a.w[i];
    if (i > 0) v += (double)a.w[i - 1] * 0x1p-64;
    return ldexp(v, i * 64 + LOWEST - e);
}
static double to_double(const Long &a, int e) {
    if (!below_zero(a)) return size_of(a, e);
    Long b = a;
    negate(b);
    return -size_of(b, e);
}
static int top_bit(const Long &a) {                                 // |a| < 2^(this + 1)
    uint64_t flip = below_zero(a) ? ~0ull : 0;
    for (int i = WORDS - 1; i >= 0; i--) if (a.w[i] ^ flip) return i * 64 + LOWEST + 63 - __builtin_clzll(a.w[i] ^ flip);
    return LOWEST;
}
static uint64_t bits64(const Long &a, int from) {                   // 64 bits of it, beginning at bit `from`
    int p = from - LOWEST;
    if (p <= -64) return 0;
    if (p < 0) return a.w[0] << -p;
    int i = p >> 6, off = p & 63;
    uint64_t sign = below_zero(a) ? ~0ull : 0, low = i < WORDS ? a.w[i] : sign, high = i + 1 < WORDS ? a.w[i + 1] : sign;
    return off ? low >> off | high << (64 - off) : low;
}
static inline uint32_t bits(const Long &a, int from) { return (uint32_t)bits64(a, from); }

// r = |a| * |b|, with everything below word `from` left out.
static void times(Long &r, const Long &a, const Long &b, int from) {
    Long x = a, y = b;
    if (below_zero(x)) negate(x);
    if (below_zero(y)) negate(y);
    int xh = WORDS - 1, yh = WORDS - 1, xl = 0, yl = 0;
    while (xh > 0 && !x.w[xh]) xh--;
    while (yh > 0 && !y.w[yh]) yh--;
    while (xl < xh && !x.w[xl]) xl++;
    while (yl < yh && !y.w[yl]) yl++;
    memset(&r, 0, sizeof r);
    int least = from + BELOW - 2;                                   // of i + j
    for (int i = xl; i <= xh; i++) {
        uint64_t carry = 0;
        int j = least - i > yl ? least - i : yl;
        for (; j <= yh; j++) {
            int k = i + j - BELOW;
            u128 s = (u128)x.w[i] * y.w[j] + carry + (k >= 0 && k < WORDS ? r.w[k] : 0);
            if (k >= 0 && k < WORDS) r.w[k] = (uint64_t)s;
            carry = (uint64_t)(s >> 64);
        }
        for (int k = i + j - BELOW; carry && k < WORDS; k++) if (k >= 0) { u128 s = (u128)r.w[k] + carry; r.w[k] = (uint64_t)s; carry = (uint64_t)(s >> 64); }
    }
}
static void times_small(Long &a, int64_t m) {                       // a *= m
    bool minus = below_zero(a) != (m < 0);
    if (below_zero(a)) negate(a);
    uint64_t n = m < 0 ? -(uint64_t)m : (uint64_t)m, carry = 0;
    for (int i = 0; i < WORDS; i++) { u128 s = (u128)a.w[i] * n + carry; a.w[i] = (uint64_t)s; carry = (uint64_t)(s >> 64); }
    if (minus) negate(a);
}
static void part_of(Long &a, uint64_t n) {                          // a /= n, towards zero
    bool minus = below_zero(a);
    if (minus) negate(a);
    u128 rest = 0;
    for (int i = WORDS - 1; i >= 0; i--) { u128 s = rest << 64 | a.w[i]; a.w[i] = (uint64_t)(s / n); rest = s % n; }
    if (minus) negate(a);
}
static void shift(Long &a, int by) {                                // a *= 2^by
    bool minus = below_zero(a);
    if (minus) negate(a);
    Long b;
    for (int i = 0; i < WORDS; i++) b.w[i] = bits64(a, LOWEST + i * 64 - by);
    a = b;
    if (minus) negate(a);
}

static Spot spots[SPOTS];
extern "C" void k_spot_clear(int32_t s) { memset(&spots[s], 0, sizeof *spots); }
extern "C" void k_spot_copy(int32_t to, int32_t from) { spots[to] = spots[from]; }
extern "C" void k_spot_add(int32_t s, const double *v, int32_t e) { for (int a = 0; a < 3; a++) add_double(spots[s].at[a], v[a], e); }
extern "C" void k_spot_between(int32_t to, int32_t from, int32_t e, double *v) {       // the way from one to the other, in 2^e units
    for (int a = 0; a < 3; a++) { Long d = spots[to].at[a]; sub(d, spots[from].at[a]); v[a] = to_double(d, e); }
}
// A place becomes a multiple of 2^g units: for the beginning of a stroke. `from`, `v`: that place plus v * 2^e.
extern "C" void k_spot_round(int32_t to, int32_t from, const double *v, int32_t e, int32_t g) {
    if (to != from) spots[to] = spots[from];
    k_spot_add(to, v, e);
    for (int a = 0; a < 3; a++) {
        Long &x = spots[to].at[a];
        add_at(x, 1, g - 1);
        int p = g - LOWEST;
        for (int i = 0; i < WORDS && i * 64 < p; i++) x.w[i] = p - i * 64 >= 64 ? 0 : x.w[i] & ~0ull << (p - i * 64);
    }
}
// For the file: one of its three numbers, without its sign. How many bits it has above bit `from`, and 32 of them.
extern "C" int32_t k_spot_top(int32_t s, int32_t axis, int32_t from) { Long v = spots[s].at[axis]; if (below_zero(v)) negate(v); int n = top_bit(v) + 1 - from; return n > 0 && top_bit(v) >= LOWEST ? n : 0; }
extern "C" bool k_spot_minus(int32_t s, int32_t axis) { return below_zero(spots[s].at[axis]); }
extern "C" uint32_t k_spot_bits(int32_t s, int32_t axis, int32_t from) { Long v = spots[s].at[axis]; if (below_zero(v)) negate(v); return bits(v, from); }
extern "C" void k_spot_take(int32_t s, int32_t other) { for (int x = 0; x < 3; x++) sub(spots[s].at[x], spots[other].at[x]); }
extern "C" void k_spot_join(int32_t s, int32_t other) { for (int x = 0; x < 3; x++) add(spots[s].at[x], spots[other].at[x]); }
extern "C" void k_spot_put(int32_t s, int32_t axis, int32_t at, uint32_t w, bool minus) { add_at(spots[s].at[axis], minus ? -(i128)w : (i128)w, at); }

// ── The waves of the ground ──

enum { LONGEST = 27, FINE = 20 };                                   // 2^27 units = 64 km
static uint32_t start_number;                                       // of this kosmos: another number, another ground
extern "C" void k_rule_start(uint32_t n) { start_number = n; }
static inline double tall(int k) { return k >= 22 ? 0.012 : 0.05; }  // a wave of 2^k units is so high, for each unit of its length
static inline uint32_t chance16(uint32_t x, uint32_t y, uint32_t z, int k) {    // the same as `chance` in rule.glsl
    uint32_t h = (x & 0xffff) * 0x8da6b343u ^ (y & 0xffff) * 0xd8163841u ^ (z & 0xffff) * 0xcb1ab31fu ^ (uint32_t)k * 0x9e3779b9u ^ start_number;
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 13;
    return h & 0xffff;
}

// A wave is a smooth curve through chances at the corners of a grid, 2^k units apart. Exactly, it is this: the smooth curve is taken at 2^20 steps between two corners, in whole numbers, and
// between those steps it is straight. The difference is a millionth of a millionth of its height, but straight things can be worked out with any number of digits at next to no cost.
struct Wave { double value, slope[3]; };                            // value in 2^k units
static Wave wave(const Spot &p, int k, int low, Long *sum) {        // `sum`: gets its height in units, exact down to 2^low
    uint32_t c[3], i[3];
    double rest[3];
    uint64_t rest_bits[3];
    int64_t soft[3][2];
    for (int a = 0; a < 3; a++) {
        uint64_t top = bits64(p.at[a], k - FINE);
        c[a] = (uint32_t)(top >> FINE);
        i[a] = (uint32_t)top & ((1u << FINE) - 1);
        rest_bits[a] = bits64(p.at[a], k - FINE - 64);
        rest[a] = (double)rest_bits[a] * 0x1p-64;
        for (int s = 0; s < 2; s++) { int64_t q = i[a] + s; soft[a][s] = q * q * (3 * (1ll << FINE) - 2 * q); }        // of 2^60
    }
    int64_t corner[8];
    for (int j = 0; j < 8; j++) corner[j] = ((int64_t)2 * chance16(c[0] + (j & 1), c[1] + (j >> 1 & 1), c[2] + (j >> 2), k) - 65535) << 44;
    auto mix = [](int64_t a, int64_t b, int64_t u) { return a + (int64_t)((i128)(b - a) * u >> 60); };
    auto grid = [&](int x, int y, int z) {
        int64_t ux = soft[0][x], uy = soft[1][y], uz = soft[2][z];
        int64_t a = mix(corner[0], corner[1], ux), b = mix(corner[2], corner[3], ux), d = mix(corner[4], corner[5], ux), e = mix(corner[6], corner[7], ux);
        return mix(mix(a, b, uy), mix(d, e, uy), uz);
    };
    int order[3] = { 0, 1, 2 };                                     // the largest rest first
    auto less = [&](int a, int b) {
        if (rest_bits[a] != rest_bits[b]) return rest_bits[a] < rest_bits[b];
        for (int at = k - FINE - 128; at > LOWEST - 64; at -= 64) { uint64_t x = bits64(p.at[a], at), y = bits64(p.at[b], at); if (x != y) return x < y; }
        return false;
    };
    if (less(order[0], order[1])) { int t = order[0]; order[0] = order[1]; order[1] = t; }
    if (less(order[1], order[2])) { int t = order[1]; order[1] = order[2]; order[2] = t; }
    if (less(order[0], order[1])) { int t = order[0]; order[0] = order[1]; order[1] = t; }
    int at[3] = { 0, 0, 0 };
    int64_t before = grid(0, 0, 0);
    const int64_t high = (int64_t)(tall(k) / 65535 * 0x1p80);
    Wave w;
    double sum_here = (double)before;
    if (sum) add_at(*sum, (i128)before * high, k - 124);
    for (int s = 0; s < 3; s++) {
        int a = order[s];
        at[a] = 1;
        int64_t now = grid(at[0], at[1], at[2]), step = now - before;
        before = now;
        sum_here += (double)step * rest[a];
        w.slope[a] = (double)step * (double)high * 0x1p-104;
        if (!sum || !step) continue;
        // step * high * (the part of the place below 2^(k - 20)) / 2^104
        i128 both = (i128)step * high;
        bool minus = both < 0;
        u128 m = minus ? -(u128)both : (u128)both;
        uint64_t m0 = (uint64_t)m, m1 = (uint64_t)(m >> 64);
        int first = word_of(low - 24 - 64), last = word_of(k - FINE - 1), many = last - first + 1;
        if (k - FINE <= LOWEST || many <= 0) continue;
        uint64_t part[WORDS + 3];
        memset(part, 0, (size_t)(many + 3) * 8);
        uint64_t mask = ((k - FINE - LOWEST) & 63) ? (1ull << ((k - FINE - LOWEST) & 63)) - 1 : ~0ull, c0 = 0, c1 = 0;
        for (int j = 0; j < many; j++) {
            uint64_t x = p.at[a].w[first + j];
            if (j == many - 1) x &= mask;
            u128 t = (u128)x * m0 + part[j] + c0;
            part[j] = (uint64_t)t; c0 = (uint64_t)(t >> 64);
            t = (u128)x * m1 + part[j + 1] + c1;
            part[j + 1] = (uint64_t)t; c1 = (uint64_t)(t >> 64);
        }
        u128 t = (u128)part[many] + c0; part[many] = (uint64_t)t; t = (u128)part[many + 1] + c1 + (uint64_t)(t >> 64); part[many + 1] = (uint64_t)t; part[many + 2] += (uint64_t)(t >> 64);
        for (int j = 0; j < many + 2; j++) part[j] = part[j] >> 40 | part[j + 1] << 24;
        part[many + 2] >>= 40;
        int skip = first - 1 < 0 ? 1 - first : 0;
        add_words(*sum, part + skip, many + 3 - skip, first - 1 + skip, minus);
    }
    w.value = sum_here * (double)high * 0x1p-124;
    return w;
}

// ── The bodies and the strokes ──

struct Body { int64_t middle[3]; double radius; };
static const double METRE = 2048;
// The whole tree is a cube of 2^56 units. The planet has a node of its own in it, 2^32 units wide. At every size above that it lies in one of the two middle cells, one after the other: so it
// is never near a wall between large cells. In the corner of one, a ray to the sky would ask for the same empty space twice, from both sides of the wall.
static const int64_t HOME = 0x0066666680000000ll;
static Body planet = { { HOME, HOME, HOME }, 1945600000.0 }, sun;

struct Stroke { int32_t kind, size, grid, first, many; int32_t lowest, words; uint64_t *base[3]; };    // kind 0: carve, 1: add. grid: its points are multiples of 2^grid units
struct Point { int32_t x, y, z; };
static Stroke *strokes;
static Point *points;
static int stroke_count, stroke_room, point_count, point_room, bit_count;
struct Bit { int32_t stroke, one, two; };                           // one straight piece of a stroke, from point to point
static int first_changed;                                           // the pieces from this one on are not worked out yet for the anchor of now
static void changed_from(int piece) { if (piece < first_changed) first_changed = piece; }
static Bit *pieces;
static int bit_room;

// How large a brush is: a quarter of a doubling for each step. size 0: 4 units.
static inline int radius_power(int size) { return size >> 2; }
static inline int radius_part(int size) { return 4 + (size & 3); }

template <typename T> static T *grown(T *list, int &room, int need) {
    if (need <= room) return list;
    room = need * 2 + 256;
    return (T *)realloc(list, (size_t)room * sizeof(T));
}

static void base_of(const Stroke &s, Spot &out) {
    memset(&out, 0, sizeof out);
    for (int a = 0; a < 3; a++) {
        for (int i = 0; i < s.words; i++) out.at[a].w[s.lowest + i] = s.base[a][i];
        if (s.words && s.base[a][s.words - 1] >> 63) for (int i = s.lowest + s.words; i < WORDS; i++) out.at[a].w[i] = ~0ull;
    }
}

extern "C" void k_strokes_forget(void) {
    for (int i = 0; i < stroke_count; i++) for (int a = 0; a < 3; a++) free(strokes[i].base[a]);
    stroke_count = point_count = bit_count = 0;
}
extern "C" int32_t k_stroke_begin(int32_t kind, int32_t size, int32_t grid, int32_t spot) {
    strokes = grown(strokes, stroke_room, stroke_count + 1);
    Stroke &s = strokes[stroke_count];
    s = { kind, size, grid, point_count, 0, 0, 0, { NULL, NULL, NULL } };
    s.lowest = word_of(grid);
    int high = s.lowest;
    for (int a = 0; a < 3; a++) { int t = word_of(top_bit(spots[spot].at[a]) + 1); if (t > high) high = t; }
    s.words = high - s.lowest + 1;
    if (s.lowest + s.words > WORDS) s.words = WORDS - s.lowest;
    for (int a = 0; a < 3; a++) {
        s.base[a] = (uint64_t *)malloc((size_t)s.words * 8);
        memcpy(s.base[a], spots[spot].at[a].w + s.lowest, (size_t)s.words * 8);
    }
    return stroke_count++;
}
extern "C" void k_stroke_spot(int32_t i, int32_t spot) { base_of(strokes[i], spots[spot]); }
extern "C" void k_stroke_point(int32_t x, int32_t y, int32_t z, bool replace) {        // of the newest stroke. replace: the newest point moves
    Stroke &s = strokes[stroke_count - 1];
    if (replace && s.many > 1) { points[point_count - 1] = { x, y, z }; changed_from(bit_count - 1); return; }
    points = grown(points, point_room, point_count + 1);
    points[point_count] = { x, y, z };
    pieces = grown(pieces, bit_room, bit_count + 1);
    if (s.many == 0) pieces[bit_count++] = { stroke_count - 1, point_count, point_count };
    else if (s.many == 1) pieces[bit_count - 1].two = point_count;
    else pieces[bit_count++] = { stroke_count - 1, point_count - 1, point_count };
    changed_from(bit_count - 1);
    point_count++;
    s.many++;
}
extern "C" int32_t k_pieces(void) { return bit_count; }
extern "C" int32_t k_stroke_take(void) {
    if (!stroke_count) return 0;
    Stroke &s = strokes[stroke_count - 1];
    if (s.many == 2) pieces[bit_count - 1].two = pieces[bit_count - 1].one;     // one point is a piece, too
    else bit_count--;
    changed_from(s.many == 2 ? bit_count - 1 : bit_count);
    point_count--;
    if (--s.many == 0) { for (int a = 0; a < 3; a++) free(s.base[a]); stroke_count--; }
    return stroke_count;
}
extern "C" int32_t k_strokes(void) { return stroke_count; }
extern "C" int32_t k_stroke_about(int32_t i, int32_t what) { const Stroke &s = strokes[i]; return what == 0 ? s.kind : what == 1 ? s.size : what == 2 ? s.grid : s.many; }
extern "C" int32_t k_stroke_point_at(int32_t i, int32_t k, int32_t axis) { const Point &p = points[strokes[i].first + k]; return axis == 0 ? p.x : axis == 1 ? p.y : p.z; }
extern "C" uint32_t k_bits_of(double v) { float f = (float)v; uint32_t w; memcpy(&w, &f, 4); return w; }

// ── The anchor ──

struct Piece { double n[3], z, axis[3], u, lo, hi, round; double scale; int e, ez, longest, kind; bool tiny; double middle[3], half[3]; };     // lengths in 2^e units. scale: 2^(e - low). middle, half: its box, seen from the anchor
static struct {
    Spot at;
    int low, waves;                                                 // the unit of everything here is 2^low. waves: how many are longer than that
    double sum[WAVES + 2], lean[WAVES + 2][3];                      // sum[i]: of the waves 1 to i - 1 at the anchor; wave i is 2^(low + i) units long
    double inside[WAVES + 2][3];                                    // where in its grid the anchor is, and which corner
    uint32_t corner[WAVES + 2][3];
    double planet_z, planet_n[3], planet_round, sun_z, sun_n[3], sun_round;      // z in 2^planet_e and 2^sun_e units
    int planet_e, sun_e;
    int ring;
} a;
static Long *running;                                               // running[i]: sum[i], exactly
static Piece *near_pieces;
static int near_room, near_count;

static double with_power(const Long &v, int low, int &e) {          // in 2^low units if it is near enough, else in larger ones
    int t = top_bit(v);
    e = t > low + 900 ? t : low;
    return to_double(v, e);
}
static inline double scaled(double v, double by) { return v == 0 ? 0 : v * by; }          // `by` may be endless
// (|e|^2 - r^2) / 2r for a ball around `middle`: 0 on it, above 0 outside, and close to it the distance.
static double ball(const Spot &p, const Body &b, int low, const Long *relief, double *n, int &e_out) {
    Long total, square;
    memset(&total, 0, sizeof total);
    int high = 0;
    for (int x = 0; x < 3; x++) { int t = top_bit(p.at[x]); if (t > high) high = t; }
    if (high > 200) {                                               // so far away that the square has no room in a long number, and nobody needs its digits: usual numbers will do
        double sum = 0;
        for (int x = 0; x < 3; x++) { double e = to_double(p.at[x], high); n[x] = ldexp(e, high) / b.radius; sum += e * e; }
        e_out = low;
        return ldexp(sum / (2 * b.radius), 2 * high - low);
    }
    int from = word_of(low - 64) - 1;
    if (from < 0) from = 0;
    for (int x = 0; x < 3; x++) {
        Long e = p.at[x];
        add_at(e, -(i128)b.middle[x], 0);
        n[x] = to_double(e, 0) / b.radius;
        times(square, e, e, from);
        add(total, square);
    }
    int64_t r = (int64_t)b.radius;
    add_at(total, -(i128)r * r, 0);
    part_of(total, (uint64_t)r * 2);
    if (relief) sub(total, *relief);
    return with_power(total, low, e_out);
}

static void one_piece(const Bit &b, Piece &out, const Spot &from, const double *base, int e, int low) {       // `from`: from the base of the stroke to the anchor, `base`: the same in 2^e units. In them all numbers are small
    const Stroke &s = strokes[b.stroke];
    const Point &p = points[b.one], &q = points[b.two];
    int power = radius_power(s.size);
    double r = ldexp(radius_part(s.size), power - e), g = ldexp(1.0, s.grid - e);
    double way[3] = { (double)(q.x - p.x), (double)(q.y - p.y), (double)(q.z - p.z) }, start[3] = { (double)p.x, (double)p.y, (double)p.z };
    double far2 = way[0] * way[0] + way[1] * way[1] + way[2] * way[2], len = sqrt(far2);
    double d[3], along = 0;
    for (int x = 0; x < 3; x++) { d[x] = base[x] - start[x] * g; out.axis[x] = len > 0 ? way[x] / len : 0; along += d[x] * out.axis[x]; }
    double all = len * g, c0 = along < 0 ? 0 : along > all ? all : along, e2 = 0;
    for (int x = 0; x < 3; x++) { d[x] -= out.axis[x] * c0; e2 += d[x] * d[x]; out.n[x] = d[x] / r; }
    double z = (e2 - r * r) / (2 * r);
    out.u = along - c0; out.lo = -c0; out.hi = all - c0; out.round = 1 / r; out.e = e; out.scale = ldexp(1.0, e - low);
    out.kind = s.kind;
    out.longest = power + 1 - low;                                  // waves longer than half its radius do not show on it
    if (out.longest > a.waves) out.longest = a.waves;
    if (out.longest < 0) out.longest = 0;
    double side = s.kind ? 1 : -1;
    for (int x = 0; x < 3; x++) {
        double one = start[x] * g, two = one + way[x] * g, m = (one + two) * 0.5;
        out.middle[x] = m - base[x]; out.half[x] = fabs(two - one) * 0.5 + r * 1.06;
    }
    out.tiny = !(sqrt(e2) < r * 0x1p60);
    double error = ldexp((e2 + r * r) / (2 * r), e - low - 50);
    if (error > 0.03 && e2 < 9 * r * r) {                           // the eye is so close to this large stroke that a usual number is not exact enough
        Long d3[3], c, t, total;
        memset(&c, 0, sizeof c); memset(&total, 0, sizeof total);
        int64_t w3[3] = { (int64_t)q.x - p.x, (int64_t)q.y - p.y, (int64_t)q.z - p.z }, s3[3] = { p.x, p.y, p.z };
        uint64_t l2 = (uint64_t)(w3[0] * w3[0] + w3[1] * w3[1] + w3[2] * w3[2]);
        for (int x = 0; x < 3; x++) { d3[x] = from.at[x]; add_at(d3[x], -(i128)s3[x], s.grid); shift(d3[x], -power); }       // from here on in 2^power units: squares stay in range
        if (l2) {
            for (int x = 0; x < 3; x++) { t = d3[x]; times_small(t, w3[x]); add(c, t); }                                     // along the piece, times its length
            Long most;
            memset(&most, 0, sizeof most);
            add_at(most, (i128)l2, s.grid - power);
            Long over = c;
            sub(over, most);
            if (below_zero(c)) memset(&c, 0, sizeof c);
            else if (!below_zero(over)) c = most;
            for (int x = 0; x < 3; x++) { t = c; times_small(t, w3[x]); part_of(t, l2); sub(d3[x], t); }
        }
        int down = word_of(low - power - 80) - 1;
        for (int x = 0; x < 3; x++) { times(t, d3[x], d3[x], down < 0 ? 0 : down); add(total, t); }
        int m = radius_part(s.size);
        add_at(total, -(i128)m * m, 0);
        part_of(total, (uint64_t)m * 2);
        shift(total, power);
        if (side < 0) negate(total);
        sub(total, running[out.longest + 1]);
        out.z = with_power(total, low, out.ez);
    } else { out.z = side * z - ldexp(a.sum[out.longest + 1], low - e); out.ez = e; }
}

static float power2(double v, int e, int32_t &out) {                // v * 2^e as a small number and a power
    int q;
    double m = frexp(v, &q);
    if (v == 0) { out = 0; return 0; }
    out = q + e;
    return (float)m;
}
static void put_surface(Surface &s, const double *n, double z, int ez, const double *axis, double u, double lo, double hi, double round, int er, int longest, int kind, int el) {
    for (int x = 0; x < 3; x++) { s.n[x] = (float)n[x]; s.axis[x] = (float)axis[x]; }
    int32_t e;
    s.z = power2(z, ez, e); s.ez = e;
    s.u = (float)u; s.lo = (float)lo; s.hi = (float)hi; s.el = el;
    s.round = power2(round, -er, e); s.er = e;
    s.info = longest << 4 | kind; s.spare = 0;
}

enum { NATURAL = 0, SUN = 8, NOTHING = 4 };                         // `kind` in Surface.info: bit 0: added (carved without it). bit 2: too small to matter. bit 3: it shines
static bool groups_new;

// Boxes around 8, 64, 512 … pieces that were made one after the other, in 2^low units. So a ray of the finger does not ask thousands of strokes that are far away.
struct Box { double low[3], high[3]; };
static Box *boxes[6];
static int box_room[6], box_levels;
static void place_boxes(int first) {
    int below = near_count, there = box_levels;
    for (box_levels = 0; box_levels < 6 && below > 8; box_levels++) {
        int l = box_levels, many = (below + 7) / 8;
        first = l < there ? first / 8 : 0;                          // a level that was not there before is new from its beginning
        boxes[l] = grown(boxes[l], box_room[l], many);
        for (int g = first; g < many; g++) {
            Box &b = boxes[l][g];
            for (int k = 0; k < 3; k++) { b.low[k] = INFINITY; b.high[k] = -INFINITY; }
            for (int i = g * 8; i < g * 8 + 8 && i < below; i++) for (int k = 0; k < 3; k++) {
                double low, high;
                if (l == 0) {
                    const Piece &p = near_pieces[i];
                    if (p.tiny) continue;
                    double m = scaled(p.middle[k], p.scale), h = p.half[k] * p.scale;
                    low = h < 1e300 && fabs(m) < 1e300 ? m - h : -INFINITY; high = h < 1e300 && fabs(m) < 1e300 ? m + h : INFINITY;
                } else { low = boxes[l - 1][i].low[k]; high = boxes[l - 1][i].high[k]; }
                if (low < b.low[k]) b.low[k] = low;
                if (high > b.high[k]) b.high[k] = high;
            }
        }
        below = many;
    }
}

// The pieces, seen from the anchor. Called when the anchor moved, and with `only_new` when only some strokes changed.
static void place_pieces(bool only_new) {
    near_pieces = grown(near_pieces, near_room, bit_count + 1);
    Spot base;
    double base_here[3] = { 0, 0, 0 };
    int was = -1, e = 0;
    int first = only_new ? first_changed < bit_count ? first_changed : bit_count : 0;
    first_changed = bit_count;
    for (int i = first; i < bit_count; i++) {
        if (pieces[i].stroke != was) {
            was = pieces[i].stroke;
            const Stroke &s = strokes[was];
            Spot b;
            base_of(s, b);
            base = a.at;
            e = radius_power(s.size) + 2;
            for (int x = 0; x < 3; x++) { sub(base.at[x], b.at[x]); int t = top_bit(base.at[x]); if (t > e) e = t; }
            for (int x = 0; x < 3; x++) base_here[x] = to_double(base.at[x], e);
        }
        one_piece(pieces[i], near_pieces[i], base, base_here, e, a.low);
    }
    near_count = bit_count;
    place_boxes(first);
}

extern "C" int32_t k_rule_low(void) { return a.low; }
extern "C" void k_rule_sun(double x, double y, double z) {          // where the sun is, in metres from the middle of the planet
    sun.radius = 6.96e8 * METRE;
    double v[3] = { x, y, z };
    for (int i = 0; i < 3; i++) sun.middle[i] = planet.middle[i] + (int64_t)(v[i] * METRE);
}
extern "C" void k_spot_planet(int32_t s) { memset(&spots[s], 0, sizeof *spots); for (int x = 0; x < 3; x++) add_at(spots[s].at[x], planet.middle[x], 0); }
extern "C" void k_spot_sun(int32_t s) { memset(&spots[s], 0, sizeof *spots); for (int x = 0; x < 3; x++) add_at(spots[s].at[x], sun.middle[x], 0); }

// Works out everything around this place, in units of 2^low.
extern "C" void k_anchor(int32_t spot, int32_t low) {
    if (!running) running = (Long *)malloc(sizeof(Long) * (WAVES + 2));
    a.at = spots[spot];
    a.low = low;
    for (int x = 0; x < 3; x++) for (int i = 0; i < WORDS && i * 64 < low - LOWEST; i++) {        // whole units: so the graphics chip has it exactly
        int more = low - LOWEST - i * 64;
        a.at.at[x].w[i] = more >= 64 ? 0 : a.at.at[x].w[i] & ~0ull << more;
    }
    a.waves = LONGEST - low;
    if (a.waves < 0) a.waves = 0;
    if (a.waves > WAVES - 2) a.waves = WAVES - 2;
    memset(&running[0], 0, sizeof(Long));
    running[1] = running[0];
    a.sum[0] = a.sum[1] = 0;
    for (int x = 0; x < 3; x++) a.lean[0][x] = a.lean[1][x] = 0;
    for (int i = 1; i <= a.waves; i++) {
        int k = low + i;
        running[i + 1] = running[i];
        Wave w = wave(a.at, k, low - 8, &running[i + 1]);
        a.sum[i + 1] = to_double(running[i + 1], low);
        for (int x = 0; x < 3; x++) {
            a.lean[i + 1][x] = a.lean[i][x] + w.slope[x];
            a.inside[i][x] = (double)bits64(a.at.at[x], k - 64) * 0x1p-64;
            a.corner[i][x] = bits(a.at.at[x], k) & 0xffff;
        }
    }
    a.planet_z = ball(a.at, planet, low, &running[a.waves + 1], a.planet_n, a.planet_e);
    a.planet_round = ldexp(1 / planet.radius, low);
    a.sun_z = ball(a.at, sun, low, NULL, a.sun_n, a.sun_e);
    a.sun_round = ldexp(1 / sun.radius, low);
    place_pieces(false);
    groups_new = true;
}
extern "C" void k_anchor_strokes(void) { place_pieces(true); groups_new = true; }

// Two anchors change places. src/witness.goose looks at a picture later, and by then a zoom counts in other units. So it has an anchor of its own. Always call it twice.
static decltype(a) other_a;
static struct { Long *running; Piece *near_pieces; int near_room, near_count, first_changed, box_room[6], box_levels; bool groups_new; Box *boxes[6]; } other;
template <typename T> static void swap_(T &x, T &y) { T t = x; x = y; y = t; }
extern "C" void k_anchor_other(void) {
    int most = (a.waves > other_a.waves ? a.waves : other_a.waves) + 2, ring = a.ring;
    for (int i = 0; i < most; i++) {
        swap_(a.sum[i], other_a.sum[i]);
        for (int x = 0; x < 3; x++) { swap_(a.lean[i][x], other_a.lean[i][x]); swap_(a.inside[i][x], other_a.inside[i][x]); swap_(a.corner[i][x], other_a.corner[i][x]); }
    }
    swap_(a.at, other_a.at); swap_(a.low, other_a.low); swap_(a.waves, other_a.waves);
    swap_(a.planet_z, other_a.planet_z); swap_(a.planet_round, other_a.planet_round); swap_(a.sun_z, other_a.sun_z); swap_(a.sun_round, other_a.sun_round);
    for (int x = 0; x < 3; x++) { swap_(a.planet_n[x], other_a.planet_n[x]); swap_(a.sun_n[x], other_a.sun_n[x]); }
    swap_(a.planet_e, other_a.planet_e); swap_(a.sun_e, other_a.sun_e);
    a.ring = ring;
    swap_(running, other.running); swap_(near_pieces, other.near_pieces); swap_(near_room, other.near_room); swap_(near_count, other.near_count); swap_(first_changed, other.first_changed);
    swap_(groups_new, other.groups_new); swap_(box_levels, other.box_levels);
    for (int l = 0; l < 6; l++) { swap_(boxes[l], other.boxes[l]); swap_(box_room[l], other.box_room[l]); }
}

// ── The rule in usual numbers, near the anchor. The same as in rule.glsl ──

static inline double mix(double x, double y, double u) { return x + (y - x) * u; }
static double wave_near(int i, const double *x, double *slope) {    // wave i at the anchor + x. Both in 2^low units
    double f[3], u[3], du[3], size = ldexp(1.0, i);
    uint32_t c[3];
    for (int k = 0; k < 3; k++) {
        double v = a.inside[i][k] + x[k] / size, down = floor(v);
        f[k] = v - down;
        c[k] = a.corner[i][k] + (uint32_t)(int64_t)down;
        u[k] = f[k] * f[k] * (3 - 2 * f[k]); du[k] = 6 * f[k] * (1 - f[k]);
    }
    double v[8];
    for (int j = 0; j < 8; j++) v[j] = chance16(c[0] + (j & 1), c[1] + (j >> 1 & 1), c[2] + (j >> 2), a.low + i) * (2.0 / 65535) - 1;
    double x00 = mix(v[0], v[1], u[0]), x10 = mix(v[2], v[3], u[0]), x01 = mix(v[4], v[5], u[0]), x11 = mix(v[6], v[7], u[0]), y0 = mix(x00, x10, u[1]), y1 = mix(x01, x11, u[1]);
    double high = tall(a.low + i);
    slope[0] += du[0] * high * mix(mix(v[1] - v[0], v[3] - v[2], u[1]), mix(v[5] - v[4], v[7] - v[6], u[1]), u[2]);
    slope[1] += du[1] * high * mix(x10 - x00, x11 - x01, u[2]);
    slope[2] += du[2] * high * (y1 - y0);
    return mix(y0, y1, u[2]) * high * size;
}
static double far_from(double t, double round) { double q = 1 + 2 * t * round; return 2 * t / (1 + sqrt(q > 0 ? q : 0)); }    // from (e^2 - r^2) / 2r to e - r

// Above 0: air, so far (nearly) to the next stone. Below 0: inside the stone. least: waves shorter than 2^least are left out. skip: pieces from this one on do not count.
static double field(const double *x, int least, int skip, double *n, int *what) {
    double far = sqrt(x[0] * x[0] + x[1] * x[1] + x[2] * x[2]);
    int split = far > 0 ? (int)ceil(log2(far)) + 13 : 1;
    if (split > a.waves + 1) split = a.waves + 1;
    if (split < 1) split = 1;
    if (least < 1) least = 1;
    static double high[WAVES + 2], lean[WAVES + 2][3];              // high[i]: of the waves from `least` to i - 1 here, less than what the anchor knows
    if (least > split) least = split;
    double sum = 0, slope[3] = { 0, 0, 0 };
    for (int i = 0; i <= least; i++) { high[i] = 0; for (int k = 0; k < 3; k++) lean[i][k] = 0; }
    for (int i = least; i < split; i++) { sum += wave_near(i, x, slope); high[i + 1] = sum; for (int k = 0; k < 3; k++) lean[i + 1][k] = slope[k]; }
    auto surface = [&](const double *normal, double z, double turn, const double *y, int longest, double side, double *out) {          // z and y in 2^low units
        int to = longest + 1 < split ? longest + 1 : split;
        double t = z + a.sum[to] - high[to], yy = y[0] * y[0] + y[1] * y[1] + y[2] * y[2];
        t += side * (normal[0] * y[0] + normal[1] * y[1] + normal[2] * y[2] + 0.5 * yy * turn);
        double ball2 = 0;                                           // far from a ball its own slope grows. far_from takes care of that
        for (int k = 0; k < 3; k++) {
            double rest = longest + 1 > to ? a.lean[longest + 1][k] - a.lean[to][k] : 0, own = normal[k] + y[k] * turn;
            t -= rest * x[k];
            ball2 += own * own;
            out[k] = side * own - rest - lean[to][k];
        }
        // Far down, the slopes of thousands of waves add up, and the ground can be steeper than 1. Then its height says more than its distance.
        double steep = sqrt((out[0] * out[0] + out[1] * out[1] + out[2] * out[2]) / (ball2 > 1 ? ball2 : 1));
        return side * far_from(side * t, turn) / (steep > 1 ? steep : 1);
    };
    double best = surface(a.planet_n, ldexp(a.planet_z, a.planet_e - a.low), a.planet_round, x, a.waves, 1, n), other[3];
    if (what) *what = 0;
    double s = surface(a.sun_n, ldexp(a.sun_z, a.sun_e - a.low), a.sun_round, x, 0, 1, other);
    if (s < best) { best = s; for (int k = 0; k < 3; k++) n[k] = other[k]; if (what) *what = 1; }
    int count = near_count < skip ? near_count : skip;
    for (int i = 0; i < count; i++) {
        bool past = false;
        for (int l = box_levels - 1; l >= 0 && !past; l--) {        // the largest box first
            int covers = 8 << (3 * l);
            if (i % covers) continue;
            const Box &b = boxes[l][i / covers];
            double d2 = 0;
            for (int k = 0; k < 3; k++) { double d = b.low[k] > x[k] ? b.low[k] - x[k] : x[k] > b.high[k] ? x[k] - b.high[k] : 0; d2 += d * d; }
            if (d2 > best * best) { i += covers - 1; past = true; }
        }
        if (past) continue;
        const Piece &p = near_pieces[i];
        if (p.tiny) continue;
        double d2 = 0;
        for (int k = 0; k < 3; k++) { double d = fabs(scaled(p.middle[k], p.scale) - x[k]) - p.half[k] * p.scale; if (d > 0) d2 += d * d; }
        if (d2 > best * best) continue;
        double along = x[0] * p.axis[0] + x[1] * p.axis[1] + x[2] * p.axis[2] + scaled(p.u, p.scale), lo = scaled(p.lo, p.scale), hi = scaled(p.hi, p.scale), y[3];
        along = along < lo ? lo : along > hi ? hi : along;
        for (int k = 0; k < 3; k++) y[k] = x[k] - p.axis[k] * along;
        double side = p.kind ? 1 : -1, t = surface(p.n, ldexp(p.z, p.ez - a.low), p.round / p.scale, y, p.longest, side, other);
        if (p.kind ? t < best : t > best) { best = t; for (int k = 0; k < 3; k++) n[k] = other[k]; if (what) *what = 2 + i; }
    }
    return best;
}

// How far this place is from the next stone, in 2^low units, and which way is out.
extern "C" double k_field(int32_t spot, double *n) {
    double x[3];
    for (int k = 0; k < 3; k++) { Long d = spots[spot].at[k]; sub(d, a.at.at[k]); x[k] = to_double(d, a.low); }
    return field(x, 1, 1 << 30, n, NULL);
}
extern "C" double k_field_at(const double *x, int32_t least, double *n) { return field(x, least, 1 << 30, n, NULL); }
// A ray from this place: how far to the first stone, in 2^low units. pixel: how wide it gets. Below 0: nothing there. skip: pieces from this one on do not count.
static int hit;
static double hit_n[3];
extern "C" int32_t k_hit(void) { return hit; }
extern "C" void k_hit_lean(double *n) { for (int k = 0; k < 3; k++) n[k] = hit_n[k]; }
static int trace_steps = 400;                                           // enough for a finger. A ray that goes flat over far hills needs more, and the tests want to be right there, too
static bool careful_trace;                                          // no guess: such a ray goes on later
extern "C" void k_trace_careful(int32_t yes) { careful_trace = yes; }
extern "C" void k_trace_steps(int32_t most) { trace_steps = most; }
static double trace_from, gave_up_at;                                 // it gave up there, and the next one begins there
extern "C" double k_trace_gave_up(void) { return gave_up_at; }
extern "C" void k_trace_on(double from) { trace_from = from; }
extern "C" double k_trace(int32_t spot, const double *d, double pixel, double most, int32_t skip) {
    double o[3], x[3], *n = hit_n, t = trace_from;
    trace_from = 0;
    for (int k = 0; k < 3; k++) { Long e = spots[spot].at[k]; sub(e, a.at.at[k]); o[k] = to_double(e, a.low); }
    double last = t, f = 0, wide = 0;
    for (int go = 0; go < trace_steps; go++) {
        for (int k = 0; k < 3; k++) x[k] = o[k] + d[k] * t;
        wide = t * pixel;
        int least = wide > 2 ? (int)floor(log2(wide)) : 1;
        f = field(x, least, skip, n, &hit);
        if (f < 0.5 * wide || (go == 0 && f <= 0)) {
            if (go == 0) return 0;
            if (f < -wide && t > last) {                            // it went in too far: half the way back, some times
                double low_end = last, high_end = t;
                for (int j = 0; j < 24; j++) {
                    double m = 0.5 * (low_end + high_end);
                    for (int k = 0; k < 3; k++) x[k] = o[k] + d[k] * m;
                    if (field(x, least, skip, n, NULL) < 0) high_end = m; else low_end = m;
                }
                return high_end;
            }
            return t;
        }
        last = t;
        t += f * 0.6 > 0.5 * wide ? f * 0.6 : 0.5 * wide;
        if (t > most) return -1;
    }
    gave_up_at = t;
    if (f < 2 * wide && !careful_trace) return t;                   // it only came close to the ground, and goes on into the sky
    hit = -1;                                                       // it gave up: nobody knows
    return -1;
}

// ── For the graphics chip ──

enum { AT_EYE = 4, AT_RULE = 5 };
#define PUT(at, base, type, field, count) k_write(at, (base) + (int64_t)offsetof(type, field), (Bytes){ (uint8_t *)&u.field, (int64_t)sizeof(u.field[0]) * (count) })
#include <stddef.h>

static struct { Group groups[GROUPS_MOST]; Surface list[STROKES_MOST]; int32_t level[4][4]; int count, tops, groups_count; } packed;

static void pack_groups(void) {
    if (!groups_new) return;
    groups_new = false;
    int count = near_count < STROKES_MOST ? near_count : STROKES_MOST, skip = near_count - count;                  // more than fit: the oldest are left out. docs/09
    packed.count = count;
    for (int i = 0; i < count; i++) {
        const Piece &p = near_pieces[i + skip];
        put_surface(packed.list[i], p.n, p.z, p.ez, p.axis, p.u, p.lo, p.hi, p.round, p.e, p.longest, p.kind | (p.tiny ? NOTHING : 0), p.e);
    }
    int at = 0, below = count;
    packed.tops = 0;
    for (int l = 0; l < 4; l++) {                                   // groups of 8, 64, 512, 4096 pieces that were made one after the other
        int many = (below + 7) / 8;
        packed.level[l][0] = at;
        for (int g = 0; g < many; g++) {
            double low[3] = { INFINITY, INFINITY, INFINITY }, high[3] = { -INFINITY, -INFINITY, -INFINITY };
            int e = -100000, adds = 0, from = g << (3 * (l + 1)), to = (g + 1) << (3 * (l + 1));
            if (to > count) to = count;
            for (int i = from; i < to; i++) if (near_pieces[i + skip].e > e) e = near_pieces[i + skip].e;
            for (int i = from; i < to; i++) {
                const Piece &p = near_pieces[i + skip];
                double f = ldexp(1.0, p.e - e);
                adds |= p.kind;
                for (int k = 0; k < 3; k++) { low[k] = fmin(low[k], (p.middle[k] - p.half[k]) * f); high[k] = fmax(high[k], (p.middle[k] + p.half[k]) * f); }
            }
            Group &out = packed.groups[at + g];
            for (int k = 0; k < 3; k++) { out.middle[k] = (float)((low[k] + high[k]) * 0.5); out.half[k] = (float)((high[k] - low[k]) * 0.5000001 + fabs(low[k]) * 1e-6); }
            out.e = e; out.adds = adds;
        }
        at += many;
        packed.groups_count = at;
        packed.tops = l + 1;
        below = many;
        if (many <= 8) break;
    }
}

extern "C" int64_t k_rule_bytes(void) { return (int64_t)sizeof(RulePlace) * RINGS; }
extern "C" int64_t k_eye_bytes(void) { return (int64_t)sizeof(EyePlace) * 8; }

// The anchor of now, written where no picture on its way reads. Gives back which of the four places that is.
extern "C" int32_t k_rule_send(void) {
    static RulePlace u;
    a.ring = (a.ring + 1) % RINGS;
    int64_t base = (int64_t)sizeof(RulePlace) * a.ring;
    pack_groups();
    int32_t head[4] = { a.low, a.waves, packed.count, packed.tops };
    k_write(AT_RULE, base, (Bytes){ (uint8_t *)head, sizeof head });
    k_write(AT_RULE, base + (int64_t)offsetof(RulePlace, level), (Bytes){ (uint8_t *)packed.level, sizeof packed.level });
    int frames = (56 - a.low) / 16 + 4;
    if (frames > FRAMES) frames = FRAMES;
    if (frames < 4) frames = 4;
    for (int f = 0; f < frames; f++) { for (int x = 0; x < 3; x++) u.at[f][x] = bits(a.at.at[x], a.low + 16 * f); u.at[f][3] = 0; }
    PUT(AT_RULE, base, RulePlace, at, frames);
    for (int i = 0; i < a.waves + 2; i++) { for (int x = 0; x < 3; x++) u.wave[i][x] = (float)a.lean[i][x]; u.wave[i][3] = (float)ldexp(a.sum[i], -i); }
    PUT(AT_RULE, base, RulePlace, wave, a.waves + 2);
    double none[3] = { 0, 0, 0 };
    put_surface(u.bodies[0], a.planet_n, a.planet_z, a.planet_e, none, 0, 0, 0, 1 / planet.radius, 0, a.waves, 1, 0);
    put_surface(u.bodies[1], a.sun_n, a.sun_z, a.sun_e, none, 0, 0, 0, 1 / sun.radius, 0, 0, 1 | SUN, 0);
    PUT(AT_RULE, base, RulePlace, bodies, 2);
    if (packed.count) {
        k_write(AT_RULE, base + (int64_t)offsetof(RulePlace, groups), (Bytes){ (uint8_t *)packed.groups, (int64_t)sizeof(Group) * packed.groups_count });
        k_write(AT_RULE, base + (int64_t)offsetof(RulePlace, strokes_at), (Bytes){ (uint8_t *)packed.list, (int64_t)sizeof(Surface) * packed.count });
    }
    return a.ring;
}

static EyePlace e;
// A place that changes with this picture: a piece of a stroke seen from the eye, in 2^low units. `how`: see shaders/kosmos/places.glsl.
extern "C" void k_eye_edit(int32_t i, const double *one, const double *two, double wide, int32_t how) {
    for (int k = 0; k < 3; k++) { e.edit[i][k] = (float)one[k]; e.edit[i][4 + k] = (float)two[k]; }
    e.edit[i][3] = (float)wide;
    e.edit[i][7] = (float)how;
}
// One straight piece of a stroke, seen from a place, in 2^low units: its two ends. Gives back its radius, or that of the thinnest thing a small number can hold.
extern "C" double k_piece(int32_t i, int32_t spot, int32_t low, double *one, double *two) {
    const Stroke &s = strokes[pieces[i].stroke];
    const Point &p = points[pieces[i].one], &q = points[pieces[i].two];
    int32_t v[2][3] = { { p.x, p.y, p.z }, { q.x, q.y, q.z } };
    Spot base;
    base_of(s, base);
    for (int x = 0; x < 3; x++) {
        for (int k = 0; k < 2; k++) {
            Long d = base.at[x];
            add_at(d, v[k][x], s.grid);
            sub(d, spots[spot].at[x]);
            (k ? two : one)[x] = to_double(d, low);
        }
    }
    return ldexp(radius_part(s.size), radius_power(s.size) - low);
}
extern "C" int32_t k_piece_kind(int32_t i) { return strokes[pieces[i].stroke].kind; }
extern "C" void k_eye_dot(int32_t i, double x, double y, double wide, double bright) { e.dots[i][0] = (float)x; e.dots[i][1] = (float)y; e.dots[i][2] = (float)wide; e.dots[i][3] = (float)bright; }
// The eye of the next picture. `slot`: of eight places. edits: how many places change. sun: the way to the middle of the sun and its power of two.
extern "C" void k_eye_send(int32_t slot, int32_t spot, int32_t low, int32_t edits, int32_t epoch, double pixel) {
    e.seed = start_number; e.low = low; e.edits = edits; e.epoch = epoch; e.pixel = (float)pixel; e.rule = a.ring; e.longest = LONGEST - low;
    e.levels = (56 - low) / 2;                                      // the whole cube is 2^56 units wide
    e.frames = (56 - low) / 16 + 3;
    if (e.frames > FRAMES) e.frames = FRAMES;
    if (e.frames < 3) e.frames = 3;
    for (int x = 0; x < 3; x++) if (below_zero(spots[spot].at[x]) || top_bit(spots[spot].at[x]) >= 56) e.levels = 0;         // outside of the tree: nothing is large enough to be seen from there
    double s[3];
    int big = 40;
    for (int x = 0; x < 3; x++) { Long d; memset(&d, 0, sizeof d); add_at(d, sun.middle[x], 0); sub(d, spots[spot].at[x]); int t = top_bit(d); if (t > big) big = t; }
    for (int x = 0; x < 3; x++) { Long d; memset(&d, 0, sizeof d); add_at(d, sun.middle[x], 0); sub(d, spots[spot].at[x]); s[x] = to_double(d, big); }
    for (int x = 0; x < 3; x++) e.sun[x] = (float)s[x];
    e.sun[3] = (float)(big - low);
    for (int f = 0; f < e.frames; f++) { for (int x = 0; x < 3; x++) e.eye[f][x] = bits(spots[spot].at[x], low + 16 * f); e.eye[f][3] = 0; }
    k_write(AT_EYE, (int64_t)sizeof(EyePlace) * slot, (Bytes){ (uint8_t *)&e, (int64_t)offsetof(EyePlace, eye) + 16 * e.frames });
}
