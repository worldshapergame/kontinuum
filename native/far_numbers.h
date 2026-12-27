// Long numbers, the waves that lie on every stone, and the parts that the stone is made of. A piece of far.cpp.

// ── Long numbers ────────────────────────────────────────────────────────────────────────

enum { WHOLE = 2, WORDS = 64 };                                     // the first word is the largest. More words, and the zoom goes on deeper
struct Long { u64 w[WORDS]; };
static int n = WORDS;                                               // so many words are in use now. Fewer only while an anchor is worked out

static inline bool below(const Long &a) { return a.w[0] >> 63; }    // below zero
static void add(Long &a, const Long &b) {
    u64 c = 0;
    for (int i = n - 1; i >= 0; i--) { u128 s = (u128)a.w[i] + b.w[i] + c; a.w[i] = (u64)s; c = (u64)(s >> 64); }
}
static void take(Long &a, const Long &b) {
    u64 c = 1;
    for (int i = n - 1; i >= 0; i--) { u128 s = (u128)a.w[i] + ~b.w[i] + c; a.w[i] = (u64)s; c = (u64)(s >> 64); }
}
static void turn_sign(Long &a) {
    u64 c = 1;
    for (int i = n - 1; i >= 0; i--) { u128 s = (u128)~a.w[i] + c; a.w[i] = (u64)s; c = (u64)(s >> 64); }
}
static void zero(Long &a) { memset(a.w, 0, sizeof(u64) * (size_t)n); }
// a / 2^e, as well as a double can say it.
static double top(Long a, int e) {
    bool minus = below(a);
    if (minus) turn_sign(a);
    for (int i = 0; i < n; i++) if (a.w[i]) {
        double v = (double)a.w[i] * 0x1p64 + (i + 1 < n ? (double)a.w[i + 1] : 0.0);
        v = ldexp(v, -64 * i - e);                                  // word i ends 64 * (1 - i) bits before the point
        return minus ? -v : v;
    }
    return 0;
}
// a += m * 2^p for a whole number m.
static void add_whole(Long &a, i64 m, int p) {
    if (!m) return;
    bool minus = m < 0;
    u64 v = minus ? 0 - (u64)m : (u64)m;
    int low = 1 - (p >= 0 ? p / 64 : -((-p + 63) / 64)), s = ((p % 64) + 64) % 64;       // the word its last bit falls into
    u64 part[2] = { v << s, s ? v >> (64 - s) : 0 };
    u64 c = 0;
    for (int i = low, k = 0; i >= 0; i--, k++) {
        u64 b = k < 2 ? part[k] : 0;
        if (i >= n) continue;
        if (minus) { u128 d = (u128)a.w[i] - b - c; a.w[i] = (u64)d; c = (u64)(d >> 64) & 1; }
        else { u128 d = (u128)a.w[i] + b + c; a.w[i] = (u64)d; c = (u64)(d >> 64); }
        if (k >= 1 && !c) break;
    }
}
static void add_double(Long &a, double v, int e) {                  // a += v * 2^e, every bit of it that fits
    if (v == 0 || v != v) return;
    int x;
    double m = frexp(v, &x);
    add_whole(a, (i64)ldexp(m, 53), x - 53 + e);
}
// 64 bits of a, from the one worth 2^(127 - from) on.
static inline u64 bits(const u64 *a, int words, int from) {
    if (from < 0) { u64 sign = (u64)((i64)a[0] >> 63); return from <= -64 ? sign : sign << (64 + from) | a[0] >> -from; }
    int i = from >> 6, s = from & 63;
    u64 one = i < words ? a[i] : 0, two = i + 1 < words ? a[i + 1] : 0;
    return s ? one << s | two >> (64 - s) : one;
}

