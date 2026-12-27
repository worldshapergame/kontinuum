// Numbers with 1,408 bits, for places in a world without a smallest and a largest thing (docs/01-WORLD.md).
// A unit is the 2,048th part of a metre, as in Stage 0. 320 bits stand before the point and 1,088 behind it: from 10^92 metres down to 10^-331.
// It is one constant (PARTS): whoever makes it larger can zoom in farther. Nothing here is fast, and it need not be: a picture needs a few of them.
#pragma once
#include <math.h>
#include <stdint.h>
#include <string.h>

enum { WHOLE = 10, PARTS = 34, LIMBS = WHOLE + PARTS, POINT = PARTS * 32 };      // words of 32 bits, the lowest first

struct Big {                                                       // below 0 as two's complement
    uint32_t w[LIMBS];
};
static inline Big big_zero() { Big b; memset(&b, 0, sizeof b); return b; }
static inline bool below_zero(const Big &a) { return a.w[LIMBS - 1] >> 31; }
static inline Big operator+(const Big &a, const Big &b) {
    Big r; uint64_t c = 0;
    for (int i = 0; i < LIMBS; i++) { c += (uint64_t)a.w[i] + b.w[i]; r.w[i] = (uint32_t)c; c >>= 32; }
    return r;
}
static inline Big operator-(const Big &a, const Big &b) {
    Big r; int64_t c = 0;
    for (int i = 0; i < LIMBS; i++) { c += (int64_t)a.w[i] - b.w[i]; r.w[i] = (uint32_t)c; c >>= 32; }
    return r;
}
static inline Big operator-(const Big &a) { return big_zero() - a; }

// Adds (or takes away) m times 2^e units.
static inline void add_whole(Big &a, uint64_t m, int e, bool minus) {
    int bit = POINT + e;
    if (bit < 0) { if (bit <= -64) return; m >>= -bit; bit = 0; }
    int i = bit >> 5, s = bit & 31;
    if (!m || i >= LIMBS) return;
    uint32_t part[3] = { (uint32_t)(m << s), (uint32_t)((m >> 1) >> (31 - s)), (uint32_t)(s ? (m >> 32) >> (32 - s) : 0) };
    int64_t c = 0;
    for (int k = 0; i < LIMBS && (k < 3 || c); k++, i++) {
        c += (int64_t)a.w[i] + (k < 3 ? (minus ? -(int64_t)part[k] : (int64_t)part[k]) : 0);
        a.w[i] = (uint32_t)c;
        c >>= 32;
    }
}
static inline void add_number(Big &a, double v, int e) {            // v times 2^e units
    if (!(v == v) || v == 0) return;
    int x;
    double m = frexp(fabs(v), &x);
    add_whole(a, (uint64_t)ldexp(m, 53), e + x - 53, v < 0);
}
static inline Big big_of(double v, int e = 0) { Big b = big_zero(); add_number(b, v, e); return b; }

// a / 2^e as a fraction with 53 digits.
static inline double number_of(const Big &a, int e) {
    bool minus = below_zero(a);
    Big p = minus ? -a : a;
    int i = LIMBS - 1;
    while (i > 0 && !p.w[i]) i--;
    double v = p.w[i];
    int k = i;
    for (int n = 0; n < 2; n++) { k--; v = v * 4294967296.0 + (k >= 0 ? p.w[k] : 0); }
    v = ldexp(v, k * 32 - POINT - e);
    return minus ? -v : v;
}
static inline uint32_t bits_at(const Big &a, int k) {                // 32 bits, beginning with the one that is worth 2^k units
    int bit = POINT + k;
    uint32_t fill = below_zero(a) ? ~0u : 0;
    if (bit < 0) return bit <= -32 ? 0 : a.w[0] << -bit;
    int i = bit >> 5, s = bit & 31;
    uint32_t low = i < LIMBS ? a.w[i] : fill, high = i + 1 < LIMBS ? a.w[i + 1] : fill;
    return s ? low >> s | high << (32 - s) : low;
}
static inline double part_below(const Big &a, int k) {               // what is left of a / 2^k behind the point, 0 to 1
    double v = (bits_at(a, k - 32) + (bits_at(a, k - 64) >> 11 << 11) * 0x1p-32) * 0x1p-32;
    return v < 1 ? v : 0x1.fffffffffffffp-1;
}
static inline Big floor_to(const Big &a, int k) {                    // without everything smaller than 2^k units
    Big r = a;
    int bit = POINT + k;
    if (bit <= 0) return r;
    for (int i = 0; i < LIMBS && i * 32 < bit; i++) r.w[i] = bit - i * 32 >= 32 ? 0 : r.w[i] >> (bit - i * 32) << (bit - i * 32);
    return r;
}
static inline int highest_bit(const Big &a) {                        // of a number that is not below 0: 2^this <= a. Far below everything for 0
    for (int i = LIMBS - 1; i >= 0; i--) if (a.w[i]) return i * 32 + 31 - __builtin_clz(a.w[i]) - POINT;
    return -100000;
}

