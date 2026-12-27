// A part of deep.cpp, which includes it: what the graphics chip gets for each picture, and the same rule once more for the processor (field, cast).
// ── What the graphics chip gets: everything as seen from the eye ────────────────────────

static struct {                                       // the same scene for the processor, in units of 2^e0
    int e0, top;                                      // top: the first number without a wave
    Place at;
    double planet_units, planet_near, sun_near, planet_n[3], planet_ih, sun_n[3], sun_ih, planet_far, sun_far;   // units: of 2^0. far: from their middles
    double waves[FAR_MOST + 1];                       // waves[j]: all waves below number j together, at the eye. Not a difference of v: in a deep hole v is far too large for that
    double v[FAR_MOST + 1], g[FAR_MOST + 1][3], colour[FAR_MOST + 1], colour_g[FAR_MOST + 1][3];
    uint32_t cell[FAR_MOST + 1][3];
    double f[FAR_MOST + 1][3];
} s;
static bool deep;

static double ball(const Place &p, const Place &m, double radius, int e, double n[3], double &ih, double &l) {  // how high the eye is above a ball, in units of 2^0
    double x[3];
    l = 0;
    int used = p.used;
    for (int i = 0; i < 3; i++) { x[i] = apart(p.a[i], m.a[i], 0, used); l += x[i] * x[i]; }
    l = sqrt(l);
    for (int i = 0; i < 3; i++) n[i] = l > 0 ? x[i] / l : i == 0;
    ih = ldexp(1 / fmax(l, 1e-9), e);
    return l - radius;
}

