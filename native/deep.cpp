// Stage 1: the rule of the stone, worked out exactly at one place: the eye. Everything else is worked out by the graphics chip, as a small difference from the eye.
// So nothing ever shakes, however far the eye is from the middle or however deep it looks. See docs/13-ENDLESS-STONE.md.
//
// One rule for all: the ground is a ball, the sun is a ball, a stroke of the brush is a row of balls with cylinders between them. Ground and strokes are pushed
// in and out by the same endless relief: waves and craters by turns, each half as wide as the one before. shaders/endless/rule.glsl says the same for the chip.
#include "stone.hpp"

uint32_t seed = 1;
Place named[NAMED];
List<Stroke> strokes;
List<Point> points;

enum {
    HOME = 912,                                                    // the unit of the largest window is 2^8 m, so the home cube is 2^40 m wide: 7 times as far as from here to the sun
    WINDOWS = HOME / 16 + 1,
    LONGEST = 19,                                                  // the widest craters lie in cells of 2^19 m
    WAVES = 928,                                                   // wave j is 2^(LONGEST - j) m long
    PRIMS = 32768, IN_CLUSTER = 16, CLUSTERS = PRIMS / IN_CLUSTER, RING = 4,
    AT_WORLD = 8, EYES = 64
};
static const i64 RADIUS = 950000, SUN_RADIUS = 651000000;
static const i64 SUN[3] = { -104239347226, 52568269357, 77270534789 };      // from the middle of the planet, 1.4 x 10^11 m
static const Vec START = { 0.29994001799400205, 0.7998400479840055, 0.5198960311896036 };       // where a new kosmos begins: here the sun stands 21 degrees high

// The same words as in shaders/endless/stone.glsl.
struct WindowG { u32 eye[3], first; float part[3]; u32 count; u32 up[3]; u32 base; float ground, curve, spare[2]; };
struct WaveG { u32 cell[3]; float rest; float part[3]; float tone; float lean[3]; float spare; };
struct PrimG { float n[3], curve, along[3]; u32 info; float a, side, b, per; };
struct ClusterG { float middle[3], far; };
struct WorldG { float ground[4]; int32_t scale[4]; float sun[4], touch_a[4], touch_b[4]; int32_t touch[4]; WindowG windows[64]; WaveG waves[WAVES]; ClusterG clusters[CLUSTERS], groups[CLUSTERS]; PrimG prims[PRIMS]; };

Place middle_of_planet() {                                         // 0101... in binary: at a third of every cell that is larger than it, so it never lies on the border of large cells
    const Big m = big(366503875924.0, METRE);
    return { m, m, m };
}

// ── The relief ──────────────────────────────────────────────────────────────────────────

static u32 mixed(u32 x, u32 y, u32 z, u32 j) {
    u32 h = x * 0x8da6b343u ^ y * 0xd8163841u ^ z * 0xcb1ab31fu ^ j * 0x9e3779b9u ^ seed * 0x85ebca6bu;
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 13;
    return h;
}
static int gentle(int k) { return k >= -30 ? 0 : k >= -120 ? 1 : k >= -500 ? 2 : 3; }                   // see rule.glsl: so all slopes together stay small, however deep one looks
static int flat_wave(int k) { return (k <= 9 ? 4 : 6) + gentle(k); }             // a wave is 2^-this of its length high
static int flat_crater(int k) { return (k <= 7 ? 2 : k <= 13 ? 3 : k == 15 ? 4 : k == 17 ? 5 : 6) + gentle(k); }       // a crater is 2^-this of its radius deep

struct Waves {                                                     // at one place
    int most, n;                                                   // so many are worked out, sums with n limbs
    u32 cell[WAVES][3];
    double part[WAVES][3], value[WAVES], rest[WAVES + 1], tone[WAVES + 1];     // value and rest in lengths of the wave. rest: this wave and all shorter ones
    Vec lean[WAVES + 1];                                           // slope of all longer ones together
    Num sum[WAVES + 1];                                            // all longer ones together, metres
};

static Num metres(const Num &v, int up, int n) {                   // v * 2^up with n limbs behind the point
    Num r;
    r.n = n;
    r.less = v.less;
    for (int i = 0; i < n + 2; i++) {
        const int from = (v.n + i - n) * 64 - up, j = from >> 6, s = from & 63;
        const u64 low = j < 0 || j > v.n + 1 ? 0 : v.d[j], high = j + 1 < 0 || j + 1 > v.n + 1 ? 0 : v.d[j + 1];
        r.d[i] = s ? low >> s | high << (64 - s) : low;
    }
    return r;
}
static int limbs_for(int digits) { const int n = (digits + 63) >> 6; return n < 1 ? 1 : n > DIGITS ? DIGITS : n; }

