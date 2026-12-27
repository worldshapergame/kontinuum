// Stage 1: places without a smallest step, the rule of the world on the processor, and the strokes of the hand. See deep.h.
// The graphics chip works out the same rule in shaders/relief.glsl. Both must agree: tests/run.py compares them at many depths.
#include "deep.h"
#include "gpu.h"
#include "places.h"
#include <math.h>
#include <stdlib.h>
#include <string.h>

Word bits(const Axis &p, long at) {      // the 64 bits that begin at bit `at`; bit 0 is one unit
    long i = at >> 6, o = at & 63;
    auto get = [&](long k) -> Word { long j = 1 - k; return j >= 0 && j < WORDS ? p.w[j] : 0; };
    return o ? get(i) >> o | get(i + 1) << (64 - o) : get(i);
}

// A number near 1, with a sign: w[0] before the point, then `n` words behind it.
struct Num { int n; bool minus; Word w[WORDS + 2]; };

static void zero(Num &a, int n) { a.n = n; a.minus = false; memset(a.w, 0, (size_t)(n + 1) * 8); }
static int larger(const Num &a, const Num &b) { for (int i = 0; i <= a.n; i++) if (a.w[i] != b.w[i]) return a.w[i] > b.w[i] ? 1 : -1; return 0; }
static void add(Num &r, const Num &a, const Num &b, bool turn = false) {          // a + b, or a - b
    bool minus = b.minus != turn;
    if (a.minus == minus) {
        Two c = 0;
        for (int i = a.n; i >= 0; i--) { c += (Two)a.w[i] + b.w[i]; r.w[i] = (Word)c; c >>= 64; }
        r.minus = a.minus;
    } else {
        int which = larger(a, b);
        const Num &x = which >= 0 ? a : b, &y = which >= 0 ? b : a;
        bool sign = which >= 0 ? a.minus : minus;
        Word borrow = 0;
        for (int i = a.n; i >= 0; i--) { Two d = (Two)x.w[i] - y.w[i] - borrow; r.w[i] = (Word)d; borrow = (Word)(d >> 64) & 1; }
        r.minus = sign && which != 0;
    }
    r.n = a.n;
}
static void times(Num &r, const Num &a, const Num &b) {
    Word t[2 * WORDS + 6];
    int n = a.n;
    memset(t, 0, sizeof(Word) * (size_t)(2 * n + 3));
    for (int i = n; i >= 0; i--) {
        if (!a.w[i]) continue;
        Word c = 0;
        for (int j = n - i + 1 < n ? n - i + 1 : n; j >= 0; j--) { Two m = (Two)a.w[i] * b.w[j] + t[i + j + 1] + c; t[i + j + 1] = (Word)m; c = (Word)(m >> 64); }
        t[i] += c;
    }                                                 // what lies below the last word is left out: at most some units there
    r.n = n; r.minus = a.minus != b.minus;
    memcpy(r.w, t + 1, (size_t)(n + 1) * 8);          // t[0] is the word above w[0]: these numbers stay small, so it is 0
}
static double plain(const Num &a, long e = 0) {       // a / 2^e
    double v = 0;
    int i = 0;
    while (i <= a.n && !a.w[i]) i++;
    for (int k = 0; k < 3 && i + k <= a.n; k++) v += ldexp((double)a.w[i + k], (int)(-64 * (i + k) - e));
    return a.minus ? -v : v;
}
static void from(Num &r, double v, int n, long down = 0) {      // v / 2^down
    zero(r, n);
    r.minus = v < 0;
    v = fabs(v);
    double whole = down ? 0 : floor(v);
    r.w[0] = (Word)whole;
    v -= whole;
    int e;
    double m = frexp(v, &e);                          // v = m 2^e, at most 53 bits
    if (m == 0) return;
    Word x = (Word)ldexp(m, 53);
    long low = 64L * n + e - down - 53;                      // place of its lowest bit, counted from the end
    int o = (int)(((low % 64) + 64) % 64);
    long k = n - (low - o) / 64;                      // too small for these places: nothing
    if (k >= 1 && k <= n) r.w[k] |= x << o;
    if (o && k - 1 >= 0 && k - 1 <= n) r.w[k - 1] |= x >> (64 - o);
}
static long small_by(const Num &a) { int i = 0; while (i < a.n && !a.w[i]) i++; return 64L * i; }         // so many binary places hold nothing but 0
static void half_down(Num &r, long s) {               // r / 2^s
    if (s <= 0) return;
    long k = s >> 6, o = s & 63;
    for (long i = r.n; i >= 0; i--) {
        Word a = i - k >= 0 ? r.w[i - k] : 0, b = i - k - 1 >= 0 ? r.w[i - k - 1] : 0;
        r.w[i] = o ? a >> o | b << (64 - o) : a;
    }
}
static void put(Num &r, const Num &a, long s) {       // a / 2^s, with as many words as r has
    long k = s >> 6, o = s & 63;
    auto get = [&](long i) -> Word { return i >= 0 && i <= a.n ? a.w[i] : 0; };
    r.minus = a.minus;
    for (long i = 0; i <= r.n; i++) r.w[i] = o ? get(i - k) >> o | get(i - k - 1) << (64 - o) : get(i - k);
}
static void root(Num &r, const Num &s) {              // each round makes about 50 more bits right
    double y = sqrt(plain(s));
    from(r, y, s.n);
    if (y == 0) return;
    static Num q, e, d;
    for (int go = 0; go < 2 + (64 * s.n) / 50; go++) {
        times(q, r, r); add(e, s, q, true);
        long down = small_by(e);
        double off = plain(e, -down) / (2 * y);
        if (off == 0) break;
        from(d, off, s.n, down); add(r, r, d);
    }
}
static void divided(Num &r, const Num &a, const Num &b) {
    double y = plain(b);
    from(r, plain(a) / y, a.n);
    static Num q, e, d;
    for (int go = 0; go < 2 + (64 * a.n) / 50; go++) {
        times(q, r, b); add(e, a, q, true);
        long down = small_by(e);
        double off = plain(e, -down) / y;
        if (off == 0) break;
        from(d, off, a.n, down); add(r, r, d);
    }
}