// Deep in the zoom, how high the eye is above the long waves needs thousands of digits. But from one picture to the next almost nothing about them changes: the eye moves a hair,
// and a wave as large as a hill is a slope there. So the waves are kept in blocks of 32 sizes. Each block knows its exact sum at one place, and its slope there. That is right until the
// eye has moved so far that the slope could be wrong by a hundredth of a unit. Then the block is worked out anew, exactly, where the eye is now. So no mistake can add up.
enum { SPAN = 32, BLOCKS = 128, S = 32 };             // long numbers here count in 2^S units
struct Known { bool fine; Place at; int n; Num sum; double slope[3]; };
static Known blocks[BLOCKS], above_ball;              // blocks[m]: the waves from 2^(32 (m - BLOCKS + 1)) units on. above_ball: how high above the smooth ball
static int words_for(int e) { int n = (S - e + 64) / 64 + 2; return n > WORDS ? WORDS : n; }                 // so many hold what is as small as 2^(e - 64) units, or as places can be
static int low_of(int m) { return SPAN * (m - BLOCKS + 1); }
static void one_wave(Num &sum, double slope[3], const Place &p, int k, int e, bool turn) {                    // adds a wave, exact to 2^(e - 64) units
    static Num r, w;
    int n = (k - e + 64) / 64 + 1;
    wave_num(r, p, k, k, n > sum.n + 1 ? sum.n + 1 : n);
    w.n = sum.n;
    put(w, r, S - k);
    add(sum, sum, w, turn);
    if (!slope) return;
    uint32_t cell[3]; double f[3];
    for (int i = 0; i < 3; i++) { cell[i] = (uint32_t)bits(p.a[i], k); f[i] = (double)bits(p.a[i], k - 64) * 0x1p-64; }
    Wave a = wave(cell, f, k);
    for (int i = 0; i < 3; i++) slope[i] += steep(k) * a.d[i];
}
static void work_out(Known &b, int m, const Place &p, int e) {                        // m below 0: the ball
    static Num x, y;
    b.at = p; b.fine = true; b.n = words_for(e);
    zero(b.sum, b.n);
    for (int i = 0; i < 3; i++) b.slope[i] = 0;
    if (m < 0) {
        for (int i = 0; i < 3; i++) { apart_num(x, p.a[i], planet.a[i], S, b.n); times(y, x, x); add(b.sum, b.sum, y); b.slope[i] = plain(x); }
        root(x, b.sum);
        double l = plain(x);
        for (int i = 0; i < 3; i++) b.slope[i] /= l;
        from(y, ldexp(RADIUS, -S), b.n);
        add(b.sum, x, y, true);
    } else for (int k = low_of(m) + SPAN - 1; k >= low_of(m); k--) if (k <= LONGEST) one_wave(b.sum, b.slope, p, k, e, false);
}
// How far the slope of a block can be trusted here: above 1 it cannot. by: how far the eye is from the place of the block, in units of 2^e.
static double trust(const Known &b, int m, const Place &p, int e, double by[3]) {
    if (!b.fine || b.n < words_for(e + 40)) return 9;
    double l = 0;
    int used = p.used > b.at.used ? p.used : b.at.used;
    for (int i = 0; i < 3; i++) { by[i] = apart(p.a[i], b.at.a[i], e, used); l += by[i] * by[i]; }
    return fmax(sqrt(l) * 0x1p-26, l * exp2(e + 7.0 - (m < 0 ? 30 : low_of(m))));
}
// Adds the waves from 2^a up to 2^b units, without b, to `sum` and to `more`, in units of 2^e, or takes them away. Whole blocks are known.
static void add_waves(Num &sum, double &more, const Place &p, int a, int b, int e, bool turn) {
    double sign = turn ? -1 : 1;
    if (b > LONGEST + 1) b = LONGEST + 1;
    for (int k = b - 1; k >= a; k--) {
        int m = (k + SPAN * (BLOCKS - 1)) / SPAN;
        if (low_of(m) < a || (low_of(m) + SPAN - 1 > k && k != LONGEST)) { one_wave(sum, NULL, p, k, e, turn); continue; }
        Known &known = blocks[m];
        double by[3];
        static Num w;
        if (trust(known, m, p, e, by) > 1) { work_out(known, m, p, e); by[0] = by[1] = by[2] = 0; }
        w.n = sum.n;
        put(w, known.sum, 0);
        add(sum, sum, w, turn);
        for (int i = 0; i < 3; i++) more += sign * known.slope[i] * by[i];
        k = low_of(m);
    }
}
static void add_slopes(double slope[3], const Place &p, int a) {                        // of all waves from 2^a units on. The blocks are known already
    for (int k = LONGEST; k >= a; k--) {
        int m = (k + SPAN * (BLOCKS - 1)) / SPAN;
        if (low_of(m) >= a) { for (int i = 0; i < 3; i++) slope[i] += blocks[m].slope[i]; k = low_of(m); continue; }
        uint32_t cell[3]; double f[3];
        for (int i = 0; i < 3; i++) { cell[i] = (uint32_t)bits(p.a[i], k); f[i] = (double)bits(p.a[i], k - 64) * 0x1p-64; }
        Wave w = wave(cell, f, k);
        for (int i = 0; i < 3; i++) slope[i] += steep(k) * w.d[i];
    }
}
// The blocks grow old together. So that they are not all worked out anew in the same picture, one of them gets its turn early.
static void one_early(const Place &p, int lowest, int e) {
    double by[3], most = 0.25;
    int which = -9;
    for (int m = -1; m < BLOCKS; m++) {
        if (m >= 0 && low_of(m) < lowest) continue;
        double u = trust(m < 0 ? above_ball : blocks[m], m, p, e, by);
        if (u > 1) return;                                                             // this one is due anyway
        if (u > most) { most = u; which = m; }
    }
    if (which > -9) work_out(which < 0 ? above_ball : blocks[which], which, p, e);
}

