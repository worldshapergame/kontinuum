// The kosmos: everything that has to be exact. Places are whole numbers of 256 bits (big.h). The graphics chip never sees them: before each picture it gets the eye's place
// in fourteen windows, one inside the other, each 65,536 times finer than the next, and everything else as seen from the eye. A pixel is a certain part of its distance, and
// so are the mistakes of numbers seen from the eye. That is why nothing shakes, whether one looks at a grain of dust or from another galaxy.
//
// The rule of the stone is that of Stage 0 (shaders/relief.glsl), at the same places: a ball of 950 km radius with waves on it, each half as long as the one before. There
// the waves ended at a millimetre. Here they never end. Then come the strokes of the brush, one after the other. shaders/kosmos/rule.glsl asks the same rule.
#include "kosmos.h"
#include <algorithm>
#include <cstdlib>

namespace {

// ── The rule ────────────────────────────────────────────────────────────────────────────

enum { METRE = 160, LONGEST = 176, SAME = 149 };                   // 2^160 units are a metre. The longest wave is 2^176 units, 64 km. Wave k here is wave k - 149 of Stage 0
const double M = std::ldexp(1.0, METRE);
const double STONE = 950000 * M, SUN_FAR = 1.5e11 * M, SUN_SIZE = 6.96e8 * M;
const double HIGHEST = 6000 * M;                                   // no hill is higher, no valley deeper
const Vec START = unit({ 0.3, 0.8, 0.52 });                        // where one stands first
Vec sun_way() {                                                    // from the stone to the sun: low over the hills at the start
    Vec side = unit(cross({ 0, 0, 1 }, START)), ahead = cross(START, side);
    return unit(START * 0.22 + side * 0.85 + ahead * 0.3);
}
Vec glow_way() {                                                   // to the bright middle of the galaxy: on the other side, so that shadows have a shape, too
    Vec side = unit(cross({ 0, 0, 1 }, START)), ahead = cross(START, side);
    return unit(START * 0.45 - side * 0.8 + ahead * 0.35);
}
Place middle() { Big m = (big(1) << 255) + (big(1) << 180); return { { m, m, m } }; }       // of the stone

int chance(uint32_t x, uint32_t y, uint32_t z, int wave) {         // -65535 to 65535
    uint32_t h = x * 0x8da6b343u ^ y * 0xd8163841u ^ z * 0xcb1ab31fu ^ (uint32_t)(wave - SAME) * 0x9e3779b9u;
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 13;
    return (int)(h & 0xffffu) * 2 - 65535;
}
double flat(int wave) { return wave - SAME >= 22 ? (double)0.012f : (double)0.05f; }       // waves longer than 2 km are flatter

struct Corners { int v[8]; };
Corners corners_of(const Place &p, int wave) {
    uint32_t c[3];
    for (int i = 0; i < 3; i++) c[i] = (uint32_t)(p.at[i] >> wave).w[0];
    Corners r;
    for (int i = 0; i < 8; i++) r.v[i] = chance(c[0] + (i & 1), c[1] + (i >> 1 & 1), c[2] + (i >> 2), wave);
    return r;
}
struct Slope { Vec by; double high; };                             // height and its change for each unit
Slope wave_at(const Place &p, int wave) {                          // with the 16 digits of a double
    Corners c = corners_of(p, wave);
    double u[3], du[3];
    for (int i = 0; i < 3; i++) {
        double f = std::ldexp((double)(p.at[i] << (256 - wave)).w[3], -64);
        u[i] = f * f * (3 - 2 * f); du[i] = 6 * f * (1 - f);
    }
    const int *v = c.v;
    double a = v[0], k1 = v[1] - v[0], k2 = v[2] - v[0], k3 = v[4] - v[0], k4 = v[0] - v[1] - v[2] + v[3], k5 = v[0] - v[2] - v[4] + v[6], k6 = v[0] - v[1] - v[4] + v[5],
           k7 = -v[0] + v[1] + v[2] - v[3] + v[4] - v[5] - v[6] + v[7];
    double s = flat(wave) / 65535;
    return { { du[0] * (k1 + k4 * u[1] + k6 * u[2] + k7 * u[1] * u[2]) * s, du[1] * (k2 + k5 * u[2] + k4 * u[0] + k7 * u[2] * u[0]) * s, du[2] * (k3 + k6 * u[0] + k5 * u[1] + k7 * u[0] * u[1]) * s },
             std::ldexp((a + k1 * u[0] + k2 * u[1] + k3 * u[2] + k4 * u[0] * u[1] + k5 * u[1] * u[2] + k6 * u[2] * u[0] + k7 * u[0] * u[1] * u[2]) * s, wave) };
}
Big wave_exactly(const Place &p, int wave) {                       // to one unit or two
    Corners c = corners_of(p, wave);
    Big u[3], three = big(3) << 192;
    for (int i = 0; i < 3; i++) {
        Big f = p.at[i] << (256 - wave) >> 64;
        u[i] = times(three - (f << 1), times(f, f));
    }
    Big v[8];
    for (int i = 0; i < 8; i++) { Big a = big((uint64_t)std::abs(c.v[i])) << 192; v[i] = c.v[i] < 0 ? -a : a; }
    for (int i = 0; i < 4; i++) v[i] = v[2 * i] + times(v[2 * i + 1] - v[2 * i], u[0]);
    for (int i = 0; i < 2; i++) v[i] = v[2 * i] + times(v[2 * i + 1] - v[2 * i], u[1]);
    Big h = v[0] + times(v[1] - v[0], u[2]);
    return shift_signed(times(h, from_double(std::ldexp(flat(wave) / 65535, 192))), 192 - wave);
}

// ── What there is ───────────────────────────────────────────────────────────────────────

// Everything is made of rounded lines: a ball is a line without length. The stone is the first one, the sun the second, then the strokes come in their order.
struct Line {
    Place from;
    Vec along;                                                     // of length 1
    double length, size;                                           // size: how thick it is, from its middle
    int waves;                                                     // the longest wave on it. 0: it is smooth
    bool carve;
};
const int GROUP = 64;
enum { STONE_LINE, SUN_LINE, FIRST_STROKE };
enum { MOST_LINES = 64 * 64 * 64, MOST_CHANGED = 8 };

Kosmos kosmos;
std::vector<Line> lines;
std::vector<uint8_t> line_dirty;                                   // for each group: its lines have to be sent anew
double reach_all;                                                  // everything but the sun lies in a ball of this size around the middle of the stone

struct Near {                                                      // a line, seen from a place
    Vec to;                                                        // from the nearest place on it to here
    Big high;                                                      // how far from its surface, exactly
    double over, low, most;                                        // where along it that is: it goes on by `low` below zero and by `most`; `over`: so far before its end or behind it
};
Near near_of(const Line &l, const Place &p) {
    Near n;
    Vec v = from_to(l.from, p);
    double s = dot(v, l.along), in = std::fmin(std::fmax(s, 0), l.length);
    n.to = v - l.along * in;
    n.over = s - in; n.low = -in; n.most = l.length - in;
    double far = length(n.to), high = far - l.size;
    if (std::fabs(high) > 0.25 * l.size) { n.high = from_double(high); return n; }
    // Near its surface, the digits of a double do not reach: over the smooth ball they end at 10^-10 m, and the waves take most of the height away again. With rounded numbers the ground would jump
    // by that much whenever the eye moves. So the place on the line is worked out exactly, too: the line is all places from + along * t, for exact numbers t from 0 to its length.
    Big d[3], t = from_double(in);
    for (int go = 0; ; go++) {
        for (int i = 0; i < 3; i++) {
            d[i] = p.at[i] - l.from.at[i];
            if (l.length > 0) { double a = i == 0 ? l.along.x : i == 1 ? l.along.y : l.along.z; Big part = times(t, from_double(std::ldexp(std::fabs(a), 192))); d[i] = a < 0 ? d[i] + part : d[i] - part; }
        }
        n.to = { to_double(d[0]), to_double(d[1]), to_double(d[2]) };
        if (l.length <= 0 || in <= 0 || in >= l.length || go == 1) break;
        t += from_double(dot(n.to, l.along));                      // how far that is from being the nearest place
    }
    n.high = length_of(d) - from_double(l.size);
    return n;
}

// ── The eye ─────────────────────────────────────────────────────────────────────────────

Place eye;
Vec right, up, ahead;                                              // of the camera
double pixel = 0.001;                                              // how large one is, seen from the eye
int wide = 384, high = 840;

Big sums[LONGEST + 2];                                             // sums[k]: all waves longer than 2^k, at the eye
Vec slopes[LONGEST + 2];
int lowest = LONGEST;                                              // so far down they are known
double nearest = M;                                                // no stone is nearer to the eye than this. units
Vec away = START;                                                  // from the nearest stone
bool inside;                                                       // the eye is inside the stone
int base = 147, from_window = 9, longest_near = 170;               // base: seen from the eye, lengths are counted in 2^base units. from_window: the finest one that is needed

double surface_at_eye(Vec &n) {                                    // how far it is to the ground, roughly, and which way is out. Below 0: inside
    double d = 1e300;
    for (size_t i = 0; i < lines.size(); i++) {
        if (i == SUN_LINE) continue;
        const Line &l = lines[i];
        if (i >= FIRST_STROKE) {                                   // too far away to matter?
            double most = length(from_to(l.from, eye)) - l.length - 1.2 * l.size;
            if (most > (l.carve ? 0 : std::fabs(d)) + 4 * nearest) continue;
        }
        Near a = near_of(l, eye);
        int w = std::max(l.waves, lowest);
        double f = to_double(l.waves > lowest ? a.high + sums[w] - sums[lowest] : a.high);
        Vec by = unit(a.to) - (l.waves > lowest ? slopes[lowest] - slopes[w] : Vec{ 0, 0, 0 });
        if (!l.carve ? f < d : -f > d) { d = l.carve ? -f : f; n = l.carve ? by * -1 : by; }
    }
    return d;
}

Place looked;                                                      // where the eye was then
int summed = LONGEST + 1;                                          // sums and slopes are right for that place from here on
bool same_lines;                                                   // and the lines are still those of that time
void look_around() {                                               // after the eye moved: the rule at its new place
    bool still = summed <= LONGEST && looked.at[0] == eye.at[0] && looked.at[1] == eye.at[1] && looked.at[2] == eye.at[2];
    if (still && same_lines) return;
    if (!still) { looked = eye; summed = LONGEST; sums[LONGEST] = big(); slopes[LONGEST] = { 0, 0, 0 }; }
    same_lines = true;
    lowest = std::max(1, std::min(LONGEST - 1, base - 6));
    for (int again = 0; again < 40; again++) {
        for (; summed > lowest; summed--) {
            Slope s = wave_at(eye, summed);
            slopes[summed - 1] = slopes[summed] + s.by;
            sums[summed - 1] = sums[summed] + wave_exactly(eye, summed);
        }
        Vec n = away;
        double d = surface_at_eye(n);
        inside = d < 0;
        away = unit(n);
        double sun = length(from_to(lines[SUN_LINE].from, eye)) - SUN_SIZE;
        nearest = std::fmin(std::fabs(d) / 1.6, std::fabs(sun));
        nearest = std::fmax(nearest, std::ldexp(1.0, 30));
        int fits = std::max(1, std::min(LONGEST - 1, (int)std::floor(std::log2(nearest)) - 13 - 6));
        if (fits >= lowest) break;                                 // the eye came much closer: finer waves count now
        lowest = std::max(fits, lowest - 24);
    }
    base = (int)std::floor(std::log2(nearest)) - 13;
    from_window = std::max(1, std::min(14, (int)std::floor((std::log2(nearest) - 13) / 16)));
    longest_near = std::max(lowest + 1, std::min((int)LONGEST, (int)std::floor(std::log2(nearest)) + 10));
}

Vec along(double x, double y) {                                    // through a pixel, one unit deep
    double a = (x - wide * 0.5) * pixel, b = (y - high * 0.5) * pixel;
    return ahead + right * a - up * b;
}

// The surface near the place eye + r, for waves from 2^least on. Long waves are straight here.
double field(Vec r, int least, size_t many, const std::vector<int> &which, const std::vector<Near> &nears, Vec *normal) {
    Place p = eye + r;
    double x = std::fmax(length(r), nearest * 0.25);
    int cut = std::min((int)LONGEST, std::max(longest_near, (int)std::ceil(std::log2(x)) + 24));
    double part[LONGEST + 2]; Vec by[LONGEST + 2];                 // waves up to 2^k
    least = std::max(1, std::min(least, cut));
    double sum = 0; Vec slope = { 0, 0, 0 };
    for (int k = 0; k < least; k++) { part[k] = 0; by[k] = { 0, 0, 0 }; }
    for (int k = least; k <= cut; k++) { Slope s = wave_at(p, k); sum += s.high; slope = slope + s.by; part[k] = sum; by[k] = slope; }
    double d = 1e300;
    for (size_t j = 0; j < many; j++) {
        const Line &l = lines[which[j]];
        const Near &a = nears[j];
        double on = std::fmin(std::fmax(dot(r, l.along) + a.over, a.low), a.most);
        Vec go = r - l.along * on, v = a.to + go;
        double s = 1 / std::fmax(length(v), l.size), f;
        f = (2 * dot(a.to * s, go) + dot(go * s, go)) / (length(v) * s + length(a.to) * s);
        Vec n = unit(v);
        if (l.waves > cut) {
            f += to_double(a.high + sums[l.waves] - sums[longest_near]) + to_double(sums[longest_near] - sums[cut]) - dot(slopes[cut] - slopes[l.waves], r) - part[cut];
            n = n - (slopes[cut] - slopes[l.waves]) - by[cut];
        } else { f += to_double(a.high) - part[l.waves]; n = n - by[l.waves]; }
        if (!l.carve ? f < d : -f > d) { d = l.carve ? -f : f; if (normal) *normal = l.carve ? n * -1 : n; }
    }
    return d;
}

// How far is the stone in this direction? Below 0: there is none. The first `strokes` lines count.
double cast(Vec d, size_t strokes) {
    d = unit(d);
    Vec from = from_to(lines[STONE_LINE].from, eye);
    double b = dot(from, d), all = std::fmax(reach_all, length(from) * 1e-12), t = 0, end;
    Vec beside = from - d * b;
    double q = length(beside);
    if (q >= all) return -1;
    double half = std::sqrt((all - q) * (all + q));
    end = half - b;
    if (end <= 0) return -1;
    t = std::fmax(-half - b, nearest * 0.5);
    std::vector<int> which; std::vector<Near> nears;
    for (size_t i = 0; i < strokes; i++) {
        if (i == SUN_LINE) continue;
        const Line &l = lines[i];
        if (i >= FIRST_STROKE) {                                   // only what lies near this ray
            Vec v = from_to(eye, l.from + l.along * (l.length / 2));
            double s = std::fmax(dot(v, d), 0);
            if (length(v - d * s) > l.length / 2 + 1.3 * l.size) continue;
        }
        which.push_back((int)i); nears.push_back(near_of(l, eye));
    }
    double last = t;
    for (int go = 0; go < 600 && t < end; go++) {
        int least = (int)std::floor(std::log2(2 * pixel * t));
        double f = field(d * t, least, which.size(), which, nears, nullptr);
        if (f < 0.3 * pixel * t) {
            double a = last, z = t;                                // between the last place outside and this one
            if (f < 0) for (int k = 0; k < 24; k++) { double m = (a + z) / 2; if (field(d * m, least, which.size(), which, nears, nullptr) > 0) a = m; else z = m; }
            return z;
        }
        last = t;
        t += std::fmax(f * 0.55, 0.4 * pixel * t);
    }
    return -1;
}

// ── Moving ──────────────────────────────────────────────────────────────────────────────

double scale = 1;                                                  // of the view. 1: that of a person. Zooming changes it, walking does not
Place focus; bool has_focus;                                       // the place that zooming goes to
double focus_far = M;
bool gliding; double glide_rate;                                   // on the way back to the body
bool left_body;                                                    // two fingers took the view away from the body. The body stays where it stood until its own feet move it
Place before_eye; Vec before_right, before_up, before_ahead; int before_base; double before_pixel; int before_wide, before_high;

Vec turned(Vec v, Vec about, double angle) { double c = std::cos(angle), s = std::sin(angle); return v * c + cross(about, v) * s + about * (dot(about, v) * (1 - c)); }
void turn_all(Vec about, double angle) { right = turned(right, about, angle); up = turned(up, about, angle); ahead = turned(ahead, about, angle); }
void tidy() { ahead = unit(ahead); right = unit(right - ahead * dot(ahead, right)); up = cross(right, ahead); }
Vec sky() { return unit(from_to(lines[STONE_LINE].from, eye)); }
double over_ball() { return length(from_to(lines[STONE_LINE].from, eye)) - STONE; }

void keep_out() {                                                  // the eye is never inside the stone
    double least = 0.2 * scale * M;
    if (gliding) least = std::fmin(least, 0.02 * length(from_to(eye, kosmos.body)) + 0.2 * M);
    for (int go = 0; go < 12; go++) {
        look_around();
        double d = (inside ? -1.0 : 1.0) * nearest * 1.6;
        if (d >= least * 0.999) return;
        eye = eye + away * ((least - d) * 1.05);
    }
}
// The way over the ground follows the ground, when it is as smooth as it looks from there: only waves longer than twice the height count, and longer than half a second of the
// way. So small stones do not shake the eye. Gives the longest wave that does not count.
double over_waves(int k) { return to_double(near_of(lines[STONE_LINE], eye).high - sums[k]); }
int smooth_wave(double speed) {
    for (int k = lowest; k < LONGEST; k++) if (std::ldexp(1.0, k) > 2 * std::fabs(over_waves(k)) + scale * M + speed) return k;
    return LONGEST;
}

// ── The brush ───────────────────────────────────────────────────────────────────────────

struct Drawing {
    bool on = false;
    size_t before = 0;                                             // so many lines were there before it: the finger feels only those
    Stroke stroke;
    std::vector<Place> passed;                                     // since the last point that is fixed
    bool open = false;                                             // the last line still moves
} drawing;
std::vector<Line> changed;                                         // since the last picture, always two: a line as it was, and as it is now. Size 0: there was none
size_t last_changed;
bool light_changed;

size_t groups() { return (lines.size() + GROUP - 1) / GROUP; }
void put_line(size_t i, const Line &l) {
    if (i >= MOST_LINES) return;
    if (!changed.empty() && last_changed == i && i < lines.size()) changed.back() = l;         // twice since the last picture: only how it was then and how it is now count
    else {
        Line before = l;
        before.size = 0;                                           // there was none
        changed.push_back(i < lines.size() ? lines[i] : before);
        changed.push_back(l);
    }
    last_changed = i; same_lines = false;
    if (i < lines.size()) lines[i] = l; else lines.push_back(l);
    if (line_dirty.size() < groups()) line_dirty.resize(groups(), 1);
    line_dirty[i / GROUP] = 1;
    double far = std::fmax(length(from_to(lines[STONE_LINE].from, l.from)), length(from_to(lines[STONE_LINE].from, l.from + l.along * l.length))) + 1.2 * l.size;
    if (!l.carve) reach_all = std::fmax(reach_all, far);
    light_changed = true;
}
double size_of(int size) { return std::exp2(size / 8.0); }
Line line_of(const Place &a, const Place &b, int size, bool carve) {
    Vec v = from_to(a, b);
    double l = length(v);
    return { a, l > 0 ? v * (1 / l) : Vec{ 1, 0, 0 }, l, size_of(size), std::max(0, size / 8 - 1), carve };
}
Place on_grid(const Place &p, int size) {
    int g = grid_of(size);
    if (g == 0) return p;
    Place r;
    for (int i = 0; i < 3; i++) r.at[i] = (p.at[i] + (big(1) << (g - 1))) >> g << g;
    return r;
}
bool same(const Place &a, const Place &b) { return a.at[0] == b.at[0] && a.at[1] == b.at[1] && a.at[2] == b.at[2]; }
double beside(const Place &p, const Place &a, const Place &b) { Near n = near_of(line_of(a, b, 0, false), p); return length(n.to); }

void add_strokes() {                                               // all lines of a kosmos that was opened
    for (const Stroke &s : kosmos.strokes) for (size_t i = 0; i < s.points.size(); i++)
        if (i > 0 || s.points.size() == 1) put_line(lines.size(), line_of(s.points[i ? i - 1 : 0], s.points[i], s.size, s.carve));
}

void begin_all() {                                                 // a kosmos without strokes
    lines.clear(); changed.clear(); line_dirty.assign(1, 1); same_lines = false;
    lines.push_back({ middle(), { 1, 0, 0 }, 0, STONE, LONGEST, false });
    lines.push_back({ middle() + sun_way() * SUN_FAR, { 1, 0, 0 }, 0, SUN_SIZE, 0, false });
    reach_all = STONE + HIGHEST;
    drawing = Drawing();
    base = 147; nearest = M; scale = 1; gliding = left_body = false; has_focus = false;
}

// ── For the graphics chip ───────────────────────────────────────────────────────────────

enum { WORLD = 7, WINDOWS = 16, WAVES = 192, GROUPS = 4096 };
struct Window { uint32_t eye[4]; float part[4]; uint32_t low[4], high[4]; };
struct Header {                                                    // the same words as `World` in shaders/kosmos/common.glsl
    float sun[4], up[4], glow[4];
    int32_t base[4];                                               // base, the finest window, the longest wave that is nearly straight near the eye, turn since something changed
    uint32_t count[4];                                             // lines, groups, supers, changed lines
    float light[4];                                                // how bright, how long light is remembered, the sun's brightness for its size, how far everything reaches
    float lamp[2][4];                                              // the sun and the stone as points: where on the picture, how large in pixels, how bright
    float start[4];                                                // how near the nearest stone is: in steps of the finest window, in far units; is the eye in the stone; how far it moved since the last picture
    Window windows[WINDOWS];
    float waves[WAVES][4];
    float changed[MOST_CHANGED * 3][4];
    float supers[64][4];
};
struct { Header h; float groups[GROUPS][4]; float line[GROUP * 3][4]; } out;
struct Told { Place from; double reach, size; int near; };        // for each group: where the eye was when it was sent, and how far it may go before that is wrong
std::vector<Told> told;
struct { bool known; Big low[3]; } windows[WINDOWS];
int since_change = 1 << 20;

float far_float(double v) { v = std::ldexp(v, -128); return (float)(std::fabs(v) < 1e38 ? v : v < 0 ? -1e38 : 1e38); }      // lengths seen from the eye are sent in 2^128 units: 0.2 nm. So everything fits
void put_words(float to[3][4], const Line &l) {
    Near a = near_of(l, eye);
    to[0][0] = far_float(a.to.x); to[0][1] = far_float(a.to.y); to[0][2] = far_float(a.to.z); to[0][3] = far_float(l.carve ? -l.size : l.size);
    to[1][0] = (float)l.along.x; to[1][1] = (float)l.along.y; to[1][2] = (float)l.along.z; to[1][3] = far_float(to_double(a.high));
    to[2][0] = l.waves >= longest_near ? far_float(to_double(a.high + sums[l.waves] - sums[longest_near])) : 0;
    to[2][1] = far_float(a.over); to[2][2] = far_float(a.low); to[2][3] = far_float(a.most);
}

void send_lines() {
    told.resize(groups(), Told{ eye, -1, 0, 0 });
    line_dirty.resize(groups(), 1);
    size_t from = groups(), to = 0;
    for (size_t g = 0; g < groups(); g++) {
        Told &t = told[g];
        if (!line_dirty[g] && length(from_to(t.from, eye)) < t.reach && (t.near == longest_near || t.size < 0)) continue;
        size_t first = g * GROUP, end = std::min(lines.size(), first + GROUP);
        Vec low = { 1e300, 1e300, 1e300 }, most = low * -1;
        double size = 0;
        for (size_t i = first; i < end; i++) {
            const Line &l = lines[i];
            put_words(out.line + (i - first) * 3, l);
            if (i < FIRST_STROKE) continue;
            for (int e = 0; e < 2; e++) {
                Vec v = from_to(eye, e ? l.from + l.along * l.length : l.from);
                low = { std::fmin(low.x, v.x), std::fmin(low.y, v.y), std::fmin(low.z, v.z) }; most = { std::fmax(most.x, v.x), std::fmax(most.y, v.y), std::fmax(most.z, v.z) };
            }
            size = std::fmax(size, l.size);
        }
        k_update(WORLD, (int64_t)sizeof(Header) + sizeof out.groups + (int64_t)(first * 48), out.line, (int64_t)(end - first) * 48);
        bool none = size == 0;
        Vec c = none ? Vec{ 0, 0, 0 } : (low + most) * 0.5;
        double r = none ? 0 : length(most - low) * 0.5 + 1.15 * size, far = std::fmax(length(c) - r, 0);
        double may = none ? 0 : std::ldexp(far, -13);
        t = Told{ eye, g == 0 ? 0 : may, size > 256 * far ? 1.0 : -1.0, longest_near };       // the first group holds the stone itself: always new
        out.groups[g][0] = far_float(c.x); out.groups[g][1] = far_float(c.y); out.groups[g][2] = far_float(c.z); out.groups[g][3] = none ? -1e30f : far_float(r + may);
        from = std::min(from, g); to = g + 1;
        line_dirty[g] = 0;
    }
    if (to > from) k_update(WORLD, (int64_t)sizeof(Header) + (int64_t)from * 16, out.groups[from], (int64_t)(to - from) * 16);
    size_t supers = (groups() + 63) / 64;
    for (size_t s = 0; s < supers; s++) {
        size_t a = s * 64, z = std::min(groups(), a + 64);
        double low[3] = { 1e300, 1e300, 1e300 }, most[3] = { -1e300, -1e300, -1e300 };
        for (size_t g = a; g < z; g++) if (out.groups[g][3] > 0) for (int i = 0; i < 3; i++) { low[i] = std::fmin(low[i], (double)out.groups[g][i] - out.groups[g][3]); most[i] = std::fmax(most[i], (double)out.groups[g][i] + out.groups[g][3]); }
        bool none = low[0] > most[0];
        double r = 0;
        for (int i = 0; i < 3; i++) { out.h.supers[s][i] = none ? 0 : (float)((low[i] + most[i]) / 2); r = std::hypot(r, none ? 0 : (most[i] - low[i]) / 2); }
        out.h.supers[s][3] = none ? -1e30f : (float)(r * 1.0001);
    }
    out.h.count[0] = (uint32_t)lines.size(); out.h.count[1] = (uint32_t)groups(); out.h.count[2] = (uint32_t)supers;
}

void put_window(int g) {
    Window &w = out.h.windows[g];
    int unit = 16 * g;
    double part[3];
    for (int i = 0; i < 3; i++) {
        Big &low = windows[g].low[i];
        if (g == 14) low = big();
        else {                                                     // the window moves by quarters of itself, and only when the eye comes near its side
            Big off = eye.at[i] - (low << (30 + unit));
            Big a = off >> (unit + 25);                            // in 32nds of a quarter
            if (!windows[g].known || a.w[1] || a.w[2] || a.w[3] || a.w[0] < 38 || a.w[0] > 90)
                low = (eye.at[i] - (big(3) << (29 + unit))) >> (30 + unit);
        }
        Big off = eye.at[i] - (low << (30 + unit));
        w.eye[i] = (uint32_t)(off >> unit).w[0];
        part[i] = unit ? std::ldexp((double)(off << (256 - unit)).w[3], -64) : 0;
        w.part[i] = std::fmin((float)part[i], 0.9999999f);
        w.low[i] = (uint32_t)low.w[0]; w.high[i] = (uint32_t)(low >> 32).w[0];
    }
    windows[g].known = true;
    w.eye[3] = 0; w.part[3] = std::ldexp(1.0f, std::max(-120, std::min(120, base - unit)));
    w.low[3] = w.high[3] = 0;
}

struct Camera { int32_t eye[4]; float right[4], up[4], ahead[4], move[3][4], back[3][4]; };
void put4(float to[4], Vec v, double w) { to[0] = (float)v.x; to[1] = (float)v.y; to[2] = (float)v.z; to[3] = (float)w; }
double turned_x, turned_y; int shift_x, shift_y;

void send_camera(int index) {                                      // as `aim` in src/rays.goose, but the unit of length may change from picture to picture
    Camera c;
    c.eye[0] = base; c.eye[1] = base - before_base; c.eye[2] = c.eye[3] = 0;
    put4(c.right, right, 0); put4(c.up, up, 0); put4(c.ahead, ahead, pixel);
    Vec gone = from_to(eye, before_eye) * std::ldexp(1.0, -base);
    double same_unit = std::ldexp(1.0, before_base - base);
    Vec x = right * (1 / pixel) + ahead * (wide / 2.0), y = ahead * (high / 2.0) - up * (1 / pixel);
    Vec from_x = before_right * before_pixel, from_y = before_up * -before_pixel, from = before_ahead - from_x * (before_wide / 2.0) - from_y * (before_high / 2.0);
    const Vec rows[3] = { x, y, ahead };
    for (int i = 0; i < 3; i++) put4(c.move[i], Vec{ dot(rows[i], from_x), dot(rows[i], from_y), dot(rows[i], from) } * same_unit, std::fmax(-1e30, std::fmin(1e30, dot(rows[i], gone))));
    Vec old_x = before_right * (1 / before_pixel) + before_ahead * (before_wide / 2.0), old_y = before_ahead * (before_high / 2.0) - before_up * (1 / before_pixel);
    Vec to_x = right * pixel, to_y = up * -pixel, to = ahead - to_x * (wide / 2.0) - to_y * (high / 2.0);
    const Vec olds[3] = { old_x, old_y, before_ahead };
    for (int i = 0; i < 3; i++) put4(c.back[i], { dot(olds[i], to_x), dot(olds[i], to_y), dot(olds[i], to) }, 0);
    k_camera(index, &c);
    // Where most of the picture went: the middle of the picture, at the distance of the place in focus.
    double far = std::fmax(focus_far, nearest);
    Vec p = ahead * far + from_to(before_eye, eye);
    double deep = std::fmax(dot(before_ahead, p), 0.1 * far);
    turned_x = std::fmax(-4096, std::fmin(4096, dot(before_right, p) / deep / before_pixel)); turned_y = std::fmax(-4096, std::fmin(4096, -dot(before_up, p) / deep / before_pixel));
    shift_x = (int)std::floor(turned_x + 0.5); shift_y = (int)std::floor(turned_y + 0.5);
}
void put_lamp(float to[4], const Line &l, double bright) {
    Vec v = from_to(eye, l.from);
    double deep = dot(v, ahead), far = length(v);
    if (deep < 0.01 * far) { to[0] = to[1] = -1e6f; to[2] = 0; to[3] = 0; return; }
    to[0] = (float)(wide * 0.5 + dot(v, right) / deep / pixel); to[1] = (float)(high * 0.5 - dot(v, up) / deep / pixel);
    to[2] = (float)std::fmin(1e6, l.size / far / pixel); to[3] = (float)bright;
}

}                                                                  // namespace