// p - q along one axis, in units of 2^e, as a long number with n words behind the point.
static void apart_num(Num &r, const Axis &p, const Axis &q, long e, int n) {
    Axis d;
    Word borrow = 0;
    for (int i = WORDS - 1; i >= 0; i--) { Two x = (Two)p.w[i] - q.w[i] - borrow; d.w[i] = (Word)x; borrow = (Word)(x >> 64) & 1; }
    bool minus = borrow;
    if (minus) { Two c = 1; for (int i = WORDS - 1; i >= 0; i--) { c += (Word)~d.w[i]; d.w[i] = (Word)c; c >>= 64; } }
    r.n = n; r.minus = minus;
    for (int i = 0; i <= n; i++) r.w[i] = bits(d, e - 64L * i);
}
static double apart(const Axis &p, const Axis &q, long e, int used) {               // the same as an ordinary number
    Word d[WORDS], borrow = 0;
    for (int i = used - 1; i >= 0; i--) { Two x = (Two)p.w[i] - q.w[i] - borrow; d[i] = (Word)x; borrow = (Word)(x >> 64) & 1; }
    bool minus = borrow;
    if (minus) { Two c = 1; for (int i = used - 1; i >= 0; i--) { c += (Word)~d[i]; d[i] = (Word)c; c >>= 64; } }
    int i = 0;
    while (i < used && !d[i]) i++;
    double v = 0;
    for (int k = 0; k < 3 && i + k < used; k++) v += ldexp((double)d[i + k], (int)(64L * (1 - i - k) - e));
    return minus ? -v : v;
}
void go(Axis &p, double v, long e) {           // p + v 2^e. What is smaller than the last word is lost
    int x;
    double m = frexp(fabs(v), &x);
    if (m == 0) return;
    Word a = (Word)ldexp(m, 53);
    long low = e + x - 53, i = low >> 6;
    int o = (int)(low & 63);
    Word put[2] = { a << o, o ? a >> (64 - o) : 0 };
    Two c = 0;
    for (long k = i; 1 - k >= 0; k++) {
        long j = 1 - k;
        Word add_it = k - i < 2 ? put[k - i] : 0;
        if (j < WORDS) {
            if (v > 0) { c += (Two)p.w[j] + add_it; p.w[j] = (Word)c; c >>= 64; }
            else { Two d = (Two)p.w[j] - add_it - (Word)c; p.w[j] = (Word)d; c = (d >> 64) & 1; }
        }
        if (k - i >= 2 && !c) break;
    }
}
int count_used(const Place &p) { int n = WORDS; while (n > 2 && !p.a[0].w[n - 1] && !p.a[1].w[n - 1] && !p.a[2].w[n - 1]) n--; return n; }

// ── The world ───────────────────────────────────────────────────────────────────────────

static const double RADIUS = 1945600000.0;            // 950 km, in units
static const double RELIEF = 4.2e6;                   // no ground is higher above the smooth ball than this: 2 km
Place planet;
static Place sun;                             // their middles
static long changes;                                  // of the strokes and of the sun, counted
static double sun_wide, sun_far, sun_to[3];           // its radius, how far it is from the planet, and where
static bool way_is_new = true;                         // the way to the sun (sun_block): nothing is known about it
static double near_strokes = -1e9;                    // new strokes may stand in that way up to here, log2 of units
static double reach_out;                              // of everything that belongs to the planet, also strokes, from its middle

Place places[PLACES];
static void no_trees(void);