// Works out the scene for a place, in units of 2^e0.
enum { ORDINARY = 41 };                               // the waves of so many sizes above the unit are added up as ordinary numbers
static void look(const Place &p, int e0) {
    s.e0 = e0; s.at = p;
    s.planet_units = ball(p, planet, RADIUS, e0, s.planet_n, s.planet_ih, s.planet_far); s.planet_near = ldexp(s.planet_units, -e0);
    s.sun_near = ldexp(ball(p, sun, sun_wide, e0, s.sun_n, s.sun_ih, s.sun_far), -e0);
    int top = LONGEST + 1 - e0;
    if (top > FAR_MOST - 1) top = FAR_MOST - 1;       // so deep that the longest waves are 10^150 times larger than the view: left out only from the table, not from the height
    s.top = top;
    deep = e0 < -8 && s.planet_units < 1e8;
    double v = s.planet_near, g[3] = { 0, 0, 0 }, c = 0, cg[3] = { 0, 0, 0 };
    int mid = top < 0 ? 0 : deep && top > ORDINARY ? ORDINARY : top;                    // from here down, the height is worked out wave by wave
    if (deep) {
        static Num x;
        double by[3], more = 0;
        one_early(p, e0 + mid, e0);
        if (trust(above_ball, -1, p, e0, by) > 1) { work_out(above_ball, -1, p, e0); by[0] = by[1] = by[2] = 0; }
        zero(x, words_for(e0));
        put(x, above_ball.sum, 0);
        for (int i = 0; i < 3; i++) more += above_ball.slope[i] * by[i];
        add_waves(x, more, p, e0 + mid, LONGEST + 1, e0, true);
        add_slopes(g, p, e0 + top);                                                    // what the table leaves out
        v = plain(x, e0 - S) + more;
    }
    if (top < 0) { s.v[0] = v; memset(s.g[0], 0, sizeof s.g[0]); s.colour[0] = 0; memset(s.colour_g[0], 0, sizeof s.colour_g[0]); }
    else { s.v[mid] = v; memcpy(s.g[top], g, sizeof g); s.colour[top] = 0; memset(s.colour_g[top], 0, sizeof s.colour_g[top]); }
    static double height[FAR_MOST + 1];
    for (int j = top - 1; j >= 0; j--) {
        int k = e0 + j;
        for (int i = 0; i < 3; i++) { s.cell[j][i] = (uint32_t)bits(p.a[i], k); s.f[j][i] = (double)bits(p.a[i], k - 64) * 0x1p-64; }
        Wave a = wave(s.cell[j], s.f[j], k);
        height[j] = steep(k) * a.n * exp2(j);
        for (int i = 0; i < 3; i++) { g[i] += steep(k) * a.d[i]; cg[i] = cg[i] * 0.5 + COLOUR * a.d[i]; }
        c += COLOUR * a.n;
        memcpy(s.g[j], g, sizeof g);
        s.colour[j] = c; memcpy(s.colour_g[j], cg, sizeof cg);
    }
    s.waves[0] = 0;
    for (int j = 0; j < top; j++) s.waves[j + 1] = s.waves[j] + height[j];
    for (int j = mid - 1; j >= 0; j--) s.v[j] = s.v[j + 1] - height[j];
    for (int j = mid; j < top; j++) s.v[j + 1] = s.v[j] + height[j];                    // far above, only the first digits matter
}

// What is known about the few strokes whose surface is close, but which are far larger than the view.
struct Side { bool fine; const Piece *of; int whole, n; long used_at; Place at; Num out, own; double n_out[3], slope[3]; };
static Side sides[24];
static long side_time;
static Side &side_of(const Piece &q) {
    Side *old = sides;
    for (Side &x : sides) { if (x.of == &q) { x.used_at = ++side_time; return x; } if (x.used_at < old->used_at) old = &x; }
    old->of = &q; old->fine = false; old->used_at = ++side_time;
    return *old;
}

