// Stage 1: places with 256 bits, and the rule of the stone worked out exactly around the eye. See place.h.
// Why C++: these are tight loops over whole numbers with many words, 120 times a second. A picture costs about 30 us here.
// The graphics chip has only fractions with 7 digits. So everything that needs more digits is worked out here once for each picture, as seen from the eye: how high it is above
// the ground, and how the long waves lean there. The shaders add what is near. So the stone is as exact at the size of an atom as at the size of a hill.
#include "whole.h"

namespace {
// ── The rule: a ball with waves on it, each half as long as the one before (shaders/relief.glsl) ──
enum { LONGEST = UNIT0 + 27, FLAT = UNIT0 + 22, CUBE = UNIT0 + 32, ALL = LONGEST + 2 };
const double RADIUS = 1945600000.0, SUN_RADIUS = 6.96e8, SUN_FAR = 1.5e11;      // in units of Stage 0: 950 km; in metres
At middle, corner, sun_middle;
I4 radius_of[2];
double sun_way[3];
bool ready = false;
void prepare() {
    if (ready) return;
    ready = true;
    // The cube of the planet lies at the digits 1, 2, 1, 2 ... of the tree, so it is near the middle of every larger cube.
    for (int i = 0; i < 3; i++) {
        corner.v[i] = {{0, 0, 0, 0}};
        for (int b = CUBE, k = 0; b < 256; b += 2, k++) corner.v[i].d[b >> 6] |= (u64)(k % 2 ? 2 : 1) << (b & 63);
        middle.v[i] = corner.v[i];
        middle.v[i].d[(CUBE - 1) >> 6] |= 1ull << ((CUBE - 1) & 63);
    }
    radius_of[0] = whole(RADIUS, UNIT0); radius_of[1] = whole(SUN_RADIUS, STEP);
    // Where Stage 0 has its sun, seen from the place where one begins.
    double up[3] = {0.3, 0.8, 0.52}, side[3] = {-0.8, 0.3, 0}, ahead[3];
    double n = sqrt(dot(up, up)), m = sqrt(dot(side, side));
    for (int i = 0; i < 3; i++) { up[i] /= n; side[i] /= m; }
    for (int i = 0; i < 3; i++) ahead[i] = up[(i + 1) % 3] * side[(i + 2) % 3] - up[(i + 2) % 3] * side[(i + 1) % 3];
    for (int i = 0; i < 3; i++) sun_way[i] = up[i] * 0.22 + side[i] * 0.85 + ahead[i] * 0.3;
    n = sqrt(dot(sun_way, sun_way));
    double away[3];
    for (int i = 0; i < 3; i++) { sun_way[i] /= n; away[i] = sun_way[i] * SUN_FAR; }
    sun_middle = middle + steps(away, STEP);
}
u32 chance_of(u32 x, u32 y, u32 z, u32 k) {                            // the same whole numbers as `chance` in relief.glsl
    u32 h = x * 0x8da6b343u ^ y * 0xd8163841u ^ z * 0xcb1ab31fu ^ k * 0x9e3779b9u;
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 13;
    return h & 0xffff;
}
double steepness(int k) { return k >= FLAT ? 0.012 : 0.05; }
u32 start_number = 0;                                                 // another number: other hills. 0: the stone of Stage 0
u32 seed_of(int k) { return (u32)(k - UNIT0) + start_number * 256; }

// One wave of 2^k steps at a place that is counted from the corner of the planet's cube: its slope, and its height as a fraction.
double wave(const At &r, int k, double slope[3], double corners[8] = nullptr) {
    u32 c[3];
    double f[3], u[3], du[3], v[8];
    for (int i = 0; i < 3; i++) {
        c[i] = (u32)bits(r.v[i].d, 4, k);
        f[i] = ldexp((double)(bits(r.v[i].d, 4, k - 64) >> 11), -53);
        u[i] = f[i] * f[i] * (3 - 2 * f[i]); du[i] = 6 * f[i] * (1 - f[i]);
    }
    for (int i = 0; i < 8; i++) v[i] = chance_of(c[0] + (i & 1), c[1] + (i >> 1 & 1), c[2] + (i >> 2), seed_of(k));
    if (corners) memcpy(corners, v, sizeof v);
    const double to = 2.0 / 65535;
    double x[4], y[2];
    for (int i = 0; i < 4; i++) x[i] = v[2 * i] + (v[2 * i + 1] - v[2 * i]) * u[0];
    for (int i = 0; i < 2; i++) y[i] = x[2 * i] + (x[2 * i + 1] - x[2 * i]) * u[1];
    double s = steepness(k);
    if (slope) {
        double a = v[1] - v[0], b = v[3] - v[2], d = v[5] - v[4], e = v[7] - v[6], low = a + (b - a) * u[1], high = d + (e - d) * u[1];
        slope[0] += du[0] * (low + (high - low) * u[2]) * to * s;
        slope[1] += du[1] * (x[1] - x[0] + (x[3] - x[2] - x[1] + x[0]) * u[2]) * to * s;
        slope[2] += du[2] * (y[1] - y[0]) * to * s;
    }
    return ldexp(((y[0] + (y[1] - y[0]) * u[2]) * to - 1) * s, k);
}
I4 part_of(const I4 &a, const I4 &b) { I8 p = times(a, b); return {{p.d[3], p.d[4], p.d[5], p.d[6]}}; }      // of numbers with 192 bits behind the point
I4 between(const I4 &a, const I4 &b, const I4 &u) { I4 d = b - a; return below_zero(d) ? a - part_of(-d, u) : a + part_of(d, u); }
// Its height, exact to one step, however long the wave is.
I4 wave_exact(const At &r, int k, const double corners[8]) {
    I4 u[3], v[8];
    for (int i = 0; i < 3; i++) {
        I4 f;
        for (int j = 0; j < 3; j++) f.d[j] = bits(r.v[i].d, 4, k - 192 + 64 * j);
        f.d[3] = 0;
        I4 left = I4{{0, 0, 0, 3}} - f - f;
        u[i] = part_of(part_of(f, f), left);
    }
    for (int i = 0; i < 8; i++) v[i] = {{0, 0, 0, (u64)corners[i]}};
    for (int i = 0; i < 4; i++) v[i] = between(v[2 * i], v[2 * i + 1], u[0]);
    for (int i = 0; i < 2; i++) v[i] = between(v[2 * i], v[2 * i + 1], u[1]);
    I4 h = between(v[0], v[1], u[2]);
    h = h + h - I4{{0, 0, 0, 65535}};                                 // -65535 to 65535. The rest of the way: times 0.05 / 65535, or 0.012 / 65535
    bool flat = k >= FLAT, minus = below_zero(h);
    h = size_of(h);
    if (flat) h = h + h + h;
    h = down_by(h, 192 - k);
    u64 by = flat ? 65535ull * 250 : 65535ull * 20;
    u128 rest = 0;
    for (int i = 3; i >= 0; i--) { rest = rest << 64 | h.d[i]; h.d[i] = (u64)(rest / by); rest %= by; }
    return minus ? -h : h;
}

// Everything about one place: what all waves of 2^k steps and longer are there together.
struct Around {
    Place place; int finest;
    At rule;
    I4 smooth, sum[ALL];                                             // height above the smooth ball; [k]: height of the waves from k on
    double slope[ALL][3], out[3], away;                               // out: from the middle of the planet; away: how far that is, in its radii
};
Around known[2];                                                      // the last two places
int newest = 0;
const Around &around(const Place *p, int finest) {
    prepare();
    finest = finest < 4 ? 4 : finest > ALL - 2 ? ALL - 2 : finest;             // far out in space there are no waves of that size, and no place for them in the tables
    for (int i = 0; i < 2; i++) if (known[i].finest == finest && !memcmp(&known[i].place, p, sizeof *p)) { newest = i; return known[i]; }
    newest = 1 - newest;
    Around &a = known[newest];
    a.place = *p; a.finest = finest;
    At here = at(p);
    a.rule = here - corner;
    At from = here - middle;
    a.smooth = far(from) - radius_of[0];
    fraction(a.out, from, UNIT0);
    double n = sqrt(dot(a.out, a.out));
    a.away = n / RADIUS;
    for (int i = 0; i < 3; i++) a.out[i] = n > 0 ? a.out[i] / n : i == 1;
    a.sum[ALL - 1] = {{0, 0, 0, 0}};
    memset(a.slope[ALL - 1], 0, sizeof a.slope[0]);
    for (int k = LONGEST; k > finest; k--) {
        double corners[8];
        memcpy(a.slope[k], a.slope[k + 1], sizeof a.slope[0]);
        double h = wave(a.rule, k, a.slope[k], corners);
        a.sum[k] = a.sum[k + 1] + (k - finest > 38 ? wave_exact(a.rule, k, corners) : whole(h, 0));
    }
    return a;
}

// ── Strokes: stone that a hand added or carved away. Each is a line with a thickness; its surface has the small waves of the stone ──
struct Piece { int kind; double radius_bit; At a, b, line; I4 radius; double length; };      // length: in radii
Piece pieces[PIECES];
int many = 0;
double most_reach = 1;
// 16 pieces one after the other are mostly near each other: a ball around them all tells quickly that none of them matters here.
struct Group { At at; double reach, thickest; };                        // all in steps: so far from `at` they reach; the thickness of the thickest
Group groups[PIECES / 16];
uint8_t nothing[PIECE_RINGS][PIECES / 16];                             // this ring of the graphics chip already knows that the group is too small to be seen
double apart(const At &a, const At &b) { double v[3]; fraction(v, a - b, 0); return sqrt(dot(v, v)); }
void to_group(int id) {
    const Piece &p = pieces[id];
    Group &g = groups[id / 16];
    double thick = exp2(p.radius_bit);
    if (id % 16 == 0) g = {p.a, 0, 0};
    g.reach = fmax(g.reach, fmax(apart(p.a, g.at), apart(p.b, g.at)) + 1.15 * thick);
    g.thickest = fmax(g.thickest, thick);
    for (auto &ring : nothing) ring[id / 16] = 0;
}
bool out_of_reach(const Piece &p, const At &here, double high) { double thick = exp2(p.radius_bit); return apart(here, p.a) - (p.length + 1.15) * thick > high; }
int rough_of(const Piece &p) { return (int)floor(p.radius_bit) - 1; }
int unit_of(const Piece &p) { return (int)floor(p.radius_bit); }

struct Seen { double to_eye[3], high, axis[3], length, along, over, away; I4 exact; };      // in units of 2^unit_of steps. along: where on the line the nearest point is; over: so far beyond that end the eye is (below 0: before the first one); exact: `high` in whole steps
void see_piece(Seen &s, const Piece &p, const Place *eye, double needed) {      // needed: how exact `high` has to be, in steps
    int unit = unit_of(p);
    At v = at(eye) - p.a;
    double w[3], l[3];
    fraction(w, v, unit); fraction(l, p.line, unit);
    s.length = sqrt(dot(l, l));
    for (int i = 0; i < 3; i++) s.axis[i] = s.length > 0 ? l[i] / s.length : 0;
    double raw = dot(w, s.axis);
    s.along = fmin(fmax(raw, 0), s.length); s.over = raw - s.along;
    double from[3];
    for (int i = 0; i < 3; i++) from[i] = w[i] - s.axis[i] * s.along;
    s.away = sqrt(dot(from, from));
    double thick = exp2(p.radius_bit - unit);
    s.high = s.away - thick;
    s.exact = whole(s.high, unit);
    if (ldexp(fmax(s.away, fmax(s.length, sqrt(dot(w, w)))), unit - 48) > needed && s.high < 0.25 * thick) {      // the numbers have too few digits for this: do it with whole ones
        At here = v;
        if (s.length > 0) {
            I8 up = {{0}}, down = {{0}}, minus = {{0}};
            for (int i = 0; i < 3; i++) {
                add_to(below_zero(v.v[i]) != below_zero(p.line.v[i]) ? minus : up, times(size_of(v.v[i]), size_of(p.line.v[i])));
                add_to(down, times(size_of(p.line.v[i]), size_of(p.line.v[i])));
            }
            take_from(up, minus);
            if (!(up.d[7] >> 63)) {                                   // how far along the line, as a part of 2^128. Both numbers are cut to 256 bits: that is exact enough
                int t = top_of(down.d, 8);
                int cut = t > 250 ? t - 250 : 0;
                I4 d, q;
                for (int i = 0; i < 4; i++) d.d[i] = bits(down.d, 8, cut + 64 * i);
                I8 n;
                for (int i = 0; i < 8; i++) n.d[i] = bits(up.d, 8, cut + 64 * i - 128);
                q = divided(n, d);
                if (q.d[2] | q.d[3]) q = {{0, 0, 1, 0}};
                for (int i = 0; i < 3; i++) {
                    I8 m = times(size_of(p.line.v[i]), q);
                    I4 part = {{m.d[2], m.d[3], m.d[4], m.d[5]}};
                    here.v[i] = below_zero(p.line.v[i]) ? here.v[i] + part : here.v[i] - part;
                }
            }
        }
        I4 r = far(here);
        fraction(from, here, unit);
        s.exact = r - p.radius;
        s.high = plain(s.exact, unit);
    }
    for (int i = 0; i < 3; i++) s.to_eye[i] = s.away > 0 ? from[i] / s.away : 0;
}
// How high above its rough surface, in units of 2^bit, at the place of `a`: with all its waves of 2^from steps and longer. The subtraction is done with whole numbers: whoever
// is as near as a grain to a stroke as thick as a house would else only get rounding errors.
double above_piece(const Piece &p, const Seen &s, const Around &a, int bit, int from) {
    int rough = rough_of(p) > ALL - 1 ? ALL - 1 : rough_of(p);
    return plain(rough <= from ? s.exact : s.exact - (a.sum[from] - a.sum[rough]), bit);
}
}

