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

#include "long.h"

// ── The state ───────────────────────────────────────────────────────────────────────────

struct Stroke { Big a[3]; int64_t w[3]; double along[3], far, r; int sign, top; };     // a ball of radius r that went from a along w (2^62 long) for `far` steps. sign: 1 adds, -1 carves. top: its longest wave
enum { MOST_STROKES = 16384, SHAPES = 4096, SHAPE_SLOTS = 16 };
struct Shape { float u[3], bend; float w[3], f; float t0, low, high, gap; int32_t e, top; float before, soft; };        // see shaders/make.comp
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
    struct Near { int i; double q[3], along, f, far, before, after, gap; bool shows; } near[SHAPES];         // the strokes that matter here. q: from the nearest point of its line to the eye.
                                                                    // before, after: the land at the eye without and with it. gap: f - before. shows: it is a part of the surface around the eye
    int nears;
    bool near_full;
    int list[SHAPES], many, looked;                                 // the strokes that were near when all of them were looked through, how many there were then,
    Big looked_at[3];                                               // where that was,
    double room;                                                    // and how far the eye may go from there before another one can matter
    uint8_t met[MOST_STROKES];                                      // does the tree on the chip know this stroke? 0: it is far too small to be seen, 1: it matters since a moment ago, 2: yes
    bool meets;                                                     // some are at 1
    double reach;                                                   // how far from the middle there may be stone, in radii of the moon
    int until;                                                      // `land` and `k_pick` know only the strokes before this one: while a stroke is drawn, the finger feels the stone as it was before
    struct { int level, slot; Big corner[3]; } still[256];          // the nodes from the whole cosmos down to the moon and the sun
    int stills;
    uint32_t still_nodes[1024][4];
    int still_used;
} d;

#include "waves.h"

// ── What the chip gets ──────────────────────────────────────────────────────────────────

static void put(int64_t offset, const void *from, int64_t n) { k_write(DEEP, offset, (Bytes){ (uint8_t *)from, n }); }

enum { SHOWN = 64 };                                                // so many strokes can meet in one place, and each of them is exact
static double soft_of(double r) { return 0.12 * r; }                // so wide is the rounded edge where a stroke meets the rest
static double join(double a, double b, double soft) {               // the smaller one, with a rounded edge
    double h = soft - fabs(a - b);
    double m = a < b ? a : b;
    return h > 0 ? m - h * (h / (4 * soft)) : m;                    // in this order: the square would not fit into a double
}

// The same for places near the eye, where the numbers of the two would only differ behind the last digit: near a rounded edge of a groove, the land is 0 and they are not. At the eye the
// second is `gap` more than the first. How much does the joined one change on a way on which they change by e and g?
static double joined(double gap, double e, double g, double soft) {
    double way = g - e, now = gap + way, h0 = soft - fabs(gap), h = soft - fabs(now);
    if (h0 > 0 && h > 0) return 0.5 * (e + g) - 0.25 * way * ((2 * gap + way) / soft);
    double m = now < 0 ? (gap < 0 ? g : g + gap) : gap < 0 ? e - gap : e;
    if (h0 > 0) m += h0 * (h0 / (4 * soft));
    if (h > 0) m -= h * (h / (4 * soft));
    return m;
}
static double joined_land(const Stroke &s, double land, double own) { return s.sign > 0 ? join(land, own, soft_of(s.r)) : -join(-land, -own, soft_of(s.r)); }
static double joined(const Stroke &s, double gap, double e, double g) { return s.sign > 0 ? joined(gap, e, g, soft_of(s.r)) : -joined(-gap, -e, -g, soft_of(s.r)); }

