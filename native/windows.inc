// What of the endless world the graphics chip gets, part of native/deep.cpp: windows of whole numbers around the eye, one for each band of sizes, and the pieces of strokes in them.
// ── The windows ─────────────────────────────────────────────────────────────────────────

struct Room { int at, size; };
struct Window {
    bool live;
    int band, base, work, shift[3];
    u64 cell[3];                                                          // its corner, in cells of its root (2^22 units)
    Room room;
    int pieces, before;                                                   // in `room`, with the balls between them. before: so many the last picture had
    int stroke, point;                                                    // up to here the strokes are looked at
    struct Far { int stroke, piece, at; } huge[SURFACES];                  // the huge pieces
    int huges;
};
static Window windows[BANDS];
static Piece *pieces;                                                     // the buffer that the chip reads
static struct { Room room; long since; } freed[512];
static int freed_count, room_end;
static long picture;
static int first_band = 1000, band_count, prepared;                        // prepared: 1 if a finer band than the first is made ready
static bool roots_new;
enum { AHEAD = 3 };                                                       // pictures that the chip may still work on

static bool find_room(int size, Room &r) {
    for (int i = 0; i < freed_count; i++) if (freed[i].room.size == size && freed[i].since + AHEAD < picture) { r = freed[i].room; freed[i] = freed[--freed_count]; return true; }
    if (room_end + size > PIECES) return false;
    r = { room_end, size };
    room_end += size;
    return true;
}
static void leave_room(Room &r) { if (r.size && freed_count < 512) { freed[freed_count++] = { r, picture }; } r = { 0, 0 }; }