static inline double kept(double v, double low, double high) { return v > low ? (v < high ? v : high) : low; }      // what is no number becomes low
// From the beginning of a piece to the eye, in its radius.
static void from_line(const Piece &q, const Line &h, double x[3]) {
    int used = s.at.used > q.a.used ? s.at.used : q.a.used;
    for (int i = 0; i < 3; i++) x[i] = apart(s.at.a[i], q.a.a[i], h.e, used) / h.r;
}
// How a piece of a stroke looks from here. x: from_line. large: its radius in units of 2^e0, or endless, or 0: then the exact way below gives a number. `whole_piece` is only read there.
static void look_at(const Piece &whole_piece, const Line &q, const double x[3], double large, Near &t) {
    const Place &p = s.at;
    const int e0 = s.e0;
    double along = 0, l = 0, y[3];
    for (int i = 0; i < 3; i++) along += x[i] * q.u[i];
    double to = kept(along, 0, q.length);
    for (int i = 0; i < 3; i++) { y[i] = x[i] - to * q.u[i]; l += y[i] * y[i]; }
    l = sqrt(l);
    double turned = q.kind == 2 ? -1 : 1, size = q.size - e0;
    int first = q.first - e0;
    if (first > s.top) first = s.top;
    if (first < 0) first = 0;
    double waves = s.waves[first], v = (l - 1) * large, v0 = turned * v - waves;
    if (deep && size > 30 && fabs(l - 1) < 0x1p-24) {                                   // so close to a large one that ordinary numbers have not enough digits
        // The same way as with the blocks of waves: exact at one place, and a slope from there. `own`: with those of its waves that do not fill a block.
        int whole = q.first >= LONGEST + 1 ? LONGEST + 1 : q.first - (((q.first % SPAN) + SPAN) % SPAN), low = e0 + (s.top > ORDINARY ? ORDINARY : s.top);
        if (whole < low) whole = low < q.first ? low : q.first;
        Side &side = side_of(whole_piece);
        double by[3] = { 0, 0, 0 }, d = 0;
        bool known = side.fine && side.whole == whole && side.n >= words_for(e0 + 40);
        if (known) {
            for (int i = 0; i < 3; i++) { by[i] = apart(p.a[i], side.at.a[i], e0, p.used > side.at.used ? p.used : side.at.used); d += by[i] * by[i]; }
            known = d < 0x1p52 && d * exp2(e0 + 7.0 - fmin(whole, q.size)) < 1;
        }
        if (!known) {
            static Num a, b, c, h, f, u2[3], x2[3];
            int n = (int)((q.size - e0 + 128) / 64) + 3;
            if (n > WORDS) n = WORDS;
            zero(c, n);
            zero(h, n);
            for (int i = 0; i < 3; i++) {
                apart_num(x2[i], p.a[i], whole_piece.a.a[i], q.e, n);
                apart_num(u2[i], whole_piece.b.a[i], whole_piece.a.a[i], q.e, n);
                times(a, u2[i], u2[i]); add(c, c, a);                                  // the length of the line, squared
                times(a, x2[i], u2[i]); add(h, h, a);
            }
            zero(f, n);
            if (along >= q.length) f.w[0] = 1; else if (along > 0) divided(f, h, c);
            zero(c, n);
            for (int i = 0; i < 3; i++) { times(a, u2[i], f); add(b, x2[i], a, true); times(a, b, b); add(c, c, a); }
            root(a, c);
            from(b, q.r, n);
            add(a, a, b, true);                                                        // outside, in units of 2^e
            side.fine = true; side.whole = whole; side.at = p; side.n = words_for(e0);
            side.out.n = side.own.n = side.n;
            put(side.out, a, S - q.e);
            side.own = side.out;
            if (q.kind == 2) side.own.minus = !side.own.minus;
            double lean[3] = { 0, 0, 0 };
            for (int k = q.first - 1; k >= whole; k--) if (k <= LONGEST) one_wave(side.own, lean, p, k, e0, true);
            for (int i = 0; i < 3; i++) { side.n_out[i] = y[i] / l; side.slope[i] = turned * side.n_out[i] - lean[i]; }
        }
        static Num sum;
        sum = side.own;
        double more = 0, out = 0;
        for (int i = 0; i < 3; i++) { more += side.slope[i] * by[i]; out += side.n_out[i] * by[i]; }
        v = plain(side.out, e0 - S) + out;
        if (low < whole) add_waves(sum, more, p, low, whole, e0, true);
        int mid = q.first < low ? q.first - e0 : low - e0;
        v0 = plain(sum, e0 - S) + more - s.waves[mid > 0 ? mid : 0];
    }
    auto small = [](double v) { return kept(v, -1e290, 1e290); };                       // farther than any ray goes
    for (int i = 0; i < 3; i++) { t.n[i] = l > 1e-12 ? y[i] / l : q.u[(i + 1) % 3]; t.u[i] = q.u[i]; t.slope[i] = first > 0 ? s.g[0][i] - s.g[first][i] : 0; }
    t.ih = 1 / kept(l * large, 1e-30, 1e290); t.along = small(along); t.length = q.length; t.size = size; t.large = large; t.v0 = small(v0); t.v = small(v);
    t.kind = first * 4 + q.kind;
}
static void to_chip(const Near &q, Sheet &t) {
    auto split = [](double v, int32_t &e) {                                             // frexp, without a call: there may be thousands of pieces
        uint64_t b;
        memcpy(&b, &v, 8);
        int x = (int)(b >> 52 & 2047);
        if (x == 0 || x == 2047) { double m = frexp(v, &x); e = m == 0 ? 0 : x; return (float)m; }
        e = x - 1022;
        b = (b & ~(2047ull << 52)) | 1022ull << 52;
        memcpy(&v, &b, 8);
        return (float)v;
    };
    auto small = [](double v) { return (float)kept(v, -1e30, 1e30); };
    for (int i = 0; i < 3; i++) { t.n[i] = (float)q.n[i]; t.u[i] = (float)q.u[i]; t.slope[i] = (float)q.slope[i]; }
    t.v0 = split(q.v0, t.e_v0); t.v = split(q.v, t.e_v); t.ih = split(q.ih, t.e_ih); t.e_ih = -t.e_ih;
    t.along = small(q.along); t.length = small(q.length); t.size = (float)q.size; t.kind = q.kind; t.pad = 0;
}