// `at`: from the corner of the home cube. finest: how long the last wave is, 2^finest m. exact: sums are right to 2^exact m.
static void work_out(Waves &w, const Place &at, int finest, int exact) {
    w.most = LONGEST - finest + 1;
    if (w.most > WAVES) w.most = WAVES;
    if (w.most < 0) w.most = 0;
    w.n = limbs_for(-exact);
    w.sum[0] = num(0, w.n);
    w.lean[0] = { 0, 0, 0 };
    w.tone[0] = 0;
    const Big *axis[3] = { &at.x, &at.y, &at.z };
    for (int j = 0; j < w.most; j++) {
        const int k = LONGEST - j, bit = METRE + k, n = limbs_for(k - exact);
        Num f[3];
        for (int a = 0; a < 3; a++) {
            w.cell[j][a] = bits_at(*axis[a], bit);
            w.part[j][a] = part_below(*axis[a], bit);
            f[a] = part_of(*axis[a], bit, n);
        }
        const u32 *c = w.cell[j];
        const double *p = w.part[j];
        Num value = num(0, n);
        Vec lean = { 0, 0, 0 };
        double even = 0;
        if (!(k & 1)) {                                            // a wave: heights at the corners of a grid, smooth between them
            i64 v[8];
            for (u32 i = 0; i < 8; i++) v[i] = (i64)(mixed(c[0] + (i & 1), c[1] + (i >> 1 & 1), c[2] + (i >> 2), (u32)j) & 0xffff) - 32768;
            const i64 k1 = v[1] - v[0], k2 = v[2] - v[0], k3 = v[4] - v[0], k4 = v[0] - v[1] - v[2] + v[3], k5 = v[0] - v[2] - v[4] + v[6], k6 = v[0] - v[1] - v[4] + v[5],
                      k7 = -v[0] + v[1] + v[2] - v[3] + v[4] - v[5] - v[6] + v[7];
            Num u[3];
            double s[3], ds[3];
            for (int a = 0; a < 3; a++) { u[a] = f[a] * f[a] * (num(3, n) - times(f[a], 2)); s[a] = p[a] * p[a] * (3 - 2 * p[a]); ds[a] = 6 * p[a] * (1 - p[a]); }
            const Num xy = u[0] * u[1];
            value = num(v[0], n) + times(u[0], k1) + times(u[1], k2) + times(u[2], k3) + times(xy, k4) + times(u[1] * u[2], k5) + times(u[2] * u[0], k6) + times(xy * u[2], k7);
            even = real(value) / 32768;
            const int flat = flat_wave(k);
            value = shifted(value, -15 - flat);
            const double size = ldexp(1, -15 - flat);
            lean = { ds[0] * ((double)k1 + (double)k4 * s[1] + (double)k6 * s[2] + (double)k7 * s[1] * s[2]) * size, ds[1] * ((double)k2 + (double)k5 * s[2] + (double)k4 * s[0] + (double)k7 * s[2] * s[0]) * size,
                     ds[2] * ((double)k3 + (double)k6 * s[0] + (double)k5 * s[1] + (double)k7 * s[0] * s[1]) * size };
        } else {                                                   // in some cells a crater, in some a boulder: a ball inside the cell
            const u32 h = mixed(c[0], c[1], c[2], (u32)j), kind = h & 255;
            const bool crater = kind < 96, boulder = !crater && kind < 144 && k <= 7;
            if (crater || boulder) {
                u32 g = h * 0x297a2d39u;
                g ^= g >> 15;
                const i64 m = crater ? 16 + (i64)((h >> 8 & 15) * 12 >> 4) : 6 + (i64)((h >> 8 & 15) * 9 >> 4);       // radius: 64ths of the cell
                i64 to[3];
                for (int a = 0; a < 3; a++) to[a] = m * 256 + (64 - 2 * m) * (i64)(g >> (a * 8) & 255);
                Num s = num(0, n);
                Vec q;
                double *qs[3] = { &q.x, &q.y, &q.z };
                for (int a = 0; a < 3; a++) { const Num d = f[a] - shifted(num(to[a], n), -14); s = s + d * d; *qs[a] = p[a] - (double)to[a] / 16384; }
                s = over(times(s, 4096), (u64)(m * m));
                const double t = real(s);
                if (t < 1) {
                    const Num left = num(1, n) - s, square = left * left;
                    const int flat = flat_crater(k);
                    double by, steep;
                    if (crater) { value = shifted(times(square * (times(s, 4) - num(1, n)), m), -6 - flat); by = ldexp((double)m, -6 - flat); steep = (1 - t) * (6 - 12 * t); }
                    else { value = shifted(times(square, 9 * m), -10 - gentle(k)); by = ldexp((double)(9 * m), -10 - gentle(k)); steep = -2 * (1 - t); }     // 0.56 of its radius high. From 0.65 on some would float in the air
                    lean = q * (steep * by * 2 * 4096 / (double)(m * m));
                }
            }
        }
        w.value[j] = real(value);
        w.lean[j + 1] = w.lean[j] + lean;
        w.tone[j + 1] = k & 1 ? w.tone[j] : w.tone[j] * 0.85 + even * 0.3;
        w.sum[j + 1] = w.sum[j] + metres(value, k, w.n);
    }
    w.rest[w.most] = 0;
    for (int j = w.most - 1; j >= 0; j--) w.rest[j] = w.value[j] + 0.5 * w.rest[j + 1];
}

