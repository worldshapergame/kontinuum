// Where the eye is, what the stone is like around it, and what the hand did there. In C++, because it is the innermost work of the processor and full of numbers that no
// language has: a place may be 10^-300 metres exact (native/big.h).
//
// The graphics chip never sees such a place. It gets WINDOWS around the eye. The first one has the finest steps, each next one 65,536 times larger ones, and each is a cube of
// 2^32 steps. All of them look at the same tree (shaders/walk.glsl). When one zooms, the windows take other steps, and nothing has to be made anew for it.
//
// The rule of the stone is that of Stage 0: a ball with waves on it, each half as long as the one before. It just never ends now. The waves that are far longer than what one sees
// are nearly straight here: the chip gets their sum, slope and bend at the eye (TABLE), and works out only about 25 shorter ones itself. The sum is where all the digits are lost:
// a million metres minus a million metres, and what is left may be smaller than an atom. So that one number is worked out with as many digits as it takes (`exact`).
#include "deep.h"
#include "rule.h"
#include <algorithm>
#include <stdlib.h>
extern "C" {
#include "gpu.h"
}

Kosmos kosmos;

namespace {

// ── What the eye knows about the stone around it ────────────────────────────────────────

enum { LOWEST = -900, LOW = LOWEST - 24, HIGH = 48 };             // waves of 2^LOW to 2^HIGH units. LOWEST: the finest step of the eye
struct Now {
    Big eye[3];                                                    // whole steps
    int unit, near, top, from;                                     // one step is 2^unit units; the nearer body; its longest wave, and the shortest one that counts here
    V up, away; double inv, high, away_far, away_high;             // away from the middle of the near body; the other body: the way to its middle, how far, how high above it
    double middle_far;
} now;
Wave waves[HIGH - LOW];
double apart[HIGH - LOW + 1];                                       // the sum of the waves between the first long one and k, at the eye. A large stroke needs only these
double left_high[HIGH - LOW + 1], slope[HIGH - LOW + 1][3], bent[HIGH - LOW + 1][6];      // for wave k: how high the eye is, minus all waves >= k; their slope; their bend, times 2^k
inline int I(int k) { return k - LOW; }

struct Fixed { bool good; Big place[3]; int unit, near; uint32_t seed; double high; V up; double inv; Wave waves[HIGH - LOW]; } fixed;    // the last place with all digits
double exact_seconds;
long exact_times;

void known_around(const Big eye[3], int unit) {                    // fills `now` and the three lists
    memcpy(now.eye, eye, sizeof now.eye);
    now.unit = unit;
    V to[2]; double far[2];
    for (int b = 0; b < 2; b++) { Place d = take(eye, bodies[b].middle); to[b] = number_of(d.p, unit); far[b] = far_of(to[b]); }
    double r0 = ldexp(bodies[0].radius, -unit), r1 = ldexp(bodies[1].radius, -unit);
    now.near = sun_there && fabs(far[1] - r1) < fabs(far[0] - r0);
    const Body &b = bodies[now.near];
    int o = 1 - now.near;
    now.up = way(to[now.near]); now.middle_far = far[now.near]; now.inv = 1 / fmax(far[now.near], 1e-300);
    now.away = way(to[o] * -1); now.away_far = sun_there || o == 0 ? far[o] : 1e300; now.away_high = now.away_far - ldexp(bodies[o].radius, -unit);
    now.top = b.longest;
    now.from = std::max(std::min(unit, b.longest + 1), (int)LOW);
    int first = std::min(unit + FIRST_LONG, b.longest + 1);

    Place p = take(eye, b.from);
    slope[I(now.top + 1)][0] = slope[I(now.top + 1)][1] = slope[I(now.top + 1)][2] = 0;
    memset(bent[I(now.top + 1)], 0, sizeof bent[0]);
    for (int k = now.top; k >= now.from; k--) {
        Wave &w = waves[I(k)];
        const double *f = w.f;
        for (int i = 0; i < 3; i++) { w.c[i] = bits_at(p.p[i], k); w.f[i] = part_below(p.p[i], k); }
        w.v = wave_at(w.c, f, (uint32_t)k + b.salt, height_of(k), &w);
        for (int i = 0; i < 3; i++) slope[I(k)][i] = slope[I(k + 1)][i] + w.g[i];
        for (int i = 0; i < 6; i++) bent[I(k)][i] = bent[I(k + 1)][i] * 0.5 + w.h[i];
    }
    // The height minus the long waves. Near the last exact place only what changed since then has to be added: that is right to a hundredth of a step.
    Place gone = take(eye, fixed.place);
    V d = number_of(gone.p, unit);
    double moved = fmax(fabs(d.x), fmax(fabs(d.y), fabs(d.z)));
    if (!fixed.good || fixed.unit != unit || fixed.near != now.near || fixed.seed != b.salt || moved > 65536) {
        double from = k_now();
        Big high;
        exact(eye, b, std::max(unit - 24, -POINT), &first, 1, &high);
        fixed.good = true; memcpy(fixed.place, eye, sizeof fixed.place); fixed.unit = unit; fixed.near = now.near; fixed.seed = b.salt;
        fixed.high = ::number_of(high, unit); fixed.up = now.up; fixed.inv = now.inv;
        for (int k = first; k <= now.top; k++) fixed.waves[I(k)] = waves[I(k)];
        left_high[I(first)] = fixed.high;
        exact_seconds += k_now() - from; exact_times++;
    } else {
        double all = fixed.high + (2 * dot(fixed.up, d) + dot(d, d) * fixed.inv) / (1 + far_of(fixed.up + d * fixed.inv));
        for (int k = first; k <= now.top; k++) {
            const Wave &a = fixed.waves[I(k)];
            if (moved < ldexp(1.0, k - unit - 18)) all -= a.g[0] * d.x + a.g[1] * d.y + a.g[2] * d.z + ldexp(bend(a.h, d), unit - k);
            else all -= ldexp(waves[I(k)].v - a.v, k - unit);
        }
        left_high[I(first)] = all;
    }
    for (int k = first; k <= now.top; k++) left_high[I(k + 1)] = left_high[I(k)] + ldexp(waves[I(k)].v, k - unit);
    for (int k = first - 1; k >= now.from; k--) left_high[I(k)] = left_high[I(k + 1)] - ldexp(waves[I(k)].v, k - unit);
    now.high = left_high[I(now.top + 1)];
    apart[I(first)] = 0;
    for (int k = first; k <= now.top; k++) apart[I(k + 1)] = apart[I(k)] + ldexp(waves[I(k)].v, k - unit);
    for (int k = first - 1; k >= now.from; k--) apart[I(k)] = apart[I(k + 1)] - ldexp(waves[I(k)].v, k - unit);
}

// ── The strokes ─────────────────────────────────────────────────────────────────────────

// Each stroke is cut into runs of up to 16 straight pieces, and boxes around boxes tell quickly which runs are near. The order of the boxes in memory is the order of the walk
// through them: a box that is missed says where to go on (`skip`). So the chip needs no stack.
struct Run { int stroke, first, many; V from; double lo[3], hi[3]; };          // first: its first point in `points`. from: that point, seen from `seen_from`
struct Box { double lo[3], hi[3]; int skip, run; };                // run: -1 for a box around boxes
std::vector<Run> runs;
std::vector<float> points;                                         // four numbers each: seen from the first one of its run, in radii
std::vector<Box> boxes;
size_t loose;                                                      // boxes at the end that are not in the tree yet
Big seen_from[3]; int seen_unit;                                   // all places of runs and boxes are seen from here, in steps of 2^seen_unit units
bool drawing, moved_strokes;
int copy_now;
uint32_t run_words, box_words, box_count;                          // where the newest copy lies for the chip
struct Capsule { V a, b; double r; bool adds; };
std::vector<Capsule> dirty;                                        // pieces that the tree does not know yet, seen from `seen_from`
// A piece of a stroke that is far larger than what one sees: nearly flat here. high: how deep the eye is inside it (outside, for added stone), minus its waves from the first long
// one on, all worked out together with all digits. to: the way to its middle, or away from it. bend: 1 / how far away its middle is, below 0 for added stone. along: the way of the
// piece, it is straight there. own: its waves are shorter than 2^own units.
struct Large { int run, own; double high; V to; double bend; V along; } larges[BIGS];
int large_count;
int cover = -1; bool cover_adds; double cover_far;                 // the newest run that is larger than 2^80 steps and has the eye deep inside: up to so far away nothing older counts

const Stroke &stroke_of(const Run &r) { return kosmos.strokes[(size_t)r.stroke]; }
int longest_of(const Stroke &s) { return (s.size >> 2) - 1; }       // its surface has all waves that are shorter than its brush is wide

void box_of(Run &r) {
    double radius = stroke_of(r).radius(seen_unit), wide = radius * 1.06;
    double lo[3] = { 1e300, 1e300, 1e300 }, hi[3] = { -1e300, -1e300, -1e300 };
    for (int i = 0; i < r.many; i++) for (int k = 0; k < 3; k++) { double v = points[(size_t)(r.first + i) * 4 + (size_t)k] * radius; lo[k] = fmin(lo[k], v); hi[k] = fmax(hi[k], v); }
    const double f[3] = { r.from.x, r.from.y, r.from.z };
    for (int k = 0; k < 3; k++) { r.lo[k] = f[k] + lo[k] - wide; r.hi[k] = f[k] + hi[k] + wide; }
}
V start_of(const Stroke &s) { Place d = take(s.start, seen_from); return number_of(d.p, seen_unit); }

void build(int *list, int n) {
    int me = (int)boxes.size();
    boxes.push_back({});
    double lo[3] = { 1e300, 1e300, 1e300 }, hi[3] = { -1e300, -1e300, -1e300 };
    for (int i = 0; i < n; i++) for (int k = 0; k < 3; k++) { lo[k] = fmin(lo[k], runs[(size_t)list[i]].lo[k]); hi[k] = fmax(hi[k], runs[(size_t)list[i]].hi[k]); }
    int wide = 0;
    for (int k = 1; k < 3; k++) if (hi[k] - lo[k] > hi[wide] - lo[wide]) wide = k;
    if (n > 1) {
        int half = n / 2;
        std::nth_element(list, list + half, list + n, [&](int a, int b) {
            double x = runs[(size_t)a].lo[wide] + runs[(size_t)a].hi[wide], y = runs[(size_t)b].lo[wide] + runs[(size_t)b].hi[wide];
            return x < y || (x == y && a < b);
        });
        build(list, half);
        build(list + half, n - half);
    }
    Box &b = boxes[(size_t)me];
    memcpy(b.lo, lo, sizeof lo); memcpy(b.hi, hi, sizeof hi);
    b.skip = (int)boxes.size();
    b.run = n == 1 ? list[0] : -1;
}
void build_all() {
    std::vector<int> list(runs.size());
    for (size_t i = 0; i < list.size(); i++) list[i] = (int)i;
    boxes.clear();
    loose = 0;
    if (!list.empty()) build(list.data(), (int)list.size());
}
void see_from(const Big eye[3], int unit) {                        // the strokes seen from another place
    if (!dirty.empty()) {
        Place d = take(seen_from, eye);
        V gone = number_of(d.p, unit);
        double f = ldexp(1.0, seen_unit - unit);
        for (Capsule &c : dirty) { c.a = c.a * f + gone; c.b = c.b * f + gone; c.r *= f; }
    }
    memcpy(seen_from, eye, sizeof seen_from);
    seen_unit = unit;
    int last = -1;
    V start = { 0, 0, 0 };
    double step = 0;
    int at = 0;                                                    // which point of its stroke a run begins with
    for (Run &r : runs) {
        const Stroke &s = stroke_of(r);
        if (r.stroke != last) { start = start_of(s); step = exp2(s.grid() - unit); last = r.stroke; at = 0; }
        const Point &p = s.points[(size_t)at];
        r.from = start + V{ p.at[0] * step, p.at[1] * step, p.at[2] * step };
        at += r.many - 1;
        box_of(r);
    }
    for (size_t i = boxes.size(); i-- > 0;) {
        Box &b = boxes[i];
        if (b.run >= 0) { memcpy(b.lo, runs[(size_t)b.run].lo, sizeof b.lo); memcpy(b.hi, runs[(size_t)b.run].hi, sizeof b.hi); continue; }
        for (int k = 0; k < 3; k++) { b.lo[k] = 1e300; b.hi[k] = -1e300; }
        for (size_t c = i + 1; c < (size_t)b.skip; c = (size_t)boxes[c].skip) for (int k = 0; k < 3; k++) { b.lo[k] = fmin(b.lo[k], boxes[c].lo[k]); b.hi[k] = fmax(b.hi[k], boxes[c].hi[k]); }
    }
    moved_strokes = true;
}

void give_point(int index, float x, float y, float z) {
    (void)index;
    points.push_back(x); points.push_back(y); points.push_back(z); points.push_back(0);
}
// Takes point `i` of the newest stroke into the runs.
bool take_point(int stroke, int i) {
    const Stroke &s = kosmos.strokes[(size_t)stroke];
    const Point &p = s.points[(size_t)i];
    double step = exp2(s.grid() - s.size * 0.25);                    // in radii
    int used = (int)(points.size() / 4);
    if (used + 2 > MOST_POINTS || runs.size() + 1 > MOST_RUNS) return false;
    if (i == 0 || runs.back().many == RUN + 1) {                   // a new run begins with the last point of the one before
        const Point &q = s.points[(size_t)(i ? i - 1 : 0)];
        double units = exp2(s.grid() - seen_unit);
        runs.push_back({ stroke, used, 1, start_of(s) + V{ q.at[0] * units, q.at[1] * units, q.at[2] * units }, {}, {} });
        give_point(used++, 0, 0, 0);
        boxes.push_back({ {}, {}, (int)boxes.size() + 1, (int)runs.size() - 1 });
        loose++;
    }
    Run &r = runs.back();
    if (i) {
        int first = i - r.many;                                    // the point of the stroke that this run began with
        const Point &q = s.points[(size_t)first];
        give_point(used, (float)((p.at[0] - q.at[0]) * step), (float)((p.at[1] - q.at[1]) * step), (float)((p.at[2] - q.at[2]) * step));
        r.many++;
    }
    box_of(r);
    Box &b = boxes.back();
    memcpy(b.lo, r.lo, sizeof b.lo); memcpy(b.hi, r.hi, sizeof b.hi);
    moved_strokes = true;
    return true;
}

inline V point_of(const Run &r, int i, double radius) { const float *p = &points[(size_t)(r.first + i) * 4]; return { p[0] * radius, p[1] * radius, p[2] * radius }; }
double to_piece(V p, V a, V b) {                                   // how far is p from the way from a to b?
    V d = b - a, q = p - a;
    double l = dot(d, d), t = l > 0 ? clamp(dot(q, d) / l, 0, 1) : 0;
    return far_of(q - d * t);
}
double to_run(const Run &r, V p, double radius) {                  // p seen from `seen_from`
    V q = p - r.from;
    if (r.many == 1) return far_of(q);
    double least = 1e300;
    V a = point_of(r, 0, radius);
    for (int i = 1; i < r.many; i++) { V b = point_of(r, i, radius); least = fmin(least, to_piece(q, a, b)); a = b; }
    return least;
}

// ── Asking: what is at this place? ──────────────────────────────────────────────────────

V eye_there() { Place d = take(now.eye, seen_from); return number_of(d.p, seen_unit); }        // the eye, seen from `seen_from`

// Above 0: so high above the stone, roughly. Below 0: inside. p: seen from the eye, in steps. `shortest`: waves shorter than 2^this units are left out. near: runs that could matter.
double height_at(V p, int shortest, const int *near, int many) {
    const Body &b = bodies[now.near];
    double m = fmax(fabs(p.x), fmax(fabs(p.y), fabs(p.z)));
    shortest = std::min(std::max(shortest, now.from), now.top + 1);
    int K = m > 0 ? std::min(std::max(ilogb(m) + 24 + now.unit, shortest), now.top + 1) : shortest;
    const double *g = slope[I(K)];
    double lean = g[0] * p.x + g[1] * p.y + g[2] * p.z + ldexp(bend(bent[I(K)], p), now.unit - K);        // what the long waves do between the eye and there
    double sums[80];                                               // of the waves that are shorter than this one
    double sum = 0;
    int n = 0;
    for (int k = shortest; k < K && n < 79; k++) {
        const Wave &w = waves[I(k)];
        double s = ldexp(1.0, now.unit - k), f[3] = { w.f[0] + p.x * s, w.f[1] + p.y * s, w.f[2] + p.z * s };
        uint32_t c[3];
        for (int i = 0; i < 3; i++) { double q = floor(f[i]); c[i] = w.c[i] + (uint32_t)(int64_t)q; f[i] -= q; }
        sums[n++] = sum;
        sum += ldexp(wave_at(c, f, (uint32_t)k + b.salt, height_of(k), nullptr), k - now.unit);
    }
    sums[n] = sum;
    double high = left_high[I(K)] + (2 * dot(now.up, p) + dot(p, p) * now.inv) / (1 + far_of(now.up + p * now.inv)) - lean - sum;
    if (now.away_far < 1e299) high = fmin(high, far_of(now.away * now.away_far - p) - (now.away_far - now.away_high));
    if (!many) return high;
    V eye = eye_there();
    double f = ldexp(1.0, seen_unit - now.unit);                   // steps of the strokes to steps of the eye
    if (cover >= 0 && m < cover_far) high = cover_adds ? -1e300 : 1e300;
    for (int i = 0; i < many; i++) {
        const Run &r = runs[(size_t)near[i]];
        if (cover >= 0 && m < cover_far && near[i] <= cover) continue;
        const Stroke &s = stroke_of(r);
        double gone[3] = { eye.x + p.x / f, eye.y + p.y / f, eye.z + p.z / f }, beyond = 0;      // how far out of its box?
        for (int k = 0; k < 3; k++) beyond = fmax(beyond, fmax(r.lo[k] - gone[k], gone[k] - r.hi[k]));
        if (beyond > 0 && (!s.adds || beyond * f > high)) continue;
        double radius = s.radius(seen_unit), side = s.adds ? -1 : 1, all = -1e300;
        for (int j = 0; j < large_count; j++) if (larges[j].run == near[i] && m < radius * f * 0.0156) {
            const Large &l = larges[j];
            int k = std::min(K, l.own);
            double across = dot(p, l.to), beside = dot(p, l.along), leans = 0;
            if (k < l.own) leans = lean - (slope[I(l.own)][0] * p.x + slope[I(l.own)][1] * p.y + slope[I(l.own)][2] * p.z + ldexp(bend(bent[I(l.own)], p), now.unit - l.own));
            all = fmax(all, side * (l.high + apart[I(k)] + across - 0.5 * l.bend * (dot(p, p) - across * across - beside * beside) - leans - sums[std::max(0, std::min(n, k - shortest))]));
        }
        if (all == -1e300) all = side * (side * (radius - to_run(r, eye + p * (1 / f), radius)) * f - sums[std::max(0, std::min(n, longest_of(s) - shortest))]);
        high = s.adds ? fmin(high, -all) : fmax(high, all);
    }
    return high;
}

enum { MOST_NEAR = 4096 };
int runs_near(V p, double far, int *out) {                         // whose boxes are not farther than `far` steps from p
    if (boxes.empty()) return 0;
    V q = eye_there() + p * ldexp(1.0, now.unit - seen_unit);
    double wide = ldexp(far, now.unit - seen_unit);
    int n = 0;
    for (size_t i = 0; i < boxes.size();) {
        const Box &b = boxes[i];
        if (b.lo[0] - wide > q.x || b.hi[0] + wide < q.x || b.lo[1] - wide > q.y || b.hi[1] + wide < q.y || b.lo[2] - wide > q.z || b.hi[2] + wide < q.z) { i = (size_t)b.skip; continue; }
        if (b.run >= 0 && n < MOST_NEAR) out[n++] = b.run;
        i++;
    }
    std::sort(out, out + n);
    return n;
}
int runs_far(V d, double far, int *out) {                // that a ray from the eye may meet
    if (boxes.empty()) return 0;
    V q = eye_there();
    double end = ldexp(far, now.unit - seen_unit);
    int n = 0;
    for (size_t i = 0; i < boxes.size();) {
        const Box &b = boxes[i];
        double in = 0, away = end;
        const double o[3] = { q.x, q.y, q.z }, w[3] = { d.x, d.y, d.z };
        for (int k = 0; k < 3; k++) {
            double inv = 1 / (fabs(w[k]) > 1e-12 ? w[k] : 1e-12), x = (b.lo[k] - o[k]) * inv, y = (b.hi[k] - o[k]) * inv;
            in = fmax(in, fmin(x, y)); away = fmin(away, fmax(x, y));
        }
        if (in > away) { i = (size_t)b.skip; continue; }
        if (b.run >= 0 && n < MOST_NEAR) out[n++] = b.run;
        i++;
    }
    std::sort(out, out + n);
    return n;
}

// With all digits: how deep is the eye in this piece of a stroke? The same as `radius - far away`, but right when that is 10^20 times smaller than the radius.
double exact_depth(const Stroke &s, const Point &a, const Point &b, int own, const Big place[3], int unit) {
    int least = std::max(unit - 24, -POINT);
    Big to[3], in_all = big_zero();
    int64_t d[3]; double l = 0, q = 0;
    for (int i = 0; i < 3; i++) {
        d[i] = (int64_t)b.at[i] - a.at[i];
        Big start = s.start[i];
        add_whole(start, (uint64_t)llabs((long long)a.at[i]), s.grid(), a.at[i] < 0);
        to[i] = place[i] - start;
        l += (double)d[i] * (double)d[i]; q += ::number_of(to[i], s.grid()) * (double)d[i];
        in_all = in_all + times_whole(to[i], d[i]);
    }
    if (l > 0 && q >= l) for (int i = 0; i < 3; i++) add_whole(to[i], (uint64_t)llabs((long long)d[i]), s.grid(), d[i] > 0);
    else if (l > 0 && q > 0) for (int i = 0; i < 3; i++) to[i] = to[i] - divided_long(times_whole(in_all, d[i]), (uint64_t)l);
    Big deep = big_of(s.radius(0)) - length_of(to, least), high[2];
    if (s.adds) deep = -deep;
    int stops[2] = { own, std::min(unit + FIRST_LONG, own) };
    exact(place, bodies[now.near], least, stops, 2, high);
    return ::number_of(deep - (high[0] - high[1]), unit);
}
double changed(int own, V d) {                                     // of the waves from the first long one to `own`, since the last exact place
    double all = 0, moved = fmax(fabs(d.x), fmax(fabs(d.y), fabs(d.z)));
    for (int k = std::min(now.unit + FIRST_LONG, now.top + 1); k < own; k++) {
        const Wave &a = fixed.waves[I(k)];
        if (moved < ldexp(1.0, k - now.unit - 18)) all += a.g[0] * d.x + a.g[1] * d.y + a.g[2] * d.z + ldexp(bend(a.h, d), now.unit - k);
        else all += ldexp(waves[I(k)].v - a.v, k - now.unit);
    }
    return all;
}
struct Kept { int run, piece, unit; Big place[3]; double high; V to; double bend; V along; };
std::vector<Kept> kept;                                            // exact depths, seen from the last exact place

void find_larges() {
    large_count = 0; cover = -1;
    if (runs.empty()) return;
    struct Found { double depth; int run, piece; };
    static std::vector<Found> all;
    all.clear();
    V eye = eye_there();
    double f = ldexp(1.0, seen_unit - now.unit);
    for (size_t i = 0; i < boxes.size();) {
        const Box &b = boxes[i];
        double wide = 0;
        for (int k = 0; k < 3; k++) wide = fmax(wide, b.hi[k] - b.lo[k]);
        wide *= 0.05;
        if (wide * f < 0x1p18 * 0.05 || b.lo[0] - wide > eye.x || b.hi[0] + wide < eye.x || b.lo[1] - wide > eye.y || b.hi[1] + wide < eye.y || b.lo[2] - wide > eye.z || b.hi[2] + wide < eye.z) { i = (size_t)b.skip; continue; }
        i++;
        if (b.run < 0) continue;
        const Run &r = runs[(size_t)b.run];
        double radius = stroke_of(r).radius(seen_unit);
        if (radius * f < 0x1p18) continue;
        V q = eye - r.from;
        for (int k = 0; k < std::max(r.many - 1, 1); k++) {
            V a = point_of(r, k, radius), c = r.many > 1 ? point_of(r, k + 1, radius) : a;
            double depth = radius - to_piece(q, a, c);
            if (fabs(depth) < radius * 0.05) all.push_back({ fabs(depth), b.run, k });
            else if (depth > 0 && radius * f > 0x1p80 && b.run >= cover) { cover = b.run; cover_adds = stroke_of(r).adds; cover_far = depth * f * 0.5; }
        }
    }
    size_t n = 0;
    for (const Found &o : all) if (o.run > cover) all[n++] = o;
    all.resize(n);
    std::sort(all.begin(), all.end(), [](const Found &a, const Found &b) { return a.depth < b.depth; });
    if (n > BIGS) n = BIGS;
    std::sort(all.begin(), all.begin() + (long)n, [](const Found &a, const Found &b) { return a.run != b.run ? a.run < b.run : a.piece < b.piece; });
    if (!fixed.good || kept.size() > 64) kept.clear();
    Place gone = take(now.eye, fixed.place);
    V d = number_of(gone.p, now.unit);
    for (size_t i = 0; i < n; i++) {
        const Run &r = runs[(size_t)all[i].run];
        const Stroke &s = stroke_of(r);
        double radius = s.radius(seen_unit), side = s.adds ? -1 : 1;
        V q = eye - r.from, a = point_of(r, all[i].piece, radius), b = r.many > 1 ? point_of(r, all[i].piece + 1, radius) : a, w = b - a, p = q - a;
        double l = dot(w, w), t = l > 0 ? dot(p, w) / l : 0;
        V out = p - w * clamp(t, 0, 1);
        double far = far_of(out);
        Large &g = larges[large_count++];
        g.run = all[i].run; g.own = std::min(longest_of(s), now.top + 1); g.to = out * (-side / far); g.bend = side / (far * f); g.along = t > 0 && t < 1 ? way(w) : V{ 0, 0, 0 };
        if (radius * f < 0x1p36) { g.high = side * (radius - far) * f - apart[I(g.own)]; continue; }
        Kept *k = nullptr;                                          // too far zoomed in for the digits of a number: work it out at the last exact place, and add what changed
        for (Kept &o : kept) if (o.run == all[i].run && o.piece == all[i].piece && o.unit == now.unit && !memcmp(o.place, fixed.place, sizeof o.place)) k = &o;
        if (!k) {
            int first = 0;                                         // which points of its stroke are these?
            for (int j = all[i].run - 1; j >= 0 && runs[(size_t)j].stroke == r.stroke; j--) first += RUN;
            Kept o = { all[i].run, all[i].piece, now.unit, {}, 0, g.to, g.bend, g.along };
            memcpy(o.place, fixed.place, sizeof o.place);
            const Point &x = s.points[(size_t)(first + all[i].piece)], &y = r.many > 1 ? s.points[(size_t)(first + all[i].piece + 1)] : x;
            o.high = exact_depth(s, x, y, g.own, fixed.place, now.unit);
            kept.push_back(o);
            k = &kept.back();
        }
        double across = dot(d, k->to), beside = dot(d, k->along);
        g.high = k->high + across - 0.5 * k->bend * (dot(d, d) - across * across - beside * beside) - changed(g.own, d);
    }
}

int near_runs[MOST_NEAR];
double clear_now() {                                                // how high the eye is above the nearest stone
    double ground = height_at({ 0, 0, 0 }, now.from, nullptr, 0);
    int n = runs_near({ 0, 0, 0 }, fmax(ground, 0) + 1, near_runs);
    return n ? height_at({ 0, 0, 0 }, now.from, near_runs, n) : ground;
}

// How far is the stone in this direction (1 long)? In steps, below 0: nothing up to `most`. pixel: how wide a pixel is there for each step of the way. least_run: only runs before this one count.
double ray(V d, double from, double most, double pixel, int runs_before) {
    int *near = near_runs, n = runs_far(d, most, near);
    while (n && near[n - 1] >= runs_before) n--;
    const double *g = slope[I(std::min(now.unit + FIRST_LONG, now.top + 1))];       // how fast does it come nearer to the ground, by the long waves? The others are steeper by 0.5 at most
    double falls = fmax(dot(V{ g[0], g[1], g[2] } - now.up, d), 0) + 0.5;
    if (n) falls = 1.4 + sqrt(g[0] * g[0] + g[1] * g[1] + g[2] * g[2]);
    double t = from;
    for (int i = 0; i < 1000 && t < most; i++) {
        double fine = fmax(t * pixel, 1);
        double high = height_at(d * t, ilogb(fine) + 1 + now.unit, near, n);
        if (high < 0.5 * fine) return t;
        t += fmax(high / (t < 0x1p17 ? falls : fmax(falls, 1.5)), 0.5 * fine);
    }
    return -1;
}

// ── What the chip gets for a picture ────────────────────────────────────────────────────

struct Window {                                                    // the same as in shaders/common.glsl
    uint32_t lo[4], hi[4], top[4];
    float rest[4], up[4], away[4], body[4];
    uint32_t into[4];
    float waves[TABLE * 3][4];
};
struct Here {
    int32_t eyes[WINDOWS][4], count[4], strokes[4], salt[4];
    uint32_t root[4];
    float ball[2][4], point[2][4], light[4], eye_seen[4];
    int32_t memory[4];
    float dirty[DIRTY * 2][4], larges[BIGS * 4][4], more[BIGS][4];
    Window windows[WINDOWS];
};
struct Where { double gone[3], scale, up[3], clear, high, sun[3], pixels[2], away[3], lights[2]; int32_t unit, near, windows, dirty, strokes, large; };      // the same as in src/phone.goose
struct Share { int32_t epoch, keep, sweep_from, sweep; double exposure, starlight, brightness, tiles; };

inline float small(double v) { return (float)clamp(v, -1e30, 1e30); }       // what lies beyond that is endlessly far for the chip
inline void put(float to[4], V v, double w) { to[0] = small(v.x); to[1] = small(v.y); to[2] = small(v.z); to[3] = small(w); }
struct Corner { Big p[3]; };

size_t points_sent;                                                 // so many of them the chip has already. They never change
void write_strokes() {                                              // a new copy for the chip. The last ones may still be in use
    uint8_t *to_points = k_mapped(15);
    if (to_points && points_sent < points.size()) { memcpy(to_points + points_sent * 4, &points[points_sent], (points.size() - points_sent) * 4); points_sent = points.size(); }
    if (!moved_strokes) return;
    uint32_t *all = (uint32_t *)k_mapped(14);
    if (!all) return;
    moved_strokes = false;
    copy_now = (copy_now + 1) % COPIES;
    const uint32_t part = MOST_RUNS * 2 + MOST_RUNS * 4;             // two words of four for a run, two for a box
    run_words = (uint32_t)copy_now * part; box_words = run_words + MOST_RUNS * 2; box_count = (uint32_t)std::min(boxes.size(), (size_t)MOST_RUNS * 2);
    auto window_for = [](double most) { return most > 0x1p40 ? (ilogb(most) - 24) / STEP : 0; };          // so that no number gets too large
    uint32_t *to = all + run_words * 4;
    for (size_t i = 0; i < runs.size(); i++, to += 8) {
        const Run &r = runs[i];
        const Stroke &s = stroke_of(r);
        double radius = s.radius(seen_unit);
        int w = window_for(fmax(radius, fmax(fabs(r.from.x), fmax(fabs(r.from.y), fabs(r.from.z)))));
        float f[4];
        put(f, r.from * ldexp(1.0, -STEP * w), ldexp(radius, -STEP * w));
        memcpy(to, f, 16);
        to[4] = (uint32_t)r.first; to[5] = (uint32_t)r.many | (s.adds ? 256u : 0) | (uint32_t)w << 16; to[6] = (uint32_t)(longest_of(s) - seen_unit); to[7] = 0;
    }
    to = all + box_words * 4;
    for (size_t i = 0; i < box_count; i++, to += 8) {
        const Box &b = boxes[i];
        double m = 0;
        for (int k = 0; k < 3; k++) m = fmax(m, fmax(fabs(b.lo[k]), fabs(b.hi[k])));
        int w = window_for(m);
        double f = ldexp(1.0, -STEP * w);
        float lo[3] = { (float)(b.lo[0] * f), (float)(b.lo[1] * f), (float)(b.lo[2] * f) }, hi[3] = { (float)(b.hi[0] * f), (float)(b.hi[1] * f), (float)(b.hi[2] * f) };
        memcpy(to, lo, 12); memcpy(to + 4, hi, 12);
        to[3] = (uint32_t)b.skip | (uint32_t)w << 24; to[7] = b.run < 0 ? 0x7fffffffu : (uint32_t)b.run;
    }
}

const double SUNLIGHT = 2.2, SUN_BRIGHT = 1.0e5;                     // light that a white wall in the sun sends back, and the face of the sun itself, on the same scale
Big before[3]; int unit_before; bool begun;
int most_windows_seen;

double lights[2];                                                   // of the near and the other ball in one pixel, if they are smaller than that
void write_windows(Here *h, double pixel, double exposure) {
    const int unit = now.unit;
    int many = 0;
    if (unit < 40) while (unit + STEP * many < 20) many++;           // the last window has the whole root in one of its cells
    if (unit < 40) many++;
    if (many > WINDOWS) many = WINDOWS;
    const Body &near = bodies[now.near], &far = bodies[1 - now.near];
    double hull = near.radius * 1.0018, all_of_it = now.middle_far + ldexp(hull, -unit);
    int last_near = many - 1;
    for (int j = many - 1; j >= 0; j--) if (all_of_it < ldexp(1.4, 30 + STEP * j)) last_near = j;
    if (!kosmos.size) last_near = 0;                                // the check and walk mode of Stage 0: one window over the whole moon
    bool near_small = ldexp(near.radius, -unit) < 1.2 * pixel * now.middle_far, far_small = !sun_there || far.radius * ldexp(1.0, -unit) < 1.2 * pixel * now.away_far;
    Big corner[3], next[3];
    auto corner_of = [&](int j, Big c[3]) {
        int e = unit + STEP * j;
        for (int i = 0; i < 3; i++) {
            if (!j && !kosmos.size) { c[i] = big_of(0x1p49); continue; }
            c[i] = floor_to(now.eye[i], e + 30);
            add_whole(c[i], part_below(now.eye[i], e + 30) < 0.5 ? 2 : 1, e + 30, true);
        }
    };
    corner_of(0, corner);
    for (int j = 0; j < many; j++) {
        int e = unit + STEP * j;
        Window &w = h->windows[j];
        Place in = take(now.eye, corner), a = take(corner, near.from);
        for (int i = 0; i < 3; i++) {
            h->eyes[j][i] = (int32_t)bits_at(in.p[i], e);
            w.rest[i] = j ? (float)part_below(now.eye[i], e) : 0.0f;
            w.lo[i] = bits_at(a.p[i], e); w.hi[i] = bits_at(a.p[i], e + 32); w.top[i] = bits_at(a.p[i], e + 64);
        }
        h->eyes[j][3] = e;
        double f = ldexp(1.0, -STEP * j);                           // steps of the eye to steps of this window
        put(w.up, now.up, now.inv / f);
        put(w.away, now.away, sun_there || now.near ? 1 / (now.away_far * f) : 0);
        w.body[0] = small(now.high * f); w.body[1] = small(sun_there || now.near ? now.away_high * f : 1e30); w.body[2] = (float)(near.longest - e); w.body[3] = (float)(far.longest - e);
        for (int m = 0; m < TABLE; m++) {
            int k = std::min(e + FIRST_LONG + m, now.top + 1);
            const double *g = slope[I(k)], *b2 = bent[I(k)];
            double s = ldexp(1.0, -(k - e));
            float *t = w.waves[m * 3];
            t[0] = (float)g[0]; t[1] = (float)g[1]; t[2] = (float)g[2]; t[3] = small(left_high[I(k)] * f);
            for (int i = 0; i < 6; i++) t[4 + i] = (float)(b2[i] * s);
            t[10] = 0; t[11] = small(apart[I(k)] * f);
        }
        if (j + 1 < many) {
            corner_of(j + 1, next);
            Place d = take(corner, next);
            for (int i = 0; i < 3; i++) w.into[i] = bits_at(d.p[i], e + STEP);
            memcpy(corner, next, sizeof corner);
        } else for (int i = 0; i < 3; i++) h->root[i] = bits_at(-corner[i], e);
    }
    h->root[3] = many ? (uint32_t)(ROOT_SIZE - (unit + STEP * (many - 1))) : 0;
    h->count[0] = many; h->count[1] = many ? last_near : -1; h->count[2] = far_small ? h->count[1] : many - 1;
    most_windows_seen = many;
    double high = now.middle_far * ldexp(1.0, unit), s;
    s = hull / fmax(high, 1); put(h->ball[0], now.up * -1, near_small ? -1 : s >= 1 || !kosmos.size ? 2 : s * s * 1.0004);
    s = far.radius * 1.01 / fmax(ldexp(now.away_far, unit), 1); put(h->ball[1], now.away, far_small ? -1 : s >= 1 ? 2 : s * s);
    // What is smaller than a pixel is one point of light: as much as reaches the eye from all of it.
    auto light_of = [&](int b, V to, double far_away) {
        double wide = ldexp(bodies[b].radius, -unit) / (pixel * far_away), cover = M_PI * wide * wide;
        if (b) return SUN_BRIGHT * cover;
        V sun = way(number_of(take(bodies[1].middle, bodies[0].middle).p, 20));
        double a = acos(clamp(-dot(sun, to), -1, 1));               // how much of its lit side one sees
        return 0.5 * SUNLIGHT * (2 / 3.0) * (sin(a) + (M_PI - a) * cos(a)) / M_PI * cover;
    };
    lights[0] = near_small && kosmos.size ? light_of(now.near, now.up * -1, now.middle_far) : 0;
    lights[1] = far_small && sun_there ? light_of(1 - now.near, now.away, now.away_far) : 0;
    put(h->point[0], now.up * -1, lights[0] * exposure); put(h->point[1], now.away, lights[1] * exposure);          // as the eye sees it: from very far away, light alone is too small a number for the chip
    h->salt[0] = (int32_t)near.salt; h->salt[1] = (int32_t)far.salt; h->salt[2] = now.near; h->salt[3] = 0;
}

}   // namespace