// ── Many digits behind the point ────────────────────────────────────────────────────────

// n words behind the point and one before it. Only as long as needed: that is what makes it quick.
struct Fix { uint32_t w[LIMBS + 3]; };

static inline void times(const uint32_t *a, const uint32_t *b, int n, uint32_t *out) {        // all have n + 1 words, n of them behind the point
    uint64_t low = 0, high = 0;                                    // one column of the sum, 96 bits
    uint32_t r[2 * (LIMBS + 3)];
    int first = n > 2 ? n - 2 : 0;                                  // the columns below it only matter for the last bits
    for (int c = first; c <= 2 * n + 1; c++) {
        for (int i = c > n ? c - n : 0; i <= n && i <= c; i++) {
            uint64_t p = (uint64_t)a[i] * b[c - i];
            low += (uint32_t)p; high += p >> 32;
        }
        r[c] = (uint32_t)low;
        low = (low >> 32) + (uint32_t)high; high >>= 32;
    }
    for (int i = 0; i <= n; i++) out[i] = r[n + i];
}
static inline bool less(const uint32_t *a, const uint32_t *b, int n) { for (int i = n; i >= 0; i--) if (a[i] != b[i]) return a[i] < b[i]; return false; }
static inline void plus(uint32_t *a, const uint32_t *b, int n) { uint64_t c = 0; for (int i = 0; i <= n; i++) { c += (uint64_t)a[i] + b[i]; a[i] = (uint32_t)c; c >>= 32; } }
static inline void minus(const uint32_t *a, const uint32_t *b, int n, uint32_t *out) { int64_t c = 0; for (int i = 0; i <= n; i++) { c += (int64_t)a[i] - b[i]; out[i] = (uint32_t)c; c >>= 32; } }
static inline void times_small(const uint32_t *a, uint32_t m, int n, uint32_t *out) { uint64_t c = 0; for (int i = 0; i <= n; i++) { c += (uint64_t)a[i] * m; out[i] = (uint32_t)c; c >>= 32; } }
// a + (b - a) * t, for t between 0 and 1
static inline void between(const uint32_t *a, const uint32_t *b, const uint32_t *t, int n, uint32_t *out) {
    Fix d = {}, p;
    bool down = less(b, a, n);
    if (down) minus(a, b, n, d.w); else minus(b, a, n, d.w);
    times(d.w, t, n, p.w);
    if (down) minus(a, p.w, n, out); else { memmove(out, a, (size_t)(n + 1) * 4); plus(out, p.w, n); }
}
static inline void add_fix(Big &to, const uint32_t *a, int n, int e, bool take) {              // a times 2^e units
    int64_t c = 0;
    int bit = POINT + e - n * 32, at = bit >> 5, s = bit & 31;       // of the lowest word of a. A shift of a number below 0 rounds down, as it should
    uint32_t before = 0;
    for (int i = 0; i <= n + 1 || c; i++) {
        uint32_t now = i <= n ? a[i] : 0, v = s ? now << s | before >> (32 - s) : now;
        before = now;
        int k = at + i;
        if (k >= LIMBS) break;
        if (k < 0) continue;
        c += (int64_t)to.w[k] + (take ? -(int64_t)v : (int64_t)v);
        to.w[k] = (uint32_t)c;
        c >>= 32;
    }
}
static inline Big divided(const Big &a, uint32_t by) {
    bool minus = below_zero(a);
    Big p = minus ? -a : a;
    uint64_t c = 0;
    for (int i = LIMBS - 1; i >= 0; i--) { c = c << 32 | p.w[i]; p.w[i] = (uint32_t)(c / by); c %= by; }
    return minus ? -p : p;
}