// ── Strokes, seen from one place ────────────────────────────────────────────────────────

struct Seen {                                                      // one part of a stroke: a ball, or two with a cylinder between them
    Vec n, along;                                                  // from its first end to the eye, and to its second end, in radii
    double radius, a, side, b, per, off;                           // metres. a, side, b: the field at the eye if the first end, the cylinder or the second end counts. off: eye to its surface
    int j, stroke;                                                 // the longest wave on its surface; whose part it is
    bool carve;
    double field; Vec lean;                                        // the one of the three that counts at the eye
};
static List<Seen> seen_strokes;

static double exact_field(const Num &square, int radius, int grid, const Num &waves, bool carve) {     // square: distance * distance, in steps of the grid
    const Num d = over(square - num(radius * radius, square.n), (u64)(2 * radius));
    const Num m = metres(d, grid - METRE, waves.n);
    return real((carve ? -m : m) - waves);
}

static int log2_of(double v) { int e; frexp(v, &e); return e - 1; }

// Each point, from the first one of its stroke, in steps of the grid. Those are whole numbers and never change, so they are worked out once. Without this list 62 strokes with
// 1,900 points took 2 ms for each question, and there are several in each picture.
static List<Vec> from_first;
static void know_points() {
    for (int i = from_first.len; i < points.len; i++) {
        const Stroke &t = strokes[points[i].stroke];
        from_first.push(real(points[i].at - points[t.first].at, t.grid));
    }
    from_first.len = points.len;
}

static void see_strokes(const Waves &w, const Place &from_middle, int exact) {
    seen_strokes.clear();
    know_points();
    const Num more_waves = w.sum[w.most];
    for (int s = 0; s < strokes.len; s++) {
        const Stroke &t = strokes[s];
        const int parts = t.count > 1 ? t.count - 1 : 1;
        const double step = ldexp(1, t.grid - METRE), radius = t.radius * step;
        const Vec to_first = real(from_middle - points[t.first].at, t.grid);
        const double far2 = dot(to_first, to_first);
        int longest = LONGEST - log2_of(radius) + 1;                // the longest wave on its surface
        if (longest < 0) longest = 0;
        if (longest > w.most) longest = w.most;
        const double waves = ldexp(w.rest[longest], LONGEST - longest);
        for (int i = 0; i < parts; i++) {
            const Vec &first = from_first[t.first + i], v = to_first - first, l = from_first[t.first + (t.count > 1 ? i + 1 : i)] - first;
            Seen e;
            e.stroke = s;
            const double r = t.radius, long2 = dot(l, l);
            e.n = v * (1 / r); e.along = l * (1 / r); e.radius = radius; e.carve = t.carve;
            e.per = long2 > 0 ? r * r / long2 : 0;
            e.j = longest;
            const double h = long2 > 0 ? dot(v, l) / long2 : 0;
            const Vec from_b = v - l, flat = v - l * h;
            const double here = h <= 0 ? size_of(v) : h >= 1 ? size_of(from_b) : size_of(flat);
            e.off = (here - r) * step;
            // With 53 digits a field is right to about square / radius * 2^-50. That is enough unless the eye is very close to a large stroke. From farther away than its size it is always
            // enough; and the long numbers must not be used there, because the square of the way, counted in steps of a tiny stroke, does not fit into them.
            if (here > 2 * r || (dot(v, v) + far2 + long2) / r * step * 0x1p-49 < ldexp(1, exact + 6)) {
                const double sign = e.carve ? -1 : 1, by = step / (2 * r);
                e.a = sign * (dot(v, v) - r * r) * by - waves;
                e.b = sign * (dot(from_b, from_b) - r * r) * by - waves;
                e.side = sign * (dot(flat, flat) - r * r) * by - waves;
            } else {
                const Place to = from_middle - points[t.first + i].at;
                const int n = limbs_for(t.grid - METRE - exact + 24);
                const Num x = num(to.x, t.grid, n), y = num(to.y, t.grid, n), z = num(to.z, t.grid, n);
                const Num more = more_waves - w.sum[e.j];
                const i64 lx = (i64)l.x, ly = (i64)l.y, lz = (i64)l.z;
                const Num square = x * x + y * y + z * z, on = times(x, lx) + times(y, ly) + times(z, lz);
                e.a = exact_field(square, t.radius, t.grid, more, e.carve);
                e.b = exact_field(square - times(on, 2) + num((i64)long2, n), t.radius, t.grid, more, e.carve);
                e.side = long2 > 0 ? exact_field(square - over(on * on, (u64)long2), t.radius, t.grid, more, e.carve) : e.a;
            }
            e.field = h <= 0 ? e.a : h >= 1 ? e.b : e.side;
            e.lean = (h <= 0 ? v : h >= 1 ? from_b : flat) * ((e.carve ? -1 : 1) / r) - (w.lean[w.most] - w.lean[e.j]);
            seen_strokes.push(e);
        }
    }
}