// Fractions from 0 to 1: f words, the largest first.
static void times(u64 *to, const u64 *a, const u64 *b, int f) {     // the lost bits are at the very end
    u64 all[2 * WORDS + 2];
    memset(all, 0, sizeof(u64) * (size_t)(2 * f));
    for (int i = f - 1; i >= 0; i--) {
        u64 c = 0;
        if (!a[i]) continue;
        for (int j = f - 1; j >= 0; j--) { u128 p = (u128)a[i] * b[j] + all[i + j + 1] + c; all[i + j + 1] = (u64)p; c = (u64)(p >> 64); }
        all[i] += c;
    }
    memcpy(to, all, sizeof(u64) * (size_t)f);
}
static void times_word(u64 *to, const u64 *a, u64 b, int f) {       // times b / 2^64
    u64 low = 0;
    for (int i = f - 1; i >= 0; i--) {
        u128 p = (u128)a[i] * b;
        u128 s = (u128)low + (u64)p;                                 // what falls out at the end of this word
        u64 out = (u64)s, c = (u64)(s >> 64);
        if (i + 1 < f) to[i + 1] = out;
        low = (u64)(p >> 64) + c;
    }
    to[0] = low;
}
static bool less(const u64 *a, const u64 *b, int f) { for (int i = 0; i < f; i++) if (a[i] != b[i]) return a[i] < b[i]; return false; }
static u64 plus(u64 *a, const u64 *b, int f) { u64 c = 0; for (int i = f - 1; i >= 0; i--) { u128 s = (u128)a[i] + b[i] + c; a[i] = (u64)s; c = (u64)(s >> 64); } return c; }
static void minus(u64 *a, const u64 *b, int f) { u64 c = 1; for (int i = f - 1; i >= 0; i--) { u128 s = (u128)a[i] + ~b[i] + c; a[i] = (u64)s; c = (u64)(s >> 64); } }
static double fraction(const u64 *a, int f) { return ((double)a[0] + (f > 1 ? (double)a[1] * 0x1p-64 : 0.0)) * 0x1p-64; }
// a += f * 2^e
static void add_fraction(Long &a, const u64 *f, int words, int e) {
    for (int i = 0; i < words; i++) {
        // the last bit of f[i] is worth 2^(e - 64 (i + 1)). A whole number of 63 bits and a sign: so in two halves
        add_whole(a, (i64)(f[i] >> 32), e - 64 * i - 32);
        add_whole(a, (i64)(f[i] & 0xffffffffu), e - 64 * i - 64);
    }
}

// ── The waves ───────────────────────────────────────────────────────────────────────────

// Wave k is 2^(k - 11) metres long: number 27 is 64 km, number 1 a millimetre, and below 0 they go on. (The 11 comes from Stage 0, where 2^-11 m was the smallest thing.)
enum { LONGEST = 27, OCTAVE = 11 };
static inline int height(int k) { return k >= 22 ? 786 : 3277; }    // of its length, in 65536ths: 0.012 and 0.05. The same numbers are in shaders/relief.glsl
static inline u32 chance(u32 x, u32 y, u32 z, u32 k) {
    u32 h = x * 0x8da6b343u ^ y * 0xd8163841u ^ z * 0xcb1ab31fu ^ k * 0x9e3779b9u;
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 13;
    return h & 0xffffu;
}

enum { MOST_WAVES = 64 * (WORDS - WHOLE) + 64 };
struct Wave { u32 cell[3]; double in[3], slope[3], value; };         // at one place: which cube of its net, where in there, how it leans (for each unit), its height in its own lengths