// How long the arrow (x, y, z) is, right down to 2^least units. Newton's way to 1 / root needs no division, and each step doubles the digits.
static inline Big length_of(const Big v[3], int least) {
    Big p[3];
    int top = -100000;
    for (int i = 0; i < 3; i++) { p[i] = below_zero(v[i]) ? -v[i] : v[i]; int h = highest_bit(p[i]); if (h > top) top = h; }
    if (top <= least || top < -POINT) return big_zero();
    int s = top + 2, n = (s - least + 31) / 32 + 1;                 // each part is below a half then
    if (n > LIMBS + 1) n = LIMBS + 1;
    Fix sum, x, y, t, u;
    memset(&sum, 0, sizeof sum);
    for (int i = 0; i < 3; i++) {
        for (int k = 0; k < n; k++) x.w[k] = bits_at(p[i], s - 32 * (n - k));
        x.w[n] = 0;
        times(x.w, x.w, n, t.w);
        plus(sum.w, t.w, n);
    }
    double q = 0;
    for (int k = 0; k < 3 && k < n; k++) q += ldexp(sum.w[n - 1 - k], -32 * (k + 1));
    double guess = 1 / sqrt(q);
    memset(&y, 0, sizeof y);
    y.w[n] = (uint32_t)guess;
    double rest = guess - y.w[n];
    for (int k = 1; k <= 2 && k <= n; k++) { rest *= 4294967296.0; y.w[n - k] = (uint32_t)rest; rest -= y.w[n - k]; }
    for (int right = 48; right < n * 32; right *= 2) {
        Fix one;                                                   // y += y (1 - sum y y) / 2
        memset(&one, 0, sizeof one);
        one.w[n] = 1;
        times(y.w, y.w, n, t.w); times(t.w, sum.w, n, u.w);
        bool over = less(one.w, u.w, n);
        if (over) minus(u.w, one.w, n, t.w); else minus(one.w, u.w, n, t.w);
        times(t.w, y.w, n, u.w);
        for (int k = 0; k <= n; k++) u.w[k] = u.w[k] >> 1 | (k < n ? u.w[k + 1] << 31 : 0);
        if (over) minus(y.w, u.w, n, y.w); else plus(y.w, u.w, n);
    }
    times(sum.w, y.w, n, t.w);
    Big out = big_zero();
    add_fix(out, t.w, n, s, false);
    return out;
}

// A place times or through a whole number of up to 64 bits.
static inline Big times_whole(const Big &a, int64_t m) {
    bool minus = below_zero(a) != (m < 0);
    Big p = below_zero(a) ? -a : a, r;
    uint64_t f = (uint64_t)(m < 0 ? -m : m);
    unsigned __int128 c = 0;
    for (int i = 0; i < LIMBS; i++) { c += (unsigned __int128)p.w[i] * f; r.w[i] = (uint32_t)c; c >>= 32; }
    return minus ? -r : r;
}
static inline Big divided_long(const Big &a, uint64_t by) {
    bool minus = below_zero(a);
    Big p = minus ? -a : a;
    unsigned __int128 c = 0;
    for (int i = LIMBS - 1; i >= 0; i--) { c = c << 32 | p.w[i]; p.w[i] = (uint32_t)(c / by); c %= by; }
    return minus ? -p : p;
}