// ── The field: below 0 is stone ─────────────────────────────────────────────────────────

struct Field { double value; Vec lean; double ground; Vec ball; };           // metres, and which way out. ground: without strokes
static int without = -1;                                           // this stroke does not count now
static Field field_of(const Waves &w, const Place &from_middle, int exact) {
    Field f;
    const Vec p = real(from_middle, METRE);
    const double far = size_of(p);
    f.ball = p * (1.0 / (double)RADIUS);
    if (far > 0x1p40) f.ground = (far - (double)RADIUS) * ((far + (double)RADIUS) / (2.0 * (double)RADIUS));
    else {
        const int n = limbs_for(-exact + 4);
        const Num x = num(from_middle.x, METRE, n), y = num(from_middle.y, METRE, n), z = num(from_middle.z, METRE, n);
        const Num ball = over(x * x + y * y + z * z - num(RADIUS * RADIUS, n), (u64)(2 * RADIUS));
        f.ground = real(metres(ball, 0, w.n) - w.sum[w.most]);
    }
    f.value = f.ground;
    f.lean = f.ball - w.lean[w.most];
    for (int i = 0; i < seen_strokes.len; i++) {
        const Seen &s = seen_strokes[i];
        if (s.stroke == without) continue;
        if (s.carve ? s.field > f.value : s.field < f.value) { f.value = s.field; f.lean = s.lean; }
    }
    return f;
}

static Waves at_eye, elsewhere;
static double last_near = 1;                                       // metres
static int exact_for(double near) { const int e = (int)floor(log2(near > 1e-290 ? near : 1e-290)) - 34; return e > -2 ? -2 : e < -METRE ? -METRE : e; }

static Field field_at(Waves &w, const Place &at) {                  // the precision fits itself to what is found
    const Place p = at - middle_of_planet();
    double near = last_near;
    for (int go = 0;; go++) {
        const int exact = exact_for(near);
        work_out(w, at, exact + 20, exact);
        see_strokes(w, p, exact);
        const Field f = field_of(w, p, exact);
        const double found = fabs(f.value);
        if (go == 30 || (found > near * 0x1p-6 || exact == -METRE)) return f;
        near = found > near * 0x1p-40 ? found : near * 0x1p-40;
    }
}

// ── What the graphics chip gets for one picture ─────────────────────────────────────────

static struct { Place at; int unit; } eyes[EYES];                  // unit: the lengths of a picture are counted in 2^unit steps
static Field here;
static double sun_far;
static int finest_unit;

static double exposure = 1;
static int32_t touch[4];
extern "C" void k_exposure(double e) { exposure = e; }
extern "C" void k_pick(int32_t x, int32_t y) { touch[1] = x; touch[2] = y; }

static struct { Place a, b; double radius; int what; } touch_at;    // what the hand did since the last picture
static int touch_steps;
void set_touch(const Place &a, const Place &b, double radius, bool carve) {       // two touches before one picture: the second one counts from the beginning of the first
    if (touch_at.what) { touch_at.b = b; return; }
    touch_at = { a, b, radius, carve ? 1 : 2 };
}


