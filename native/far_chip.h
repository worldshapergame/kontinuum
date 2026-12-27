// What the graphics chip gets: short numbers, seen from the eye. A piece of far.cpp.

// ── What the graphics chip gets ─────────────────────────────────────────────────────────

// The world is a chain of windows around the eye. Each one is a tree of 2^32 units a side, always on the grid of the world, and its unit is 2^16 times as large as that of the
// window inside it. A ray that leaves one goes on in the next. `Window`, `GpuPart` and `Place` are the same words as in shaders/common.glsl.
enum { WINDOWS = 14, FINE_ONES = 8, SLOTS = 16, WAVES = 288, WAVES_TOP = 104, WAVES_MORE = 64, CHANGES = 6 };     // the same numbers as in shaders/common.glsl. WAVES_TOP: enough for the windows far out
struct Window { u32 eye[3], root, low[3]; int32_t octave; u32 high[3]; float unit; u32 top[3]; float over; float ball[4], sun[4], gap[4]; float next, ball_size, sun_size, free_way; };
struct GpuPart { float off[3], over; float line[3], from; float to, size, gap; int32_t gap_at; int32_t scale, waves, kind, waves_at; };
struct Place { u32 parts_at, parts, groups, windows; int32_t waves_from, changes, spare[2]; Window win[SLOTS]; GpuPart ball[2]; float changed[CHANGES][4]; float waves[WAVES + WAVES_MORE][4]; int32_t moved[SLOTS][4]; float side[4], skyline[8][4]; float dot_at[2][4], dot_light[4]; };
static_assert(sizeof(Window) == 128 && sizeof(GpuPart) == 64, "the shaders expect these sizes");
enum { PLACES = 7, PARTS = 14, PART_RINGS = 6 };
struct Camera { float home[4], right[4], up[4], ahead[4], move[3][4], back[3][4]; };
extern "C" int64_t k_place_size(void) { return (int64_t)sizeof(Place) * EYES; }
extern "C" int64_t k_parts_size(void) { return (int64_t)(PART_RINGS * (MOST_PARTS + MOST_PARTS / GROUP)) * (int64_t)sizeof(GpuPart); }

static struct { bool on; int number; u128 begin[3]; int32_t moved[4]; } window[SLOTS];  // which window lies in which place of the memory, and where its corner is, in its own units
static bool all_new;
static struct { Long middle[3]; double size; int scale; } change[CHANGES];              // balls in which the stone changed since the last camera
static int changes;
static int ring;

static float f32(double v) { return v > 1e37 ? 1e37f : v < -1e37 ? -1e37f : fabs(v) < 1e-37 ? 0.0f : (float)v; }
static void put3(float *to, const double *v, double w) { to[0] = f32(v[0]); to[1] = f32(v[1]); to[2] = f32(v[2]); to[3] = f32(w); }

// Strokes that were made at all sizes since: which entry of `waves` tells how the waves lean that do not belong to a part? Far below a stroke, those near its size are not in the table
// (the ground there is a plane for the chip). Such numbers get an entry of their own at the end.
static int extra_waves[WAVES_MORE], extra_count;
static int wave_entry(int k) {
    int fine = WAVES - WAVES_TOP;
    if (k - here.from < fine) return k < here.from ? 0 : k - here.from;
    if (k >= LONGEST + 2 - WAVES_TOP) return k > LONGEST + 1 ? WAVES - 1 : WAVES + k - (LONGEST + 2);
    int best = 0;
    for (int i = 0; i < extra_count; i++) { if (extra_waves[i] == k) return WAVES + i; if (abs(extra_waves[i] - k) < abs(extra_waves[best] - k)) best = i; }
    if (extra_count == WAVES_MORE) return WAVES + best;               // strokes of more sizes than there is room for: the nearest will do
    extra_waves[extra_count] = k;
    return WAVES + extra_count++;
}
static void fill_part(GpuPart &g, const Part &p, const Seen &s, int unit) {
    double turn = s.far > 0 ? 1 / s.far : 0;
    double near = s.far > 1e-6 * s.size ? s.far : 1e-6 * s.size;     // in the very middle of a ball there is no direction
    for (int a = 0; a < 3; a++) { g.off[a] = turn > 0 ? f32(s.off[a] * turn) : a == 1; g.line[a] = f32(s.line[a]); }
    g.over = f32(1 / near); g.from = f32(s.from); g.to = f32(s.to); g.size = f32(s.size);
    // The gap counts 2^gap_at units: a stroke of the hand can be 2^3000 units away, and no float holds that
    double gap = s.gap;
    g.gap_at = 0;
    if (!(fabs(gap) < 1e300)) { gap = s.own; g.gap_at = s.scale - unit; }
    if (gap != 0 && (g.gap_at || fabs(gap) > 0x1p60)) { int e = ilogb(gap); gap = ldexp(gap, -e); g.gap_at += e; }
    g.gap = f32(gap); g.scale = s.scale - unit; g.waves = p.waves; g.kind = p.kind; g.waves_at = wave_entry(p.waves);
}