// How far a place beside the eye is from the surface: above 0 in the open, below 0 in stone. r: from the eye, in units of 2^e0. wide: no waves shorter than that.
// which, count: the strokes that are asked, in their order. n: the way out of the stone. The rule is the one of relief.glsl.
static double beside(double nr, double rr, double ih) { double m = sqrt(1 + 2 * nr * ih + rr * ih * ih); return (2 * nr + rr * ih) / (m + 1); }
static double field(const double r[3], double wide, const int *which, int count, double n[3]) {
    double rr = r[0] * r[0] + r[1] * r[1] + r[2] * r[2], t = sqrt(rr);
    auto dot3 = [&](const double *a) { return a[0] * r[0] + a[1] * r[1] + a[2] * r[2]; };
    int top = s.top < 0 ? 0 : s.top;
    int far = t > 0 ? (int)ceil(log2(t)) + 14 : 0, least = wide > 1 ? (int)ceil(log2(wide)) : 0;
    if (far > top) far = top;
    if (far < 0) far = 0;
    if (least > far) least = far;
    double sum[FAR_MOST + 1], g[FAR_MOST + 1][3];                                       // of all waves below this number that are asked one by one
    double w = 0, d[3] = { 0, 0, 0 };
    sum[least] = 0; memset(g[least], 0, sizeof g[least]);
    for (int j = least; j < far; j++) {
        uint32_t c[3]; double f[3], small = exp2(-j);
        for (int i = 0; i < 3; i++) { double x = s.f[j][i] + r[i] * small, whole = floor(x); c[i] = s.cell[j][i] + (uint32_t)(int64_t)whole; f[i] = x - whole; }
        Wave a = wave(c, f, s.e0 + j);
        double high = steep(s.e0 + j);
        w += high * a.n * exp2(j);
        for (int i = 0; i < 3; i++) d[i] += high * a.d[i];
        sum[j + 1] = w; memcpy(g[j + 1], d, sizeof d);
    }
    double v = s.v[far] + beside(dot3(s.planet_n), rr, s.planet_ih) - dot3(s.g[far]) - w;
    double m = 0;
    for (int i = 0; i < 3; i++) { n[i] = s.planet_n[i] + r[i] * s.planet_ih; m += n[i] * n[i]; }
    m = sqrt(m);
    for (int i = 0; i < 3; i++) n[i] = n[i] / m - s.g[far][i] - d[i];
    for (int q = 0; q < count; q++) {
        const Near &h = sheets[which[q]];
        const double size = h.large, turned = (h.kind & 3) == 2 ? -1 : 1;
        if (rr == 0 && (turned > 0 ? h.v > v + 0.1 * size : -h.v < v - 0.1 * size)) continue;           // for the eye itself: it does not matter there
        double small = exp2(-h.size), x[3], along = h.along;
        for (int i = 0; i < 3; i++) along += r[i] * small * h.u[i];
        double go = fmin(fmax(along, 0), h.length) - fmin(fmax(h.along, 0), h.length), nn = 0, yy = 0;
        if (go != 0) go *= size;
        for (int i = 0; i < 3; i++) { x[i] = r[i] - h.u[i] * go; nn += x[i] * h.n[i]; yy += x[i] * x[i]; }
        double more = beside(nn, yy, h.ih), rough = turned * (h.v + more);
        if (turned > 0 ? rough > v + 0.1 * size : rough < v - 0.1 * size) continue;     // it does not matter here
        int first = h.kind >> 2;
        double value, lean[3] = { 0, 0, 0 };
        if (first <= least) value = rough;
        else if (first <= far) { value = rough - sum[first]; memcpy(lean, g[first], sizeof lean); }
        else {
            double left = 0;
            for (int i = 0; i < 3; i++) { double k = h.slope[i] - (s.g[0][i] - s.g[far][i]); left += k * r[i]; lean[i] = k + d[i]; }
            value = h.v0 + turned * more + s.waves[far] - left - w;
        }
        if (turned > 0 ? value < v : value > v) {
            v = value;
            double l = 0;
            for (int i = 0; i < 3; i++) { x[i] = h.n[i] + x[i] * h.ih; l += x[i] * x[i]; }
            l = sqrt(l);
            for (int i = 0; i < 3; i++) n[i] = turned * x[i] / l - lean[i];
        }
    }
    return v / fmax(sqrt(n[0] * n[0] + n[1] * n[1] + n[2] * n[2]), 1);                       // deep in the zoom all slopes together are steep: a height is not a distance there
}