static int slot_of(int pieces_in) { return pieces_in / GROUP * (GROUP + 1) + pieces_in % GROUP + 1; }     // where piece number `pieces_in` lies: each group begins with its ball
static bool put_piece(Window &w, const Piece &p) {
    if (slot_of(w.pieces) >= w.room.size) {
        Room more;
        int size = w.room.size ? w.room.size * 2 : 72;
        if (slot_of(w.pieces) >= 2048 * (GROUP + 1) || !find_room(size, more)) return false;
        if (w.room.size) memcpy(pieces + more.at, pieces + w.room.at, sizeof(Piece) * (size_t)w.room.size);
        leave_room(w.room);
        w.room = more;
    }
    Piece *to = pieces + w.room.at;
    to[slot_of(w.pieces)] = p;
    // The ball around the group. a: its middle, a[3]: its radius
    Piece &ball = to[slot_of(w.pieces) / (GROUP + 1) * (GROUP + 1)];
    double from = -p.b[3], till = from + p.c[0], half = fmin((till - from) * 0.5, 1e9), at = fmax(fmin((from + till) * 0.5, 1e9), -1e9), c[3], r = half + p.c[1] * 1.04 + 1;
    for (int i = 0; i < 3; i++) c[i] = -p.a[i] + p.b[i] * at;              // the nearest point of the line, seen from the middle, and along it
    uint32_t what;
    memcpy(&what, &p.c[2], 4);
    if (what & 4u) r = 1e9;
    if (w.pieces % GROUP == 0) ball = Piece{};
    // And at every 8th group one around 8 groups (b), at every 64th one around 64 (c)
    for (int level = 0, many = GROUP; level < 3; level++, many *= 8) {
        Piece &first = to[slot_of(w.pieces / many * many) - 1];
        float *around = level == 0 ? first.a : level == 1 ? first.b : first.c;
        if (w.pieces % many == 0) { for (int i = 0; i < 3; i++) around[i] = (float)c[i]; around[3] = (float)r; }
        else { double d = 0; for (int i = 0; i < 3; i++) d += (c[i] - around[i]) * (c[i] - around[i]); around[3] = fmaxf(around[3], (float)((sqrt(d) + r) * 1.000001)); }
    }
    w.pieces++;
    return true;
}
static int unit_of(int band) { return band * 8 + FIRST_UNIT; }
static void middle_of(const Window &w, Place &p) {                       // of a window: near the eye, so only the low digits of its cells matter
    const int e = unit_of(w.band) + WINDOW - 2;
    for (int i = 0; i < 3; i++) {
        copy(p.x[i], eye.x[i]);
        floor_to(p.x[i], e);
        int64_t off = (int64_t)(w.cell[i] + 2 - bits_of(eye.x[i], e));
        add_whole(p.x[i], (u64)llabs((long long)off), off < 0, e);
    }
}
static int shown_stroke, shown_point;                                      // so far the last picture knew them
static void look_at_strokes(Window &w) {                                 // those that came since the last time
    if (w.stroke == stroke_count || (w.stroke == stroke_count - 1 && w.point == strokes[w.stroke].many)) return;
    const int unit = unit_of(w.band);
    Place mid, v;
    middle_of(w, mid);
    for (; w.stroke < stroke_count; w.stroke++, w.point = 0) {
        const Stroke &s = strokes[w.stroke];
        const double r = ldexp(thick(s.size), (s.size >> 2) - unit);
        if (r < 1) { if (w.stroke == stroke_count - 1) { w.point = s.many; return; } continue; }        // smaller than any pixel
        from_home(s, mid, v);
        double a[3], far = 0;
        for (int i = 0; i < 3; i++) { a[i] = in_units(v.x[i], s.size >> 2); far += a[i] * a[i]; }
        bool near = sqrt(far) < (s.reach + 1.1) * thick(s.size) + ldexp(WIDE, unit - (s.size >> 2));
        for (; near && w.point < s.many; w.point++) {
            if (!w.point && s.many > 1) continue;
            Piece p;
            Reach how = piece_of(s, w.point, v, unit, p);
            if (how == AWAY) continue;
            if (how == AROUND) { w.base = s.op == OP_CARVE ? BASE_EMPTY : BASE_SOLID; w.pieces = w.huges = 0; w.work = WORK_NEW; w.before = 0; leave_room(w.room); continue; }
            uint32_t what;
            memcpy(&what, &p.c[2], 4);
            if (what & 4u) {
                if (w.huges < SURFACES - 4) { p.c[3] = (float)w.huges; w.huge[w.huges++] = { w.stroke, w.point, w.pieces }; }
                else { what &= ~4u; memcpy(&p.c[2], &what, 4); }
            }
            if (!put_piece(w, p)) trouble("there is no room for more strokes in one place");
            else if (w.work == WORK_NONE) w.work = WORK_HAND;
            if (w.work == WORK_NEW && (w.stroke < shown_stroke || (w.stroke == shown_stroke && w.point < shown_point))) w.before = w.pieces;      // the rest is new for the pixels
        }
        w.point = s.many;
        if (w.stroke == stroke_count - 1) return;
    }
}
static Window &window_of(int band) {                                      // around the eye. Where it stays, the tree stays, too
    Window &w = windows[band & (BANDS - 1)];
    const int e = unit_of(band) + WINDOW - 2;
    bool new_one = !w.live || w.band != band;
    if (!new_one && w.work == WORK_NONE) memset(w.shift, 0, sizeof w.shift);
    int64_t off[3] = { 0, 0, 0 };
    if (!new_one) for (int i = 0; i < 3; i++) {
        double at = (double)(int64_t)(bits_of(eye.x[i], e) - w.cell[i]) + ldexp((double)(bits_of(eye.x[i], e - 32) & 0xffffffffull), -32);
        if (at >= 1.1 && at <= 2.9) continue;
        off[i] = (int64_t)floor(at + 0.5) - 2;
        if (off[i] > 3 || off[i] < -3) new_one = true;
    }
    if (new_one) {
        for (int i = 0; i < 3; i++) w.cell[i] = bits_of(eye.x[i], e) + (bits_of(eye.x[i], e - 1) & 1) - 2;
        w.work = WORK_NEW;
        memset(w.shift, 0, sizeof w.shift);
    } else if (off[0] || off[1] || off[2]) {
        for (int i = 0; i < 3; i++) { w.cell[i] += (u64)off[i]; w.shift[i] += (int)off[i]; }
        if (w.work != WORK_NEW) w.work = w.work == WORK_HAND || w.stroke < stroke_count - 1 || (stroke_count && w.stroke < stroke_count && w.point < strokes[w.stroke].many) ? WORK_NEW : WORK_MOVED;      // both at once: anew
    } else { look_at_strokes(w); return w; }
    w.live = true; w.band = band; w.base = BASE_GROUND;
    leave_room(w.room);
    w.pieces = w.before = w.huges = w.stroke = w.point = 0;
    int work = w.work;
    w.work = WORK_NEW;
    look_at_strokes(w);
    w.work = work;
    return w;
}

