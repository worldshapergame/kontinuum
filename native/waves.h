// The waves of the land and the height above the ball, in short and in long numbers. A part of native/deep.cpp, which includes it in its middle.
// ── The waves ───────────────────────────────────────────────────────────────────────────

static inline uint32_t dice(uint32_t x, uint32_t y, uint32_t z, uint32_t k) {           // chance() in shaders/relief.glsl, before it becomes a fraction
    uint32_t h = x * 0x8da6b343u ^ y * 0xd8163841u ^ z * 0xcb1ab31fu ^ k * 0x9e3779b9u;
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 13;
    return h & 0xffffu;
}
static float size_of(int bit) {                                     // height of a wave / its length
    int k = bit - UNIT;
    if (k >= 22) return 0.012f;                                     // longer than 2 km: flatter
    if (k >= 1) return 0.05f;
    // Below a millimetre the same land goes on for ever, wave after wave. If each were as steep as the ones above, their slopes would add up without a limit and the ground
    // would stand on its head some hundred steps deeper. So they get gentler, very slowly. And some sizes are rough and some are calm, so that no depth looks like the last one.
    auto rough = [](int at) { return dice((uint32_t)at, 5u, 9u, 1234u) / 65535.0; };
    double x = -k / 5.0, i = floor(x), f = x - i, mood = rough((int)i) * (1 - f) + rough((int)i + 1) * f;
    return (float)(0.044 / sqrt(1 - k / 100.0) * (0.35 + 1.3 * mood));
}
struct Wave { double slope[3], height; };                           // height / 2^k
static inline Wave wave(const uint32_t *c, const double *f, int bit) {
    uint32_t k = (uint32_t)(bit - UNIT);
    double v[8], u[3], du[3];
    for (int i = 0; i < 8; i++) v[i] = dice(c[0] + (i & 1), c[1] + (i >> 1 & 1), c[2] + (i >> 2), k) * (2.0 / 65535) - 1;
    for (int i = 0; i < 3; i++) { u[i] = f[i] * f[i] * (3 - 2 * f[i]); du[i] = 6 * f[i] * (1 - f[i]); }
    double k1 = v[1] - v[0], k2 = v[2] - v[0], k3 = v[4] - v[0], k4 = v[0] - v[1] - v[2] + v[3], k5 = v[0] - v[2] - v[4] + v[6], k6 = v[0] - v[1] - v[4] + v[5],
           k7 = -v[0] + v[1] + v[2] - v[3] + v[4] - v[5] - v[6] + v[7], s = d.size[bit];
    return { { du[0] * (k1 + k4 * u[1] + k6 * u[2] + k7 * u[1] * u[2]) * s, du[1] * (k2 + k5 * u[2] + k4 * u[0] + k7 * u[2] * u[0]) * s, du[2] * (k3 + k6 * u[0] + k5 * u[1] + k7 * u[0] * u[1]) * s },
             (v[0] + k1 * u[0] + k2 * u[1] + k3 * u[2] + k4 * u[0] * u[1] + k5 * u[1] * u[2] + k6 * u[2] * u[0] + k7 * u[0] * u[1] * u[2]) * s };
}

