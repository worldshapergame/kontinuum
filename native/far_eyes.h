// Where the eye is, and how far every part is from there, exactly. A piece of far.cpp.

// ── Eyes ────────────────────────────────────────────────────────────────────────────────

enum { EYES = 64 };
struct Eye { Long at[3]; double right[3], up[3], ahead[3], size, least; int width, height; int finest, zoom; };        // finest: number of its finest window. zoom: 2^zoom of its units are one unit of the camera
static Eye eyes[EYES];
static Long home[3];

static double dot(const double *a, const double *b) { return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]; }
static double length(const double *a) { return sqrt(dot(a, a)); }

struct Seen {                                                       // a part, seen from one place. Lengths count 2^scale metres
    double off[3];                                                  // from the nearest place on its line to here
    double far;                                                     // the length of that
    double line[3], from, to, now;                                  // direction of its line; begin and end seen from here along it, and the nearest place between them
    double size;                                                    // radius
    double gap;                                                     // how far this place is outside of its stone, waves and all. Below 0: inside
    double own;                                                     // the same, counted in 2^scale metres. A hole that a hand made can be 2^3000 times as large as what one sees at its floor
    int scale;
};

// Exact numbers take long when the eye is deep down in the small: at 10^-1000 m there are 3,300 waves, each with 200 digits. So they are worked out for one place, the anchor, a little
// in every picture, and the eye measures from there: what changes on the way from the anchor to the eye is small, and for that 16 digits are plenty.
struct Anchor {
    bool on, ready;
    double slice, work, worked;                                      // so much work for it in every picture at least; all of it; what is done
    Long at[3];
    int words, finest, unit;                                        // finest: its numbers are exact down to 2^finest metres. unit: of `gap`
    int from, count, waves_done, parts_done;
    Long *sum;                                                       // of all waves below number from + i. Only the words in use
    Wave *wave;
    double (*lean)[3];                                               // how all waves from number from + i on up lean together
    double *over;                                                    // sum[i] in lengths of wave from + i
    Seen *seen; int room;
};
static Anchor anchors[2], *anchor = &anchors[0], *coming = &anchors[1];

// What the last work was about: the eye, and how all parts look from it.
static struct {
    int eye;                                                        // -1: nothing
    int finest;                                                     // number of the finest window: its unit is 2^(16 finest) metres
    Seen *seen; int seen_room;                                      // gaps in finest units
    double gap;                                                     // to the stone as a whole, finest units, straight away from its line or its middle
    double nearest;                                                 // about the shortest way. Every wave adds a little slope, and very deep down so many of them have been added that
                                                                    // the ground may be five times as steep as up here: then the shortest way is a fifth of the gap
    double free[3];                                                 // which way the gap grows fastest: straight away from the ground, however it leans
    int live;                                                       // parts that belong to finished strokes; what comes after them is being made now
    int from, near, end;                                            // waves from..near are worked out for the eye itself, near..end are those of the anchor
    Wave wave[256];
    double lean[257][3], over[257];                                 // as in the anchor, for the eye
} here = { -1, 0, NULL, 0, 0, 0, {}, 0, 0, 0, 0, {}, {}, {} };

static void drop_parts(int down_to) {
    while (part_count > down_to) free(parts[--part_count].at);
    for (int i = 0; i < 2; i++) if (anchors[i].on && anchors[i].parts_done > down_to) { anchors[i].parts_done = down_to; if (i != anchor - anchors) anchors[i].ready = false; }
    here.eye = -1;
}
static void look_at(const Long *at, const Part &p, Seen &s) {
    int e = p.unit + 4;                                             // a radius is 8 to 15 units, so about 1. Not so for the planet: 2^20 m
    if (p.unit >= 0) e = 20 + p.unit;
    s.scale = e;
    double d[3], back = ldexp(1.0, p.unit - e);
    for (int a = 0; a < 3; a++) d[a] = apart(at[a], p.at + a * p.words, p.words, e);
    s.size = p.size * back;
    double way[3] = { p.way[0] * back, p.way[1] * back, p.way[2] * back }, l = length(way);
    if (l > 0) {
        for (int a = 0; a < 3; a++) s.line[a] = way[a] / l;
        double along = dot(d, s.line);
        s.from = -along; s.to = l - along;
        s.now = s.from > 0 ? s.from : s.to < 0 ? s.to : 0;
        for (int a = 0; a < 3; a++) s.off[a] = d[a] - (along + s.now) * s.line[a];
    } else {
        s.line[0] = s.line[1] = s.line[2] = s.from = s.to = s.now = 0;
        memcpy(s.off, d, sizeof d);
    }
    s.far = length(s.off);
}