Place start_of_strokes() { return middle(); }

// ── What Goose calls (src/kosmos.goose) ─────────────────────────────────────────────────

extern "C" {

void k_kosmos_new(void) {
    kosmos = Kosmos();
    begin_all();
    // The same place as in Stage 0: 1.7 m over the ground, looking ahead and a little down.
    Vec side = unit(cross({ 0, 0, 1 }, START)), forward = cross(START, side);
    eye = middle() + START * (STONE + HIGHEST);
    base = 150;
    for (int go = 0; go < 60; go++) {                              // down to the ground, in smaller and smaller steps
        look_around();
        double d = (inside ? -1.0 : 1.0) * nearest * 1.6 - 1.7 * M;
        if (std::fabs(d) < 0.001 * M) break;
        eye = eye + START * -(d * 0.8);
    }
    double a = -0.1;
    right = side; ahead = forward * std::cos(a) + START * std::sin(a); up = cross(right, ahead);
    tidy();
    kosmos.eye = kosmos.body = eye;
    kosmos.eye_ahead = kosmos.body_ahead = ahead; kosmos.eye_up = kosmos.body_up = up;
}
bool k_kosmos_open(const uint8_t *data, int64_t n) {               // gives back false and stays a new one when this is not a kosmos
    k_kosmos_new();
    Kosmos k;
    if (!unpack(data, (size_t)n, k)) return false;
    kosmos = k;
    begin_all();
    add_strokes();
    changed.clear();
    eye = kosmos.eye; ahead = kosmos.eye_ahead; up = kosmos.eye_up; right = cross(ahead, up); scale = kosmos.scale;
    tidy();
    left_body = length(from_to(eye, kosmos.body)) > 0;
    nearest = 1.7 * scale * M;
    base = std::max(17, (int)std::floor(std::log2(nearest)) - 13);
    look_around();
    return true;
}
void k_kosmos_view(void) { kosmos.eye = eye; kosmos.eye_ahead = ahead; kosmos.eye_up = up; kosmos.scale = scale; }        // for the file: where the view is now
const Kosmos *k_kosmos(void) { return &kosmos; }
int64_t k_kosmos_strokes(void) { return (int64_t)kosmos.strokes.size(); }
int64_t k_kosmos_lines(void) { return (int64_t)lines.size() - FIRST_STROKE; }

void k_kosmos_size(int32_t w, int32_t h, double size) { wide = w; high = h; pixel = size; }

// Everything but fingers on the stone: the stick and the arrows (metres in the scale of a person), and looking around (radians).
void k_kosmos_move(double to_right, double to_ahead, double rise, double yaw, double pitch) {
    if (yaw != 0 || pitch != 0) {
        Vec s = sky();
        bool ground = over_ball() < 0.05 * STONE;                  // near the stone, up is up. Out there, up is where the head is
        turn_all(ground ? s : up, -yaw);
        double is = std::asin(std::fmax(-1, std::fmin(1, dot(ahead, s))));
        double to = ground ? std::fmax(-1.55, std::fmin(1.55, is + pitch)) - is : pitch;
        turn_all(right, to);
        tidy();
        gliding = false;
    }
    double go = std::hypot(to_right, to_ahead) * scale * M, lift = rise * scale * M;
    if (go > 0 || lift != 0) {
        gliding = false;
        if (scale == 1) left_body = false;                              // walking at one's own size: here one stands now
        look_around();
        int smooth = smooth_wave(go * 60);
        double held = over_waves(smooth);
        Vec s = sky(), flat = ahead - s * dot(ahead, s);
        if (length(flat) < 0.05) flat = up - s * dot(up, s);
        flat = unit(flat);
        Vec way = unit(cross(flat, s) * to_right + flat * to_ahead);
        double far = length(from_to(lines[STONE_LINE].from, eye)), angle = std::fmod(go / far, 2 * M_PI);
        if (go > 0) {
            double half = std::sin(angle / 2);
            eye = eye + (way * (far * std::sin(angle)) - s * (2 * far * half * half));
            turn_all(cross(s, way), angle);
            tidy();
            if (smooth < LONGEST) { look_around(); if (smooth >= lowest) eye = eye + sky() * (held - over_waves(smooth)); }
        }
        if (lift != 0) eye = eye + sky() * lift;
        keep_out();
    }
}

// Two fingers. x, y: the pixel between them; ratio: below 1 comes closer; dx, dy: how far that pixel moved, in heights of the picture.
void k_kosmos_zoom(double x, double y, double ratio, double dx, double dy, bool fresh) {
    gliding = false;
    look_around();
    Vec d = unit(along(x, y));
    double t = cast(d, lines.size());
    if (t > 0) { focus = eye + d * t; has_focus = true; }
    else if (fresh && !has_focus) { focus = lines[STONE_LINE].from + sky() * STONE; has_focus = true; }
    if (!has_focus) return;
    Vec q = from_to(eye, focus);
    double far = length(q);
    ratio = std::fmax(0.2, std::fmin(5, ratio));
    if (far * ratio > std::ldexp(1.0, 252) || (ratio < 1 && far * ratio < std::ldexp(1.0, 34))) ratio = 1;      // the ends of the numbers: 4 x 10^27 m, and 10^-38 m
    if (t <= 0 && ratio < 1) {                                     // coming back from far away: the place turns to the middle of the picture
        Vec to = unit(q), about = cross(ahead, to);
        double s = length(about);
        if (s > 1e-9) turn_all(about * (1 / s), std::asin(std::fmin(1, s)) * std::fmin(1, 1.5 * (1 - ratio)) + (dot(ahead, to) < 0 ? 0.05 : 0));
        tidy();
    }
    Vec back = q * -ratio;                                         // from the place to the new eye
    if (dx != 0 || dy != 0) {                                      // and around it
        Vec s = unit(from_to(lines[STONE_LINE].from, focus));
        bool ground = over_ball() < 0.3 * STONE;
        Vec about = ground ? s : up;
        double a = -dx * 3, b = dy * 3;
        back = turned(back, about, a); turn_all(about, a);
        Vec flat = right;
        double is = std::asin(std::fmax(-1, std::fmin(1, dot(unit(back), s))));
        if (ground) b = std::fmax(0.03, std::fmin(1.5, is - b)) - is; else b = -b;
        back = turned(back, flat, -b); turn_all(flat, -b);
        tidy();
    }
    if (ratio != 1 || dx != 0 || dy != 0) left_body = true;
    eye = focus + back;
    scale *= ratio;
    focus_far = far * ratio;
    keep_out();
}
void k_kosmos_zoomed(void) {                                       // the fingers left: the view is as large as its height over the stone says
    look_around();
    double s = nearest * 1.6 / (1.7 * M);
    scale = s > 0.33 && s < 3 ? 1 : s;
}

// Back to the body: the same place, the same height, the same size.
void k_kosmos_home(void) { gliding = true; double l = length(from_to(eye, kosmos.body)); glide_rate = std::fmax(5, std::log(std::fmax(l, M) / (0.001 * M)) / 2.2); }
void k_kosmos_tick(double dt) {
    if (gliding) {
        Vec o = from_to(kosmos.body, eye);
        double l = length(o), part = std::exp(-glide_rate * dt);
        Vec to = kosmos.body_ahead, about = cross(ahead, to);
        double s = length(about), a = std::atan2(s, dot(ahead, to));
        if (s > 1e-9) turn_all(about * (1 / s), a * (1 - part)); else if (a > 1) turn_all(up, 0.1);
        if (l < 0.002 * M) { eye = kosmos.body; ahead = kosmos.body_ahead; up = kosmos.body_up; right = cross(ahead, up); gliding = left_body = false; scale = 1; tidy(); look_around(); }
        else { eye = kosmos.body + o * part; scale = std::fmax(1, l * part / (20 * M)); tidy(); keep_out(); }
    } else if (!left_body && scale == 1 && !drawing.on) { kosmos.body = eye; kosmos.body_ahead = ahead; kosmos.body_up = up; }
    // The horizon gets level again, slowly.
    Vec s = sky();
    if (std::fabs(dot(ahead, s)) < 0.97 && over_ball() < 0.3 * STONE) {
        double roll = std::atan2(dot(right, s), dot(up, s));
        if (std::fabs(roll) > 1e-7) { turn_all(ahead, roll * std::fmin(1, 6 * dt)); tidy(); }
    }
    look_around();
    Vec d = unit(ahead);
    double t = cast(d, lines.size());
    if (t > 0) focus_far = t;
}

// The brush. what: 0 the finger comes down, 1 it moves, 2 it leaves. size: of the brush, in pixels. Gives back 1 when a stroke is finished.
int32_t k_kosmos_brush(int32_t what, double x, double y, double size, bool carve) {
    if (what == 0) { drawing = Drawing(); drawing.on = true; drawing.before = lines.size(); }
    if (!drawing.on) return 0;
    if (what < 2) {
        look_around();
        Vec d = unit(along(x, y));
        double t = cast(d, drawing.before);
        if (t <= 0 || lines.size() + 4 > MOST_LINES) return 0;
        Stroke &s = drawing.stroke;
        if (s.points.empty()) { s.carve = carve; s.size = (int)std::lround(8 * std::log2(std::fmax(size * pixel * t, 256))); }
        Place p = on_grid(eye + d * t, s.size);
        double thick = size_of(s.size);
        if (s.points.empty()) {
            s.points.push_back(p);
            put_line(lines.size(), line_of(p, p, s.size, s.carve));
            drawing.open = true; drawing.passed.clear();
            return 0;
        }
        const Place last = s.points.back();
        if (same(p, last) || (!drawing.passed.empty() && same(p, drawing.passed.back()))) return 0;
        if (length(from_to(drawing.passed.empty() ? last : drawing.passed.back(), p)) > 10 * thick) return 0;       // it jumped to another hill
        bool straight = true;                                      // may one line stand for all places since the last point?
        for (const Place &q : drawing.passed) straight = straight && beside(q, last, p) <= thick / 8;
        if (!straight) {
            s.points.push_back(drawing.passed.back());
            drawing.passed.clear();
            put_line(lines.size(), line_of(s.points.back(), p, s.size, s.carve));
        } else put_line(lines.size() - 1, line_of(last, p, s.size, s.carve));
        drawing.passed.push_back(p);
        return 0;
    }
    drawing.on = false;
    if (drawing.stroke.points.empty()) return 0;
    if (!drawing.passed.empty()) drawing.stroke.points.push_back(drawing.passed.back());
    kosmos.strokes.push_back(drawing.stroke);
    return 1;
}

// Everything the next picture needs, on the list of work: the camera `index`, the windows, the waves and the lines. bright: of the eye, memory: how many rays a place remembers.
void k_kosmos_send(int32_t index, double bright, double memory) {
    if (!before_wide || before_wide < 0) { before_eye = eye; before_right = right; before_up = up; before_ahead = ahead; before_base = base; before_pixel = pixel; before_wide = wide; before_high = high; }
    send_camera(index);
    send_lines();
    Header &h = out.h;
    put4(h.sun, sun_way(), 0); put4(h.up, sky(), 0); put4(h.glow, glow_way(), 0);
    if (!changed.empty()) since_change = 0; else since_change = std::min(since_change + 1, 1 << 20);
    h.base[0] = base; h.base[1] = from_window; h.base[2] = longest_near; h.base[3] = since_change;
    while (changed.size() > MOST_CHANGED) changed.erase(changed.begin(), changed.begin() + 2);      // the hand never does so much in one picture
    h.count[3] = (uint32_t)changed.size();
    for (size_t i = 0; i < changed.size(); i++) put_words(h.changed + i * 3, changed[i]);
    changed.clear();
    h.light[0] = (float)bright; h.light[1] = (float)memory; h.light[2] = 1.0f; h.light[3] = far_float(reach_all);
    put_lamp(h.lamp[0], lines[SUN_LINE], 1); put_lamp(h.lamp[1], lines[STONE_LINE], 1);
    h.start[0] = (float)std::ldexp(nearest, -16 * from_window); h.start[1] = far_float(nearest); h.start[2] = (float)(inside ? 1 : 0); h.start[3] = far_float(length(from_to(before_eye, eye)));
    for (int g = 1; g <= 14; g++) put_window(g);
    memset(h.waves, 0, sizeof h.waves);
    for (int k = longest_near; k <= LONGEST; k++) { put4(h.waves[k], slopes[k], std::ldexp(to_double(sums[longest_near] - sums[k]), -k)); }
    k_update(WORLD, 0, &h, sizeof h);
    before_eye = eye; before_right = right; before_up = up; before_ahead = ahead; before_base = base; before_pixel = pixel; before_wide = wide; before_high = high;
}
void k_kosmos_forget_view(void) { before_wide = 0; for (auto &w : windows) w.known = false; told.clear(); std::fill(line_dirty.begin(), line_dirty.end(), 1); since_change = 1 << 20; }        // the next picture is the first one
int64_t k_kosmos_bytes(void) { return (int64_t)sizeof(Header) + (int64_t)sizeof out.groups + (int64_t)MOST_LINES * 48; }
double k_kosmos_tell(int32_t what) {
    switch (what) {
        case 0: return turned_x; case 1: return turned_y; case 2: return shift_x; case 3: return shift_y;
        case 4: return nearest * 1.6 / M;                          // metres to the nearest stone
        case 5: return focus_far / M;                              // metres to what lies in the middle of the picture
        case 6: return scale;
        case 7: return base; case 8: return from_window;
        case 9: return gliding; case 10: return over_ball() / M;
        case 11: return out.h.lamp[1][0]; case 12: return out.h.lamp[1][1]; case 13: return out.h.lamp[1][2];       // where the stone is on the picture, and how large
        case 14: return inside; case 15: return drawing.on; case 16: return longest_near; case 17: return (double)lines.size();
        case 21: return out.h.count[3]; case 22: return out.h.base[3]; case 23: return pixel;
        case 18: return out.h.lamp[0][0]; case 19: return out.h.lamp[0][1]; case 20: return out.h.lamp[0][2];
    }
    return 0;
}
// For tests: how far is the stone through this pixel, in units of the picture (2^base)? Below 0: sky.
double k_kosmos_cast(double x, double y) { double t = cast(along(x, y), lines.size()); return t < 0 ? -1 : std::ldexp(t, -base); }
// For tests: the eye goes to a place over the ground: metres ahead and to the right on the ball, metres up, degrees.
void k_kosmos_pose(double up_m, double ahead_m, double pitch, double yaw) {
    Vec side = unit(cross({ 0, 0, 1 }, START)), forward = cross(START, side);
    eye = middle() + (START * (STONE + up_m * M) + forward * (ahead_m * M));
    double a = pitch * M_PI / 180, y = yaw * M_PI / 180;
    Vec f = forward * std::cos(y) + side * std::sin(y);
    right = side * std::cos(y) - forward * std::sin(y); ahead = f * std::cos(a) + START * std::sin(a); up = cross(right, ahead);
    tidy();
    look_around();
}
}
