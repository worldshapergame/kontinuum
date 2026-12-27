// The stone at any place near the eye, and the strokes of the hand. A piece of far.cpp.

// ── The stone at any place near the eye, for the hand ───────────────────────────────────

// How much higher than at the eye are the waves at a place `r` (from the eye, in 2^unit metres)? The same rule as in shaders/make.comp, with more digits.
// `sees`: details smaller than this do not matter.
static struct { int unit, low, high; double sum[258], lean[258][3]; } there;    // all waves from `low` up to here together, and how they lean
static inline const Wave &wave_of(int k) { return k < here.near ? here.wave[k - here.from] : anchor->wave[k - anchor->from]; }
static void waves_there(const double *r, double sees, bool lean, int unit) {
    int low = (int)floor(log2(fmax(sees, 1))) + unit + OCTAVE, high = (int)ceil(log2(fmax(length(r), 1))) + unit + OCTAVE + 16;
    if (low < here.from) low = here.from;
    if (low > here.end) low = here.end;
    if (high < low) high = low;
    if (high > here.end) high = here.end;
    if (high - low > 256) low = high - 256;
    there.unit = unit; there.low = low; there.high = high;
    double run = 0, run_lean[3] = { 0, 0, 0 };
    there.sum[0] = there.lean[0][0] = there.lean[0][1] = there.lean[0][2] = 0;
    for (int k = low; k < high; k++) {
        const Wave &w = wave_of(k);
        double l = ldexp(1.0, unit + OCTAVE - k), slope[3];
        Wave v;
        for (int a = 0; a < 3; a++) { double q = w.in[a] + r[a] * l, f = floor(q); v.cell[a] = w.cell[a] + (u32)(i64)f; v.in[a] = q - f; }
        u32 c[8];
        corners(v.cell, k, c);
        run += (blend(v.in, c, k, lean ? slope : NULL) - w.value) / l;
        there.sum[k + 1 - low] = run;
        if (lean) { for (int a = 0; a < 3; a++) run_lean[a] += slope[a]; memcpy(there.lean[k + 1 - low], run_lean, sizeof run_lean); }
    }
}
static double part_there(const double *r, int i, double *lean) {      // how far that place is outside of one part
    const Part &p = parts[i];
    const Seen &s = here.seen[i];
    double b[3], along, shift, sign = p.kind == CARVE ? -1 : 1;
    if (!(s.far < 1e150)) return s.gap;
    double more = farther(s, r, there.unit, b, &along, &shift);
    int known = p.waves < there.low ? there.low : p.waves < there.high ? p.waves : there.high;
    double waves = there.sum[known - there.low];
    const double *at = lean_from(known), *over = lean_from(p.waves);
    bool longer = p.waves > known;
    if (longer) waves += (at[0] - over[0]) * r[0] + (at[1] - over[1]) * r[1] + (at[2] - over[2]) * r[2];
    if (lean) {
        double l = length(b);
        for (int a = 0; a < 3; a++) lean[a] = sign * (l > 0 ? b[a] / l : 0) - there.lean[known - there.low][a] - (longer ? at[a] - over[a] : 0);
    }
    return (fabs(s.gap) < 1e300 ? ldexp(s.gap, 16 * here.finest - there.unit) : ldexp(s.own, s.scale - there.unit)) + sign * more - waves;
}
static void ask_parts(const double *r, double sees, const int *which, int count, const int *some, double *gap, int unit) {
    waves_there(r, sees, false, unit);
    for (int i = 0; i < count; i++) gap[which[i]] = part_there(r, some[which[i]], NULL);
}
static double stone(const double *r, double sees, int count, const int *some, double *lean, int unit) {
    waves_there(r, sees, lean != NULL, unit);
    double all = 1e300, one[3];
    for (int j = 0; j < count; j++) {
        int i = some ? some[j] : j;
        double gap = part_there(r, i, lean ? one : NULL);
        if (parts[i].kind == CARVE ? gap > all : gap < all) { all = gap; if (lean) memcpy(lean, one, sizeof one); }
    }
    return all;
}