// How much farther from the line of a part is a place, if one goes `r` (in 2^unit metres) from where `s` was seen? In the same units, and without losing digits, however large the
// part is. to: from the line to there, in units of the part. along, shift: how far one went along the line, and how far the nearest place on it moved.
static double farther(const Seen &s, const double *r, int unit, double *to, double *along, double *shift) {
    double w[3] = { r[0], r[1], r[2] }, u[3] = { 0, 0, 0 }, over = s.far > 0 ? ldexp(1 / s.far, unit - s.scale) : 0, small = ldexp(1.0, unit - s.scale);
    *along = *shift = 0;
    if (s.from != s.to) {
        double a = dot(r, s.line), from = ldexp(s.from, s.scale - unit), end = ldexp(s.to, s.scale - unit), go;
        if (s.from > 0) go = a > end ? end - from : a > from ? a - from : 0;
        else if (s.to < 0) go = a < from ? from - end : a < end ? a - end : 0;
        else go = a < from ? from : a > end ? end : a;
        for (int x = 0; x < 3; x++) w[x] -= go * s.line[x];
        *along = a; *shift = go;
    }
    for (int x = 0; x < 3; x++) to[x] = s.off[x] + w[x] * small;
    if (!(s.far > 0)) return length(w);
    if (over * length(w) > 1e100) return length(w);
    for (int x = 0; x < 3; x++) u[x] = s.off[x] / s.far;
    double b[3] = { u[0] + w[0] * over, u[1] + w[1] * over, u[2] + w[2] * over };
    return (2 * dot(u, w) + dot(w, w) * over) / (length(b) + 1);
}
static void anchor_part(Anchor &a, int i) {                         // how far is the anchor outside of this part?
    if (i >= a.room) { a.room = i + 256 + part_count; a.seen = (Seen *)realloc(a.seen, sizeof(Seen) * (size_t)a.room); }
    const Part &p = parts[i];
    Seen &s = a.seen[i];
    look_at(a.at, p, s);
    if (!(s.far < 1e150)) { s.gap = s.own = p.kind == CARVE ? -1e300 : 1e300; return; }
    double sign = p.kind == CARVE ? -1 : 1;
    int k = p.waves <= a.from ? 0 : p.waves >= a.from + a.count ? a.count : p.waves - a.from;
    double waves = k > 0 ? ldexp(a.over[k], a.from + k - OCTAVE - s.scale) : 0, gap = sign * (s.far - s.size) - waves;
    if (fabs(gap) > 0x1p-10 * (s.far + s.size)) { s.gap = ldexp(gap, s.scale - a.unit); s.own = gap; return; }
    Long exact;                                                     // the skin is so near that a double would not do
    skin(a.at, p, a.finest, exact);
    if (sign < 0) turn_sign(exact);
    take(exact, a.sum[k]);
    s.gap = top(exact, a.unit); s.own = top(exact, s.scale);
}
static double cost_of(int words) { return 900 + 22.0 * words * words; }   // nanoseconds for one wave or part on a PC, a phone needs about twice as long
static int words_of(const Anchor &a, int i) { int f = (a.from + i - OCTAVE - a.finest + 63) / 64 + 1; return f < 1 ? 1 : f > WORDS ? WORDS : f; }
enum { SLICE = 250000 };                                             // of cost_of(): so much of every picture is for the next anchor
static void anchor_begin(Anchor &a, const Long *at, int number) {    // good for eyes whose finest window has this number, or up to 2 more
    a.on = false; a.ready = false;
    memcpy(a.at, at, sizeof a.at);
    a.unit = 16 * number; a.finest = 16 * number - 72;
    a.words = WHOLE + (a.finest < 0 ? (-a.finest + 63) / 64 : 0) + 1;
    if (a.words > WORDS) a.words = WORDS;
    a.from = 16 * number + OCTAVE - 2;
    if (a.from > LONGEST + 1) a.from = LONGEST + 1;
    a.count = LONGEST + 1 - a.from;
    if (a.count > MOST_WAVES) { a.count = MOST_WAVES; a.from = LONGEST + 1 - a.count; }
    if (!a.wave) {
        a.wave = (Wave *)malloc(sizeof(Wave) * MOST_WAVES);
        a.sum = (Long *)malloc(sizeof(Long) * (MOST_WAVES + 1));
        a.lean = (double (*)[3])malloc(sizeof(double) * 3 * (MOST_WAVES + 1));
        a.over = (double *)malloc(sizeof(double) * (MOST_WAVES + 1));
    }
    a.waves_done = a.parts_done = 0;
    double all = 0;
    for (int i = 0; i < a.count; i++) all += cost_of(words_of(a, i));
    a.work = all + cost_of(a.words) * part_count; a.worked = 0;
    a.slice = fmax(SLICE, all / 150);                                // very deep down it is more work. It has to be ready before the eye is too far away from the last one
    memset(&a.sum[0], 0, sizeof(Long));
    a.over[0] = 0;
    a.on = true;
}
static bool anchor_go_on(Anchor &a, double most) {                   // true: it is ready. `most`: so much work, counted and not measured: then the same way always gives the same numbers
    n = a.words;
    double begun = most;
    for (; !a.ready && most > 0;) {
        if (a.waves_done < a.count) {
            int i = a.waves_done++;
            most -= cost_of(words_of(a, i));
            Long one;
            wave_at(a.at, a.from + i, a.finest, a.wave[i], one);
            memcpy(&a.sum[i + 1], &a.sum[i], sizeof(u64) * (size_t)n);
            add(a.sum[i + 1], one);
            a.over[i + 1] = top(a.sum[i + 1], a.from + i + 1 - OCTAVE);
            if (a.waves_done == a.count) {
                double lean[3] = { 0, 0, 0 };
                memcpy(a.lean[a.count], lean, sizeof lean);
                for (int j = a.count - 1; j >= 0; j--) { for (int x = 0; x < 3; x++) lean[x] += a.wave[j].slope[x]; memcpy(a.lean[j], lean, sizeof lean); }
            }
        } else if (a.count == 0 && a.parts_done == 0 && a.waves_done == 0) { memset(a.lean[0], 0, sizeof a.lean[0]); a.waves_done = 1; }
        else if (a.parts_done < part_count) { anchor_part(a, a.parts_done++); most -= cost_of(n); }
        else a.ready = true;
    }
    n = WORDS;
    a.worked += begun - most;
    return a.ready;
}
static void anchor_new_parts(void) {
    if (anchor->ready) {
        n = anchor->words;
        while (anchor->parts_done < part_count) anchor_part(*anchor, anchor->parts_done++);
        n = WORDS;
    }
    here.eye = -1;
}

