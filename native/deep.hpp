// Stage 1: numbers without end. A place is three whole numbers of 1024 bits, counted in steps of 2^-904 m from the corner of the home cube.
// One constant (LIMBS) says how long they are. The graphics chip never sees them: it gets places relative to the eye (docs/13-ENDLESS-STONE.md).
#pragma once
#include <math.h>
#include <stdint.h>
#include <string.h>

typedef uint64_t u64;
typedef int64_t i64;
typedef uint32_t u32;
typedef unsigned __int128 u128;

enum { LIMBS = 16, BITS = LIMBS * 64, METRE = 904 };                // bit METRE is worth one metre. So the smallest step is 2^-904 m, and the largest place 2^119 m

struct Big {                                                       // two's complement, the lowest limb first
    u64 d[LIMBS];
};
static inline bool negative(const Big &a) { return a.d[LIMBS - 1] >> 63; }
static inline Big operator+(const Big &a, const Big &b) {
    Big r;
    u64 carry = 0;
    for (int i = 0; i < LIMBS; i++) { u128 s = (u128)a.d[i] + b.d[i] + carry; r.d[i] = (u64)s; carry = (u64)(s >> 64); }
    return r;
}
static inline Big operator-(const Big &a, const Big &b) {
    Big r;
    u64 borrow = 0;
    for (int i = 0; i < LIMBS; i++) { u128 s = (u128)a.d[i] - b.d[i] - borrow; r.d[i] = (u64)s; borrow = (u64)(s >> 64) & 1; }
    return r;
}
static inline Big nothing() { Big r; memset(&r, 0, sizeof r); return r; }
static inline Big minus(const Big &a) { return nothing() - a; }

// The limb that begins at this bit; below 0 there are zeros, above the end the sign.
static inline u64 limb_at(const Big &a, int bit) {
    const u64 end = negative(a) ? ~0ull : 0;
    int i = bit >> 6, s = bit & 63;                                // >> rounds down, also below zero
    u64 low = i < 0 ? 0 : i >= LIMBS ? end : a.d[i], high = i + 1 < 0 ? 0 : i + 1 >= LIMBS ? end : a.d[i + 1];
    return s ? low >> s | high << (64 - s) : low;
}
static inline u32 bits_at(const Big &a, int bit) { return (u32)limb_at(a, bit); }

// `value` in units of 2^bit steps. All 53 digits of it that are not smaller than a step are kept.
static inline Big big(double value, int bit) {
    Big r = nothing();
    if (value == 0 || value != value) return r;
    int e;
    double m = frexp(fabs(value), &e);
    u64 whole = (u64)ldexp(m, 53);
    int at = e - 53 + bit;
    if (at < 0) { if (at <= -64) return r; whole >>= -at; at = 0; }
    int i = at >> 6, s = at & 63;
    if (i < LIMBS) r.d[i] = whole << s;
    if (s && i + 1 < LIMBS) r.d[i + 1] = whole >> (64 - s);
    return value < 0 ? minus(r) : r;
}
static inline double real(const Big &x, int bit) {                  // the other way round
    const bool less = negative(x);
    const Big a = less ? minus(x) : x;
    int i = LIMBS - 1;
    while (i > 0 && !a.d[i]) i--;
    double v = ldexp((double)a.d[i], i * 64 - bit);
    if (i > 0) v += ldexp((double)a.d[i - 1], i * 64 - 64 - bit);
    return less ? -v : v;
}
static inline Big whole_of(const Big &a, int bit) {                 // rounded down to steps of 2^bit
    Big r = a;
    for (int i = 0; i < LIMBS; i++) if (bit >= i * 64 + 64) r.d[i] = 0; else if (bit > i * 64) r.d[i] &= ~0ull << (bit - i * 64);
    return r;
}
static inline double part_below(const Big &a, int bit) {            // the rest of a / 2^bit, 0 to 1
    return (double)(limb_at(a, bit - 53) & ((1ull << 53) - 1)) * 0x1p-53;
}