// ── The functions that Goose calls ──────────────────────────────────────────────────────
extern "C" {
void place_middle(Place *out, int sun) { prepare(); put(out, sun ? sun_middle : middle); }
void place_move(Place *p, const Vec3 *by, double bit) { put(p, at(p) + steps(by->v, bit)); }
void place_from(Vec3 *out, const Place *a, const Place *b, double bit) { fraction(out->v, at(a) - at(b), bit); }

double place_smooth(const Place *p, double bit, int sun) {
    prepare();
    int b = (int)floor(bit);
    I4 h = far(at(p) - (sun ? sun_middle : middle)) - radius_of[sun ? 1 : 0];
    return plain(h, b) * exp2(b - bit);
}
double place_high(const Place *p, int finest, double bit) {
    const Around &a = around(p, finest);
    const At here = at(p);
    int b = (int)floor(bit);
    double h = plain(a.smooth - a.sum[a.finest + 1], b);
    for (int i = 0; i < many; i++) {
        if (i % 16 == 0 && apart(here, groups[i / 16].at) - groups[i / 16].reach > ldexp(fabs(h), b)) { i += 15; continue; }      // too far away to change that
        if (out_of_reach(pieces[i], here, ldexp(fabs(h), b))) continue;
        Seen s;
        see_piece(s, pieces[i], p, exp2(finest));
        double g = above_piece(pieces[i], s, a, b, a.finest + 1);
        h = pieces[i].kind == 2 ? fmax(h, -g) : fmin(h, g);
    }
    return h * exp2(b - bit);
}
void place_out(Vec3 *out, const Place *p, int finest) {
    const Around &a = around(p, finest);
    const At here = at(p);
    double h = plain(a.smooth - a.sum[a.finest + 1], finest), n[3];
    for (int i = 0; i < 3; i++) n[i] = a.out[i] - a.slope[a.finest + 1][i];
    for (int j = 0; j < many; j++) {
        if (j % 16 == 0 && apart(here, groups[j / 16].at) - groups[j / 16].reach > ldexp(fabs(h), finest)) { j += 15; continue; }
        if (out_of_reach(pieces[j], here, ldexp(fabs(h), finest))) continue;
        Seen s;
        see_piece(s, pieces[j], p, exp2(finest));
        double g = above_piece(pieces[j], s, a, finest, a.finest + 1), sign = pieces[j].kind == 2 ? -1 : 1;
        if (sign * h > g * 1.0 && sign < 0 ? false : (pieces[j].kind == 2 ? -g > h : g < h)) {
            int rough = rough_of(pieces[j]);
            rough = rough < a.finest + 1 ? a.finest + 1 : rough > ALL - 1 ? ALL - 1 : rough;
            h = sign * g;
            for (int i = 0; i < 3; i++) n[i] = sign * (s.to_eye[i] - (a.slope[a.finest + 1][i] - a.slope[rough][i]));
        }
    }
    double l = sqrt(dot(n, n));
    for (int i = 0; i < 3; i++) out->v[i] = l > 0 ? n[i] / l : a.out[i];
}

static float small(double x) { return (float)(x > 1e30 ? 1e30 : x < -1e30 ? -1e30 : x); }

static uint32_t levels[4];                                            // of the index
void frame_data(Frame *f, const Place *eye, int unit, int sun) {
    const Around &a = around(eye, unit);
    memset(f, 0, offsetof(Frame, window));
    At here = at(eye);
    f->unit = unit; f->windows = WINDOWS - 4; f->longest = LONGEST - unit; f->flat = FLAT - unit;
    f->seed = (int32_t)seed_of(unit); f->pieces = many; f->index_mask = ENTRIES - 1;
    memcpy(f->levels, levels, sizeof levels);
    double to_sun[3], away[2] = {a.away, 0}, sun_radius = SUN_RADIUS * 0x1p11;      // in units of Stage 0
    fraction(to_sun, here - sun_middle, UNIT0);
    double n = sqrt(dot(to_sun, to_sun));
    away[1] = n / sun_radius;
    for (int i = 0; i < 3; i++) { f->planet[i] = (float)a.out[i]; f->sun[i] = n > 0 ? (float)(to_sun[i] / n) : 0; f->light[i] = (float)sun_way[i]; }
    f->planet[3] = small(away[0]); f->sun[3] = small(away[1]); f->light[3] = (float)sun;
    f->reach = (float)(most_reach > 1.0018 ? most_reach : 1.0018); f->sun_reach = 1.0001f;
    f->radius_bit = (float)(log2(RADIUS) + UNIT0 - unit); f->sun_bit = (float)(log2(sun_radius) + UNIT0 - unit);
    I4 sun_high = far(here - sun_middle) - radius_of[1];
    for (int i = 0; i < 3; i++) for (int w = 0; w < 8; w++) f->place[w][i] = (u32)bits(here.v[i].d, 4, 32 * w);
    for (int w = 0; w < WINDOWS; w++) {
        Window &win = f->window[w];
        int b = unit + 16 * w;
        for (int i = 0; i < 3; i++) {
            win.eye[i] = (u32)bits(here.v[i].d, 4, b); win.rule[i] = (u32)bits(a.rule.v[i].d, 4, b);
            u64 rest = bits(here.v[i].d, 4, b - 64);
            win.under[i] = w ? (float)ldexp((double)rest, -64) : 0; win.over[i] = !w ? 1 : rest ? (float)ldexp((double)(0 - rest), -64) : 1;
        }
        win.bend = small(ldexp(1 / fmax(away[0] * RADIUS, 1e-9), b - UNIT0)); win.sun_bend = small(ldexp(1 / fmax(n, 1e-9), b - UNIT0));
        win.sun_high = sun ? small(plain(sun_high, b)) : 1e30f;
    }
    for (int k = 0; k < TABLE; k++) {
        int i = k + unit < a.finest + 1 ? a.finest + 1 : k + unit > ALL - 1 ? ALL - 1 : k + unit;
        for (int j = 0; j < 3; j++) f->waves[k][j] = (float)a.slope[i][j];
        f->waves[k][3] = small(plain(a.smooth - a.sum[i], k + unit));
    }
}
void pieces_seen(PieceSeen *out, Frame *f, const Place *eye, int ring) {
    const Around &a = around(eye, f->unit);
    const At here = at(eye);
    static Seen kept[CLOSE];                                          // the pieces whose surface is so near that the 7 digits of the graphics chip are not enough
    double part[CLOSE];                                               // how near: as a part of their thickness
    int which[CLOSE], used = 0;
    for (int i = 0; i < many; i++) {
        const Group &g = groups[i / 16];
        if (i % 16 == 0 && g.thickest < 1.2e-4 * (apart(here, g.at) - g.reach)) {       // a third of a pixel at most: it counts as nothing, and that has to be written only once
            uint8_t &known_there = nothing[ring][i / 16];
            for (int j = i; j < i + 16 && j < many && !known_there; j++) { PieceSeen none = {}; none.to_eye[1] = none.axis[0] = 1; none.high = 1e20f; none.bend = 1e-20f; none.rough = 1000; none.kind = 1; out[j] = none; }
            known_there = 1;
            i += 15;
            continue;
        }
        nothing[ring][i / 16] = 0;
        const Piece &p = pieces[i];
        Seen s;
        see_piece(s, p, eye, exp2(f->unit - 4));
        PieceSeen &o = out[i];
        for (int j = 0; j < 3; j++) { o.to_eye[j] = (float)s.to_eye[j]; o.axis[j] = (float)s.axis[j]; }
        o.high = small(s.high); o.length = small(s.length); o.along = small(s.along); o.bend = small(1 / fmax(s.away, 1e-4)); o.over = small(s.over); o.spare = 0;
        o.rough = rough_of(p) - f->unit; o.kind = p.kind; o.bit = unit_of(p) - f->unit; o.id = i;
        double near = fabs(above_piece(p, s, a, unit_of(p), a.finest + 1));
        if (near > 0x1p-10) continue;
        int slot = used;
        if (used < CLOSE) used++;
        else { slot = 0; for (int j = 1; j < CLOSE; j++) if (part[j] > part[slot]) slot = j; if (part[slot] <= near) continue; out[which[slot]].spare = 0; }
        kept[slot] = s; part[slot] = near; which[slot] = i; o.spare = (float)(slot + 1);
    }
    for (int j = 0; j < used; j++) for (int k = 0; k < TABLE; k++) {
        int from = k + f->unit < a.finest + 1 ? a.finest + 1 : k + f->unit > ALL - 1 ? ALL - 1 : k + f->unit;
        if (k > 0 && from > rough_of(pieces[which[j]]) + 1) break;    // nobody asks for these
        f->close[j][k] = small(above_piece(pieces[which[j]], kept[j], a, k + f->unit, from));
    }
}

// How far one sees: goes along a line until the ground comes. The same sums as in the shaders, with more digits.
int patience = 600;                                                     // steps. A line that skims over the ground can take thousands: only tests wait for that, else it counts as stone
void place_patient(int steps) { patience = steps; }
double place_see(const Place *eye, int unit, const Vec3 *way, double pixel, double start) {
    Around a = around(eye, unit);
    static Seen s[PIECES];
    static int near[PIECES];
    static double middle_at[PIECES], beside[PIECES], round[PIECES];     // of a ball around the stroke, in units: how far along the line, how far from it (squared), and its radius
    double d[3], n = sqrt(dot(way->v, way->v));
    for (int i = 0; i < 3; i++) d[i] = way->v[i] / n;
    double b = dot(a.out, d) * a.away, over = plain(a.smooth, UNIT0) / RADIUS, reach = fmax(most_reach, 1.0018), c = (over + 1 - reach) * (a.away + reach), root2 = b * b - c;
    if (root2 < 0) return 1e9;
    double first = -b - sqrt(root2), last = -b + sqrt(root2);          // in radii
    if (last < 0) return 1e9;
    double to_units = ldexp(RADIUS, UNIT0 - unit), end = last * to_units, t = first > 0 ? first * to_units : exp2(start - unit);
    int count = 0;
    for (int i = 0; i < many; i++) {                                  // the strokes that the line comes near to
        if (i % 16 == 0) {
            const Group &g = groups[i / 16];
            double v[3], l, away = 0;
            fraction(v, g.at - at(eye), 0);
            l = fmax(dot(v, d), 0);
            for (int j = 0; j < 3; j++) away += (v[j] - d[j] * l) * (v[j] - d[j] * l);
            if (away > g.reach * g.reach * 1.0001) { i += 15; continue; }
        }
        see_piece(s[count], pieces[i], eye, exp2(unit - 4));
        const Seen &q = s[count];
        double m[3], u = ldexp(1.0, unit_of(pieces[i]) - unit), thick = exp2(pieces[i].radius_bit - unit_of(pieces[i])) * 1.2 + q.length;      // a ball around it
        for (int j = 0; j < 3; j++) m[j] = -q.to_eye[j] * q.away - q.axis[j] * q.along;      // from the eye to its first end
        double l = fmax(dot(m, d), 0), g = 0;
        for (int j = 0; j < 3; j++) g += (m[j] - d[j] * l) * (m[j] - d[j] * l);
        if (g >= thick * thick) continue;
        middle_at[count] = dot(m, d) * u; beside[count] = 0; round[count] = thick * u;
        for (int j = 0; j < 3; j++) { double e = (m[j] - d[j] * dot(m, d)) * u; beside[count] += e * e; }
        near[count++] = i;
    }
    double before = 0, before_high = 0;
    for (int guard = 0; guard < patience; guard++) {
        double x[3] = {d[0] * t, d[1] * t, d[2] * t}, big[3], sum = 0, sums[ALL + 1], up = 0, flat[3] = {0, 0, 0};
        int K = (int)ceil(log2(fmax(t, 1))) + 14 + unit, least = (int)floor(log2(fmax(t * pixel, 1))) + 1 + unit;
        if (K > ALL - 1) K = ALL - 1;
        if (K < a.finest + 1) K = a.finest + 1;
        At r = a.rule + steps(x, unit);
        double bend = ldexp(1 / (a.away * RADIUS), unit - UNIT0);
        for (int i = 0; i < 3; i++) { big[i] = a.out[i] + x[i] * bend; flat[i] = a.slope[K][i]; }
        up = (2 * dot(a.out, x) + t * t * bend) / (sqrt(dot(big, big)) + 1);
        double h = plain(a.smooth - a.sum[K], unit) + up - dot(flat, x);
        for (int k = K - 1; k >= least; k--) { sums[k + 1] = sum; sum += ldexp(wave(r, k, nullptr), -unit); }      // sums[k]: all from k on
        h -= sum;
        for (int i = 0; i < count; i++) {
            const Piece &p = pieces[near[i]];
            const Seen &q = s[i];
            double most = round[i] + (p.kind == 2 ? fmax(-h, 0) : fmax(h, 0)), to = t - middle_at[i];
            if (beside[i] + to * to > most * most) continue;          // too far away to change h
            int rough = rough_of(p);
            double high = above_piece(p, q, a, unit, K), rest = 0;    // rest: the small waves that this stroke has: those below `rough`
            if (rough >= K) rest = sum + dot(a.slope[K], x) - dot(a.slope[rough > ALL - 1 ? ALL - 1 : rough], x);
            else if (rough > least) rest = sum - sums[rough];
            double e = ldexp(1.0, unit - unit_of(p)), y[3], z[3], l = fmin(fmax(dot(q.axis, x) * e + q.over, -q.along), q.length - q.along), bent = 1 / fmax(q.away, 1e-30);
            for (int j = 0; j < 3; j++) { y[j] = x[j] * e - q.axis[j] * l; z[j] = q.to_eye[j] + y[j] * bent; }
            double g = high + (2 * dot(q.to_eye, y) + dot(y, y) * bent) / (sqrt(dot(z, z)) + 1) / e - rest;
            h = p.kind == 2 ? fmax(h, -g) : fmin(h, g);
        }
        if (h < 0.05 * t * pixel) {
            if (before_high > 0 && h < 0) t = before + (t - before) * before_high / (before_high - h);
            return log2(fmax(t, 1e-9)) + unit;
        }
        before = t; before_high = h;
        t += fmax(0.55 * h, 0.4 * t * pixel);
        if (t > end) return 1e9;
    }
    return log2(t) + unit;
}
}