// How much quicker than the place does the gap change there, at most? t: how far away. Waves that are longer than that lean there as they do here.
static double steep_at(double t, const double *up, bool strokes, int unit) {
    const double *lean = lean_from(unit + OCTAVE + (int)ceil(log2(fmax(t, 1))));
    double a = 0, b = 0;
    for (int x = 0; x < 3; x++) { a += (up[x] - lean[x]) * (up[x] - lean[x]); b += lean[x] * lean[x]; }
    a = sqrt(a);
    return fmax(1, strokes ? fmax(a, 0.8 * (1 + sqrt(b))) : a);
}
static bool comes_near(int i, const double *d) {                     // could a ray in this direction meet the part? The sun does not count, the planet always does
    const Seen &s = here.seen[i];
    if (!(s.far < 1e150) || i == 1) return false;
    if (i == 0) return true;
    double c[3], reach = 1.5 * (s.size * 1.2 + 0.5 * (s.to - s.from));
    for (int a = 0; a < 3; a++) c[a] = -s.off[a] + s.line[a] * (0.5 * (s.from + s.to) - s.now);
    double b = dot(c, d), q = dot(c, c);
    return !(q > reach * reach && (b < 0 || q - b * b > reach * reach));
}
// What was found out about each window stays right as long as the eye has not gone far, seen from there.
enum { SUNS = 256 };
static struct { bool on, free; Long from[3]; } *sunny;
static bool sun_reaches(const Eye &eye, int number, int last) {
    if (number >= last) return true;                                  // that one holds everything there is
    if (!sunny) sunny = (decltype(sunny))calloc(SUNS, sizeof *sunny);
    auto &s = sunny[number & (SUNS - 1)];
    int unit = 16 * number;
    if (s.on) {
        double gone[3];
        for (int a = 0; a < 3; a++) { Long x = eye.at[a]; take(x, s.from[a]); gone[a] = top(x, unit); }
        if (length(gone) < 0x1p24) return s.free;
    }
    s.on = s.free = true;
    memcpy(s.from, eye.at, sizeof s.from);
    int some[256], count = 0;                                         // strokes that are too small to matter do not count
    for (int i = 0; i < part_count && count < 256; i++) {
        const Seen &q = here.seen[i];
        if ((i == 0 || (ldexp(q.size + q.to - q.from, q.scale - unit) > 0x1p22 && ldexp(q.size, q.scale - unit) < 0x1p60)) && comes_near(i, sun_way)) some[count++] = i;
    }
    double up[3], t = 0x1p30, r[3];
    k_up((int)(&eye - eyes), up);
    for (int go = 0; go < 2000 && t < 0x1p46; go++) {                 // to the place where the next window ends
        for (int a = 0; a < 3; a++) r[a] = sun_way[a] * t;
        double gap = stone(r, 0.004 * t, count, some, NULL, unit) / steep_at(t, up, count > 1, unit);
        if (gap <= 0) { s.free = false; break; }
        t += fmax(0.55 * gap, 0.004 * t);
    }
    return s.free;
}