// A number with n * 64 binary digits behind the point and up to 128 before it.
enum { DIGITS = LIMBS + 2 };
struct Num {
    bool less;
    int n;
    u64 d[DIGITS + 2];                                             // d[n], d[n + 1]: before the point
};
static inline Num num(i64 v, int n) { Num r; memset(&r, 0, sizeof r); r.n = n; r.less = v < 0; r.d[n] = v < 0 ? 0 - (u64)v : (u64)v; return r; }
static inline Num num(const Big &x, int bit, int n) {               // x in units of 2^bit
    Num r;
    r.less = negative(x);
    r.n = n;
    const Big a = r.less ? minus(x) : x;
    for (int i = 0; i < n + 2; i++) r.d[i] = limb_at(a, bit + (i - n) * 64);
    return r;
}
static inline Num part_of(const Big &x, int bit, int n) {           // the part of x / 2^bit behind the point, 0 to 1
    Num r;
    r.less = false;
    r.n = n;
    for (int i = 0; i < n; i++) r.d[i] = limb_at(x, bit + (i - n) * 64);
    r.d[n] = r.d[n + 1] = 0;
    return r;
}
static inline int compare(const Num &a, const Num &b) {
    for (int i = a.n + 1; i >= 0; i--) if (a.d[i] != b.d[i]) return a.d[i] < b.d[i] ? -1 : 1;
    return 0;
}
static inline Num operator-(const Num &a) { Num r = a; r.less = !a.less; return r; }
static inline Num operator+(const Num &a, const Num &b) {           // both have the same n
    Num r;
    r.n = a.n;
    if (a.less == b.less) {
        u64 carry = 0;
        for (int i = 0; i < a.n + 2; i++) { u128 s = (u128)a.d[i] + b.d[i] + carry; r.d[i] = (u64)s; carry = (u64)(s >> 64); }
        r.less = a.less;
        return r;
    }
    const bool first = compare(a, b) >= 0;
    const Num &x = first ? a : b, &y = first ? b : a;
    u64 borrow = 0;
    for (int i = 0; i < a.n + 2; i++) { u128 s = (u128)x.d[i] - y.d[i] - borrow; r.d[i] = (u64)s; borrow = (u64)(s >> 64) & 1; }
    r.less = x.less;
    return r;
}
static inline Num operator-(const Num &a, const Num &b) { return a + -b; }
static inline Num operator*(const Num &a, const Num &b) {
    const int n = a.n, m = n + 2;
    u64 t[2 * (DIGITS + 2)];
    memset(t, 0, sizeof(u64) * 2 * (size_t)m);
    for (int i = 0; i < m; i++) {
        if (!a.d[i]) continue;
        u64 carry = 0;
        for (int j = 0; j < m; j++) { u128 s = (u128)a.d[i] * b.d[j] + t[i + j] + carry; t[i + j] = (u64)s; carry = (u64)(s >> 64); }
        t[i + m] += carry;
    }
    Num r;
    r.n = n;
    r.less = a.less != b.less;
    memcpy(r.d, t + n, sizeof(u64) * (size_t)m);
    return r;
}
static inline Num times(const Num &a, i64 k) {
    Num r;
    r.n = a.n;
    r.less = a.less != (k < 0);
    const u64 f = k < 0 ? 0 - (u64)k : (u64)k;
    u64 carry = 0;
    for (int i = 0; i < a.n + 2; i++) { u128 s = (u128)a.d[i] * f + carry; r.d[i] = (u64)s; carry = (u64)(s >> 64); }
    return r;
}
static inline Num over(const Num &a, u64 k) {
    Num r;
    r.n = a.n;
    r.less = a.less;
    u64 rest = 0;
    for (int i = a.n + 1; i >= 0; i--) { u128 s = (u128)rest << 64 | a.d[i]; r.d[i] = (u64)(s / k); rest = (u64)(s % k); }
    return r;
}
static inline Num shifted(const Num &a, int up) {                   // times 2^up
    Num r;
    r.n = a.n;
    r.less = a.less;
    for (int i = 0; i < a.n + 2; i++) {
        const int from = i * 64 - up, j = from >> 6, s = from & 63;
        const u64 low = j < 0 || j > a.n + 1 ? 0 : a.d[j], high = j + 1 < 0 || j + 1 > a.n + 1 ? 0 : a.d[j + 1];
        r.d[i] = s ? low >> s | high << (64 - s) : low;
    }
    return r;
}
static inline double real(const Num &a) {
    int i = a.n + 1;
    while (i > 0 && !a.d[i]) i--;
    double v = ldexp((double)a.d[i], (i - a.n) * 64);
    if (i > 0) v += ldexp((double)a.d[i - 1], (i - a.n - 1) * 64);
    return a.less ? -v : v;
}
static inline bool is_zero(const Num &a) { for (int i = 0; i < a.n + 2; i++) if (a.d[i]) return false; return true; }

struct Vec { double x, y, z; };
static inline Vec operator+(Vec a, Vec b) { return { a.x + b.x, a.y + b.y, a.z + b.z }; }
static inline Vec operator-(Vec a, Vec b) { return { a.x - b.x, a.y - b.y, a.z - b.z }; }
static inline Vec operator*(Vec a, double k) { return { a.x * k, a.y * k, a.z * k }; }
static inline double dot(Vec a, Vec b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
static inline double size_of(Vec a) { return sqrt(dot(a, a)); }

struct Place { Big x, y, z; };
static inline Place operator+(const Place &a, const Place &b) { return { a.x + b.x, a.y + b.y, a.z + b.z }; }
static inline Place operator-(const Place &a, const Place &b) { return { a.x - b.x, a.y - b.y, a.z - b.z }; }
static inline Place place(Vec v, int bit) { return { big(v.x, bit), big(v.y, bit), big(v.z, bit) }; }
static inline Vec real(const Place &p, int bit) { return { real(p.x, bit), real(p.y, bit), real(p.z, bit) }; }