// ── What the chip gets ──────────────────────────────────────────────────────────────────

static double clear_far;                                                  // how far the eye is from the stone, in units of the first band. Below 0: inside
static double clear_way[3];                                               // away from it, and as steep as it is

// The true field at the eye, in the units of a band whose waves are counted: ground and strokes together.
static double field_here(const Window &w, double *way) {
    const int unit = unit_of(w.band);
    // Waves shorter than an eighth of the distance change it by less than 1 %. The ones before that are counted now.
    auto high = [&](const Surface &f, double *s) {
        for (int k = unit + LEAN_FROM; ; k--) {
            const Lean l = lean(f, k);
            if (fabs(l.high) < 0.125 || k == unit + LEAN_FROM) memcpy(s, l.s, sizeof l.s);       // only waves that are nearly straight over this distance tell where the ground is
            if (fabs(l.high) > 8 || k <= unit + 4) return ldexp(l.high, k - unit);
        }
    };
    double s[3], f;
    if (w.base == BASE_GROUND) {
        f = high(around[0], s);
        for (int i = 0; i < 3; i++) way[i] = up[i] - s[i];
        double m = sqrt(dot3(way, way));
        f /= m;
        for (int i = 0; i < 3; i++) way[i] /= m;
    } else { f = w.base == BASE_EMPTY ? 1e30 : -1e30; for (int i = 0; i < 3; i++) way[i] = up[i]; }
    if (!w.pieces) return f;
    double x[3];
    for (int i = 0; i < 3; i++) x[i] = (double)(int64_t)(bits_of(eye.x[i], unit) - (w.cell[i] << (WINDOW - 2))) - (1 << (WINDOW - 1)) + ldexp((double)bits_of(eye.x[i], unit - 64), -64);
    for (int j = 0; j < w.pieces; j++) {
        const Piece &p = pieces[w.room.at + slot_of(j)];
        uint32_t what;
        memcpy(&what, &p.c[2], 4);
        double n[3], d = p.a[3] + piece_more(p, x, n);
        if (what & 4u) {
            for (int i = 1; i < surfaces; i++) if (around[i].stroke == w.huge[(int)p.c[3]].stroke && around[i].piece == w.huge[(int)p.c[3]].piece) { d = high(around[i], s); for (int q = 0; q < 3; q++) n[q] = around[i].toward[q] - s[q]; }
        } else if (fabs(d) < p.c[1] * 0.1 + 32) {                          // with its waves, but not those that are too long for it
            const int cut = (int)(what >> 8) - 64 + unit;
            double all = d;
            for (int k = cut - 1; k >= unit + 4; k--) {
                const Lean l = waves_from(cut, k, nullptr);
                all = d + ldexp(l.high, k - unit);
                if (fabs(all) < ldexp(0.125, k - unit) || k == cut - 1) memcpy(s, l.s, sizeof s);
                if (fabs(all) > ldexp(8, k - unit)) break;
            }
            if (cut > unit + 4) { d = all; for (int q = 0; q < 3; q++) n[q] -= s[q]; }
        }
        double m = sqrt(dot3(n, n));
        d /= m;
        if ((what & 3u) != OP_CARVE) { if (d < f) { f = d; for (int i = 0; i < 3; i++) way[i] = n[i] / m; } }
        else if (-d > f) { f = -d; for (int i = 0; i < 3; i++) way[i] = -n[i] / m; }
    }
    return f;
}
static void meet_huge(const Window &w) {
    for (int h = 0; h < w.huges; h++) {
        bool there = false;
        for (int i = 1; i < surfaces; i++) there = there || (around[i].stroke == w.huge[h].stroke && around[i].piece == w.huge[h].piece);
        if (!there && surfaces < SURFACES) huge_surface(w.huge[h].stroke, w.huge[h].piece);
    }
}