static void corners(const u32 *cell, int k, u32 *c) { for (int i = 0; i < 8; i++) c[i] = chance(cell[0] + (u32)(i & 1), cell[1] + (u32)(i >> 1 & 1), cell[2] + (u32)(i >> 2), (u32)k); }
// Its height and how it leans from the eight corners, in lengths.
static double blend(const double *in, const u32 *c, int k, double *slope) {
    double u[3], d[3], v[8];
    for (int a = 0; a < 3; a++) { u[a] = in[a] * in[a] * (3 - 2 * in[a]); d[a] = 6 * in[a] * (1 - in[a]); }
    for (int i = 0; i < 8; i++) v[i] = c[i] * 0x1p-15 - 1;
    double x[4], s[4];
    for (int i = 0; i < 4; i++) { s[i] = v[2 * i + 1] - v[2 * i]; x[i] = v[2 * i] + s[i] * u[0]; }
    double y0 = x[0] + (x[1] - x[0]) * u[1], y1 = x[2] + (x[3] - x[2]) * u[1], size = height(k) * 0x1p-16;
    if (slope) {
        double s0 = s[0] + (s[1] - s[0]) * u[1], s1 = s[2] + (s[3] - s[2]) * u[1], t0 = x[1] - x[0], t1 = x[3] - x[2];
        slope[0] = d[0] * (s0 + (s1 - s0) * u[2]) * size; slope[1] = d[1] * (t0 + (t1 - t0) * u[2]) * size; slope[2] = d[2] * (y1 - y0) * size;
    }
    return (y0 + (y1 - y0) * u[2]) * size;
}
// How much higher is it at `in` + `by`, in the same cube? Without losing digits when `by` is tiny.
static double blend_more(const double *in, const double *by, const u32 *c, int k) {
    double u[3], more[3], v[8];
    for (int a = 0; a < 3; a++) {
        double f = in[a], d = by[a];
        u[a] = f * f * (3 - 2 * f);
        more[a] = d * (6 * f * (1 - f) + d * (3 - 6 * f - 2 * d));
    }
    for (int i = 0; i < 8; i++) v[i] = c[i] * 0x1p-15 - 1;
    double at[4], up[4];                                              // along x, and what that changes
    for (int i = 0; i < 4; i++) { double s = v[2 * i + 1] - v[2 * i]; at[i] = v[2 * i] + s * u[0]; up[i] = s * more[0]; }
    double y[2], z[2];
    for (int i = 0; i < 2; i++) { double s = at[2 * i + 1] - at[2 * i], t = up[2 * i + 1] - up[2 * i]; y[i] = at[2 * i] + s * u[1]; z[i] = up[2 * i] + t * (u[1] + more[1]) + s * more[1]; }
    return (z[0] + (z[1] - z[0]) * (u[2] + more[2]) + (y[1] - y[0]) * more[2]) * (height(k) * 0x1p-16);
}
static void cell_at(const Long *at, int k, Wave &w) {                 // where a place lies in the net of a wave
    int e = k - OCTAVE;
    for (int a = 0; a < 3; a++) { w.cell[a] = (u32)(bits(at[a].w, WORDS, 127 - e - 31) >> 32); w.in[a] = ((double)(bits(at[a].w, WORDS, 128 - e) >> 11)) * 0x1p-53; }
}
// One wave at a place, exactly down to 2^finest metres.
static void wave_at(const Long *at, int k, int finest, Wave &w, Long &value) {
    int e = k - OCTAVE, f = (e - finest + 63) / 64 + 1;              // fraction words
    if (f < 1) f = 1;
    if (f > n) f = n;
    u64 in[3][WORDS], u[3][WORDS], v[4][WORDS], t[WORDS], g[WORDS];
    cell_at(at, k, w);
    for (int a = 0; a < 3; a++) {
        for (int j = 0; j < f; j++) in[a][j] = bits(at[a].w, WORDS, 128 - e + 64 * j);
        // f f (3 - 2 f) = f f + 2 f f (1 - f)
        bool none = true;
        for (int j = 0; j < f; j++) none = none && !in[a][j];
        if (none) { memset(u[a], 0, sizeof(u64) * (size_t)f); continue; }
        memset(g, 0, sizeof(u64) * (size_t)f);
        minus(g, in[a], f);                                         // 1 - f
        times(t, in[a], in[a], f);
        times(g, t, g, f);
        memcpy(u[a], t, sizeof(u64) * (size_t)f);
        plus(u[a], g, f); plus(u[a], g, f);
    }
    u32 c[8];
    corners(w.cell, k, c);
    w.value = blend(w.in, c, k, w.slope);
    // the same with whole numbers: heights from 0 to 65535, as the upper 16 bits of a fraction
    for (int i = 0; i < 4; i++) {
        u32 a = c[2 * i], b = c[2 * i + 1];
        times_word(t, u[0], (u64)(a < b ? b - a : a - b) << 48, f);
        memset(v[i], 0, sizeof(u64) * (size_t)f);
        v[i][0] = (u64)a << 48;
        if (a < b) plus(v[i], t, f); else minus(v[i], t, f);
    }
    for (int axis = 1; axis < 3; axis++) for (int i = 0; i < (axis == 1 ? 2 : 1); i++) {
        u64 *a = v[axis == 1 ? 2 * i : 0], *b = v[axis == 1 ? 2 * i + 1 : 1];
        bool up = less(a, b, f);
        u64 d[WORDS];
        memcpy(d, up ? b : a, sizeof(u64) * (size_t)f);
        minus(d, up ? a : b, f);
        times(d, d, u[axis], f);
        u64 *to = v[i];
        if (to != a) memcpy(to, a, sizeof(u64) * (size_t)f);
        if (up) plus(to, d, f); else minus(to, d, f);
    }
    // (2 v - 1) * height * length
    times_word(t, v[0], (u64)height(k) << 48, f);
    zero(value);
    add_fraction(value, t, f, e + 1);
    add_whole(value, -(i64)height(k), e - 16);
}