static inline const double *lean_from(int k) {                       // of all waves from number k on, at the eye
    static const double none[3] = { 0, 0, 0 };
    if (k < here.from) k = here.from;
    if (k < here.near) return here.lean[k - here.from];
    if (k >= here.end) return none;
    return anchor->lean[k - anchor->from];
}
static inline double over_below(int k) {                             // of all waves below number k, at the eye, in lengths of wave k
    if (k <= here.from) return 0;
    if (k <= here.near) return here.over[k - here.from];
    int top_one = k < here.end ? k : here.end;
    if (top_one <= anchor->from) return ldexp(here.over[here.near - here.from], here.near - k);
    return ldexp(anchor->over[top_one - anchor->from], top_one - k);
}

// The eye, seen from the anchor. false: it is too far away from there.
static bool from_anchor(const Eye &eye, int number) {
    const Anchor &a = *anchor;
    int unit = 16 * number;
    double d[3];
    for (int x = 0; x < 3; x++) { Long l = eye.at[x]; take(l, a.at[x]); d[x] = top(l, unit); }
    double gone = length(d);
    here.finest = number;
    here.end = LONGEST + 1;
    here.from = unit + OCTAVE - 2;
    if (here.from > here.end) here.from = here.end;
    if (here.end - here.from > MOST_WAVES) here.from = here.end - MOST_WAVES;
    int near = (int)ceil(log2(fmax(gone, 0x1p30))) + unit + OCTAVE + 40;                  // waves longer than that are straight on the way from there to here
    if (near < a.from) near = a.from;
    if (near > here.end) near = here.end;
    if (near < here.from) near = here.from;
    if (near - here.from > 256) return false;
    here.near = near;
    int low = a.from < here.from ? here.from : a.from;               // from here on both know the wave
    double all = 0, more = 0;
    static double change[257];                                       // how much the waves below number from + i changed between the anchor and the eye, units
    here.over[0] = 0; change[0] = 0;
    for (int k = here.from; k < near; k++) {
        Wave &w = here.wave[k - here.from];
        int i = k - here.from;
        cell_at(eye.at, k, w);
        u32 c[8];
        corners(w.cell, k, c);
        w.value = blend(w.in, c, k, w.slope);
        double l = ldexp(1.0, k - OCTAVE - unit);
        all += w.value * l;
        here.over[i + 1] = all / (2 * l);
        if (k < low) more += w.value * l;
        else {
            const Wave &o = a.wave[k - a.from];
            double by[3] = { d[0] / l, d[1] / l, d[2] / l };
            if (fabs(by[0]) > 0.5 || fabs(by[1]) > 0.5 || fabs(by[2]) > 0.5) { more += (w.value - o.value) * l; change[i + 1] = more; continue; }
            // First to the border of the cube, then on in the next one. There the way begins at 0 or 1
            double first[3], begin[3], rest[3];
            bool over = false;
            for (int x = 0; x < 3; x++) {
                bool cross = o.cell[x] != w.cell[x], up = by[x] > 0;
                first[x] = !cross ? by[x] : up ? 1 - o.in[x] : -o.in[x];
                begin[x] = !cross ? w.in[x] : up ? 0 : 1;
                rest[x] = !cross ? 0 : up ? w.in[x] : w.in[x] - 1;
                over = over || cross;
            }
            u32 there[8];
            if (over) { corners(o.cell, k, there); more += blend_more(begin, rest, c, k) * l; }
            more += blend_more(o.in, first, over ? there : c, k) * l;
        }
        change[i + 1] = more;
    }
    double lean[3] = { 0, 0, 0 };
    if (near < here.end) memcpy(lean, a.lean[near - a.from], sizeof lean);
    memcpy(here.lean[near - here.from], lean, sizeof lean);
    for (int k = near - 1; k >= here.from; k--) { for (int x = 0; x < 3; x++) lean[x] += here.wave[k - here.from].slope[x]; memcpy(here.lean[k - here.from], lean, sizeof lean); }

    if (part_count > here.seen_room) { here.seen_room = part_count + 256; here.seen = (Seen *)realloc(here.seen, sizeof(Seen) * (size_t)here.seen_room); }
    int who = -1;
    double gap = 1e300, straight = near < here.end ? dot(a.lean[near - a.from], d) : 0;
    for (int i = 0; i < part_count; i++) {
        Seen &s = here.seen[i];
        s = a.seen[i];
        const Part &p = parts[i];
        double sign = p.kind == CARVE ? -1 : 1;
        if (s.far < 1e150) {
            double b[3], along = 0, shift = 0, out = farther(s, d, unit, b, &along, &shift);
            if (s.from != s.to) {                                    // in units of the part. What is too small for that does not matter there
                double m = ldexp(along, unit - s.scale);
                s.now += ldexp(shift, unit - s.scale) - m; s.from -= m; s.to -= m;
                if (s.from <= 0 && s.to >= 0) s.now = 0;
            }
            for (int x = 0; x < 3; x++) s.off[x] = b[x];
            s.far = length(b);
            double waves;                                            // how much its waves changed
            if (p.waves <= here.from) waves = 0;
            else if (p.waves <= near) waves = change[p.waves - here.from];
            else { const double *x = lean_from(p.waves); waves = change[near - here.from] + straight - dot(x, d); }
            s.gap = ldexp(s.gap, a.unit - unit) + sign * out - waves;
            s.own += ldexp(sign * out - waves, unit - s.scale);
        }
        if (p.kind == CARVE ? s.gap > gap : s.gap < gap) { gap = s.gap; who = i; }
    }
    here.gap = here.nearest = gap;
    if (who >= 0) {
        const Seen &s = here.seen[who];
        const double *all_of = lean_from(here.from), *over = lean_from(parts[who].waves);
        double l = length(s.off), side[3];
        for (int x = 0; x < 3; x++) side[x] = (l > 0 ? s.off[x] / l : 0) * (parts[who].kind == CARVE ? -1 : 1) - (all_of[x] - over[x]);
        l = length(side);
        here.nearest = gap / fmax(l, 1);
        for (int x = 0; x < 3; x++) here.free[x] = l > 0 ? side[x] / l : x == 1;
    }
    return a.finest <= unit - 16 && gone <= 0x1p26 * fmax(fabs(gap), ldexp(1.0, (int)fmax(eye.least - unit, -40)));
}