static inline double grown(const double *u, double bend, const double *x) {             // |q + x| - |q|, for u = q / |q| and bend = 1 / |q|
    double m = most(x);
    if (m == 0) return 0;
    double y[3] = { x[0] / m, x[1] / m, x[2] / m }, b = bend * m, a = 2 * dot(u, y) + b * dot(y, y), in = 1 + b * a;
    return m * a / (1 + sqrt(in > 0 ? in : 0));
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
static Big exact_stroke(const Stroke &s, const Big *p, int unit, const Big &waves) {            // the same with waves, however little is left, in 2^unit steps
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
    return out;
}
static Big exact_join(const Stroke &s, Big a, Big b, int unit) {    // `join` in whole numbers. Near the edge it is (a + b) / 2 - soft / 4 - (a - b)^2 / (4 soft)
    double soft = ldexp(soft_of(s.r), -unit);
    if (s.sign < 0) { negate(a); negate(b); }
    Big gap = b;
    sub(gap, a);
    double g = number(gap);
    if (fabs(g) >= soft) a = g < 0 ? b : a;
    else {
        if (g < 0) negate(gap);
        int e;
        u64 m = (u64)ldexp(frexp(soft, &e), 64), rest = 0, all[2 * LIMBS + 1] = {};      // soft = m 2^(e - 64)
        for (int i = 0; i < LIMBS; i++) {
            u128 c = 0;
            for (int j = 0; j < LIMBS; j++) { c += (u128)gap.w[i] * gap.w[j] + all[1 + i + j]; all[1 + i + j] = (u64)c; c >>= 64; }
            all[1 + i + LIMBS] = (u64)c;
        }
        for (int i = 2 * LIMBS; i >= 0; i--) { u128 v = (u128)rest << 64 | all[i]; all[i] = (u64)(v / m); rest = (u64)(v % m); }
        Big square;
        int down = e + 2;                                           // gap^2 2^64 / m, and what is left of 4 soft
        for (int i = 0; i < LIMBS; i++) {
            int at = down + 64 * i, k = at >> 6, r = at & 63;
            square.w[i] = k > 2 * LIMBS ? 0 : all[k] >> r | (r && k < 2 * LIMBS ? all[k + 1] << (64 - r) : 0);
        }
        add(a, b);
        a = shifted_down(a, 1);
        sub(a, whole(soft / 4));
        sub(a, square);
    }
    if (s.sign < 0) negate(a);
    return a;
}

// Long numbers take long: 2 milliseconds at the very bottom. But the eye moves in small steps. So what was worked out with them at one place serves for the places around it:
// from there on, the ball and the short waves are worked out with plain numbers, and waves that are very long on that way are straight. The nearer the stone comes, the more digits
// are missing, and then, some hundred times nearer, the long numbers are asked again. Nothing adds up: it always counts from the place where all was exact.
static struct {
    bool fine, land;
    Big at[3];
    int unit, least;
    double f, q[3], total[3], height[LONGEST + 1], lean[LONGEST + 1][3];             // total: the slope of all waves together
    struct { int i; double f, q[3], beyond, before, gap, after; } stroke[SHOWN];      // in their order
    int strokes;
} known;
static double heights[LONGEST + 1];                                 // of each wave, where `look` is now
// The land and these strokes at p, exact to 2^need steps. False: too far from the known place.
struct Told { double f, gap, after; };
static bool from_known(const Big *p, int need, bool land, const int *exact, int exacts, Told *told) {
    if (!known.fine || known.unit > need - 2 || (land && !known.land)) return false;
    double v[3];
    for (int i = 0; i < 3; i++) v[i] = between(p[i], known.at[i]);
    double way = length(v);
    int e = 0;
    frexp(way, &e);
    int from = way > 0 ? e + 26 : 0;                                // from this wave on they are straight. In the middle between two mistakes: a bend that is left out, and too few digits
    if (from > LONGEST + 1) from = LONGEST + 1;
    if (from - 56 > need) return false;
    if (from < d.least) from = d.least;
    if (from < known.least) from = known.least;
    auto change = [&](int top) {                                    // of all waves up to this one together
        double all = 0;
        for (int k = d.least; k < from && k <= top; k++) all += k < known.least ? heights[k] : heights[k] - known.height[k];
        for (int k = known.least; k < d.least && k <= top; k++) all -= known.height[k];
        if (top >= from) { const double *a = from > known.least ? known.lean[from - 1] : known.total; for (int i = 0; i < 3; i++) all += (a[i] - known.lean[top][i]) * v[i]; }
        return all;
    };
    auto farther = [](const double *q, const double *x) { double l = length(q), u[3] = { q[0] / l, q[1] / l, q[2] / l }; return grown(u, 1 / l, x); };
    // One after the other, as in `look`. at: the land there, now: here, changed: now - at, but with all digits
    double changed = land ? farther(known.q, v) - change(LONGEST) : 0, at = known.f, now = land ? at + changed : d.ball_f, ball = now;
    bool all_digits = land;
    for (int i = 0, j = 0, e2 = 0; e2 < exacts; i++) {
        const auto &n = d.near[i];
        const Stroke &s = d.strokes[n.i];
        if (exact[e2] != i) {
            double with = joined_land(s, now, n.f);
            if (with != now) { now = with; all_digits = false; }
            continue;
        }
        while (j < known.strokes && known.stroke[j].i != n.i) j++;
        if (j == known.strokes) return false;
        const auto &o = known.stroke[j];
        if ((o.beyond > 0) != (n.far > 0) || (o.beyond < 0) != (n.far < 0)) return false;      // it was beside the line, now it is beyond its end
        double x[3], on = n.far == 0 ? dot(v, s.along) : 0;
        for (int k = 0; k < 3; k++) x[k] = v[k] - s.along[k] * on;
        double own = s.sign * farther(o.q, x) - change(s.top > LONGEST ? LONGEST : s.top);
        if (!all_digits || at != o.before) changed = now - o.before;
        told[e2].f = o.f + own;
        told[e2].gap = o.gap + (own - changed);
        changed = joined(s, o.gap, changed, own);
        told[e2].after = now = o.after + changed;
        at = o.after; all_digits = true; e2++;
    }
    if (land) d.ball_f = ball;
    return true;
}
static double smallest(double a, double b) { return a < b ? a : b; }
// Which strokes may matter at p? All of them are only looked through again when the eye has gone so far that another one may have come near.
static void look_around(const Big *p) {
    double v[3], q[3], along, beyond;
    for (int i = 0; i < 3; i++) v[i] = between(p[i], d.looked_at[i]);
    if (d.looked < 0 || length(v) > 0.99 * d.room) { d.looked = 0; d.many = 0; d.room = INFINITY; d.near_full = false; for (int i = 0; i < 3; i++) d.looked_at[i] = p[i]; }
    for (; d.looked < d.count; d.looked++) {                        // also: the new ones
        const Stroke &s = d.strokes[d.looked];
        double f = from_stroke(s, d.looked_at, q, &along, &beyond);
        if (f > s.r * 4000) { d.room = smallest(d.room, f - s.r * 4000); d.met[d.looked] = 0; }
        else if (d.many < SHAPES - 1) d.list[d.many++] = d.looked;
        else d.near_full = true;
    }
}

// Everything about the land at place p: all waves from 2^(unit + 4) steps on, and how high p is above it, exact to 2^need steps.
static double look(const Big *p, int unit, int need) {
    d.least = unit + 4 < 1 ? 1 : unit + 4;
    double q[3];
    for (int i = 0; i < 3; i++) q[i] = between(p[i], d.middle[i]);
    double r = ldexp(RADIUS, UNIT), high = length(q) - r;
    double all = 0;
    if (d.least > LONGEST) d.least = LONGEST;
    for (int k = d.least; k <= LONGEST; k++) {
        for (int i = 0; i < 3; i++) { d.cell[k][i] = bits32(p[i], k); d.part[k][i] = (double)bits64(p[i], k - 64) * 0x1p-64; if (d.part[k][i] >= 1) d.part[k][i] = 1 - 0x1p-53; }
        Wave w = wave(d.cell[k], d.part[k], k);
        all += heights[k] = ldexp(w.height, k);
        d.sum[k] = all;
        for (int i = 0; i < 3; i++) d.lean[k][i] = w.slope[i];
    }
    double lean[3] = { 0, 0, 0 };
    for (int k = LONGEST; k >= d.least; k--) for (int i = 0; i < 3; i++) { double own = d.lean[k][i]; d.lean[k][i] = lean[i]; lean[i] += own; }

    // Which strokes matter? Those that are not far smaller than a pixel. For some of them, and for the land, a double has too few digits.
    look_around(p);
    d.nears = 0;
    for (int j = 0; j < d.many; j++) {
        int i = d.list[j];
        const Stroke &s = d.strokes[i];
        double v[3], along, beyond, f = from_stroke(s, p, v, &along, &beyond);
        if (f > s.r * 4000) { d.met[i] = 0; continue; }             // smaller than half a pixel
        if (!d.met[i]) { d.met[i] = 1; d.meets = true; }
        auto &n = d.near[d.nears];
        n.i = i; memcpy(n.q, v, sizeof v); n.along = along; n.far = beyond;
        n.f = s.sign * f - (s.top >= d.least ? d.sum[s.top > LONGEST ? LONGEST : s.top] : 0);
        d.nears++;
    }
    d.ball_f = high - all;
    // One after the other, they change the land.
    double f = d.ball_f;
    for (int i = 0; i < d.nears; i++) { auto &n = d.near[i]; n.before = f; n.gap = n.f - f; n.after = f = joined_land(d.strokes[n.i], f, n.f); }

    // For which of them does a double have too few digits? From the last one back: which are a part of the surface around the eye? Where one hides all that was before, that only shows at
    // the distance `from`, and has to be right only as far as one sees from there.
    int exact[SHOWN], exacts;
    bool exact_land;
    auto choose = [&](double margin, double digits) {
        double from = fabs(f);
        exacts = 0;
        for (int i = d.nears - 1; i >= 0; i--) {
            auto &n = d.near[i];
            const Stroke &s = d.strokes[n.i];
            double gap = s.sign * n.gap, edge = margin * soft_of(s.r);
            n.shows = gap <= edge;
            if (!n.shows) continue;                                 // it does not reach here
            if (from < digits * s.r && exacts < SHOWN) exact[exacts++] = i;
            if (gap < -edge && from < -gap) from = -gap;
        }
        for (int i = 0; i < exacts / 2; i++) { int j = exact[i]; exact[i] = exact[exacts - 1 - i]; exact[exacts - 1 - i] = j; }
        exact_land = fabs(high) < r * 0.5 && from < r * 16 * digits;
    };
    choose(1.05, 0x1p-24);
    if (!exact_land && !exacts) return f;
    static Told told[SHOWN];
    if (!from_known(p, need, exact_land, exact, exacts, told)) {
        choose(1.2, 0x1p-22);                                       // some more, so that they are known when the eye comes nearer
        Big sum = {}, ball = {};
        static Big own[SHOWN];
        for (int k = d.least; k <= LONGEST; k++) {
            add_height(sum, p, k, unit);
            for (int e = 0; e < exacts; e++) {
                const Stroke &s = d.strokes[d.near[exact[e]].i];
                if ((s.top < d.least ? d.least : s.top > LONGEST ? LONGEST : s.top) == k) own[e] = exact_stroke(s, p, unit, s.top < d.least ? Big{} : sum);
            }
        }
        if (exact_land) {
            Big v[3];
            for (int i = 0; i < 3; i++) { v[i] = p[i]; sub(v[i], d.middle[i]); v[i] = shifted_down(v[i], unit); }
            ball = ball_height(v, shifted_down(whole(r), unit));
            sub(ball, sum);
            d.ball_f = ldexp(number(ball), unit);
        } else ball = whole(ldexp(d.ball_f, -unit));
        known.fine = true; known.land = exact_land; known.unit = unit; known.least = d.least; known.f = d.ball_f; known.strokes = exacts;
        for (int i = 0; i < 3; i++) { known.at[i] = p[i]; known.q[i] = q[i]; known.total[i] = lean[i]; }
        memcpy(known.height + d.least, heights + d.least, (size_t)(LONGEST - d.least + 1) * sizeof *heights);
        memcpy(known.lean + d.least, d.lean + d.least, (size_t)(LONGEST - d.least + 1) * sizeof *d.lean);
        for (int i = 0, e = 0; e < exacts; i++) {
            const auto &n = d.near[i];
            const Stroke &s = d.strokes[n.i];
            double before = ldexp(number(ball), unit);
            if (exact[e] != i) {
                double with = joined_land(s, before, n.f);
                if (with != before) add(ball, whole(ldexp(with - before, -unit)));
                continue;
            }
            auto &o = known.stroke[e];
            o.i = n.i; o.beyond = n.far; memcpy(o.q, n.q, sizeof o.q);
            o.before = before; o.f = told[e].f = ldexp(number(own[e]), unit); o.gap = told[e].gap = ldexp(between(own[e], ball), unit);
            ball = exact_join(s, ball, own[e], unit);
            o.after = told[e].after = ldexp(number(ball), unit);
            e++;
        }
    }
    // All of them once more, around those that are exact now
    f = d.ball_f;
    for (int i = 0, e = 0; i < d.nears; i++) {
        auto &n = d.near[i];
        n.before = f;
        if (e < exacts && exact[e] == i) { n.f = told[e].f; n.gap = told[e].gap; f = told[e++].after; }
        else { n.gap = n.f - f; f = joined_land(d.strokes[n.i], f, n.f); }
        n.after = f;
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
        f = look(d.eye, unit, unit + 14);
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
    s.f = look(s.at, s.band * BAND - 24 < 0 ? 0 : s.band * BAND - 24, s.scale - 6 < 0 ? 0 : s.scale - 6);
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
    memset(waves[d.least - 1], 0, 16);                              // a stroke whose waves are all shorter looks here
    for (int k = d.least; k <= LONGEST; k++) { for (int i = 0; i < 3; i++) waves[k][i] = (float)d.lean[k][i]; waves[k][3] = (float)ldexp(d.sum[k], -k); }
    put(DEEP_AT + (int64_t)slot * DEEP_SLOT + BANDS * 64 + (int64_t)(d.least - 1) * 16, waves[d.least - 1], (LONGEST - d.least + 2) * 16);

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
        o.f = bounded(ldexp(n.f, -s.scale)); o.before = bounded(ldexp(n.before, -s.scale)); o.gap = bounded(ldexp(n.gap, -o.e));
        o.t0 = bounded(ldexp(n.far, -o.e)); o.low = bounded(ldexp(-n.along, -o.e)); o.high = bounded(ldexp(t.far - n.along, -o.e));
        o.top = t.top > LONGEST ? LONGEST : t.top < d.least - 1 ? d.least - 1 : t.top;
        if (n.shows) o.top |= 1 << 16;
        o.soft = (float)(t.sign * ldexp(soft_of(t.r), -o.e));
    }
    if (d.nears) {                                                  // one more, for the land after the last stroke
        shapes[d.nears].before = bounded(ldexp(d.near[d.nears - 1].after, -s.scale));
        k_write(SHAPES_AT, (int64_t)s.first * (int64_t)sizeof(Shape), (Bytes){ (uint8_t *)shapes, (int64_t)(d.nears + 1) * (int64_t)sizeof(Shape) });
    }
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
        case 15: {                                                  // so many strokes make a rounded edge right here
            int n = 0;
            for (int i = 0; i < d.nears; i++) n += d.near[i].shows && fabs(d.near[i].gap) < 0.8 * soft_of(d.strokes[d.near[i].i].r);
            return n;
        }
        case 14: return d.reach > 1.003 ? d.reach : 1.003;          // no stone is farther from the middle of the moon than this, in radii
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

// The land at x steps from the eye, with all waves from 2^fine steps on. The same rule as in shaders/make.comp.
static int on_way[SHAPES], ways;                                    // the strokes near the line that is looked along, of d.near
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
    // f = `at` + e: the land at the eye, and how much it changes on the way to x
    double at = d.ball_f, e = d.sum[longest] - before + grown(u, 1 / (way * ldexp(RADIUS, UNIT)), x) - dot(d.lean[longest], x) - all;
    for (int i = 0; i < ways; i++) {
        const auto &n = d.near[on_way[i]];
        const Stroke &t = d.strokes[n.i];
        double h = dot(t.along, x) + n.far, low = -n.along, high = t.far - n.along, y[3], q = length(n.q);
        h = h < low ? low : h > high ? high : h;
        for (int k = 0; k < 3; k++) y[k] = x[k] - t.along[k] * h;
        double v[3] = { n.q[0], n.q[1], n.q[2] };
        if (q > 0) for (int k = 0; k < 3; k++) v[k] /= q;
        double g = t.sign * (q > 0 ? grown(v, 1 / q, y) : length(y));
        int top = t.top > LONGEST ? LONGEST : t.top;
        if (top >= fine) {
            int cut = top < longest ? top : longest;
            g += d.sum[cut] - before - height[cut];
            if (top > longest) for (int k = 0; k < 3; k++) g -= (d.lean[longest][k] - d.lean[top][k]) * x[k];
        } else if (top >= d.least) g += d.sum[top];
        if (at != n.before) e += at - n.before;                     // strokes were left out that change something at the eye and nothing here
        e = joined(t, n.gap, e, g);
        at = n.after;
    }
    return at + e;
}
extern "C" double k_land(double x, double y, double z, double fine) {                    // metres from the eye; metres above the land. fine: the shortest wave that counts
    refresh();
    double v[3] = { steps(x), steps(y), steps(z) };
    ways = 0;
    for (int i = 0; i < d.nears && d.near[i].i < d.until; i++) on_way[ways++] = i;
    return ldexp(land(v, floor_log2(steps(fine))), -(UNIT + 11));
}
// How far is the stone in this direction (a unit vector)? Metres, from the eye. Below 0: there is none. pixel: how large one is at 1 m.
extern "C" double k_pick(double x, double y, double z, double pixel) {
    refresh();
    const Seen &s = d.here;
    double u[3] = { x, y, z }, near = s.far, t = near * 0.05, was = 0, limit = (length(s.ball[0]) + 1.1) * ldexp(RADIUS, UNIT);
    // From space: begin where the way meets the moon
    double b = dot(s.ball[0], u), out = d.reach > 1.02 ? d.reach : 1.02, c = dot(s.ball[0], s.ball[0]) - out * out;
    if (c > 0) {
        if (length(s.ball[0]) > 1e6) return -1;
        double in = b * b - c;
        if (in < 0 || b > 0) return -1;
        double first = (-b - sqrt(in)) * ldexp(RADIUS, UNIT);
        if (first > t) t = first;
    }
    // Only strokes that the line can meet
    ways = 0;
    for (int i = 0; i < d.nears && d.near[i].i < d.until; i++) {
        const auto &n = d.near[i];
        const Stroke &q = d.strokes[n.i];
        double c1[3], ahead, wide = 0.5 * q.far + 1.4 * q.r;
        for (int k = 0; k < 3; k++) c1[k] = q.along[k] * (0.5 * q.far - n.along) - n.q[k];         // from the eye to its middle
        ahead = dot(c1, u);
        for (int k = 0; k < 3; k++) c1[k] -= u[k] * ahead;
        if (n.shows || (ahead > -wide && length(c1) < wide)) on_way[ways++] = i;
    }
    double v[3];
    bool inside = s.f < 0;
    for (int i = 0; i < 4000 && t < limit; i++) {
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

#include "hand.h"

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
    d.until = MOST_STROKES;
    d.looked = -1; d.reach = 0; d.meets = false; known.fine = false;
    d.moved = true;
    k_mark_middle();
    return true;
}