// The eye of picture `index` is where it is now, and looks along these three axes; a pixel is `size` wide. Gives back how near the nearest stone may be, metres.
extern "C" double k_deep_look(int32_t index, int32_t slot, const Vec *right, const Vec *up, const Vec *ahead, double size) {
    const Place &at = named[EYE];
    here = field_at(at_eye, at);
    const Vec p = real(at - middle_of_planet(), METRE), to_sun = { (double)SUN[0] - p.x, (double)SUN[1] - p.y, (double)SUN[2] - p.z };
    const double far = size_of(p), high = far > 2.0 * (double)RADIUS ? far - 1.02 * (double)RADIUS : fabs(here.value) / 1.5;
    sun_far = size_of(to_sun);
    double near = high;
    if (sun_far - (double)SUN_RADIUS < near) near = fabs(sun_far - (double)SUN_RADIUS);
    if (near < 0x1p-888) near = 0x1p-888;
    last_near = near;
    const int bit = METRE + log2_of(near);
    int fine = (bit - 16) & ~15;                                    // so a pixel is 50 units wide or more, everywhere
    if (fine > HOME) fine = HOME;
    if (fine < 0) fine = 0;
    finest_unit = fine;
    eyes[index & (EYES - 1)].at = at;
    eyes[index & (EYES - 1)].unit = bit - 7;

    WorldG *g = (WorldG *)gpu_memory(AT_WORLD);
    if (!g) return near;
    g += slot & (RING - 1);
    g->ground[0] = (float)here.ball.x; g->ground[1] = (float)here.ball.y; g->ground[2] = (float)here.ball.z; g->ground[3] = 0;

    const Vec sun_way = to_sun * (1 / sun_far);
    g->scale[1] = LONGEST + METRE - fine; g->scale[2] = bit - 7 - fine; g->scale[3] = (int32_t)seed;
    g->sun[0] = (float)sun_way.x; g->sun[1] = (float)sun_way.y; g->sun[2] = (float)sun_way.z; g->sun[3] = (float)exposure;
    touch[0] = touch_steps = 0;
    if (touch_at.what) {
        const int unit = bit - 7;
        const Vec ends[2] = { real(touch_at.a - at, unit), real(touch_at.b - at, unit) };
        float *to[2] = { g->touch_a, g->touch_b };
        double most = 1e300;
        for (int i = 0; i < 2; i++) {
            to[i][0] = (float)dot(ends[i], *right); to[i][1] = (float)-dot(ends[i], *up); to[i][2] = (float)dot(ends[i], *ahead);
            most = fmin(most, size_of(ends[i]));
        }
        const double wide = touch_at.radius * ldexp(1, METRE - unit), far = fmax(most, wide);
        g->touch_a[3] = (float)wide; g->touch_b[3] = 0;
        if (wide > far * size * 0.5) {                             // it is large enough to be seen
            touch[0] = touch_at.what;
            const int w = (int)ceil((log2(far + 3 * wide) + unit - fine - 30) / 16);
            touch[3] = w < 0 ? 0 : w > (HOME - fine) / 16 ? (HOME - fine) / 16 : w;
            // How many sizes of nodes are there, from the smallest one that holds the whole touch, down to a pixel?
            int top = 0;
            const Big *p[2][3] = { { &touch_at.a.x, &touch_at.a.y, &touch_at.a.z }, { &touch_at.b.x, &touch_at.b.y, &touch_at.b.z } };
            const Big edge = big(1.3 * touch_at.radius, METRE);
            for (int a = 0; a < 3; a++) {
                const Big one = *p[0][a] - edge, two = *p[0][a] + edge, three = *p[1][a] - edge, four = *p[1][a] + edge;
                for (int i = LIMBS - 1; i >= 0; i--) {
                    const u64 other = (one.d[i] ^ two.d[i]) | (one.d[i] ^ three.d[i]) | (one.d[i] ^ four.d[i]);
                    if (other) { const int h = i * 64 + 63 - __builtin_clzll(other); if (h > top) top = h; break; }
                }
            }
            const int pixel = unit + (int)floor(log2(fmax(far - wide, 1) * size));
            touch_steps = (top - pixel) / 2 + 2;
            touch_steps = touch_steps < 2 ? 2 : touch_steps > 24 ? 24 : touch_steps;
        }
        touch_at.what = 0;
    }
    memcpy(g->touch, touch, sizeof touch);

    for (int j = 0; j <= at_eye.most && j < WAVES; j++) {
        WaveG &w = g->waves[j];
        const bool real_one = j < at_eye.most;
        for (int a = 0; a < 3; a++) { w.cell[a] = real_one ? at_eye.cell[j][a] : 0; w.part[a] = real_one ? (float)at_eye.part[j][a] : 0; }
        w.rest = (float)at_eye.rest[j];
        w.tone = (float)at_eye.tone[j];
        w.lean[0] = (float)at_eye.lean[j].x; w.lean[1] = (float)at_eye.lean[j].y; w.lean[2] = (float)at_eye.lean[j].z;
    }

    // The windows. Each is a cube of 2^32 units around the eye, with units 2^16 times as large as in the one before. The largest is the home cube and stays where it is.
    const Big *axis[3] = { &at.x, &at.y, &at.z };
    bool at_home = true;
    for (int a = 0; a < 3; a++) { const Big top = whole_of(*axis[a], HOME + 32); for (int i = 0; i < LIMBS; i++) at_home = at_home && !top.d[i]; }
    bool inside = at_home;
    if (at_home) for (int a = 0; a < 3; a++) { const u32 c = bits_at(*axis[a], HOME); inside = inside && c > 0x10000u && c < 0xffff0000u; }
    const int windows = (HOME - fine) / 16 + 1;
    g->scale[0] = windows;
    u32 corner[WINDOWS][3];
    for (int i = 0; i < windows; i++) {
        const int unit = fine + 16 * i;
        WindowG &w = g->windows[i];
        memset(&w, 0, sizeof w);
        const double metre = ldexp(1, METRE - unit);               // in units
        w.ground = (float)(here.ground * metre);
        w.curve = (float)(1 / ((double)RADIUS * metre));
        if (unit == HOME) {
            for (int a = 0; a < 3; a++) {
                corner[i][a] = 0;
                if (at_home) { w.eye[a] = bits_at(*axis[a], HOME); w.part[a] = (float)part_below(*axis[a], HOME); continue; }
                double v = real(*axis[a], HOME);
                const double in = v < 0 ? 0 : v > 4294967040.0 ? 4294967040.0 : floor(v);       // the eye is far outside: whole numbers up to the cube, the rest as a fraction
                w.eye[a] = (u32)in;
                w.part[a] = (float)(v - in);
            }
            continue;
        }
        w.base = inside ? 0 : 3;
        for (int a = 0; a < 3; a++) {
            const u32 cell = bits_at(*axis[a], unit + 30), low = bits_at(*axis[a], unit) & 0x3fffffffu;
            const u32 back = low >> 29 ? 1 : 2;                      // so the eye is always between 1.5 and 2.5 of the 4 cells
            corner[i][a] = cell - back;
            w.eye[a] = back << 30 | low;
            w.part[a] = (float)part_below(*axis[a], unit);
        }
    }
    for (int i = 0; i + 1 < windows; i++) for (int a = 0; a < 3; a++) g->windows[i].up[a] = (corner[i][a] << 14) - (corner[i + 1][a] << 30);

    // Which strokes touch which window? In a window that lies inside a stroke as a whole, everything older than it is gone.
    static List<int> in[WINDOWS];
    for (int i = 0; i < windows; i++) in[i].clear();
    for (int s = 0; s < seen_strokes.len; s++) {
        const Seen &e = seen_strokes[s];
        const double rough = 0.15 * e.radius;
        if (e.radius < e.off * 0x1p-15) continue;                  // less than a 50th of a pixel: no cell is that small there, and from nearer the stone gets new cells
        for (int i = 0; i < windows; i++) {
            const double unit = ldexp(1, fine + 16 * i - METRE);
            if (e.radius < 4 * unit) break;                        // too small to be seen in this window, and in all larger ones
            const double wide = 0x1p32 * 1.15 * unit;
            if (e.off - rough > wide) continue;
            if (e.off + rough < -wide) { in[i].clear(); g->windows[i].base = e.carve ? 1 : 2; continue; }
            in[i].push(s);
        }
    }
    const auto sun_in = [&](int i) { return sun_far - (double)SUN_RADIUS < ldexp(1, 33 - (METRE - fine - 16 * i)) || i == windows - 1; };
    int cluster = 0, over = -CLUSTERS;                             // more than 32,000 parts of strokes in view: the oldest ones are left out, but never the sun, which comes last
    for (int i = 0; i < windows; i++) over += (in[i].len + sun_in(i) + IN_CLUSTER - 1) / IN_CLUSTER;
    for (int i = 0; i < windows; i++) {
        WindowG &w = g->windows[i];
        const double metre = ldexp(1, METRE - fine - 16 * i);
        const int all = in[i].len + sun_in(i);
        int need = (all + IN_CLUSTER - 1) / IN_CLUSTER;
        if (over > 0 && need > 1) { const int less = over < need - 1 ? over : need - 1; need -= less; over -= less; }
        const int skip = all > need * IN_CLUSTER ? all - need * IN_CLUSTER : 0;
        w.first = (u32)cluster;
        w.count = (u32)need;
        Vec low8, high8;                                           // around eight times sixteen
        bool always8 = false;
        for (int c = 0; c < need; c++) {
            Vec low = { 1e300, 1e300, 1e300 }, high = low * -1;
            bool always = false;
            if (!(c & 7)) { low8 = low; high8 = high; always8 = false; }
            for (int k = 0; k < IN_CLUSTER; k++) {
                PrimG &t = g->prims[(cluster + c) * IN_CLUSTER + k];
                const int which = skip + c * IN_CLUSTER + k;
                if (which >= all) { memset(&t, 0, sizeof t); continue; }
                double radius;
                Vec a, b;
                if (which == in[i].len) {                          // the sun comes last
                    radius = (double)SUN_RADIUS;
                    const Vec n = to_sun * (-1 / radius);
                    t = { { (float)n.x, (float)n.y, (float)n.z }, (float)(1 / (radius * metre)), { 0, 0, 0 }, 1u | 2u, (float)((sun_far * sun_far - radius * radius) / (2 * radius) * metre), 0, 0, 0 };
                    a = b = n * -1;
                } else {
                    const Seen &e = seen_strokes[in[i][which]];
                    radius = e.radius;
                    t = { { (float)e.n.x, (float)e.n.y, (float)e.n.z }, (float)(1 / (radius * metre)), { (float)e.along.x, (float)e.along.y, (float)e.along.z },
                          1u | (e.carve ? 4u : 0u) | 8u | (u32)e.j << 8, (float)(e.a * metre), (float)(e.side * metre), (float)(e.b * metre), (float)e.per };
                    a = e.n * -1; b = a + e.along;
                }
                const double size = radius * metre;
                if (size > 0x1p60) { always = true; continue; }
                const double edge = 1.2;
                const Vec *both[2] = { &a, &b };
                for (const Vec *v : both) {
                    const Vec l = (*v - Vec{ edge, edge, edge }) * size, h = (*v + Vec{ edge, edge, edge }) * size;
                    low = { fmin(low.x, l.x), fmin(low.y, l.y), fmin(low.z, l.z) }; high = { fmax(high.x, h.x), fmax(high.y, h.y), fmax(high.z, h.z) };
                }
            }
            const auto ball = [](bool always, Vec low, Vec high) -> ClusterG {
                if (always) return { { 0, 0, 0 }, 1e30f };
                const Vec m = (low + high) * 0.5;
                return { { (float)m.x, (float)m.y, (float)m.z }, (float)(size_of(high - low) * 0.5) };
            };
            g->clusters[cluster + c] = ball(always, low, high);
            low8 = { fmin(low8.x, low.x), fmin(low8.y, low.y), fmin(low8.z, low.z) }; high8 = { fmax(high8.x, high.x), fmax(high8.y, high.y), fmax(high8.z, high.z) };
            always8 = always8 || always;
            g->groups[cluster + (c & ~7)] = ball(always8, low8, high8);
        }
        cluster += need;
    }
    return near;
}