// The cube of 2^32 units around the planet lies far from every wall of the larger cubes around it: at 1, 2, 1, 2 ... of 4 in each.
extern "C" void k_deep_start(const double *to_sun, double far, double wide) {
    k_strokes_end(0); no_trees(); near_strokes = -1e9;       // the strokes and the trees of the last kosmos
    memset(&planet, 0, sizeof planet);
    for (int i = 0; i < 3; i++) {
        Axis &a = planet.a[i];
        for (int k = 0; k < (ROOT - 32) / 2; k++) { int b = 32 + 2 * k; a.w[1 - (b >> 6)] |= (Word)(k & 1 ? 2 : 1) << (b & 63); }
        a.w[1] += 1ull << 31;
    }
    planet.used = 2;
    sun = planet;
    for (int i = 0; i < 3; i++) { sun_to[i] = to_sun[i]; go(sun.a[i], floor(to_sun[i] * far), 0); }
    sun_far = far; sun_wide = wide; changes++; way_is_new = true;
    reach_out = RADIUS + RELIEF;
}
extern "C" void k_deep_sun(const double *to_sun) {                                     // the sun goes somewhere else, as far away as before
    sun = planet; changes++; way_is_new = true;
    for (int i = 0; i < 3; i++) { sun_to[i] = to_sun[i]; go(sun.a[i], floor(to_sun[i] * sun_far), 0); }
}
extern "C" void k_place_local(int32_t id, double x, double y, double z) {            // seen from the middle of the planet, in units
    Place &p = places[id];
    p = planet;
    go(p.a[0], x, 0); go(p.a[1], y, 0); go(p.a[2], z, 0);
    p.used = count_used(p);
}
extern "C" void k_place_same(int32_t to, int32_t from_id) { places[to] = places[from_id]; }
extern "C" void k_place_go(int32_t id, const double *by, int32_t e) {               // in units of 2^e
    Place &p = places[id];
    for (int i = 0; i < 3; i++) go(p.a[i], by[i], e);
    p.used = count_used(p);
}
extern "C" void k_place_apart(int32_t a, int32_t b, int32_t e, double *out) { for (int i = 0; i < 3; i++) out[i] = apart(places[a].a[i], places[b].a[i], e, WORDS); }
extern "C" void k_place_from_middle(int32_t id, int32_t of_sun, int32_t e, double *out) { for (int i = 0; i < 3; i++) out[i] = apart(places[id].a[i], (of_sun ? sun : planet).a[i], e, WORDS); }
// Forgets what is finer than 2^e units, so that a place in the file is short.
extern "C" void k_place_round(int32_t id, int32_t e) {
    Place &p = places[id];
    for (int i = 0; i < 3; i++) for (int k = 0; k < WORDS; k++) {
        long low = 64L * (1 - k);                                                  // the lowest bit of this word
        if (low >= e) continue;
        p.a[i].w[k] = low + 64 <= e ? 0 : p.a[i].w[k] >> (e - low) << (e - low);
    }
    p.used = count_used(p);
}

// ── The rule: waves ─────────────────────────────────────────────────────────────────────

// The same words as in relief.glsl. `k`: the wave is 2^k units long, any whole number. Only the low 16 bits of a corner count, so a wave comes back after 65536 lengths.
static inline int chance17(uint32_t x, uint32_t y, uint32_t z, int k) {               // -65535 ... 65535
    uint32_t h = (x & 0xffff) * 0x8da6b343u ^ (y & 0xffff) * 0xd8163841u ^ (z & 0xffff) * 0xcb1ab31fu ^ (uint32_t)k * 0x9e3779b9u;
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 13;
    return 2 * (int)(h & 0xffff) - 65535;
}
static inline double steep(int k) { return k >= 22 ? 0.012 : 0.05; }                   // how high a wave is, of its length
static const double COLOUR = 0.5;                                                      // how much of the colour each wave holds

struct Wave { double n, d[3]; };                                                       // its height, of its own size, and how that changes along each axis, in lengths of the wave
static Wave wave(const uint32_t c[3], const double f[3], int k) {
    double v[8];
    for (int i = 0; i < 8; i++) v[i] = chance17(c[0] + (i & 1), c[1] + (i >> 1 & 1), c[2] + (i >> 2), k) * (1 / 65535.0);
    double u[3], du[3];
    for (int i = 0; i < 3; i++) { u[i] = f[i] * f[i] * (3 - 2 * f[i]); du[i] = 6 * f[i] * (1 - f[i]); }
    double x00 = v[0] + (v[1] - v[0]) * u[0], x10 = v[2] + (v[3] - v[2]) * u[0], x01 = v[4] + (v[5] - v[4]) * u[0], x11 = v[6] + (v[7] - v[6]) * u[0];
    double y0 = x00 + (x10 - x00) * u[1], y1 = x01 + (x11 - x01) * u[1];
    double d0 = (v[1] - v[0]) + ((v[3] - v[2]) - (v[1] - v[0])) * u[1], d1 = (v[5] - v[4]) + ((v[7] - v[6]) - (v[5] - v[4])) * u[1];
    double e0 = x10 - x00, e1 = x11 - x01;
    return { y0 + (y1 - y0) * u[2], { (d0 + (d1 - d0) * u[2]) * du[0], (e0 + (e1 - e0) * u[2]) * du[1], (y1 - y0) * du[2] } };
}
// The height of a wave as a long number, for places so deep that an ordinary number has not enough digits. In units of 2^s.
static void wave_num(Num &r, const Place &p, int k, long s, int n) {
    static Num f, u[3], a, b, t, x[4], y[2];
    uint32_t c[3];
    for (int i = 0; i < 3; i++) {
        c[i] = (uint32_t)bits(p.a[i], k);
        zero(f, n);
        for (int j = 1; j <= n; j++) f.w[j] = bits(p.a[i], k - 64L * j);
        times(a, f, f);                                                                // f f (3 - 2 f)
        from(b, 3, n); add(b, b, f, true); add(b, b, f, true);
        times(u[i], a, b);
    }
    auto whole = [&](Num &to, int v) { zero(to, n); to.minus = v < 0; to.w[0] = (Word)abs(v); };
    for (int i = 0; i < 4; i++) {
        int one = chance17(c[0], c[1] + (i & 1), c[2] + (i >> 1), k), two = chance17(c[0] + 1, c[1] + (i & 1), c[2] + (i >> 1), k);
        whole(a, one); whole(b, two - one);
        times(t, b, u[0]); add(x[i], a, t);
    }
    for (int i = 0; i < 2; i++) { add(a, x[2 * i + 1], x[2 * i], true); times(t, a, u[1]); add(y[i], x[2 * i], t); }
    add(a, y[1], y[0], true); times(t, a, u[2]); add(a, y[0], t);
    from(b, steep(k) / 65535, n);
    times(r, a, b);
    half_down(r, s - k);
}