// ── The index of the strokes ────────────────────────────────────────────────────────────
namespace {
Entry entries[ENTRIES];
u32 listed[LISTED];
u32 listed_used = 0, spare[20];                                        // spare: places for lists that nobody uses any more, by their size. The first word of each says where the next one is
u32 room_of(u32 count) { u32 r = 4; while (r < count) r *= 2; return r; }
enum { MANY = 8, MOST = 12 };                                          // so many strokes in a list are fine, and so many the shaders read at most
struct Change { u32 first, count; } changes[8192];                     // words, over both arrays
int changed = 0;
bool all_changed = false, no_room = false;
void changed_at(const void *p, u32 count) {
    u32 first = p >= (void *)listed && p < (void *)(listed + LISTED) ? (u32)((u32 *)p - listed) + ENTRIES * 8 : (u32)((u32 *)p - (u32 *)entries);
    if (all_changed || !count) return;
    if (changed && changes[changed - 1].first == first && changes[changed - 1].count == count) return;
    if (changed == 8192) all_changed = true; else changes[changed++] = {first, count};
}
struct Cell { At at; int bit; };                                        // a cube of 2^bit steps, its corner counted from that of the planet's cube
Entry *entry(const Cell &c, bool make) {
    u32 x = (u32)bits(c.at.v[0].d, 4, c.bit), y = (u32)bits(c.at.v[1].d, 4, c.bit), z = (u32)bits(c.at.v[2].d, 4, c.bit), level = (u32)c.bit / 2 + 1;
    u32 h = x * 0x8da6b343u ^ y * 0xd8163841u ^ z * 0xcb1ab31fu ^ level * 0x9e3779b9u;
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 13;
    for (int i = 0; i < PROBES; i++) {
        Entry &e = entries[(h + i) & (ENTRIES - 1)];
        if (e.level == level && e.x == x && e.y == y && e.z == z) return &e;
        if (e.level) continue;
        if (!make) return nullptr;
        e = {x, y, z, level, 0, 0, 0, 0};
        levels[(level - 1) >> 5] |= 1u << ((level - 1) & 31);
        changed_at(&e, 8);
        return &e;
    }
    if (make) no_room = true;
    return nullptr;
}
int level_of(const Piece &p) { int b = (int)ceil(p.radius_bit + 1.15); return b + (b & 1); }      // the smallest cells that are larger than the stroke is thick
// 0: the stroke is not in this cell. 1: it is. 2: it fills it. 3: only its rough surface may be there
int touches(const Piece &p, const Cell &c) {
    double m[3], l[3], half = 0.5;
    fraction(m, c.at + corner - p.a, c.bit); fraction(l, p.line, c.bit);
    for (int i = 0; i < 3; i++) m[i] += half;
    double ll = dot(l, l), s = ll > 0 ? fmin(fmax(dot(m, l) / ll, 0), 1) : 0;
    for (int i = 0; i < 3; i++) m[i] -= s * l[i];
    double thick = exp2(p.radius_bit - c.bit), away = sqrt(dot(m, m));
    if (away > thick * 1.06 + 0.88) return 0;
    if (away + 0.88 < thick * 0.92) return 2;
    double o[3];                                                        // the corners of a cube stick out: is the nearest point of it really near?
    for (int i = 0; i < 3; i++) o[i] = fmax(fabs(m[i]) - half, 0);
    return ll == 0 && sqrt(dot(o, o)) > thick * 1.06 + 0.02 ? 0 : 1;
}
// Which of its 64 cells may this stroke touch? Quickly: those in the box around it.
u64 box_of(const Piece &p, const Cell &c) {
    double m[3], l[3], thick = exp2(p.radius_bit - c.bit + 2) * 1.06 + 0.04;
    fraction(m, p.a - corner - c.at, c.bit - 2); fraction(l, p.line, c.bit - 2);
    int from[3], to[3];
    for (int i = 0; i < 3; i++) {
        double low = floor(fmin(m[i], m[i] + l[i]) - thick), high = floor(fmax(m[i], m[i] + l[i]) + thick);
        if (low > 3 || high < 0) return 0;
        from[i] = low < 0 ? 0 : (int)low; to[i] = high > 3 ? 3 : (int)high;
    }
    u64 mask = 0;
    for (int z = from[2]; z <= to[2]; z++) for (int y = from[1]; y <= to[1]; y++) for (int x = from[0]; x <= to[0]; x++) mask |= 1ull << (x | y << 2 | z << 4);
    return mask;
}
void give(Entry *e, int id, bool alone) {                               // one more stroke for this cell. alone: it fills the cell, so all before it is gone
    if (e->count && listed[e->first + e->count - 1] == (u32)id) return;
    if (alone && e->count) { u32 room = room_of(e->count); listed[e->first] = spare[__builtin_ctz(room)]; spare[__builtin_ctz(room)] = e->first + 1; e->count = 0; e->first = 0; }
    if (e->count == 0 || e->count == room_of(e->count)) {               // full: find a place with twice as much room
        u32 room = e->count ? e->count * 2 : 4, &free = spare[__builtin_ctz(room)], first = listed_used;
        if (free) { first = free - 1; free = listed[first]; }
        else if (listed_used + room > LISTED) { no_room = true; return; }
        else listed_used += room;
        memcpy(listed + first, listed + e->first, e->count * 4);
        if (e->count) { u32 old = e->count; listed[e->first] = spare[__builtin_ctz(old)]; spare[__builtin_ctz(old)] = e->first + 1; }
        e->first = first;
        changed_at(listed + e->first, e->count);
    }
    listed[e->first + e->count++] = (u32)id;
    changed_at(listed + e->first + e->count - 1, 1);
    changed_at(e, 8);
}
Cell inside(const Cell &c, int i) {
    Cell d = {c.at, c.bit - 2};
    for (int j = 0; j < 3; j++) d.at.v[j] = d.at.v[j] + up_by(I4{{(u64)(i >> (2 * j) & 3), 0, 0, 0}}, d.bit);
    return d;
}
bool below(const Entry *e, int i) { return (i < 32 ? e->below_lo >> i : e->below_hi >> (i - 32)) & 1; }
Entry *part(Entry *e, const Cell &c, int i, const Cell &d) {             // the entry of one of its 64 cells, made if there is none
    Entry *n = entry(d, true);
    if (!n || below(e, i)) return n;
    (i < 32 ? e->below_lo : e->below_hi) |= 1u << (i & 31);
    changed_at(e, 8);
    for (u32 k = 0; k < e->count; k++) { int id = (int)listed[e->first + k], how = touches(pieces[id], d); if (how) give(n, id, how == 2); }
    (void)c;
    return n;
}
// How high a place in a cell is above the stone there, when only these strokes count: in sizes of the cell, at most half of it. Before them there was all stone, or none.
double pile(const float *high, const u32 *list, u32 count, u32 without, double h) {
    for (u32 k = 0; k < count; k++) if (k != without) h = pieces[list[k]].kind == 2 ? fmax(h, -high[k]) : fmin(h, high[k]);
    return fmin(fmax(h, -0.5), 0.5);
}
void heights(const Piece &p, const Cell &c, float *high, int step) {     // at 4 x 4 x 4 places in the cell
    double m[3], l[3], thick = exp2(p.radius_bit - c.bit);
    fraction(m, c.at + corner - p.a, c.bit); fraction(l, p.line, c.bit);
    double ll = dot(l, l);
    for (int i = 0; i < 64; i++) {
        double x[3] = {m[0] + (i & 3) / 3.0, m[1] + (i >> 2 & 3) / 3.0, m[2] + (i >> 4) / 3.0}, s = ll > 0 ? fmin(fmax(dot(x, l) / ll, 0), 1) : 0;
        for (int j = 0; j < 3; j++) x[j] -= s * l[j];
        high[i * step] = (float)(sqrt(dot(x, x)) - thick);
    }
}
// Too many strokes at one place: those go that change nothing there, because later ones cover them. `all`: if there are none, those that change least.
void thin_out(Entry *e, const Cell &c, bool all) {
    static float high[64][64];
    u32 list[64], count = e->count < 64 ? e->count : 64;
    if (count <= MOST) return;
    memcpy(list, listed + e->first + (e->count - count), count * 4);
    for (u32 k = 0; k < count; k++) heights(pieces[list[k]], c, &high[0][k], 64);
    // Quickly first: which strokes are the last word anywhere? If those alone give the same, the others are not needed.
    bool needed[64] = {}, same = true;
    u32 few[64], left = 0;
    static float less[64][64];
    for (int i = 0; i < 64; i++) for (double start = -9; start < 10; start += 18) {
        double h = start;
        int last = -1;
        for (u32 k = 0; k < count; k++) { double g = pieces[list[k]].kind == 2 ? fmax(h, -high[i][k]) : fmin(h, high[i][k]); if (g != h) { h = g; last = (int)k; } }
        if (last >= 0 && fabs(h - start) > 0) needed[last] = true;
    }
    for (u32 k = 0; k < count; k++) if (needed[k]) { few[left] = list[k]; for (int i = 0; i < 64; i++) less[i][left] = high[i][k]; left++; }
    for (int i = 0; i < 64 && same; i++) for (double h = -9; h < 10; h += 18) same = same && fabs(pile(less[i], few, left, ~0u, h) - pile(high[i], list, count, ~0u, h)) < 0.02;
    if (same) { count = left; memcpy(list, few, left * 4); memcpy(high, less, sizeof high); }
    while (count > (same && count <= MOST ? MOST : MOST - 3)) {                                          // some more than needed, so that it is not done again for every stroke
        double least = 1e9;
        u32 which = 0;
        for (u32 k = 0; k < count; k++) {
            double most = 0;
            for (int i = 0; i < 64 && most < least; i++) for (double h = -9; h < 10; h += 18) most = fmax(most, fabs(pile(high[i], list, count, k, h) - pile(high[i], list, count, ~0u, h)));
            if (most < least) { least = most; which = k; }
        }
        if ((count <= MOST || !all) && least > 0.02) break;
        count--;
        for (u32 k = which; k < count; k++) { list[k] = list[k + 1]; for (int i = 0; i < 64; i++) high[i][k] = high[i][k + 1]; }
    }
    if (count == e->count) return;
    u32 room = room_of(e->count);                                       // the list keeps its place, but may be too large for it now
    while (room > 4 && room / 2 >= count) { room /= 2; listed[e->first + room] = spare[__builtin_ctz(room)]; spare[__builtin_ctz(room)] = e->first + room + 1; }
    memcpy(listed + e->first, list, count * 4);
    e->count = count;
    changed_at(listed + e->first, count); changed_at(e, 8);
}
// Too many strokes for one cell: all its parts where any of them is get lists of their own. Once: later strokes make the parts that they need.
// The parts of parts would be hundreds for each stroke, so only where they are needed. least: the smallest cells for this stroke.
bool was_split[ENTRIES];
void split(Entry *e, const Cell &c, int least) {
    if (e->count <= MANY || was_split[e - entries]) return;
    if (c.bit <= least + 2) {
        if (e->count <= MOST) return;
        thin_out(e, c, c.bit <= least);
        if (e->count <= MOST) return;
    }
    was_split[e - entries] = true;
    u64 may = 0;
    for (u32 k = 0; k < e->count; k++) may |= box_of(pieces[listed[e->first + k]], c);
    for (int i = 0; i < 64; i++) {
        bool any = below(e, i);
        if (!any && !(may >> i & 1)) continue;
        Cell d = inside(c, i);
        for (u32 k = 0; k < e->count && !any; k++) any = touches(pieces[listed[e->first + k]], d) != 0;
        if (!any) continue;
        Entry *n = part(e, c, i, d);
        if (!n) return;
        split(n, d, least);
    }
}
void insert(int id, const Cell &c, Entry *e, int how) {
    const Piece &p = pieces[id];
    bool here = c.bit <= level_of(p);
    if (here) { give(e, id, how == 2); split(e, c, level_of(p) - 4); }
    u64 may = here && !was_split[e - entries] ? (u64)e->below_hi << 32 | e->below_lo : ~0ull;
    if (may) may &= box_of(p, c);
    for (; may; may &= may - 1) {
        int i = __builtin_ctzll(may);
        Cell d = inside(c, i);
        int t = touches(p, d);
        if (!t) continue;
        Entry *n = part(e, c, i, d);
        if (!n) return;
        insert(id, d, n, t);
    }
}
void index_piece(int id) {
    enum { TOP = CUBE + 2 };
    const Piece &p = pieces[id];
    double r = exp2(p.radius_bit - TOP) * 1.1, a[3], b[3];
    fraction(a, p.a - corner, TOP); fraction(b, p.b - corner, TOP);
    int from[3], to[3];
    for (int i = 0; i < 3; i++) { from[i] = (int)floor(fmin(a[i], b[i]) - r); to[i] = (int)floor(fmax(a[i], b[i]) + r); if (to[i] - from[i] > 3) to[i] = from[i] + 3; }
    for (int z = from[2]; z <= to[2]; z++) for (int y = from[1]; y <= to[1]; y++) for (int x = from[0]; x <= to[0]; x++) {
        int v[3] = {x, y, z};
        Cell c;
        c.bit = TOP;
        for (int i = 0; i < 3; i++) c.at.v[i] = v[i] < 0 ? -up_by(I4{{(u64)-v[i], 0, 0, 0}}, TOP) : up_by(I4{{(u64)v[i], 0, 0, 0}}, TOP);
        int t = touches(p, c);
        if (!t) continue;
        Entry *e = entry(c, true);
        if (e) insert(id, c, e, t);
    }
}
}