static bool window_at(Window &w, int slot, int number, const Eye &eye, int first, int32_t *moved) {
    u128 at[3];
    bool fresh = !window[slot].on || window[slot].number != number || all_new, away = false;
    i64 go[3] = { 0, 0, 0 };
    for (int a = 0; a < 3; a++) {
        at[a] = (u128)bits(eye.at[a].w, WORDS, -16 * number) << 64 | bits(eye.at[a].w, WORDS, 64 - 16 * number);
        if (!fresh) { u128 in = at[a] - window[slot].begin[a]; away = away || in < ((u128)1 << 30) || in >= ((u128)3 << 30); }
    }
    if (fresh || away) for (int a = 0; a < 3; a++) {
        u128 begin = ((at[a] >> 30) - ((at[a] >> 29 & 1) ? 1 : 2)) << 30;
        i64 far = (i64)((begin - window[slot].begin[a]) >> 30);
        go[a] = fresh ? 0 : begin - window[slot].begin[a] < (u128)1 << 100 || window[slot].begin[a] - begin < (u128)1 << 100 ? far : 99;
        window[slot].begin[a] = begin;
    }
    for (int a = 0; a < 3; a++) if (go[a] > 3 || go[a] < -3) fresh = true;
    window[slot].on = true; window[slot].number = number;
    // How it moved since the graphics chip heard of it last
    int32_t *sum = window[slot].moved;
    if (fresh) { sum[0] = sum[1] = sum[2] = 0; sum[3] = 2; }
    else if (away && sum[3] != 2) { for (int a = 0; a < 3; a++) { sum[a] += (int32_t)go[a]; if (sum[a] > 3 || sum[a] < -3) sum[3] = 2; } if (sum[3] != 2) sum[3] = 1; }
    memcpy(moved, sum, sizeof window[slot].moved);
    memset(&w, 0, sizeof w);
    for (int a = 0; a < 3; a++) { u128 b = window[slot].begin[a]; w.eye[a] = (u32)(at[a] - b); w.low[a] = (u32)b; w.high[a] = (u32)(b >> 32); w.top[a] = (u32)(b >> 64); }
    w.root = (u32)slot;
    w.octave = 16 * number + OCTAVE;
    w.unit = f32(ldexp(1.0, 16 * (number - first))); w.over = f32(ldexp(1.0, -16 * (number - first)));
    return moved[3] != 0;
}

static float ball_in(float *to, const Long *eye, const double *middle, double radius, int unit) {       // from the eye to its middle, and how far outside of it the eye is: d d - r r
    double d[3];
    for (int a = 0; a < 3; a++) { Long x = eye[a]; add_double(x, -middle[a], 0); d[a] = -top(x, 0); }
    double l = length(d), in_units = ldexp(1.0, -unit);
    if (l * in_units > 0x1p60 && l < 2 * radius) { to[0] = to[1] = to[2] = 0; to[3] = -1e36f; return 1e18f; }                   // so large that this window sees no end of it
    if (l * in_units > 0x1p60) { to[0] = to[1] = to[2] = 0; to[3] = 1e36f; return 0; }                                      // so far that no ray of this window meets it
    put3(to, d, 0);
    for (int a = 0; a < 3; a++) to[a] = f32(d[a] * in_units);
    to[3] = f32((l - radius) * (l + radius) * in_units * in_units);
    return f32(radius * in_units);
}