// Everything that depends on the place of an eye.
static void settle_at(int index) {
    Eye &eye = eyes[index];
    if (here.eye == index) return;
    int guess = here.finest;
    bool fresh = false;
    if (!anchor->ready) { anchor_begin(*anchor, eye.at, guess); anchor_go_on(*anchor, 1e300); fresh = true; }
    int deepest = -(64 * (WORDS - WHOLE - 2) - 64) / 16;             // the end of the numbers
    double l = 0;
    for (int go = 0; go < 1000; go++) {
        bool near = from_anchor(eye, guess), lost = fabs(here.gap) > 1e200;      // lost: even the planet is too far away for a number in these units
        if ((!near || lost) && !(fresh && !lost && anchor->unit <= 16 * guess)) {
            anchor_begin(*anchor, eye.at, guess);                    // too far away, and the next one is not ready: this picture has to wait for it
            anchor_go_on(*anchor, 1e300);
            coming->on = false;
            fresh = true;
            from_anchor(eye, guess);
        }
        l = log2(fmax(fabs(here.nearest) * 0.5, 1e-300)) + 16.0 * guess;      // the nearest stone. A slope brings it nearer than straight down
        if (l < eye.least) l = eye.least;
        // The eye should be 2^12 to 2^29 units away from the nearest thing: near enough for the window to reach far, far enough for its units to be small
        int want = guess;
        if (l - 16.0 * guess < 12 || l - 16.0 * guess > 29.5) want = (int)floor((l - 13) / 16);
        if (want < guess - 40) want = guess - 40;                    // by 2^640 at most in one go: a double ends at 2^1023
        if (want > guess + 40) want = guess + 40;
        if (want < deepest) want = deepest;
        if (want == guess) break;
        guess = want;
    }
    eye.finest = guess; eye.zoom = (int)fmax(floor(l) - 16 * guess - 8, 0);
    here.eye = index;
    if (fresh) return;
    // The next anchor: a little work in every picture. It begins when the eye is 2^12 times as far from this one as from the nearest stone, and has to be ready at 2^26 (from_anchor).
    // So the work goes on at least as fast as the eye does: with few pictures a second, or a very fast zoom, no picture has to do all that is left
    double d[3];
    for (int x = 0; x < 3; x++) { Long q = eye.at[x]; take(q, anchor->at[x]); d[x] = top(q, 16 * guess); }
    double gone = log2(fmax(length(d), 1e-300) / fmax(fabs(here.nearest), ldexp(1.0, (int)fmax(eye.least - 16 * guess, -40)))) - 12;
    if (coming->on && anchor_go_on(*coming, fmax(coming->slice, gone / 12 * coming->work - coming->worked))) {
        Anchor *a = anchor; anchor = coming; coming = a; coming->on = coming->ready = false; here.eye = -1; settle_at(index);
        return;
    }
    if (!coming->on && gone > 0) anchor_begin(*coming, eye.at, guess);
}