// 0: the smallest unit, as a number of bits. 1: how many windows. 2: the unit of a picture's lengths. 3: J of the smallest window (see rule.glsl). 4: the field at the eye, metres.
// 5 to 7: which way out of the stone. 8: height above the smooth ball. 9 to 11: straight up. 12: metres to the sun, from its surface. 13 to 15: towards the sun. 16: waves in use.
extern "C" double k_deep_number(int32_t what, int32_t index) {
    const Vec p = real(named[EYE] - middle_of_planet(), METRE), s = { (double)SUN[0], (double)SUN[1], (double)SUN[2] };
    const double far = size_of(p), bend = size_of(here.lean);
    switch (what) {
        case 0: return finest_unit;
        case 1: return (HOME - finest_unit) / 16 + 1;
        case 2: return eyes[index & (EYES - 1)].unit;
        case 3: return LONGEST + METRE - finest_unit;
        case 4: return here.value;
        case 5: return here.lean.x / bend;
        case 6: return here.lean.y / bend;
        case 7: return here.lean.z / bend;
        case 8: return far - (double)RADIUS;
        case 9: return p.x / far;
        case 10: return p.y / far;
        case 11: return p.z / far;
        case 12: return sun_far - (double)SUN_RADIUS;
        case 13: return s.x / size_of(s);
        case 14: return s.y / size_of(s);
        case 15: return s.z / size_of(s);
        case 16: return at_eye.most;
        case 17: return bend;
        case 18: return touch_steps;                               // steps for mend.comp. 0: the hand changed nothing
        case 19: return sun_far;
        case 20: return far;
    }
    return 0;
}