// ── Parts ───────────────────────────────────────────────────────────────────────────────

enum { ADD = 0, CARVE = 1, GLOWS = 2 };                            // the same numbers are in shaders/common.glsl
struct Part {
    u64 *at; int words;                                             // where it begins: 3 long numbers with so many words
    int unit;                                                       // the small numbers below count 2^unit metres
    int32_t way[3]; u32 size;                                       // from there to its end, and the radius
    int waves;                                                      // it has all waves below this number
    int kind;
    u32 stroke;
};
enum { MOST_PARTS = 16384, GROUP = 64 };
static Part *parts;
static int part_count, part_room;
static double relief_top;                                           // the ball that holds the planet and all strokes near it: metres from the middle

static const double PLANET = 950000, SUN_FAR = 1.496e11, SUN_SIZE = 6.96e8;
static const i64 MIDDLE = 1 << 20;                                  // metres: where the middle of the planet is, on each axis
static bool has_sun;

static Part &new_part(void) {
    if (part_count == part_room) { part_room = part_room ? 2 * part_room : 256; parts = (Part *)realloc(parts, sizeof(Part) * (size_t)part_room); }
    Part &p = parts[part_count++];
    memset(&p, 0, sizeof p);
    return p;
}
static void drop_parts(int down_to);
static void put_place(Part &p, const Long *at, int unit) {
    p.words = WHOLE + (unit < 0 ? (-unit + 63) / 64 : 0);
    if (p.words > WORDS) p.words = WORDS;
    p.unit = unit;
    p.at = (u64 *)realloc(p.at, sizeof(u64) * 3 * (size_t)p.words);
    for (int a = 0; a < 3; a++) memcpy(p.at + a * p.words, at[a].w, sizeof(u64) * (size_t)p.words);
}
static void get_place(const Part &p, Long *at) {
    for (int a = 0; a < 3; a++) { memset(&at[a], 0, sizeof at[a]); memcpy(at[a].w, p.at + a * p.words, sizeof(u64) * (size_t)p.words); }
}
// (a - b) / 2^e where b has fewer words. Quick: parts are many.
static double apart(const Long &a, const u64 *b, int words, int e) {
    u64 d[WORDS], c = 1;
    int m = n > words ? n : words;
    for (int i = m - 1; i >= 0; i--) { u128 s = (u128)a.w[i] + ~(i < words ? b[i] : 0) + c; d[i] = (u64)s; c = (u64)(s >> 64); }
    bool below0 = d[0] >> 63;
    if (below0) { c = 1; for (int i = m - 1; i >= 0; i--) { u128 s = (u128)~d[i] + c; d[i] = (u64)s; c = (u64)(s >> 64); } }
    for (int i = 0; i < m; i++) if (d[i]) {
        double v = ldexp((double)d[i] * 0x1p64 + (i + 1 < m ? (double)d[i + 1] : 0.0), -64 * i - e);
        return below0 ? -v : v;
    }
    return 0;
}

