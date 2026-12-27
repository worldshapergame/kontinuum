// Whole numbers of 1024 bits, for native/deep.cpp. Only that file includes this one.
typedef unsigned __int128 u128;
typedef uint64_t u64;
enum { LIMBS = 16, UNIT = 884, LONGEST = UNIT + 27, CUBE = UNIT + 32, BAND = 16, BANDS = 64, STATIC_BAND = 56, SLOTS = 64 };
static const double RADIUS = 1945600000.0;                          // of the moon, in units of 2^-11 m
static const double TOO_FAR = 2400;                                 // radii: from here the moon is smaller than a pixel, and shade.comp draws a point of light
static const double SUN_RADIUS = 1.4336e12, SUN_FAR = 3.0720e14;    // 700,000 km and 150 million km

struct Big { u64 w[LIMBS]; };                                       // two's complement
struct Vec { double x[3]; };

static inline double dot(const double *a, const double *b) { return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]; }
static inline double most(const double *a) { double m = fabs(a[0]); if (fabs(a[1]) > m) m = fabs(a[1]); return fabs(a[2]) > m ? fabs(a[2]) : m; }
static inline double length(const double *a) {                      // squares of these numbers do not fit into a double
    double m = most(a);
    if (m == 0) return 0;
    double x = a[0] / m, y = a[1] / m, z = a[2] / m;
    return m * sqrt(x * x + y * y + z * z);
}

// ── Long numbers ────────────────────────────────────────────────────────────────────────

static void add(Big &a, const Big &b) { u128 c = 0; for (int i = 0; i < LIMBS; i++) { c += (u128)a.w[i] + b.w[i]; a.w[i] = (u64)c; c >>= 64; } }
static void negate(Big &a) { u128 c = 1; for (int i = 0; i < LIMBS; i++) { c += (u64)~a.w[i]; a.w[i] = (u64)c; c >>= 64; } }
static void sub(Big &a, const Big &b) { u128 c = 1; for (int i = 0; i < LIMBS; i++) { c += (u128)a.w[i] + (u64)~b.w[i]; a.w[i] = (u64)c; c >>= 64; } }
static bool below_zero(const Big &a) { return a.w[LIMBS - 1] >> 63; }
static u64 bits64(const Big &a, int bit) {                          // 64 bits from this one on. Outside of the number: 0
    if (bit <= -64 || bit >= LIMBS * 64) return 0;
    if (bit < 0) return a.w[0] << -bit;
    int i = bit >> 6, s = bit & 63;
    u64 v = a.w[i] >> s;
    if (s && i + 1 < LIMBS) v |= a.w[i + 1] << (64 - s);
    return v;
}
static uint32_t bits32(const Big &a, int bit) { return (uint32_t)bits64(a, bit); }
static Big power(int bit) { Big a = {}; if (bit >= 0 && bit < LIMBS * 64) a.w[bit >> 6] = 1ull << (bit & 63); return a; }
static Big whole(double v) {                                        // the nearest whole number towards 0
    Big a = {};
    int e;
    double m = frexp(fabs(v), &e);                                  // v = m * 2^e
    if (m == 0 || !(fabs(v) < INFINITY)) return a;
    u64 n = (u64)ldexp(m, 63);                                      // v = n * 2^(e - 63)
    int s = e - 63;
    if (s <= -64) return a;
    if (s < 0) a.w[0] = n >> -s;
    else {
        int i = s >> 6, r = s & 63;
        if (i < LIMBS) a.w[i] = n << r;
        if (r && i + 1 < LIMBS) a.w[i + 1] = n >> (64 - r);
    }
    if (v < 0) negate(a);
    return a;
}
static double number(Big a) {
    bool minus = below_zero(a);
    if (minus) negate(a);
    int i = LIMBS - 1;
    while (i > 0 && !a.w[i]) i--;
    double v = i > 0 ? ldexp((double)a.w[i], 64 * i) + ldexp((double)a.w[i - 1], 64 * (i - 1)) : (double)a.w[0];
    return minus ? -v : v;
}
static double between(const Big &a, const Big &b) { Big d = a; sub(d, b); return number(d); }
static void cut_below(Big &a, int bit) {                            // a whole number of 2^bit
    for (int i = 0; i < LIMBS && i * 64 < bit; i++) a.w[i] = bit >= (i + 1) * 64 ? 0 : a.w[i] & ~0ull << (bit - i * 64);
}
static Big shifted_down(const Big &a, int bit) {                    // keeps the sign
    Big r;
    u64 fill = below_zero(a) ? ~0ull : 0;
    for (int i = 0; i < LIMBS; i++) {
        int at = bit + i * 64;
        r.w[i] = at >= LIMBS * 64 ? fill : bits64(a, at) | (at > (LIMBS - 1) * 64 && fill ? ~0ull << (LIMBS * 64 - at) : 0);
    }
    return r;
}