extern "C" {
int pieces_count(void) { return many; }
void place_start(uint32_t number) {
    start_number = number;
    known[0].finest = known[1].finest = 0;                               // what was worked out belongs to the old hills
}
uint32_t place_started(void) { return start_number; }
int piece_grid(double radius_bit) { int g = (int)floor(radius_bit) - 5; return g < 0 ? 0 : g; }      // points of a stroke lie on a grid, about 1/32 to 1/64 of its thickness
void index_all(void) { all_changed = true; changed = 0; memset(nothing, 0, sizeof nothing); }
void pieces_clear(void) {
    many = 0; most_reach = 1; listed_used = 0; no_room = false; memset(spare, 0, sizeof spare);
    memset(entries, 0, sizeof entries); memset(levels, 0, sizeof levels); memset(was_split, 0, sizeof was_split);
    index_all();
}
int piece_add(int kind, double radius_bit, const Place *a, const Place *b) {
    prepare();
    if (many == PIECES || no_room || kind < 1 || kind > 2 || !(radius_bit > 8 && radius_bit < CUBE)) return -1;
    Piece &p = pieces[many];
    radius_bit = floor(radius_bit * 16 + 0.5) / 16;                         // so the file can hold it with few digits, and gives back exactly this stone
    int grid = piece_grid(radius_bit);
    p.kind = kind; p.radius_bit = radius_bit; p.a = at(a); p.b = at(b);
    for (int i = 0; i < 3; i++) { p.a.v[i] = up_by(down_by(p.a.v[i], grid), grid); p.b.v[i] = up_by(down_by(p.b.v[i], grid), grid); }
    p.line = p.b - p.a;
    int unit = unit_of(p);
    p.radius = whole(exp2(radius_bit - unit), unit);
    double l[3];
    fraction(l, p.line, radius_bit);
    p.length = sqrt(dot(l, l));
    if (kind == 1) for (int i = 0; i < 2; i++) {
        double r[3];
        fraction(r, (i ? p.b : p.a) - middle, UNIT0);
        most_reach = fmax(most_reach, (sqrt(dot(r, r)) + 1.1 * exp2(radius_bit - UNIT0)) / RADIUS);
    }
    to_group(many);
    index_piece(many);
    if (no_room) return -1;
    return many++;
}
int piece_at(int i, double *radius_bit, Place *a, Place *b) {
    if (i < 0 || i >= many) return 0;
    *radius_bit = pieces[i].radius_bit; put(a, pieces[i].a); put(b, pieces[i].b);
    return pieces[i].kind;
}
// The strokes from number `newest` on enter the tree in this picture. Those from `fresh` on did that a moment ago: around them the pixels are looked at again.
void frame_cut(Frame *f, const Place *eye, int newest, int fresh) {
    if (many - newest > FRESH) newest = many - FRESH;
    if (many - fresh > FRESH) fresh = many - FRESH;
    if (fresh < 0) fresh = 0;
    if (fresh >= many) return;
    double thickest = -1e9;
    for (int i = fresh; i < many; i++) thickest = fmax(thickest, pieces[i].radius_bit);
    int bit = (int)floor(thickest);
    f->fresh_bit = bit - f->unit; f->fresh_count = many - fresh; f->cut_id = many > newest ? many - newest : 0;
    f->cut_level = 0;
    At low, high;
    for (int i = newest; i < many; i++) {
        const Piece &p = pieces[i];
        if (p.kind == 1) f->cut_level = 1;                                // stone comes where there may be none
        I4 r = whole(1.1 * exp2(p.radius_bit - unit_of(p)), unit_of(p));
        for (int e = 0; e < 2; e++) for (int j = 0; j < 3; j++) {
            const I4 &v = (e ? p.b : p.a).v[j];
            I4 l = v - r, h = v + r;
            if ((i == newest && !e) || below_zero(l - low.v[j])) low.v[j] = l;
            if ((i == newest && !e) || below_zero(high.v[j] - h)) high.v[j] = h;
        }
    }
    f->cut_small = ((bit - 2) & ~1) - f->unit;
    if (many > newest) for (int j = 0; j < 3; j++) for (int w = 0; w < 8; w++) { f->cut[0][w][j] = (u32)bits(low.v[j].d, 4, 32 * w); f->cut[1][w][j] = (u32)bits(high.v[j].d, 4, 32 * w); }
    for (int i = many - 1, k = 0; i >= fresh; i--, k++) {                  // the newest ones first
        double a[3], b[3];
        fraction(a, pieces[i].a - at(eye), bit); fraction(b, pieces[i].b - at(eye), bit);
        for (int j = 0; j < 3; j++) { f->fresh[k][0][j] = small(a[j]); f->fresh[k][1][j] = small(b[j]); }
        f->fresh[k][0][3] = (float)exp2(pieces[i].radius_bit - bit);
    }
}
int index_changes(u32 *first, const u32 **words, u32 *count) {
    static u32 next = 0;
    if (all_changed) {                                                   // from the beginning, in large parts. Lists that nobody uses are left out
        u32 end = ENTRIES * 8 + listed_used;
        if (next >= end) { next = 0; all_changed = false; changed = 0; return 0; }
        u32 stop = next < ENTRIES * 8 ? ENTRIES * 8 : end;
        *first = next; *count = stop - next > 16000 ? 16000 : stop - next;
        *words = next < ENTRIES * 8 ? (u32 *)entries + next : listed + (next - ENTRIES * 8);
        next += *count;
        return 1;
    }
    if ((int)next >= changed) { next = 0; changed = 0; return 0; }
    Change c = changes[next++];
    *first = c.first; *count = c.count; *words = c.first < ENTRIES * 8 ? (u32 *)entries + c.first : listed + (c.first - ENTRIES * 8);
    return 1;
}

#include "place_test.h"
}