// The same height with as many digits as somebody deep below needs. A fraction is n words long, the highest first at [n - 1]. All of them are from 0 to 1.
static void times(int n, const u64 *a, const u64 *b, u64 *out) {
    u64 all[2 * LIMBS] = {};
    for (int i = 0; i < n; i++) {
        u128 c = 0;
        for (int j = 0; j < n; j++) { c += (u128)a[i] * b[j] + all[i + j]; all[i + j] = (u64)c; c >>= 64; }
        all[i + n] = (u64)c;
    }
    memcpy(out, all + n, (size_t)n * 8);
}
static int compare(int n, const u64 *a, const u64 *b) { for (int i = n - 1; i >= 0; i--) if (a[i] != b[i]) return a[i] < b[i] ? -1 : 1; return 0; }
static void plus(int n, u64 *a, const u64 *b) { u128 c = 0; for (int i = 0; i < n; i++) { c += (u128)a[i] + b[i]; a[i] = (u64)c; c >>= 64; } }
static void minus(int n, u64 *a, const u64 *b) { u128 c = 1; for (int i = 0; i < n; i++) { c += (u128)a[i] + (u64)~b[i]; a[i] = (u64)c; c >>= 64; } }
static void mix(int n, u64 *a, const u64 *b, const u64 *t) {        // a + (b - a) t
    u64 gap[LIMBS];
    bool up = compare(n, a, b) <= 0;
    memcpy(gap, up ? b : a, (size_t)n * 8);
    minus(n, gap, up ? a : b);
    times(n, gap, t, gap);
    if (up) plus(n, a, gap); else minus(n, a, gap);
}
// Adds wave `bit` at place p to `sum`, which counts in 2^unit steps.
static void add_height(Big &sum, const Big *p, int bit, int unit) {
    int n = (bit - unit + 24 + 63) / 64;
    if (n > LIMBS) n = LIMBS;
    if (n < 1) n = 1;
    u64 u[3][LIMBS];
    uint32_t c[3];
    for (int i = 0; i < 3; i++) {
        u64 f[LIMBS], g[LIMBS];
        for (int j = 0; j < n; j++) f[j] = bits64(p[i], bit - 64 * (n - j));
        c[i] = bits32(p[i], bit);
        times(n, f, f, u[i]);
        for (int j = 0; j < n; j++) g[j] = ~(f[j] >> 1 | (j + 1 < n ? f[j + 1] << 63 : 0));             // 3/4 - f/2: a quarter of 3 - 2f
        g[n - 1] -= 1ull << 62;
        times(n, u[i], g, u[i]);
        for (int j = n - 1; j >= 0; j--) u[i][j] = u[i][j] << 2 | (j ? u[i][j - 1] >> 62 : 0);
    }
    u64 v[4][LIMBS] = {};
    for (int i = 0; i < 4; i++) {                                   // corners are 16 bits long, so the first step needs no long product
        uint32_t a = dice(c[0], c[1] + (i & 1), c[2] + (i >> 1), (uint32_t)(bit - UNIT)), b = dice(c[0] + 1, c[1] + (i & 1), c[2] + (i >> 1), (uint32_t)(bit - UNIT));
        u64 gap = a < b ? b - a : a - b, step[LIMBS];
        u128 carry = 0;
        for (int j = 0; j < n; j++) { carry += (u128)u[0][j] * gap; step[j] = (u64)carry; carry >>= 64; }
        for (int j = 0; j < n; j++) step[j] = step[j] >> 16 | (j + 1 < n ? step[j + 1] : (u64)carry) << 48;
        v[i][n - 1] = (u64)a << 48;
        if (a < b) plus(n, v[i], step); else minus(n, v[i], step);
    }
    mix(n, v[0], v[1], u[1]); mix(n, v[2], v[3], u[1]); mix(n, v[0], v[2], u[2]);
    // v is (height / size + 1) / 2 * 65535 / 65536
    u64 half[LIMBS] = {};
    half[n - 1] = 0x7fff800000000000ull;
    bool low = compare(n, v[0], half) < 0;
    u64 m[LIMBS];
    memcpy(m, low ? half : v[0], (size_t)n * 8);
    minus(n, m, low ? v[0] : half);
    u64 size = (u64)ldexp(2.0 * (double)d.size[bit] * (65536.0 / 65535.0), 64);
    u128 carry = 0;
    for (int j = 0; j < n; j++) { carry += (u128)m[j] * size; if (j) m[j - 1] = (u64)carry; else {} carry >>= 64; if (j == n - 1) m[j] = (u64)carry; }
    // m is now one word too low: it was divided by 2^64 while it was multiplied
    Big r = {};
    int down = 64 * n - (bit - unit);                               // of the n words, so many bits are behind the point
    for (int j = 0; j < LIMBS; j++) {
        int at = down + 64 * j;
        u64 x = 0;
        int i = at >> 6, s = at & 63;
        if (i < n) x = m[i] >> s | (s && i + 1 < n ? m[i + 1] << (64 - s) : 0);
        r.w[j] = x;
    }
    if (low) negate(r);
    add(sum, r);
}

// |q| - r, exact to 2^unit steps. q and r are whole numbers of that size.
static Big ball_height(const Big *q, const Big &r) {
    Big y;
    double guess;
    u64 square[2 * LIMBS] = {};
    double v[3];
    for (int i = 0; i < 3; i++) {
        Big a = q[i];
        v[i] = number(a);
        if (below_zero(a)) negate(a);
        u128 over = 0;
        u64 one[2 * LIMBS] = {};
        for (int j = 0; j < LIMBS; j++) {
            if (!a.w[j]) continue;
            u128 c = 0;
            for (int k = 0; k < LIMBS; k++) { c += (u128)a.w[j] * a.w[k] + one[j + k]; one[j + k] = (u64)c; c >>= 64; }
            one[j + LIMBS] = (u64)c;
        }
        for (int j = 0; j < 2 * LIMBS; j++) { over += (u128)square[j] + one[j]; square[j] = (u64)over; over >>= 64; }
    }
    guess = length(v);
    y = whole(guess);
    for (int go = 0; go < 60; go++) {                               // each round brings 50 more bits
        u64 mine[2 * LIMBS] = {};
        for (int j = 0; j < LIMBS; j++) {
            if (!y.w[j]) continue;
            u128 c = 0;
            for (int k = 0; k < LIMBS; k++) { c += (u128)y.w[j] * y.w[k] + mine[j + k]; mine[j + k] = (u64)c; c >>= 64; }
            mine[j + LIMBS] = (u64)c;
        }
        bool more = compare(2 * LIMBS, square, mine) >= 0;
        u64 rest[2 * LIMBS];
        memcpy(rest, more ? square : mine, sizeof rest);
        minus(2 * LIMBS, rest, more ? mine : square);
        int i = 2 * LIMBS - 1;
        while (i > 0 && !rest[i]) i--;
        // rest / (2 guess), without a number that is too large for a double
        int e;
        double g = frexp(guess, &e), top = (double)rest[i] + (i ? ldexp((double)rest[i - 1], -64) : 0), step = ldexp(top / (2 * g), 64 * i - e);
        if (step < 0.75) break;
        Big s = whole(step < 1 ? 1 : step);
        if (more) add(y, s); else sub(y, s);
    }
    sub(y, r);
    return y;
}