// How far is the eye from the skin of a part without waves, exactly? The nearest place on its line, then a square root.
static void skin(const Long *eye, const Part &p, int finest, Long &out) {
    Long d[3];
    get_place(p, d);
    for (int a = 0; a < 3; a++) { Long b = eye[a]; take(b, d[a]); d[a] = b; }
    if (p.way[0] || p.way[1] || p.way[2]) {                         // t = d * way / way * way, as parts of the unit. All of it in whole numbers
        Long t;
        zero(t);
        u64 square = 0;
        for (int a = 0; a < 3; a++) {
            i64 v = p.way[a];
            square += (u64)(v * v);
            if (!v) continue;
            Long s = d[a];
            bool m = below(s) != (v < 0);
            if (below(s)) turn_sign(s);
            u64 k = (u64)(v < 0 ? -v : v), c = 0;
            for (int i = n - 1; i >= 0; i--) { u128 x = (u128)s.w[i] * k + c; s.w[i] = (u64)x; c = (u64)(x >> 64); }
            if (m) turn_sign(s);
            add(t, s);
        }
        Long end;
        zero(end);
        add_whole(end, (i64)square, p.unit);
        bool past = false;
        if (!below(t)) { Long r = end; take(r, t); past = below(r); }
        if (past) for (int a = 0; a < 3; a++) add_whole(d[a], -(i64)p.way[a], p.unit);
        else if (!below(t)) for (int a = 0; a < 3; a++) {
            i64 v = p.way[a];
            if (!v) continue;
            Long s = t;
            u64 k = (u64)(v < 0 ? -v : v), c = 0;
            for (int i = n - 1; i >= 0; i--) { u128 x = (u128)s.w[i] * k + c; s.w[i] = (u64)x; c = (u64)(x >> 64); }
            c = 0;
            for (int i = 0; i < n; i++) { u128 x = (u128)c << 64 | s.w[i]; s.w[i] = (u64)(x / square); c = (u64)(x % square); }
            if (v > 0) take(d[a], s); else add(d[a], s);
        }
    }
    // Its length: as fractions of 2^e, squared and summed up, a quarter of it so that it stays below 1. The root is improved 50 bits at a time.
    int e = -100000;
    for (int a = 0; a < 3; a++) {
        if (below(d[a])) turn_sign(d[a]);
        int x = -100000;
        for (int i = 0; i < n; i++) if (d[a].w[i]) { x = 128 - 64 * i - __builtin_clzll(d[a].w[i]); break; }
        if (x > e) e = x;
    }
    zero(out);
    if (e > -100000) {
        int f = (e - finest + 63) / 64 + 1;
        if (f < 2) f = 2;
        if (f > n) f = n;
        u64 s[WORDS], t[WORDS], q[WORDS], r[WORDS];
        memset(s, 0, sizeof s);
        for (int a = 0; a < 3; a++) {
            for (int j = 0; j < f; j++) t[j] = bits(d[a].w, n, 128 - e + 64 * j);
            times(t, t, t, f);
            for (int j = f - 1; j >= 0; j--) t[j] = t[j] >> 2 | (j ? t[j - 1] << 62 : 0);
            plus(s, t, f);
        }
        double h = sqrt(fraction(s, f));
        memset(r, 0, sizeof r);
        r[0] = (u64)(h * 0x1p64);
        for (int go = 0; go < f * 64 / 48 + 2; go++) {
            times(q, r, r, f);
            bool more = less(q, s, f);
            memcpy(t, more ? s : q, sizeof(u64) * (size_t)f);
            minus(t, more ? q : s, f);
            int i = 0;
            while (i < f && !t[i]) i++;
            if (i == f) break;
            double c = (double)t[i] * 0x1p-64 + (i + 1 < f ? (double)t[i + 1] * 0x1p-128 : 0.0);        // * 2^(-64 i)
            c = c / (2 * h);
            Long step;                                              // as a fraction: borrowed from the long numbers, whose point is after word 1
            memset(&step, 0, sizeof step);
            add_double(step, c, -64 * i);
            u64 add_to[WORDS];
            for (int j = 0; j < f; j++) add_to[j] = j + WHOLE < WORDS ? step.w[j + WHOLE] : 0;
            if (more) plus(r, add_to, f); else minus(r, add_to, f);
        }
        add_fraction(out, r, f, e + 1);
    }
    add_whole(out, -(i64)p.size, p.unit);
}