// ── Strokes ─────────────────────────────────────────────────────────────────────────────

struct Near { double n[3], u[3], slope[3], v0, v, ih, along, length, size, large; int kind; };      // a piece as seen from the eye: the same as Sheet in deep.h, as ordinary numbers
static Piece *pieces;
static int many;
static Near *sheets;                                  // of the newest scene
// Where the eye is as seen from each piece. With numbers of 4,224 bits that takes long, and a kosmos may have thousands of pieces. So a piece keeps the answer for an eye that is at most
// EYES_KEPT looks old, and only the way from there to the eye of now is added, in ordinary numbers. In each look the next few pieces are worked out in full, one after the other.
struct Line { double x[3], u[3], length, size, r, large; int e, first, kind, eye, e0; };           // x: from its beginning to that eye, in its radius. r: its radius in units of 2^e, large: of 2^e0. eye: which one, -1: not known
enum { EYES_KEPT = 64, AT_ONCE = STROKES / EYES_KEPT + 1 };
static Line *lines;
static struct { Place at; double by[3]; } eyes_kept[EYES_KEPT];                         // by: how far the eye of now is from it, in units of 2^e0
static int eye_now, next_line, eye_room;                                                // eye_room: so many of them are in use
static bool always_exact;                                                               // for tests/many.cpp

static int *all_of_them;                              // 0, 1, 2 ...
static void ready(void) {
    if (pieces) return;
    pieces = (Piece *)calloc(STROKES, sizeof *pieces); sheets = (Near *)calloc(STROKES, sizeof *sheets); lines = (Line *)calloc(STROKES, sizeof *lines); all_of_them = (int *)malloc(STROKES * sizeof(int));
    for (int i = 0; i < STROKES; i++) all_of_them[i] = i;
}
static void shape(Piece &p) {
    long e = (long)floor(p.size);
    double r = exp2(p.size - (double)e), d[3], l = 0;
    int used = p.a.used > p.b.used ? p.a.used : p.b.used;
    for (int i = 0; i < 3; i++) { d[i] = apart(p.b.a[i], p.a.a[i], e, used) / r; l += d[i] * d[i]; }
    l = sqrt(l);
    p.length = l;
    for (int i = 0; i < 3; i++) p.u[i] = l > 0 ? d[i] / l : i == 2;
    p.first = (int)floor(p.size);
    double far = 0;
    for (int go_on = 0; go_on < 2; go_on++) {
        double x[3], m = 0;
        for (int i = 0; i < 3; i++) { x[i] = apart((go_on ? p.b : p.a).a[i], planet.a[i], 0, used); m += x[i] * x[i]; }
        far = fmax(far, sqrt(m));
    }
    reach_out = fmax(reach_out, far + 1.2 * exp2(p.size));
}
static Line line_of(const Piece &p) {
    Line t;
    for (int i = 0; i < 3; i++) { t.x[i] = 0; t.u[i] = p.u[i]; }
    t.length = p.length; t.size = p.size; t.e = (int)floor(p.size); t.r = exp2(p.size - t.e); t.first = p.first; t.kind = p.kind; t.eye = -1; t.e0 = 1 << 30; t.large = 0;
    return t;
}

#include "deep_seen.inc"             // everything as seen from the eye: what the graphics chip gets, and the look of the processor along a line

// ── For the game (src/deep.goose) ───────────────────────────────────────────────────────

static Piece cut_pieces[CUTS];
static int cuts;
static double stone_near, piece_pixel = 0.001;
extern "C" int32_t k_unit(void) { return s.e0; }