static void fill_band(const Window &w, Band &b, Piece *far, int &far_used, int far_end) {
    const int unit = unit_of(w.band);
    memset(&b, 0, sizeof b);
    for (int i = 0; i < 3; i++) {
        u64 low = w.cell[i] << (WINDOW - 2);
        b.low[i] = (uint32_t)low; b.high[i] = (uint32_t)(low >> 32);
        b.eye[i] = (int32_t)(int64_t)(bits_of(eye.x[i], unit) - low);
        b.part[i] = (float)ldexp((double)(bits_of(eye.x[i], unit - 64) >> 40), -24);
        b.up[i] = (float)up[i];
        b.work[i] = w.shift[i];
        b.ball[i] = small(-up[i] / (round_1 > 0 ? round_1 : 1e-300) * ldexp(1, -unit));
    }
    b.eye[3] = w.band; b.low[3] = (uint32_t)unit;
    b.up[3] = small(round_1 * ldexp(1, unit)); b.ball[3] = small(RADIUS * ldexp(1, -unit));
    b.work[3] = w.work;
    int base = w.base;
    const Lean g = lean(around[0], unit + LEAN_FROM);
    double n[3], m;
    for (int i = 0; i < 3; i++) n[i] = up[i] - g.s[i];
    m = sqrt(dot3(n, n));
    double high = ldexp(g.high, LEAN_FROM) / m;
    if (base == BASE_GROUND) {                                            // does the ground reach into this window at all?
        if (high > 2.3e7 || RADIUS * ldexp(1, -unit) < 1.5) base = BASE_EMPTY;
        else if (high < -2.3e7) base = BASE_SOLID;
    }
    b.high[3] = (uint32_t)base;
    b.part[3] = (float)(1 / m);
    for (int j = 0; j < LEANS; j++) {
        const Lean l = j ? lean(around[0], unit + LEAN_FROM + j) : g;
        for (int i = 0; i < 3; i++) b.lean[j][i] = (float)(l.s[i] / m);
        b.lean[j][3] = small(ldexp(l.high, LEAN_FROM + j) / m);
    }
    for (int k = 0; k < 32; k++) {
        b.size[k] = (float)(steep(k + unit) * ldexp(1, k) / m);
        double left = 0;
        for (int j = k - 1; j > k - 12; j--) left += steep(j + unit) * ldexp(1, j);
        b.left[k] = (float)(left * 1.001 / m);
    }
    b.hand[0] = (uint32_t)w.room.at; b.hand[1] = (uint32_t)w.pieces; b.hand[2] = (uint32_t)w.before; b.hand[3] = (uint32_t)far_used;
    for (int h = 0; h < w.huges; h++, far_used += 4) {                     // seen from the eye: a piece, and then its leans as those of the ground
        if (far_used + 4 > far_end) { trouble("too many large strokes in one place"); break; }
        const Stroke &s = strokes[w.huge[h].stroke];
        Piece &p = far[far_used];
        memset(&p, 0, 4 * sizeof p);
        for (int q = 1; q < surfaces; q++) {
            const Surface &f = around[q];
            if (f.stroke != w.huge[h].stroke || f.piece != w.huge[h].piece) continue;
            const Axis x = axis_of(s, f.piece);
            const double k = ldexp(1, (s.size >> 2) - unit);
            const double fit = fmin(k, 1e12 / fmax(f.across, 1e-9)), on = f.along < 0 ? f.along : f.along > f.len ? f.along - f.len : 0;       // what is that large is flat here
            for (int i = 0; i < 3; i++) { p.a[i] = (float)((f.toward[i] * f.across - x.n[i] * on) * fit); p.b[i] = (float)x.n[i]; }
            p.b[3] = small(f.along * fit); p.c[0] = small(f.len * fit); p.c[1] = small(thick(s.size) * fit);
            float (*leans)[4] = (float(*)[4])(void *)(&p + 1);
            for (int j = 0; j < LEANS; j++) {
                const Lean l = lean(f, unit + LEAN_FROM + j);
                for (int i = 0; i < 3; i++) leans[j][i] = (float)l.s[i];
                leans[j][3] = small(ldexp(l.high, LEAN_FROM + j));
            }
            // Its waves end at `from`. Above that, the leans hold none of them
            p.a[3] = (float)(f.from - unit > 31 ? 31 : f.from - unit);
        }
    }
}