// Walks along a ray until it meets the stone. far: in 2^deep metres. The farther away, the larger the unit: the way may be 10^1000 times as long as its first step.
static bool cast(int index, const double *ray, int count, double *far, int *deep) {
    settle_at(index);
    const Eye &eye = eyes[index];
    double l = length(ray), d[3] = { ray[0] / l, ray[1] / l, ray[2] / l }, t = 0, r[3] = { 0, 0, 0 };
    int unit = 16 * here.finest;
    *deep = unit;
    static int *some, *now;
    static double *gap_at, *seen_at;                                  // how far each part was when it was asked last, and where on the ray that was
    static int room;
    if (count > room) {
        room = count + 256;
        some = (int *)realloc(some, sizeof(int) * (size_t)room); now = (int *)realloc(now, sizeof(int) * (size_t)room);
        gap_at = (double *)realloc(gap_at, sizeof(double) * (size_t)room); seen_at = (double *)realloc(seen_at, sizeof(double) * (size_t)room);
    }
    int m = 0;
    for (int i = 0; i < count; i++) if (comes_near(i, d)) { gap_at[m] = here.seen[i].gap; seen_at[m] = 0; some[m++] = i; }
    double leave;                                                     // where it leaves the ball that holds everything, metres
    {
        double c[3], b, q, planet[3];
        for (int a = 0; a < 3; a++) { Long x = eye.at[a]; add_whole(x, -MIDDLE, 0); planet[a] = top(x, 0); }
        q = length(planet);
        for (int a = 0; a < 3; a++) c[a] = -planet[a];
        b = dot(c, d);
        double far2 = b * b - (q - relief_top) * (q + relief_top);
        if (far2 < 0) return false;
        far2 = sqrt(far2);
        leave = b < 0 ? (relief_top - q) * (q + relief_top) / (far2 - b) : b + far2;
        if (leave <= 0) return false;
    }
    double pixel = eye.size * 0.5, step = 0;
    if (here.gap < 0) return false;                                   // the eye is inside of the stone
    // Between the fine windows of the chip and the coarse ones lies more than anybody can tell apart. There this ray meets the skyline, too, or passes it
    double up[3], steep = 1;
    k_up(index, up);
    int far_ones = last_window(eye) - (WINDOWS - FINE_ONES - 1), plane = unit + 16 * FINE_ONES + 16;
    bool planes = far_ones > here.finest + FINE_ONES;
    if (planes) make_skyline(up, unit + 16 * (FINE_ONES - 1) + 32 + OCTAVE, 16 * far_ones + ENTRY + OCTAVE + 2);
    for (int go = 0; go < 4000 && t < ldexp(leave, -unit); go++) {
        if (t > 0x1p72) {                                             // a larger unit
            unit += 32; t *= 0x1p-32; step *= 0x1p-32;
            for (int i = 0; i < m; i++) { gap_at[i] *= 0x1p-32; seen_at[i] *= 0x1p-32; if (!(fabs(gap_at[i]) < 1e290)) gap_at[i] = seen_at[i] = 0; }      // no double could hold it: ask again
        }
        if (planes && ldexp(t, unit - plane) > 1) {
            if (under_skyline(d)) { *far = t; *deep = unit; return true; }   // so far away, and somewhere there
            planes = false;
            if (ldexp(t, unit - 16 * far_ones - ENTRY) < 1) { unit = 16 * far_ones + ENTRY - 48; t = 0x1p48; }
            step = 0;
            for (int i = 0; i < m; i++) { gap_at[i] = 0; seen_at[i] = 0; }        // ask them all
        }
        steep = steep_at(t, up, m > 1, unit);
        double most = 1.5 * steep;
        for (int a = 0; a < 3; a++) r[a] = d[a] * t;
        // Nothing comes nearer than one goes, or not much. So a part that was far away needs no question for a while
        int asked = 0;
        for (int i = 0; i < m; i++) if (fabs(gap_at[i]) < 2 * most * (t - seen_at[i]) || go == 0) now[asked++] = i;
        ask_parts(r, pixel * t, now, asked, some, gap_at, unit);
        for (int i = 0; i < asked; i++) seen_at[now[i]] = t;
        double gap = 1e300;
        for (int i = 0; i < m; i++) {
            double g = fabs(gap_at[i]) - most * (t - seen_at[i]);
            if (gap_at[i] < 0) g = -g;
            gap = parts[some[i]].kind == CARVE ? fmax(gap, g) : fmin(gap, g);
        }
        gap /= steep;
        if (gap < pixel * t * 0.5) {                                  // there. A few halvings make it sharp
            double low = t - step, high = t;
            int near = 0;
            for (int i = 0; i < m; i++) if (fabs(gap_at[i]) - most * (t - seen_at[i]) < steep * (4 * step + pixel * t) || i == 0) now[near++] = some[i];
            for (int k = 0; k < 20 && step > 0; k++) {
                double h = 0.5 * (low + high);
                for (int a = 0; a < 3; a++) r[a] = d[a] * h;
                if (stone(r, pixel * h, near, now, NULL, unit) > 0) low = h; else high = h;
            }
            *far = high; *deep = unit;
            return true;
        }
        step = fmax(gap * 0.55, pixel * t * 0.5);
        t += step;
    }
    return false;
}
extern "C" void k_touch(int32_t index, const double *ray, Touch *out) {
    double far = 0;
    int deep;
    memset(out, 0, sizeof *out);
    index &= EYES - 1;
    if (!cast(index, ray, here.live ? here.live : part_count, &far, &deep)) { out->deep = 16 * here.finest; return; }
    double l = length(ray), r[3], lean[3] = { 0, 1, 0 };
    for (int a = 0; a < 3; a++) r[a] = ray[a] / l * far;
    stone(r, eyes[index].size * far, here.live ? here.live : part_count, NULL, lean, deep);
    l = length(lean);
    out->far = far; out->hit = 1; out->deep = deep;
    out->x = lean[0] / l; out->y = lean[1] / l; out->z = lean[2] / l;
}