static long seen_changes = -1;
static void look_at_all(const Place &p, int e0) {
    if (seen_changes == changes && s.e0 == e0 && !memcmp(p.a, s.at.a, sizeof p.a)) return;          // known already
    seen_changes = changes;
    look(p, e0);
    eye_now = (eye_now + 1) % EYES_KEPT;
    if (eye_room < EYES_KEPT) eye_room++;
    eyes_kept[eye_now].at = p;
    for (int k = 0; k < eye_room; k++) {
        const Place &was = eyes_kept[(eye_now + EYES_KEPT - k) % EYES_KEPT].at;
        double *by = eyes_kept[(eye_now + EYES_KEPT - k) % EYES_KEPT].by;
        for (int i = 0; i < 3; i++) by[i] = k ? apart(p.a[i], was.a[i], e0, p.used > was.used ? p.used : was.used) : 0;
    }
    if (next_line >= many) next_line = 0;
    for (int m = 0; m < many; m++) {
        Line &q = lines[m];
        if (q.e0 != e0) { q.e0 = e0; q.large = exp2(q.size - e0); }
        const double large = q.large;
        double x[3];
        bool known = q.eye >= 0 && !always_exact && (m < next_line || m >= next_line + AT_ONCE);
        if (known) {
            // Good enough as long as the new way is not much shorter than the two it is made of: they end at the 53rd digit.
            const double *by = eyes_kept[q.eye].by;
            double long_ones = 0, now = 1;
            for (int i = 0; i < 3; i++) { double b = by[i] / large; x[i] = q.x[i] + b; long_ones += q.x[i] * q.x[i] + b * b; now += x[i] * x[i]; }
            known = long_ones < 0x1p16 * now && now < 1e300;                             // not when one of them is no number, too
        }
        if (!known) { from_line(pieces[m], q, x); for (int i = 0; i < 3; i++) q.x[i] = x[i]; q.eye = eye_now; }
        look_at(pieces[m], q, x, large, sheets[m]);
    }
    next_line += AT_ONCE;
    double r[3] = { 0, 0, 0 }, n[3];
    stone_near = field(r, 0, all_of_them, many, n);
}
// Works out everything for the eye at a place, and gives back which unit fits: 2^e0. Then the nearest thing is 2^11 to 2^13 units away.
extern "C" int32_t k_look(int32_t id) {
    ready();
    const int least = 128 - 64 * (WORDS - 2);
    int e0 = s.e0;
    for (int go_on = 0; go_on < 400; go_on++) {
        look_at_all(places[id], e0);
        double much = log2(fmax(fmin(fabs(stone_near), fabs(s.sun_near)), 0x1p-30));
        if (much >= 10.7 && much < 13.3) break;                                         // a little hysteresis: it does not go back and forth
        int step = 2 * (int)floor((much - 11) / 2);
        if (step < -36) step = -36;
        if (step > 400) step = 400;
        int next = e0 + step;
        if (next > ROOT - 30) next = ROOT - 30;
        if (next < least) next = least;
        if (next == e0) break;
        e0 = next;
    }
    return s.e0;
}
extern "C" int32_t k_look_fixed(int32_t id, int32_t e0) { ready(); look_at_all(places[id], e0); return s.e0; }      // the same with a unit that is given: for the check, whose pictures all have one
extern "C" double k_near(int32_t of_sun) { return of_sun ? s.sun_near : stone_near; }   // how far the eye is from the nearest surface, in units of 2^e0. Below 0: it is in the stone
// Which way is up for an eye whose stone is 2^size units away. For people it is away from the middle of the planet. But each size of waves adds a little to the slope of the ground, and
// after hundreds of sizes it would stand like a wall, and a look ahead would go past it. So for small eyes the waves shorter than UP_FROM that are larger than the view count, too.
enum { UP_FROM = 3 };                                  // 2^3 units: 4 mm
extern "C" void k_upright(double size, double *up) {
    double all[3] = { 0, 0, 0 };
    for (int i = 0; i < 3; i++) up[i] = s.planet_n[i];
    if (deep && size + 5 < UP_FROM) {
        int last = UP_FROM - s.e0, top = last < s.top ? last : s.top;                     // the table holds the waves up to `top`
        if (last > s.top) { add_slopes(all, s.at, UP_FROM); for (int i = 0; i < 3; i++) up[i] -= s.g[s.top][i] - all[i]; }
        for (int j = top - 1; j >= 0; j--) {
            double much = (s.e0 + j - size - 5) / 4;                                     // the newest ones come in softly
            if (much <= 0) break;
            for (int i = 0; i < 3; i++) up[i] -= fmin(much, 1) * (s.g[j][i] - s.g[j + 1][i]);
        }
        double l = sqrt(up[0] * up[0] + up[1] * up[1] + up[2] * up[2]);
        for (int i = 0; i < 3; i++) up[i] = l > 1e-6 ? up[i] / l : s.planet_n[i];
    }
}
extern "C" double k_high(void) { return s.planet_units; }                               // units above the smooth ball
extern "C" double k_cast(const double *d, double pixel, int32_t strokes, double *n) { return cast(d, pixel, strokes < 0 || strokes > many ? many : strokes, n); }
// Does the sun reach this place? From the rule alone, for the tests: as to_sun in walk.glsl, but without cells. r: from the eye, in units of 2^e0. t: how far that is. size: of a cell there.
extern "C" bool k_lit(const double *from, double t, double size) {
    const double cone = 0.0093, end = 512 * fmax(t, 1);
    double n[3], reach = reach_out / s.planet_far;
    for (double go = 0; go < end;) {
        double r[3] = { from[0] + sun_to[0] * go, from[1] + sun_to[1] * go, from[2] + sun_to[2] * go }, out = 0, along = 0;
        for (int i = 0; i < 3; i++) { double x = s.planet_n[i] + r[i] * s.planet_ih; out += x * x; along += x * sun_to[i]; }
        if (out - fmin(along, 0) * fmin(along, 0) > reach * reach) return true;
        double wide = size + cone * go, v = field(r, wide, all_of_them, many, n);
        if (v < 0) return false;
        go += fmax(v / 1.6, 0.5 * wide);
    }
    return !(sun_block() > log2(end));
}
extern "C" double k_field(const double *r, double wide, double *n) { return field(r, wide, all_of_them, many, n); }
extern "C" double k_colour(const double *r, double wide) {                              // of the stone: the same as in relief.glsl
    double t = sqrt(r[0] * r[0] + r[1] * r[1] + r[2] * r[2]);
    int top = s.top < 0 ? 0 : s.top, far = t > 0 ? (int)ceil(log2(t)) + 9 : 0, least = wide > 1 ? (int)ceil(log2(wide)) : 0;
    far = far > top ? top : far < 0 ? 0 : far;
    if (least > far) least = far;
    double c = s.colour[far];
    for (int i = 0; i < 3; i++) c += s.colour_g[far][i] * r[i] * exp2(-far);
    for (int j = least; j < far; j++) {
        uint32_t cell[3]; double f[3], small = exp2(-j);
        for (int i = 0; i < 3; i++) { double x = s.f[j][i] + r[i] * small, whole = floor(x); cell[i] = s.cell[j][i] + (uint32_t)(int64_t)whole; f[i] = x - whole; }
        c += COLOUR * wave(cell, f, s.e0 + j).n;
    }
    return c;
}