// A straight look from the eye: how far away is the first surface? In units of 2^e0, below 0: nothing there. pixel: how wide a pixel is one unit away.
static double cast(const double d[3], double pixel, int count_of, double n[3]) {
    static int *close;
    if (!close) close = (int *)malloc(STROKES * sizeof(int));
    int count = 0;
    for (int m = 0; m < count_of; m++) {                                               // only strokes that the look can meet
        const Near &h = sheets[m];
        double size = h.large, at = fmin(fmax(h.along, 0), h.length), c[3], b = 0, cc = 0, wide = (1.2 + 0.5 * h.length) * size;
        if (!(wide < 1e100)) { close[count++] = m; continue; }
        for (int i = 0; i < 3; i++) { c[i] = -h.n[i] / h.ih + h.u[i] * (0.5 * h.length - at) * size; b += c[i] * d[i]; cc += c[i] * c[i]; }
        if (cc - (b > 0 ? b * b : 0) < wide * wide) close[count++] = m;
    }
    // From space the way to the planet is long and empty.
    double b = 0, cross[3], c2 = 0, wide = reach_out / s.planet_far, t = 0;
    for (int i = 0; i < 3; i++) { b += s.planet_n[i] * d[i]; int j = (i + 1) % 3, k = (i + 2) % 3; cross[i] = s.planet_n[j] * d[k] - s.planet_n[k] * d[j]; c2 += cross[i] * cross[i]; }
    if (wide < 1) {
        if (c2 >= wide * wide || b >= 0) return -1;
        t = fmax(-b - sqrt(wide * wide - c2), 0) / s.planet_ih;
    }
    double was_t = t, was_v = 0;
    for (int step = 0; step < 1000; step++) {
        double r[3] = { d[0] * t, d[1] * t, d[2] * t };
        double v = field(r, 2 * pixel * t, close, count, n);
        if (v < 0.3 * pixel * t || (step == 0 && v <= 0)) {
            if (step && v < 0 && was_v > 0) {                                           // between the last two places
                double a = was_t, b = t;
                for (int go_on = 0; go_on < 24; go_on++) {
                    double m = 0.5 * (a + b), q[3] = { d[0] * m, d[1] * m, d[2] * m };
                    if (field(q, 2 * pixel * m, close, count, n) > 0) a = m; else b = m;
                }
                t = b;
            }
            return t;
        }
        was_t = t; was_v = v;
        t += fmax(v / 1.6, 0.4 * pixel * t);
        double out = 0, along = 0;                                                      // leaves the planet for good?
        for (int i = 0; i < 3; i++) { double x = s.planet_n[i] + d[i] * t * s.planet_ih; out += x * x; along += x * d[i]; }
        if (along >= 0 && out > wide * wide) break;
    }
    return -1;
}