// ── The hand ────────────────────────────────────────────────────────────────────────────

enum { TOLERANCE = 1 };                                              // a finger trembles: a stroke may pass its samples this many units aside. A radius is 8 to 15 units
struct Stroke { int kind, unit; u32 size; int first, points; };      // its points are in `trail`: the first one as a long place, the others as steps
static struct { int32_t *step; int count, room; } trail;
static struct { Stroke *list; int count, room; } strokes;
static struct { u64 *word; size_t count, room; } deeps;               // the first places of the strokes, words after words
static struct { size_t at; int words; } *stroke_place;
static struct {
    bool on;
    int eye, base;                                                   // base: parts before this stroke
    Stroke s;
    Long begin[3];                                                   // the place all samples are counted from
    int32_t knot[3], last[3];
    int32_t samples[256][3]; int count;                              // since the last knot
    int32_t points[4096][3]; int point_count;
} hand;

static void note_change(const Part &p) {
    Long at[3];
    get_place(p, at);
    double l = 0;
    for (int a = 0; a < 3; a++) { add_whole(at[a], p.way[a], p.unit - 1); l += (double)p.way[a] * p.way[a]; }
    double size = p.size * 1.12 + sqrt(l) * 0.5 + 1;
    if (changes < CHANGES) {
        memcpy(change[changes].middle, at, sizeof at);
        change[changes].scale = p.unit; change[changes].size = size;
        changes++;
        return;
    }
    // More than the chip is told about at once: one ball grows until it holds this one, too. The one that has to grow least.
    int best = 0;
    double least = 1e300, way[3] = { 0, 0, 0 };
    for (int i = 0; i < CHANGES; i++) {
        double d[3], r = ldexp(change[i].size, change[i].scale - p.unit);
        for (int a = 0; a < 3; a++) { Long q = at[a]; take(q, change[i].middle[a]); d[a] = top(q, p.unit); }
        double far = length(d), needs = fmax(far + size, r) - r;
        if (needs < least) { least = needs; best = i; memcpy(way, d, sizeof d); }
    }
    double r = ldexp(change[best].size, change[best].scale - p.unit), far = length(way), all = fmax(r, (far + r + size) / 2);
    if (far + size > r) {                                               // else it is already in there
        if (far + r <= size) { memcpy(change[best].middle, at, sizeof at); all = size; }
        else for (int a = 0; a < 3; a++) add_double(change[best].middle[a], way[a] / far * (all - r), p.unit);
        change[best].scale = p.unit; change[best].size = all * 1.001 + 1;
    }
}
static void put_part(int kind, int unit, u32 size, const Long *begin, const int32_t *from, const int32_t *to, u32 stroke) {
    Part &p = new_part();
    Long at[3];
    for (int a = 0; a < 3; a++) { at[a] = begin[a]; add_whole(at[a], from[a], unit); p.way[a] = to[a] - from[a]; }
    put_place(p, at, unit);
    p.kind = kind; p.size = size; p.stroke = stroke;
    p.waves = unit + 3 + OCTAVE;                                      // waves up to half as long as the brush is wide
    anchor_new_parts();
    // The ball that holds everything has to hold this, too, unless it is far out in space
    double m[3], l = 0;
    for (int a = 0; a < 3; a++) { add_whole(at[a], -MIDDLE, 0); m[a] = top(at[a], 0); l += (double)p.way[a] * p.way[a]; }
    double out = length(m) + ldexp(size * 1.2 + sqrt(l), unit);
    if (out > relief_top) relief_top = out;
}