// How high the ground is above a place on the way straight up, in units. The place is given as seen from the middle of the planet; strokes do not count.
extern "C" double k_ground(double x, double y, double z, double ux, double uy, double uz) {
    double low = -12e6, high = 12e6;
    for (int i = 0; i < 40; i++) {
        double h = (low + high) / 2, x0[3] = { x + ux * h, y + uy * h, z + uz * h };
        Place p = planet;
        for (int j = 0; j < 3; j++) go(p.a[j], x0[j], 0);
        double v = sqrt(x0[0] * x0[0] + x0[1] * x0[1] + x0[2] * x0[2]) - RADIUS;
        for (int k = LONGEST; k >= 0; k--) {
            uint32_t c[3]; double f[3];
            for (int j = 0; j < 3; j++) { c[j] = (uint32_t)bits(p.a[j], k); f[j] = (double)bits(p.a[j], k - 64) * 0x1p-64; }
            v -= steep(k) * wave(c, f, k).n * exp2(k);
        }
        if (v > 0) high = h; else low = h;
    }
    return high;
}

static void window_for(const Place &p, int e, Window &w) {
    memset(&w, 0, sizeof w);
    for (int i = 0; i < 3; i++) {
        Word x = bits(p.a[i], e), low = x & ((1u << 30) - 1);
        w.eye[i] = (uint32_t)(low + ((low < (1u << 29) ? 2ull : 1ull) << 30));          // so the eye is far from every wall of its window
        Word base = x - w.eye[i];
        w.lo[i] = (uint32_t)base; w.hi[i] = (uint32_t)(base >> 32);
    }
    w.e = e;
}