extern "C" void k_aim_done(void) {                                    // the graphics chip has got the last camera: what moved and changed until now is told
    for (int i = 0; i < SLOTS; i++) memset(window[i].moved, 0, sizeof window[i].moved);
    changes = 0;
}
extern "C" void k_new_tree(void) { for (int i = 0; i < SLOTS; i++) window[i].on = false; }      // all stone on the graphics chip is forgotten
static double sun_way[3];                                           // to the sun, seen from the middle of the planet

// Between the fine windows and those far out lies more than anybody can tell apart, up to 2^3500 times from one end to the other. The ground there has every size of waves, and at each
// size it leans another way. All that counts is what it hides: how high does it stand in each of 32 directions, as a slope? `side` is the direction number 0, 8 is a quarter turn on.
static struct { int from, to; double at_from[3], at_to[3], up[3], side[3], ahead[3]; float high[33]; } skyline = { 0, 0, {}, {}, {}, {}, {}, {} };
static void way_of(double p, double *u, double *v) {                  // p: 0 to 4 round about, as in walk.glsl. No sine needed
    double a = p < 2 ? 1 - p : p - 3, b = p < 2 ? 1 - fabs(a) : fabs(a) - 1, l = sqrt(a * a + b * b);
    *u = a / l; *v = b / l;
}
static void make_skyline(const double *up, int from, int to) {        // from, to: numbers of waves
    const double *first = lean_from(from), *last = lean_from(to);
    if (skyline.from == from && skyline.to == to && !memcmp(first, skyline.at_from, sizeof skyline.at_from) && !memcmp(last, skyline.at_to, sizeof skyline.at_to) && dot(up, skyline.up) > 1 - 1e-9) return;
    skyline.from = from; skyline.to = to;
    memcpy(skyline.at_from, first, sizeof skyline.at_from); memcpy(skyline.at_to, last, sizeof skyline.at_to); memcpy(skyline.up, up, sizeof skyline.up);
    double *x = skyline.side, *y = skyline.ahead, u[33], v[33], high[33];
    int least = fabs(up[0]) < fabs(up[1]) ? (fabs(up[0]) < fabs(up[2]) ? 0 : 2) : fabs(up[1]) < fabs(up[2]) ? 1 : 2;
    for (int a = 0; a < 3; a++) x[a] = (a == least) - up[least] * up[a];
    double l = length(x);
    for (int a = 0; a < 3; a++) x[a] /= l;
    for (int a = 0; a < 3; a++) y[a] = up[(a + 1) % 3] * x[(a + 2) % 3] - up[(a + 2) % 3] * x[(a + 1) % 3];
    for (int q = 0; q < 33; q++) { way_of((q & 31) / 8.0, &u[q], &v[q]); high[q] = -1e9; }
    for (int k = from; k <= to; k++) {
        const double *lean = lean_from(k);
        double steep = 1 / fmax(1 - dot(lean, up), 0.1), p = dot(lean, x) * steep, r = dot(lean, y) * steep;
        for (int q = 0; q < 33; q++) high[q] = fmax(high[q], p * u[q] + r * v[q]);
    }
    for (int q = 0; q < 33; q++) skyline.high[q] = (float)high[q];
}
static bool under_skyline(const double *d) {                          // does the ground of the gap stand in this way?
    double rise = dot(d, skyline.up), u = dot(d, skyline.side), v = dot(d, skyline.ahead), l = sqrt(u * u + v * v), s = fabs(u) + fabs(v);
    if (l < 1e-9) return rise < 0;
    double p = (v >= 0 ? 1 - u / s : 3 + u / s) * 8;
    int q = (int)p; if (q > 31) q = 31;
    return rise < l * (skyline.high[q] + (skyline.high[q + 1] - skyline.high[q]) * (p - q));
}
enum { ENTRY = 14 };                                                  // 2^14 units out a ray begins in the first window behind the gap, just as if it came from the window before
static bool sun_reaches(const Eye &eye, int number, int last);         // is the way to the sun free where window `number` ends and everything behind it begins?
static int last_window(const Eye &eye) {                               // the number of the one that holds everything that is there
    double middle_far = 0, sun_far = 0;
    for (int i = 0; i < 3; i++) {
        Long d = eye.at[i];
        double q = top(d, 0), a = q - MIDDLE, b = q - (MIDDLE + sun_way[i] * SUN_FAR);
        middle_far += a * a; sun_far += b * b;
    }
    int last = (int)ceil((log2(fmax(sqrt(middle_far) + relief_top, has_sun ? sqrt(sun_far) + SUN_SIZE : 0)) - 30) / 16);
    return last < eye.finest ? eye.finest : last;
}
extern "C" void k_aim(int32_t now, int32_t before, Aim *out) {
    memset(out, 0, sizeof *out);
    settle_at(now);
    Eye &a = eyes[before & (EYES - 1)], &b = eyes[now & (EYES - 1)];
    if (before == now) { a.finest = b.finest; a.zoom = b.zoom; }

    // How a point of one picture gets to its place in the next one: worked out here once, with many digits, instead of for every pixel. Depths count 2^zoom units.
    Camera c;
    memset(&c, 0, sizeof c);
    int unit = 16 * b.finest + b.zoom, old_unit = 16 * a.finest + a.zoom;
    if (!(a.size > 0)) old_unit = unit;
    double gone[3], same = ldexp(1.0, old_unit - unit);
    for (int i = 0; i < 3; i++) { Long d = a.at[i]; take(d, b.at[i]); gone[i] = top(d, unit); }
    double x[3], y[3], from_x[3], from_y[3], from[3], old_x[3], old_y[3], to_x[3], to_y[3], to[3];
    if (!(a.size > 0)) a = b;
    for (int i = 0; i < 3; i++) {
        x[i] = b.right[i] / b.size + b.ahead[i] * (b.width / 2.0); y[i] = b.ahead[i] * (b.height / 2.0) - b.up[i] / b.size;
        from_x[i] = a.right[i] * a.size * same; from_y[i] = -a.up[i] * a.size * same;
        from[i] = a.ahead[i] * same - from_x[i] * (a.width / 2.0) - from_y[i] * (a.height / 2.0);
        old_x[i] = a.right[i] / a.size + a.ahead[i] * (a.width / 2.0); old_y[i] = a.ahead[i] * (a.height / 2.0) - a.up[i] / a.size;
        to_x[i] = b.right[i] * b.size; to_y[i] = -b.up[i] * b.size;
        to[i] = b.ahead[i] - to_x[i] * (b.width / 2.0) - to_y[i] * (b.height / 2.0);
    }
    const double *rows[3] = { x, y, b.ahead }, *old_rows[3] = { old_x, old_y, a.ahead };
    for (int i = 0; i < 3; i++) {
        double m[3] = { dot(rows[i], from_x), dot(rows[i], from_y), dot(rows[i], from) }, k[3] = { dot(old_rows[i], to_x), dot(old_rows[i], to_y), dot(old_rows[i], to) };
        put3(c.move[i], m, dot(rows[i], gone)); put3(c.back[i], k, 0);
    }
    put3(c.right, b.right, 0); put3(c.up, b.up, 0); put3(c.ahead, b.ahead, b.size);
    double up[3];
    k_up(now, up);
    c.home[0] = f32(ldexp(1.0, b.zoom)); c.home[1] = f32(up[0]); c.home[2] = f32(up[1]); c.home[3] = f32(up[2]);
    double deep = fmax(dot(a.ahead, b.ahead), 0.1);
    for (int i = 0; i < 2; i++) {
        double t = dot(old_rows[i], b.ahead) / deep - (i ? a.height : a.width) / 2.0;
        t = t > 4096 ? 4096 : t < -4096 ? -4096 : t;
        out->turned[i] = t;
        out->shift[i] = (int32_t)floor(t + 0.5);
    }
    k_camera(now, &c);

    // The windows, from the finest one to the one that holds everything that is there.
    static Place p;
    memset(&p, 0, offsetof(Place, waves));
    double planet[3] = { (double)MIDDLE, (double)MIDDLE, (double)MIDDLE }, sun[3];
    for (int i = 0; i < 3; i++) sun[i] = MIDDLE + sun_way[i] * SUN_FAR;
    int first = b.finest, last = last_window(b), number[WINDOWS], count = 0;
    if (last - first < WINDOWS) for (int i = first; i <= last; i++) number[count++] = i;
    else { for (int i = 0; i < FINE_ONES; i++) number[count++] = first + i; for (int i = WINDOWS - FINE_ONES - 1; i >= 0; i--) number[count++] = last - i; }
    // A window keeps its place in the memory as long as it is needed. A new one gets a place that nobody needs now.
    int slot[WINDOWS];
    bool taken[SLOTS] = { false };
    for (int i = 0; i < count; i++) {
        slot[i] = -1;
        for (int k = 0; k < SLOTS; k++) if (window[k].on && window[k].number == number[i]) { slot[i] = k; taken[k] = true; break; }
    }
    for (int i = 0; i < count; i++) for (int k = 0; k < SLOTS && slot[i] < 0; k++) if (!taken[k]) { slot[i] = k; taken[k] = true; }
    bool moved = false;
    for (int i = 0; i < count; i++) {
        Window &w = p.win[i];
        int32_t how[4];
        moved = window_at(w, slot[i], number[i], b, first, how) || moved;
        memcpy(p.moved[w.root], how, sizeof how);
        w.ball_size = ball_in(w.ball, b.at, planet, relief_top, 16 * number[i]);
        if (has_sun) w.sun_size = ball_in(w.sun, b.at, sun, SUN_SIZE * 1.001, 16 * number[i]); else w.sun[3] = 1e36f;
        w.next = i + 1 < count ? f32(ldexp(1.0, 16 * (number[i] - number[i + 1]))) : 0;
        // How the ground lies as a whole where this window ends. w: 1: the next window is no neighbour. What lies between is the skyline
        const double *to_there = lean_from(16 * number[i] + 32 + OCTAVE);
        double lean[3] = { up[0] - to_there[0], up[1] - to_there[1], up[2] - to_there[2] };
        put3(w.gap, lean, i + 1 < count && number[i + 1] != number[i] + 1 ? 1 : 0);
    }
    // The way of the light through the windows far out is the same for all that one sees from here. So it is worked out once, here, and no ray has to go it
    bool free_way = has_sun, gap = last - first >= WINDOWS;
    if (gap) {
        make_skyline(up, 16 * number[FINE_ONES - 1] + 32 + OCTAVE, 16 * number[FINE_ONES] + ENTRY + OCTAVE + 2);
        put3(p.side, skyline.side, 0);
        memcpy(p.skyline, skyline.high, sizeof p.skyline);
    }
    for (int k = last, i = count - 1; i >= 0 && k >= first; k--) {
        if (gap && k > number[FINE_ONES - 1] && k < number[FINE_ONES]) { free_way = free_way && !under_skyline(sun_way); k = number[FINE_ONES - 1]; }
        free_way = free_way && (k < first + 1 || sun_reaches(b, k, last));
        if (k == number[i]) p.win[i--].free_way = free_way || !has_sun ? 1 : 0;
    }
    all_new = false;
    for (int i = 0; i < SLOTS; i++) if (!taken[i]) window[i].on = false;          // a window that nobody needs now does not hear what changes
    p.windows = (u32)count;
    // What is smaller than a pixel is a dot with all its light
    memset(p.dot_at, 0, sizeof p.dot_at);
    for (int k = 0; k < 2; k++) {
        double d[3], l;
        for (int i = 0; i < 3; i++) { Long q = b.at[i]; d[i] = -(top(q, 0) - (k ? sun[i] : planet[i])); }
        l = length(d);
        if (l > 0 && (k == 0 || has_sun)) { for (int i = 0; i < 3; i++) d[i] /= l; put3(p.dot_at[k], d, (k ? SUN_SIZE : PLANET) / l); }
        if (!k) p.dot_light[0] = f32(0.5 * 0.67 * (1 - dot(d, sun_way)) * 0.5);                    // how much of its lit side one sees
    }
    p.dot_light[1] = 4;

    // The waves at the place of the eye: how those from here on up lean, and how high those below are, in lengths of this one.
    p.waves_from = here.from;
    extra_count = 0;
    for (int i = 0; i < WAVES; i++) {
        int k = i < WAVES - WAVES_TOP ? here.from + i : LONGEST + 2 - WAVES_TOP + (i - (WAVES - WAVES_TOP));
        put3(p.waves[i], lean_from(k), over_below(k));
    }

    // The parts. The first two are always there. Only what could be seen now goes to the chip, in groups that can be passed over at once.
    int whole = 16 * first;
    for (int i = 0; i < 2 && i < part_count; i++) fill_part(p.ball[i], parts[i], here.seen[i], whole);
    ring = (ring + 1) % PART_RINGS;
    int groups_most = MOST_PARTS / GROUP;
    p.parts_at = (u32)(ring * (MOST_PARTS + groups_most));
    static GpuPart list[MOST_PARTS + MOST_PARTS / GROUP];
    int m = 0;
    double low[3] = { 0, 0, 0 }, high[3] = { 0, 0, 0 }, wide = 0, least = 0.2 * b.size;             // a stroke that is smaller than a fifth of a pixel cannot be seen from here
    for (int many = MOST_PARTS + 1; many > MOST_PARTS; least *= 1.5) {                                // more than the chip has room for: the smallest ones have to wait until one comes closer
        many = 0;
        for (int i = 2; i < part_count; i++) many += here.seen[i].far < 1e150 && here.seen[i].size + here.seen[i].to - here.seen[i].from > least * here.seen[i].far;
        if (many <= MOST_PARTS) break;
    }
    for (int i = 2; i < part_count; i++) {
        const Seen &s = here.seen[i];
        double l = s.to - s.from;
        if (!(s.far < 1e150) || !(s.size + l > least * s.far)) continue;
        if (m == MOST_PARTS) break;
        fill_part(list[groups_most + m], parts[i], s, whole);
        // The ball around its group: counts 2^scale units, the scale of its largest stroke, and its place counts its radius
        static int scale;
        double q[3], r = s.size * 1.1 + 0.5 * l;
        for (int k = 0; k < 3; k++) q[k] = -s.off[k] + s.line[k] * (0.5 * (s.from + s.to) - s.now);            // its middle, seen from the eye
        if (m % GROUP == 0) { scale = s.scale; wide = r; for (int k = 0; k < 3; k++) low[k] = high[k] = q[k]; }
        else if (s.scale > scale) { double back = ldexp(1.0, scale - s.scale); scale = s.scale; wide *= back; for (int k = 0; k < 3; k++) { low[k] *= back; high[k] *= back; } }
        else { double back = ldexp(1.0, s.scale - scale); r *= back; for (int k = 0; k < 3; k++) q[k] *= back; }
        wide = fmax(wide, r);
        for (int k = 0; k < 3; k++) { low[k] = fmin(low[k], q[k]); high[k] = fmax(high[k], q[k]); }
        GpuPart &g = list[m / GROUP];
        double h[3] = { (high[0] - low[0]) / 2, (high[1] - low[1]) / 2, (high[2] - low[2]) / 2 }, mid[3] = { (high[0] + low[0]) / 2, (high[1] + low[1]) / 2, (high[2] + low[2]) / 2 };
        memset(&g, 0, sizeof g);
        double radius = length(h) + wide;
        for (int k = 0; k < 3; k++) g.off[k] = f32(mid[k] / radius);
        g.over = f32(1 / radius); g.scale = scale - whole;
        m++;
    }
    p.parts = (u32)m; p.groups = (u32)((m + GROUP - 1) / GROUP);
    for (int i = 0; i < extra_count; i++) put3(p.waves[WAVES + i], lean_from(extra_waves[i]), over_below(extra_waves[i]));
    if (p.groups) k_write(PARTS, (i64)p.parts_at * (i64)sizeof(GpuPart), Bytes{ (uint8_t *)list, (i64)p.groups * (i64)sizeof(GpuPart) });
    if (m) k_write(PARTS, (i64)(p.parts_at + (u32)groups_most) * (i64)sizeof(GpuPart), Bytes{ (uint8_t *)(list + groups_most), (i64)m * (i64)sizeof(GpuPart) });

    p.changes = changes;
    for (int i = 0; i < changes; i++) {
        double d[3];
        for (int k = 0; k < 3; k++) { Long q = change[i].middle[k]; take(q, b.at[k]); d[k] = top(q, whole); }
        put3(p.changed[i], d, ldexp(change[i].size, change[i].scale - whole));
    }
    out->changed = changes;
    k_write(PLACES, (i64)(now & (EYES - 1)) * (i64)sizeof(Place), Bytes{ (uint8_t *)&p, sizeof(Place) });

    out->height = ldexp(here.gap, whole); out->finest = whole;
    out->near = log2(fmax(fabs(here.nearest), 1e-300)) + whole;
    out->windows = count; out->parts = part_count - 2; out->moved = moved;
}