static void place_eye(Eye &eye, const Stand *s) {
    memcpy(eye.right, s->right, sizeof eye.right); memcpy(eye.up, s->up, sizeof eye.up); memcpy(eye.ahead, s->ahead, sizeof eye.ahead);
    eye.size = s->size; eye.least = s->least; eye.width = s->width; eye.height = s->height;
}
extern "C" void k_stand(int32_t index, const Stand *s) {
    Eye &eye = eyes[index & (EYES - 1)];
    memset(eye.at, 0, sizeof eye.at);
    for (int a = 0; a < 3; a++) { add_whole(eye.at[a], MIDDLE, 0); add_double(eye.at[a], s->at[a], 0); }
    place_eye(eye, s);
    if (here.eye == index) here.eye = -1;
}
extern "C" void k_go(int32_t index, int32_t from, const Stand *s, int32_t deep) {
    Eye &eye = eyes[index & (EYES - 1)], &old = eyes[from & (EYES - 1)];
    bool still = s->at[0] == 0 && s->at[1] == 0 && s->at[2] == 0;
    if (&eye != &old) memcpy(eye.at, old.at, sizeof eye.at);
    for (int a = 0; a < 3; a++) add_double(eye.at[a], s->at[a], deep);
    double least = old.least;
    int finest = old.finest, zoom = old.zoom;
    place_eye(eye, s);
    if (still && here.eye == from && least == s->least) { eye.finest = finest; eye.zoom = zoom; here.eye = index; }       // nothing to work out again
    else if (here.eye == index) here.eye = -1;
}
extern "C" void k_up(int32_t index, double *up) {
    Eye &eye = eyes[index & (EYES - 1)];
    double l = 0;
    for (int a = 0; a < 3; a++) { Long d = eye.at[a]; add_whole(d, -MIDDLE, 0); up[a] = top(d, 0); }
    l = length(up);
    for (int a = 0; a < 3; a++) up[a] = l > 0 ? up[a] / l : a == 1;
}
extern "C" double k_from_middle(int32_t index) {
    double up[3];
    Eye &eye = eyes[index & (EYES - 1)];
    for (int a = 0; a < 3; a++) { Long d = eye.at[a]; add_whole(d, -MIDDLE, 0); up[a] = top(d, 0); }
    return log2(fmax(length(up), 1e-300));
}
extern "C" double k_apart(int32_t index, int32_t other, int32_t deep) {
    double d[3];
    for (int a = 0; a < 3; a++) { Long b = eyes[index & (EYES - 1)].at[a]; take(b, other < 0 ? home[a] : eyes[other & (EYES - 1)].at[a]); d[a] = top(b, deep); }
    return length(d);
}
extern "C" double k_ground(const double *at, const double *up) {      // halves the way from 6 km under the smooth ball to 6 km above it
    double low = -6000, high = 6000;
    for (int go = 0; go < 44; go++) {
        double h = (low + high) * 0.5, ground = 0;
        for (int k = LONGEST; k > -10; k--) {
            double l = ldexp(1.0, OCTAVE - k), in[3];
            u32 cell[3], c[8];
            for (int a = 0; a < 3; a++) { double q = (MIDDLE + at[a] + up[a] * h) * l, f = floor(q); cell[a] = (u32)(i64)f; in[a] = q - f; }
            corners(cell, k, c);
            ground += blend(in, c, k, NULL) / l;
        }
        if (h > ground) high = h; else low = h;
    }
    return high;
}
extern "C" void k_remember(int32_t index, const double *ray, double far, int32_t deep) {
    double l = length(ray);
    for (int a = 0; a < 3; a++) { home[a] = eyes[index & (EYES - 1)].at[a]; add_double(home[a], ray[a] / l * far, deep); }
}
extern "C" void k_home(int32_t index, Touch *out) {
    double d[3], l = 0;
    memset(out, 0, sizeof *out);
    // In units that fit: about as large as the way itself
    for (int deep = 64; deep > -64 * (WORDS - WHOLE) && !(l > 1); deep -= 64) {
        for (int a = 0; a < 3; a++) { Long b = home[a]; take(b, eyes[index & (EYES - 1)].at[a]); d[a] = top(b, deep); }
        l = length(d);
        out->far = l; out->deep = deep;
    }
    if (!(l > 0)) return;
    out->x = d[0] / l; out->y = d[1] / l; out->z = d[2] / l; out->hit = 1;
}
extern "C" double k_near(int32_t index) { settle_at(index & (EYES - 1)); return log2(fmax(fabs(here.nearest), 1e-300)) + 16.0 * here.finest; }
extern "C" void k_free(int32_t index, double *way) { settle_at(index & (EYES - 1)); memcpy(way, here.free, sizeof here.free); }
extern "C" int32_t k_inside(int32_t index) { settle_at(index & (EYES - 1)); return here.gap < 0; }