// Writes the scene of the newest k_look for the graphics chip: the windows, the table of the long waves, the strokes and what changed.
extern "C" void k_scene(int32_t slot) {
    Scene *to = (Scene *)gpu_mapped(SCENES) + slot;
    Sheet *strokes = (Sheet *)gpu_mapped(SHEETS) + (size_t)(slot & 3) * STROKES;
    const Place &p = s.at;
    int count = 0;
    for (; count < WINDOWS; count++) {
        Window w;
        int e = s.e0 + WINDOW_STEP * count;
        window_for(p, e, w);
        for (int i = 0; i < 3; i++) w.planet[i] = (float)s.planet_n[i];
        w.planet[3] = (float)ldexp(1 / s.planet_far, e); w.smaller = (float)ldexp(1, s.e0 - e);
        to->window[count] = w;
        if (e >= LAST_WINDOW) { count++; break; }
    }
    int near = (int)floor(log2(fmin(fmax(fabs(stone_near), 8), 0x1p28)));
    to->window[0].chain = (uint32_t)(near & ~1);
    const Window &w = to->window[count - 1];
    to->e0 = s.e0; to->windows = count; to->strokes = many; to->sheets = (slot & 3) * STROKES;
    to->top_level = 30 + w.e; to->top_cell = -1;
    if (w.e >= LAST_WINDOW) {                                                          // where is the cube with all stone? Else the zoom is so deep that no picture shows the planet
        uint32_t cell[3];
        for (int i = 0; i < 3; i++) cell[i] = (uint32_t)(bits(planet.a[i], w.e) - ((Word)w.hi[i] << 32 | w.lo[i])) >> 30;
        to->top_cell = (int)(cell[0] | cell[1] << 2 | cell[2] << 4);
    }
    int top = s.top < 0 ? 0 : s.top;
    to->far_top = top;
    for (int k = 0; k <= top; k++) {
        float *f = to->far[k];
        for (int i = 0; i < 3; i++) { f[i] = (float)s.g[k][i]; f[4 + i] = (float)s.colour_g[k][i]; }
        f[3] = (float)(s.v[k] * exp2(-k)); f[7] = (float)s.colour[k];
        to->waves[k] = (float)(s.waves[k] * exp2(-k));
    }
    for (int i = 0; i < 3; i++) { to->sun_to[i] = (float)sun_to[i]; to->sun[i] = (float)-s.sun_n[i]; }
    to->sun_to[3] = (float)(reach_out / s.planet_far);
    to->sun[3] = (float)(sun_wide / s.sun_far); to->sun_far = (float)(log2(s.sun_far) - s.e0); to->planet_wide = (float)(RADIUS / s.planet_far); to->sun_block = (float)sun_block();
    bool whole = true;
    for (int m = 0; m < many; m++) whole = whole && (lines[m].kind != 2 || lines[m].size < 20);           // somebody took a mountain away: one may see through where it was
    to->solid = whole && s.planet_far > RADIUS ? (float)((RADIUS - 1.5 * RELIEF) / s.planet_far) : 0;
    for (int m = 0; m < many; m++) to_chip(sheets[m], strokes[m]);
    to->cuts = cuts;
    if (cuts) {
        // The box around all of it, in the smallest window that holds it, and how many levels of the tree have to be made anew: from the smallest cell that holds the whole box
        // down to cells of about two pixels. The levels end at the units of this window, so a larger one would leave rough stone for some pictures.
        int j = 0;
        double away = 1e30;
        for (int c = 0; c < cuts; c++) {
            const Piece &q = cut_pieces[c];
            Near t;
            const Line line = line_of(q);
            double x[3];
            from_line(q, line, x);
            look_at(q, line, x, exp2(q.size - s.e0), t);
            to_chip(t, to->cut[c]);
            while (j < count - 1 && s.e0 + WINDOW_STEP * j < fmax(q.size + log2(1.1 + q.length) - 26, s.e0 - log2(t.ih) - 29)) j++;
            away = fmin(away, fmax(1 / t.ih - 1.1 * exp2(q.size - s.e0), 256));                // in units of window 0
        }
        const Window &here = to->window[j];
        int e = s.e0 + WINDOW_STEP * j;
        Word differ = 0;
        for (int i = 0; i < 3; i++) {
            int64_t least = 0xffffffffll, most = 0;
            Word base = (Word)here.hi[i] << 32 | here.lo[i];
            for (int c = 0; c < cuts; c++) for (int end = 0; end < 2; end++) {
                const Piece &q = cut_pieces[c];
                int64_t r = (int64_t)ceil(exp2(q.size - e) * 1.02) + 2, x = (int64_t)(bits((end ? q.b : q.a).a[i], e) - base);
                if (x - r < least) least = x - r;
                if (x + r > most) most = x + r;
            }
            to->cut_lo[i] = (uint32_t)(least < 0 ? 0 : least); to->cut_hi[i] = (uint32_t)(most > 0xffffffffll ? 0xffffffffll : most);
            differ |= to->cut_lo[i] ^ to->cut_hi[i];
        }
        int high = 63 - __builtin_clzll(differ | 1), top_size = (high & ~1) + 2;       // the node whose cells tell the corners of the box apart is 2^top_size units of this window wide
        int last_size = (int)floor(log2(away * piece_pixel * 2)) + 2 - WINDOW_STEP * j;
        last_size -= last_size & 1;
        if (last_size < 2) last_size = 2;
        // Cells of a 32nd of the ball are enough at once, however large it is on the screen. What is still finer, rays ask for.
        double widest = -1e9;
        for (int c = 0; c < cuts; c++) widest = fmax(widest, cut_pieces[c].size - e);
        int enough = ((int)floor(widest) - 3) & ~1;
        if (last_size < enough) last_size = enough;
        int levels = top_size < last_size ? 1 : (top_size - last_size) / 2 + 1;
        to->cut_window = j; to->cut_levels = levels > 20 ? 20 : levels;
    }
}
// Where the two trees begin for the picture whose scene was just written (Root in deep.h).
struct Rooted { bool fine, real, tops; int A, set, e0; Word key[3], base[WINDOWS][3]; };   // A: it begins with cells of 2^A. real: with the node that holds all stone. key: which cells those are. tops, base: the windows of the last picture
static Rooted rooted[2], planned[2];
static void no_trees(void) { memset(rooted, 0, sizeof rooted); }
enum { AT_ROOTS = 192, REAL_UNTIL = -600, ROOT_STEP = 64 };                             // nodes[192] to nodes[319]: twice 64 cells
static void key_of(const Place &p, int A, Word key[3]) { for (int i = 0; i < 3; i++) key[i] = (bits(p.a[i], A - 1) + 1) >> 1; }       // the same rule as begin_of in make.glsl
static bool one_key(const Word a[3], const Word b[3]) { return a[0] == b[0] && a[1] == b[1] && a[2] == b[2]; }
// how: 1: the tree is empty. 2: its memory is nearly full, so something may be missing. Gives back 1 when it has to begin anew: the hand touched two cells of the beginning at once.
extern "C" int32_t k_root(int32_t slot, int32_t tree, int32_t how) {
    Scene *to = (Scene *)gpu_mapped(SCENES) + slot;
    const Place &p = s.at;
    const int e0 = s.e0;
    Rooted &old = rooted[tree], &now = planned[tree];
    Word base[WINDOWS][3];
    for (int w = 0; w < WINDOWS; w++) for (int i = 0; i < 3; i++) base[w][i] = w < to->windows ? (Word)to->window[w].hi[i] << 32 | to->window[w].lo[i] : 0;
    Root r;
    memset(&r, 0, sizeof r);
    r.from = -1;
    bool holds = old.fine && !(how & 1);
    now = old;
    now.real = holds && old.real ? e0 >= REAL_UNTIL : e0 > (holds ? -RAYS_END : REAL_UNTIL + 10);
    now.A = 0;
    if (!now.real) {
        bool stays = holds && !old.real && old.A - e0 >= RAYS_END && old.A - e0 <= RAYS_END + ROOT_STEP + 8;
        now.A = stays ? old.A : -((-(e0 + RAYS_END)) / ROOT_STEP) * ROOT_STEP;
    }
    now.key[0] = now.key[1] = now.key[2] = 0;
    if (!now.real) key_of(p, now.A, now.key);
    Word was[3] = { 0, 0, 0 };
    if (holds && !old.real) key_of(p, old.A, was);
    const int level = now.real ? to->top_level - e0 : now.A - e0, before = old.real ? to->top_level - e0 : old.A - e0;
    const bool near_by = holds && one_key(was, old.key);                                 // the eye is still inside the old beginning
    auto slots = [](int set) { return AT_ROOTS + 64 * set; };
    r.up = level;
    r.node = now.real ? 0 : slots(old.set);
    if (near_by && now.real == old.real && now.A == old.A) {                             // it goes on as it was
        if (old.tops && old.e0 == e0 && !to->cuts && !(how & 2))
            for (int w = 0; w < to->windows && 30 + WINDOW_STEP * w <= level; w++) if (one_key(old.base[w], base[w])) { r.from = w; break; }
    } else if (near_by && !now.real && (old.real ? 34 : old.A) - e0 < FAR_MOST - 2 && (old.real || now.A < old.A)) {      // deeper
        r.up = before; r.node = old.real ? 0 : slots(old.set);
        now.set = old.real ? 0 : 1 - old.set;
        r.save = level; r.to = slots(now.set);
    } else {
        r.anew = 1;
        now.set = 1 - old.set;
        r.node = now.real ? 0 : slots(now.set);
        if (near_by && !old.real && (now.real || now.A > old.A) && old.A - e0 >= 64) { r.link = old.A - e0; r.link_node = slots(old.set); }        // out again
    }
    if (to->cuts) {
        old.tops = false;
        if (holds && !old.real) for (int c = 0; c < cuts; c++) for (int i = 0; i < 3; i++) {
            Place low = cut_pieces[c].a, high = low;
            const Place &b = cut_pieces[c].b;
            Word first = ~(Word)0, last = 0;
            for (int end = 0; end < 2; end++) {
                low = high = end ? b : cut_pieces[c].a;
                double wide = 1.05 * exp2(cut_pieces[c].size - e0) + 4;
                go(low.a[i], -wide, e0); go(high.a[i], wide, e0);
                Word x = bits(low.a[i], old.A), y = bits(high.a[i], old.A);
                if (x < first) first = x;
                if (y > last) last = y;
            }
            if (first != last) return 1;
        }
    }
    now.fine = now.tops = true; now.e0 = e0;
    memcpy(now.base, base, sizeof base);
    to->root[tree] = r;
    return 0;
}
extern "C" void k_rooted(int32_t tree) { rooted[tree] = planned[tree]; }               // the chip did it (chain.comp)
extern "C" int64_t k_deep_sizes(int32_t what) { return (int64_t)(what == 0 ? sizeof(Scene) : what == 1 ? sizeof(Sheet) : (size_t)STROKES); }
extern "C" void k_cuts_done(void) { cuts = 0; }                                         // a picture has shown them, or there is a new tree anyway
extern "C" int32_t k_cut_levels(int32_t slot) {                                         // of the scene that was just written: levels of the tree to make anew, 0: nothing changed
    const Scene *of = (const Scene *)gpu_mapped(SCENES) + slot;
    return of->cuts ? of->cut_levels : 0;
}