// The way from the eye to the sun crosses all sizes: grains, hills, the whole planet. Far away it is the same way for everything near the eye. So it is worked out here, and a light
// ray needs to go only 512 times as far as its beginning is from the eye. Gives back log2 of how far the last thing in the way is, in units of 2^e0, -1 if there is nothing.
// The way is kept in parts of 16 sizes each. A part is right until the eye has moved a 256th of its beginning: so when the eye flies on, only the nearest parts are new.
enum { PART = 16, PARTS_OF_WAY = 256 };
struct Part { bool fine; Place at; double last; };                                       // last: log2 of units, below -1e8: nothing in the way
static Part *parts;
static int part_low(int i) { return PART * (i - PARTS_OF_WAY + 3); }

static double walk_to_sun(double t, double end, const int *close, int count) {            // from t to end. The last thing in the way, or -1
    const double cone = 0.0093;
    double last = -1, reach = reach_out / s.planet_far, n[3];
    while (t < end) {
        double r[3] = { sun_to[0] * t, sun_to[1] * t, sun_to[2] * t }, out = 0, along = 0;
        for (int i = 0; i < 3; i++) { double x = s.planet_n[i] + r[i] * s.planet_ih; out += x * x; along += x * sun_to[i]; }
        if (out - fmin(along, 0) * fmin(along, 0) > reach * reach) break;                // it leaves the planet for good
        double v = field(r, cone * t, close, count, n);
        if (v < 0) last = log2(t);
        t += fmax(fabs(v) / 1.6, 0.5 * cone * t);
    }
    return last;
}
static int on_the_way(int *close) {                                                      // the strokes that may stand between the eye and the sun
    int count = 0;
    for (int m = 0; m < many; m++) {
        const Near &h = sheets[m];
        double size = h.large, at = fmin(fmax(h.along, 0), h.length), b = 0, cc = 0, wide = (1.2 + 0.5 * h.length) * size;
        if (size < 1) continue;
        if (!(wide < 1e100)) { close[count++] = m; continue; }
        for (int i = 0; i < 3; i++) { double c = -h.n[i] / h.ih + h.u[i] * (0.5 * h.length - at) * size; b += c * sun_to[i]; cc += c * c; }
        if (cc - (b > 0 ? b * b : 0) < wide * wide) close[count++] = m;
    }
    return count;
}
static void look_at_all(const Place &p, int e0);
static double sun_block(void) {
    static int *close;
    if (!close) { close = (int *)malloc(STROKES * sizeof(int)); parts = (Part *)calloc(PARTS_OF_WAY, sizeof *parts); }
    int count = -1;                                                                      // the strokes on the way are looked for only when a part is new
    for (int i = 0; i < PARTS_OF_WAY; i++) if (way_is_new || part_low(i) <= near_strokes) parts[i].fine = false;
    way_is_new = false; near_strokes = -1e9;
    const double begin = 4096;
    const int e0 = s.e0, LARGE = 300;                                                    // the square of a longer way than 2^500 units is no number any more
    const Place at = s.at;
    double last = -1;
    for (int i = 0; i < PARTS_OF_WAY; i++) {
        int low = part_low(i) - e0;                                                      // in units of the eye
        if (low + PART <= 12) continue;
        if (low <= 12) {
            count = on_the_way(close);
            last = fmax(last, walk_to_sun(begin, exp2(low + PART), close, count));
            continue;
        }
        Part &part = parts[i];
        double d = 0;
        if (part.fine) for (int k = 0; k < 3; k++) { double x = apart(at.a[k], part.at.a[k], e0, at.used > part.at.used ? at.used : part.at.used); d += x * x; }
        if (!part.fine || d > exp2(2 * fmin(low - 8, 500))) {
            if (part_low(i) - s.e0 > LARGE) { look_at_all(at, part_low(i) - 12); count = -1; }      // seen with a larger unit
            if (count < 0) count = on_the_way(close);
            low = part_low(i) - s.e0;
            double found = walk_to_sun(exp2(low), exp2(low + PART), close, count);
            part.fine = true; part.at = at; part.last = found < 0 ? -1e9 : found + s.e0;
        }
        last = fmax(last, part.last - e0);
    }
    look_at_all(at, e0);
    return last < 0 ? -1 : last;
}