// From the ray of a finger to a sample of the stroke, in units of the stroke.
static bool sample(int eye, const double *ray, int32_t *to) {
    double far;
    int deep;
    if (!cast(eye, ray, hand.base, &far, &deep)) return false;
    double l = length(ray);
    for (int a = 0; a < 3; a++) {
        Long at = eyes[eye].at[a];
        int keep = n; n = WORDS;
        add_double(at, ray[a] / l * far, deep);
        take(at, hand.begin[a]);
        double v = top(at, hand.s.unit);
        n = keep;
        if (!(fabs(v) < 1e9)) return false;
        to[a] = (int32_t)floor(v + 0.5);
    }
    return true;
}
extern "C" int32_t k_hand_down(int32_t index, int32_t kind, const double *ray, double size) {
    double far;
    int deep;
    index &= EYES - 1;
    if (hand.on) k_hand_up();
    if (!cast(index, ray, part_count, &far, &deep)) return 0;
    double radius = log2(size * far) + deep;                          // metres
    hand.s.kind = kind == CARVE ? CARVE : ADD;
    hand.s.unit = (int)floor(radius) - 3;
    hand.s.size = (u32)floor(exp2(radius - hand.s.unit) + 0.5);
    if (hand.s.size > 15) hand.s.size = 15;
    if (hand.s.size < 8) hand.s.size = 8;
    if (hand.s.unit < -64 * (WORDS - WHOLE) + 8) return 0;            // the end of the numbers
    double l = length(ray);
    int keep = n;
    n = WORDS;
    for (int a = 0; a < 3; a++) {                                     // to the nearest whole unit
        Long at = eyes[index].at[a];
        add_double(at, ray[a] / l * far, deep);
        add_whole(at, 1, hand.s.unit - 1);
        for (int i = 0; i < WORDS; i++) {                             // all bits below the unit are cut off
            int low = 64 * (1 - i);                                   // of the last bit of this word
            if (low >= hand.s.unit) continue;
            int cut = hand.s.unit - low;
            at.w[i] = cut >= 64 ? 0 : at.w[i] >> cut << cut;
        }
        hand.begin[a] = at;
    }
    n = keep;
    hand.on = true; hand.eye = index; hand.base = part_count; here.live = part_count;
    memset(hand.knot, 0, sizeof hand.knot); memset(hand.last, 0, sizeof hand.last);
    hand.count = 0; hand.point_count = 1;
    memset(hand.points[0], 0, sizeof hand.points[0]);
    put_part(hand.s.kind, hand.s.unit, hand.s.size, hand.begin, hand.knot, hand.knot, (u32)strokes.count);
    note_change(parts[part_count - 1]);
    return 1;
}
static bool straight(const int32_t *from, const int32_t *to) {        // does the line pass all samples closely enough?
    double way[3] = { (double)to[0] - from[0], (double)to[1] - from[1], (double)to[2] - from[2] }, square = dot(way, way);
    for (int i = 0; i < hand.count; i++) {
        double d[3] = { (double)hand.samples[i][0] - from[0], (double)hand.samples[i][1] - from[1], (double)hand.samples[i][2] - from[2] }, t = square > 0 ? dot(d, way) / square : 0;
        t = t < 0 ? 0 : t > 1 ? 1 : t;
        for (int a = 0; a < 3; a++) d[a] -= way[a] * t;
        if (dot(d, d) > (double)(TOLERANCE * TOLERANCE) * 1.0001) return false;
    }
    return true;
}
extern "C" int32_t k_hand_move(int32_t index, const double *ray) {
    if (!hand.on) return 0;
    int32_t to[3];
    index &= EYES - 1;
    if (!sample(index, ray, to)) return 0;
    if (!memcmp(to, hand.last, sizeof to)) return 1;
    // The place before this one becomes a knot when the way bends there, or when the piece has become as long as the brush is wide: with every move of the finger the stone is made again
    // around the whole piece that still moves. Up to now a long straight stroke did that again and again for a ball as wide as the stroke is long.
    double piece[3] = { (double)to[0] - hand.knot[0], (double)to[1] - hand.knot[1], (double)to[2] - hand.knot[2] };
    if (hand.count == 256 || (hand.count > 0 && dot(piece, piece) > 4.0 * hand.s.size * hand.s.size) || !straight(hand.knot, to)) {
        drop_parts(part_count - 1);
        put_part(hand.s.kind, hand.s.unit, hand.s.size, hand.begin, hand.knot, hand.last, (u32)strokes.count);
        memcpy(hand.knot, hand.last, sizeof hand.knot);
        if (hand.point_count < 4095) memcpy(hand.points[hand.point_count++], hand.last, sizeof hand.last);
        else { k_hand_up(); return 0; }
        hand.count = 0;                                               // what was there stays as it was
    } else { note_change(parts[part_count - 1]); drop_parts(part_count - 1); }
    put_part(hand.s.kind, hand.s.unit, hand.s.size, hand.begin, hand.knot, to, (u32)strokes.count);
    note_change(parts[part_count - 1]);
    memcpy(hand.samples[hand.count++], to, sizeof to);
    memcpy(hand.last, to, sizeof to);
    return 1;
}
static void keep_stroke(const Stroke &s, const Long *begin, const int32_t (*points)[3], int count) {
    if (strokes.count == strokes.room) {
        strokes.room = strokes.room ? 2 * strokes.room : 256;
        strokes.list = (Stroke *)realloc(strokes.list, sizeof(Stroke) * (size_t)strokes.room);
        stroke_place = (decltype(stroke_place))realloc(stroke_place, sizeof *stroke_place * (size_t)strokes.room);
    }
    int words = WHOLE + (s.unit < 0 ? (-s.unit + 63) / 64 : 0);
    if (deeps.count + 3 * (size_t)words > deeps.room) { deeps.room = 2 * deeps.room + 3 * WORDS + 1024; deeps.word = (u64 *)realloc(deeps.word, sizeof(u64) * deeps.room); }
    if (trail.count + 3 * count > trail.room) { trail.room = 2 * trail.room + 3 * count + 1024; trail.step = (int32_t *)realloc(trail.step, sizeof(int32_t) * (size_t)trail.room); }
    Stroke &t = strokes.list[strokes.count];
    t = s;
    t.first = trail.count; t.points = count;
    stroke_place[strokes.count].at = deeps.count; stroke_place[strokes.count].words = words;
    strokes.count++;
    for (int a = 0; a < 3; a++) { memcpy(deeps.word + deeps.count, begin[a].w, sizeof(u64) * (size_t)words); deeps.count += (size_t)words; }
    memcpy(trail.step + trail.count, points, sizeof(int32_t) * 3 * (size_t)count);
    trail.count += 3 * count;
}
static void journal_stroke(int which);
extern "C" void k_hand_up(void) {
    if (!hand.on) return;
    hand.on = false;
    here.live = 0;
    if (hand.point_count == 1 || memcmp(hand.points[hand.point_count - 1], hand.last, sizeof hand.last)) memcpy(hand.points[hand.point_count++], hand.last, sizeof hand.last);
    if (hand.point_count == 2 && !hand.last[0] && !hand.last[1] && !hand.last[2]) hand.point_count = 1;          // only a tap
    keep_stroke(hand.s, hand.begin, hand.points, hand.point_count);
    journal_stroke(strokes.count - 1);
}
static void stroke_parts(int which) {                                  // the parts of a stroke that is kept
    const Stroke &s = strokes.list[which];
    Long begin[3];
    memset(begin, 0, sizeof begin);
    int words = stroke_place[which].words;
    for (int a = 0; a < 3; a++) memcpy(begin[a].w, deeps.word + stroke_place[which].at + (size_t)(a * words), sizeof(u64) * (size_t)words);
    const int32_t (*p)[3] = (const int32_t (*)[3])(trail.step + s.first);
    if (s.points == 1) put_part(s.kind, s.unit, s.size, begin, p[0], p[0], (u32)which);
    for (int i = 0; i + 1 < s.points; i++) put_part(s.kind, s.unit, s.size, begin, p[i], p[i + 1], (u32)which);
}
extern "C" int64_t k_strokes(void) { return strokes.count; }
extern "C" int64_t k_parts(void) { return part_count - 2; }