// The hand. kind: 1 adds stone, 2 takes it away. size: log2 of the radius, in units. Gives back the number of the piece, -1: no more room.
static void changed(const Piece &p) {
    changes++;
    if (cuts == CUTS) cuts = CUTS - 1;                                                           // never happens: the game changes at most three pieces for one picture
    Piece &c = cut_pieces[cuts++];
    c = p;
    c.size += 0.16;                                                                    // the waves on it, and a little more
    c.length *= exp2(-0.16);
    for (Side &x : sides) if (x.of == &p || x.of == &c) x.of = NULL;
    double l = 0;
    int used = p.a.used > s.at.used ? p.a.used : s.at.used, e = s.e0;
    for (int i = 0; i < 3; i++) { double x = apart(p.a.a[i], s.at.a[i], e, used); l += x * x; }
    near_strokes = fmax(near_strokes, log2(sqrt(l) + exp2(p.size - e) * (p.length + 2)) + e + 1);        // farther away than that it is in nobody's way
}
extern "C" void k_pixel(double size) { piece_pixel = size; }
extern "C" int32_t k_stroke(int32_t kind, double size, int32_t a, int32_t b, int32_t joined) {         // joined: it goes on where the last one ended
    ready();
    if (many == STROKES) return -1;
    Piece &p = pieces[many];
    p.a = places[a]; p.b = places[b]; p.kind = kind; p.size = size; p.joined = joined != 0;
    shape(p);
    lines[many] = line_of(p);
    changed(p);
    return many++;
}
extern "C" void k_stroke_to(int32_t i, int32_t b) {                                     // its end goes somewhere else
    if (i < 0 || i >= many) return;
    changed(pieces[i]);
    pieces[i].b = places[b];
    shape(pieces[i]);
    lines[i] = line_of(pieces[i]);
    changed(pieces[i]);
}
extern "C" int32_t k_strokes(void) { return many; }
extern "C" void k_look_exact(bool yes) { always_exact = yes; seen_changes = -1; }
extern "C" void k_strokes_end(int32_t count) { if (count < many) many = count; cuts = 0; changes++; way_is_new = true; for (Side &x : sides) x.of = NULL; }     // forgets the last ones. The tree has to be made anew then
Piece *piece_at(int i) { return i >= 0 && i < many ? &pieces[i] : NULL; }

// To the nearest place whose numbers are multiples of 2^e units. So a stroke is the same before it was saved and after.
extern "C" void k_place_snap(int32_t id, int32_t e) {
    Place &p = places[id];
    for (int i = 0; i < 3; i++) go(p.a[i], 1, e - 1);
    k_place_round(id, e);
}
// The eye must not be in stone, and not too close to it: moves the place straight away from the nearest stone until that is at least `least` away, in units of 2^e.
// Gives back how far the stone is then, in units of 2^e.
extern "C" double k_keep_out(int32_t id, double least, int32_t e) {
    double v = 0;
    for (int go_on = 0; go_on < 24; go_on++) {
        k_look(id);
        double r[3] = { 0, 0, 0 }, n[3], l = 0;
        field(r, 0, all_of_them, many, n);
        v = ldexp(stone_near, s.e0 - e);
        if (v >= least) break;
        for (int i = 0; i < 3; i++) l += n[i] * n[i];
        l = sqrt(l);
        for (int i = 0; i < 3; i++) go(places[id].a[i], n[i] / l * (least * 1.02 - v), e);
        places[id].used = count_used(places[id]);
    }
    return v;
}