// ── For Goose ───────────────────────────────────────────────────────────────────────────

extern "C" {

// A new kosmos, or (free: false) the still moon of Stage 0 with one window over all of it. sun: the way to it. Its distance is that of the real one.
void k_deep_new(uint32_t seed, bool free, double x, double y, double z) {
    kosmos.strokes.clear();
    kosmos.seed = seed; kosmos.size = free ? 1 : 0;
    all_new();
    Body &moon = bodies[0], &sun = bodies[1];
    V to = way({ x, y, z }) * 306376438600000.0;
    for (int i = 0; i < 3; i++) {
        moon.from[i] = big_of(0x1p49); moon.middle[i] = big_of(0x1p49 + 0x1p31);
        sun.from[i] = big_zero(); sun.middle[i] = floor_to(moon.middle[i] + big_of(i == 0 ? to.x : i == 1 ? to.y : to.z), 20);
    }
    moon.radius = 1945600000.0; moon.longest = 27; moon.salt = seed;
    sun.radius = 1425408000000.0; sun.longest = 33; sun.salt = seed + 4096;
    sun_there = free;
}
int64_t k_here_bytes(void) { return (int64_t)sizeof(Here); }
int64_t k_stroke_bytes(void) { return (int64_t)16 * COPIES * MOST_RUNS * 6; }
int64_t k_point_bytes(void) { return (int64_t)16 * MOST_POINTS; }
void k_deep_opened(void) { points_sent = 0; moved_strokes = true; begun = false; }        // the chip has just been opened: it knows nothing yet
bool k_eye_free(void) { return kosmos.size > 0; }
// Units from the middle of the moon. For Stage 0, and to begin.
void k_eye_set(double x, double y, double z) {
    const double v[3] = { x, y, z };
    for (int i = 0; i < 3; i++) { kosmos.eye[i] = bodies[0].middle[i]; add_number(kosmos.eye[i], v[i], 0); }
    kosmos.unit = 0;
}
void k_eye_move(double x, double y, double z) {                     // in steps
    const double v[3] = { x, y, z };
    for (int i = 0; i < 3; i++) add_number(kosmos.eye[i], v[i], kosmos.unit);
}
double k_step(int32_t to) { return ldexp(1.0, kosmos.unit - to); }   // how large a step is, in 2^to units
int32_t k_unit(void) { return kosmos.unit; }

// Everything around the eye for one picture, into place `slot` of the chip's memory. pixel: how wide a pixel is, one step before the eye.
void k_here(int32_t slot, double pixel, const Share *share, Where *out) {
    Big eye[3];
    int unit = kosmos.unit;
    for (int go = 0; go < 6; go++) {
        for (int i = 0; i < 3; i++) eye[i] = kosmos.size ? floor_to(kosmos.eye[i], unit) : floor_to(kosmos.eye[i], 0);
        known_around(eye, unit);
        if (!kosmos.size) break;
        if (seen_unit != unit || !runs.size()) see_from(eye, unit);
        find_larges();
        double clear = fmax(fabs(clear_now()), 1);                  // the nearest stone should be 3,000 to 23,000 steps away: then a pixel there is some steps wide
        int by = 0;
        if (clear > 0x1p14 * 1.42) by = (int)ceil((log2(clear) - 13.5) / 2) * 2; else if (clear < 0x1p11 * 1.42) by = -2 * (int)ceil((12.5 - log2(clear)) / 2);
        if (begun) by = std::max(by, -4);
        if (unit + by < LOWEST) by = LOWEST - unit;
        if (unit + by > 280) by = 280 - unit;
        if (!by) break;
        unit += by;
    }
    if (!kosmos.size && !runs.empty()) see_from(eye, unit);
    kosmos.unit = unit;
    Place far = take(eye, seen_from);
    V d = number_of(far.p, unit);
    if (!runs.empty() && (seen_unit != unit || fabs(d.x) + fabs(d.y) + fabs(d.z) > 32768)) see_from(eye, unit);
    find_larges();
    write_strokes();

    Here *h = (Here *)k_mapped(7);
    if (h) {
        h += slot;
        write_windows(h, pixel, share->exposure);
        V from = eye_there();
        put(h->eye_seen, from, 0);
        size_t n = std::min(dirty.size(), (size_t)DIRTY);
        for (size_t i = 0; i < n; i++) { put(h->dirty[2 * i], dirty[i].a - from, dirty[i].r); put(h->dirty[2 * i + 1], dirty[i].b - from, dirty[i].adds ? 1 : 0); }
        for (int i = 0; i < large_count; i++) {
            const Large &l = larges[i];
            const double *g = slope[I(l.own)], *b2 = bent[I(l.own)], f = ldexp(1.0, now.unit - l.own);       // the waves it does not have, taken out of what the chip takes away
            put(h->larges[4 * i], l.to + V{ g[0], g[1], g[2] }, l.high);
            put(h->larges[4 * i + 1], l.to, l.bend);
            put(h->larges[4 * i + 2], l.along, l.own - now.unit);
            put(h->larges[4 * i + 3], { b2[0] * f, b2[1] * f, b2[2] * f }, 0);
            const int id = l.run + 1; memcpy(&h->larges[4 * i + 3][3], &id, 4);
            float *more = h->more[i]; more[0] = (float)(b2[3] * f); more[1] = (float)(b2[4] * f); more[2] = (float)(b2[5] * f); more[3] = 0;
        }
        for (int i = large_count; i < BIGS; i++) memset(h->larges[4 * i + 3], 0, 16);
        h->salt[3] = cover + 1; h->eye_seen[3] = cover >= 0 ? (float)log2(cover_far) : 0; h->more[0][3] = cover_adds;
        h->strokes[0] = (int32_t)n; h->strokes[1] = (int32_t)run_words; h->strokes[2] = (int32_t)box_words; h->strokes[3] = (int32_t)box_count;
        h->memory[0] = share->epoch; h->memory[1] = share->keep; h->memory[2] = share->sweep_from; h->memory[3] = share->sweep;
        h->light[0] = small(share->exposure); h->light[1] = (float)share->starlight; h->light[2] = (float)share->tiles; h->light[3] = (float)share->brightness;
        dirty.erase(dirty.begin(), dirty.begin() + (long)n);
        out->dirty = (int32_t)n;
    }
    if (!begun) { memcpy(before, eye, sizeof before); unit_before = unit; }
    begun = true;
    Place gone = take(before, eye);
    V g = number_of(gone.p, unit);
    out->gone[0] = g.x; out->gone[1] = g.y; out->gone[2] = g.z;
    out->scale = ldexp(1.0, unit_before - unit);
    memcpy(before, eye, sizeof before); unit_before = unit;
    out->up[0] = now.up.x; out->up[1] = now.up.y; out->up[2] = now.up.z;
    out->clear = clear_now(); out->high = now.high;
    V sun = way(number_of(take(bodies[1].middle, bodies[0].middle).p, 20));
    out->sun[0] = sun.x; out->sun[1] = sun.y; out->sun[2] = sun.z;
    out->pixels[0] = ldexp(bodies[0].radius, -unit) / (pixel * (now.near ? now.away_far : now.middle_far));
    out->pixels[1] = sun_there ? ldexp(bodies[1].radius, -unit) / (pixel * (now.near ? now.middle_far : now.away_far)) : 0;
    out->away[0] = now.away.x; out->away[1] = now.away.y; out->away[2] = now.away.z; out->lights[0] = lights[0]; out->lights[1] = lights[1];
    out->unit = unit; out->near = now.near; out->windows = most_windows_seen; out->strokes = (int32_t)kosmos.strokes.size(); out->large = large_count;
}

// These ask about the stone around the eye of the last picture. All ways are in its steps.
double k_height(double x, double y, double z) {
    V p = { x, y, z };
    double ground = height_at(p, now.from, nullptr, 0);
    int n = runs_near(p, fmax(ground, 0) + 1, near_runs);
    return n ? height_at(p, now.from, near_runs, n) : ground;
}
double k_ray(double x, double y, double z, double from, double most, double pixel, bool without_stroke) {
    int before_run = without_stroke && drawing && !runs.empty() ? (int)runs.size() : 1 << 30;
    if (without_stroke && drawing) while (before_run > 0 && runs[(size_t)before_run - 1].stroke == (int)kosmos.strokes.size() - 1) before_run--;
    return ray(way({ x, y, z }), from, most, pixel, before_run);
}

// The hand. radius in steps; the points are places seen from the eye of the last picture.
void k_stroke_begin(bool adds, double radius) {
    if (drawing || !(radius > 0)) return;
    Stroke s;
    s.adds = adds; s.size = (int)lround((log2(radius) + now.unit) * 4);
    for (int i = 0; i < 3; i++) s.start[i] = big_zero();
    kosmos.strokes.push_back(s);
    drawing = true;
}
bool k_stroke_to(double x, double y, double z) {                    // true: this point is new enough to count
    if (!drawing) return false;
    Stroke &s = kosmos.strokes.back();
    const double v[3] = { x, y, z };
    Point p = { { 0, 0, 0 } };
    if (s.points.empty()) {
        for (int i = 0; i < 3; i++) {                              // to the nearest point of its grid
            Big b = now.eye[i];
            add_number(b, v[i], now.unit);
            add_whole(b, 1, s.grid() - 1, false);
            s.start[i] = floor_to(b, s.grid());
        }
    } else {
        Place from = take(now.eye, s.start);
        double far = 0;
        const Point &last = s.points.back();
        for (int i = 0; i < 3; i++) {
            double at = ::number_of(from.p[i], s.grid()) + v[i] * ldexp(1.0, now.unit - s.grid());
            if (!(fabs(at) < 2e9)) return false;
            p.at[i] = (int32_t)lround(at);
            far += ((double)p.at[i] - last.at[i]) * ((double)p.at[i] - last.at[i]);
        }
        if (sqrt(far) < 0.45 * s.radius(s.grid())) return false;
    }
    s.points.push_back(p);
    if (s.points.size() == 1 && runs.empty()) { memcpy(seen_from, now.eye, sizeof seen_from); seen_unit = now.unit; }
    if (!take_point((int)kosmos.strokes.size() - 1, (int)s.points.size() - 1)) { s.points.pop_back(); if (s.points.empty()) { kosmos.strokes.pop_back(); drawing = false; } return false; }
    const Run &r = runs.back();
    double radius = s.radius(seen_unit);
    V b = r.from + point_of(r, r.many - 1, radius), a = r.many > 1 ? r.from + point_of(r, r.many - 2, radius) : b;
    dirty.push_back({ a, b, radius, s.adds });
    return true;
}
void k_stroke_end(void) {
    if (!drawing) return;
    drawing = false;
    if (kosmos.strokes.back().points.empty()) { kosmos.strokes.pop_back(); return; }
    remember(kosmos.strokes.back());
    if (loose > 48) { build_all(); moved_strokes = true; }
}
int32_t k_strokes(void) { return (int32_t)kosmos.strokes.size(); }
int32_t k_waiting(void) { return (int32_t)dirty.size(); }            // pieces that the tree does not know yet

void k_look_keep(const double *v, double size) { memcpy(&kosmos.look, v, sizeof kosmos.look); if (kosmos.size) kosmos.size = size; }
double k_look_kept(double *v) { memcpy(v, &kosmos.look, sizeof kosmos.look); return kosmos.size; }
// For tests: seconds for one exact height, and how far the quick way is off from it now, in steps.
double k_exact_seconds(void) { return exact_times ? exact_seconds / (double)exact_times : 0; }
double k_exact_error(void) {
    Big all;
    int first = std::min(now.unit + FIRST_LONG, now.top + 1);
    exact(now.eye, bodies[now.near], std::max(now.unit - 24, -POINT), &first, 1, &all);
    return fabs(::number_of(all, now.unit) - left_high[I(first)]);
}
}

void all_new() {
    bodies[0].salt = kosmos.seed; bodies[1].salt = kosmos.seed + 4096;
    points_sent = 0;
    runs.clear(); points.clear(); boxes.clear(); dirty.clear(); kept.clear();
    loose = 0; drawing = false; moved_strokes = true; fixed.good = false; begun = false;
    large_count = 0;
    memcpy(seen_from, kosmos.eye, sizeof seen_from);
    seen_unit = kosmos.unit;
    for (size_t s = 0; s < kosmos.strokes.size(); s++) for (size_t i = 0; i < kosmos.strokes[s].points.size(); i++) take_point((int)s, (int)i);
    build_all();
}