// ── Moving ──────────────────────────────────────────────────────────────────────────────

extern "C" void k_place_go(int32_t which, const Vec *by) { named[which] = named[which] + place(*by, METRE); }      // metres
extern "C" void k_place_copy(int32_t to, int32_t from) { named[to] = named[from]; }
extern "C" void k_place_eye(int32_t to, int32_t index) { named[to] = eyes[index & (EYES - 1)].at; }                // where the eye of a picture was
extern "C" void k_place_between(int32_t a, int32_t b, Vec *out) { *out = real(named[a] - named[b], METRE); }       // a - b, metres
extern "C" void k_eye_moved(int32_t from, int32_t to, Vec *out) {   // the eye of picture `from` minus that of `to`, in the unit of `to`
    *out = real(eyes[from & (EYES - 1)].at - eyes[to & (EYES - 1)].at, eyes[to & (EYES - 1)].unit);
}
extern "C" void k_place_on_ground(int32_t which, double high) {     // this high above the stone, straight up or down from where it is
    for (int go = 0; go < 2000; go++) {                             // the field changes at most 2.2 times as fast as the way: so short steps from above never go through thin stone into a hollow
        last_near = fabs(high);
        const Field f = field_at(elsewhere, named[which]);
        const Vec up = real(named[which] - middle_of_planet(), METRE);
        const double off = f.value - high;
        named[which] = named[which] + place(up * (-0.45 * off / size_of(up)), METRE);
        if (fabs(off) < 0.001 * high) break;
    }
}
extern "C" void k_place_start(int32_t which) {                      // where a new kosmos begins
    named[which] = middle_of_planet() + place(START * (double)RADIUS, METRE);
}
extern "C" void k_place_up(int32_t which, Vec *out) { const Vec p = real(named[which] - middle_of_planet(), METRE); *out = p * (1 / size_of(p)); }        // away from the middle of the planet
extern "C" double k_place_far(int32_t which) { return size_of(real(named[which] - middle_of_planet(), METRE)); }
extern "C" double k_field(int32_t which, Vec *lean) {               // how far it is to the stone from somewhere, about, metres. Below 0: inside
    const Field f = field_at(elsewhere, named[which]);
    *lean = f.lean;
    return f.value * (2 / (1 + fmax(size_of(f.ball), 1)));         // the field of a ball grows with the square of the distance: far away that is not how far it is
}
// A ray from the eye along `way` (length 1), for the finger of a person: where does it meet the stone? `guess`: about how far, metres. The place gets a name. last: without
// the newest stroke, so that a hand that moves on does not dig into its own trench. Gives back how far it is; below 0: nowhere.
extern "C" double k_ray(const Vec *way, double guess, bool last, int32_t which, Vec *out) {
    if (!(guess > 0) || !(guess < 1e30)) return -1;
    without = last ? strokes.len - 1 : -1;
    double t = guess, found = -1;
    const double old = last_near;
    for (int go = 0; go < 24; go++) {
        const Place at = named[EYE] + place(*way * t, METRE);
        const int fine = log2_of(t) - 10;                          // a pixel is about a thousandth of the way
        work_out(elsewhere, at, fine, fine - 24);
        const Place p = at - middle_of_planet();
        see_strokes(elsewhere, p, fine - 24);
        const Field f = field_of(elsewhere, p, fine - 24);
        *out = f.lean * (1 / size_of(f.lean));
        if (fabs(f.value) < t * 0.0005) { named[which] = at; found = t; break; }
        const double down = -dot(f.lean, *way), step = f.value / fmax(down, 0.35);
        t += fmax(fmin(step, 0.25 * t), -0.25 * t);
        if (go > 16 && f.value > 0.02 * t) break;                  // it goes past
    }
    without = -1;
    last_near = old;
    return found;
}
// For tests: the field at a point seen from the eye. `near`: how exact, metres.
extern "C" double k_field_from_eye(const Vec *by, double near) {
    last_near = near;
    const Field f = field_at(elsewhere, named[EYE] + place(*by, METRE));
    return f.value;
}
void places_changed() { last_near = 1; from_first.clear(); }
extern "C" int32_t k_world_bytes(void) { return (int32_t)(sizeof(WorldG) * RING); }
extern "C" void k_seed(uint32_t s) { seed = s; }
