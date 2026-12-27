// Whole numbers of 256 bits, for places in the kosmos (docs/01-WORLD.md). One unit is 2^-160 m, the whole cube is 2^96 m wide: some 45 times the observable universe on
// each side of its middle. Sums wrap around, so a difference of two places is right whatever the places are. Only what Stage 1 needs.
#pragma once
#include <cmath>
#include <cstdint>
#include <cstring>

typedef unsigned __int128 u128;

struct Big {
    uint64_t w[4];                                                 // the lowest first; below zero as two's complement
    bool below() const { return w[3] >> 63; }
};
static inline Big big(uint64_t v = 0) { return Big{ { v, 0, 0, 0 } }; }
static inline Big operator+(const Big &a, const Big &b) {
    Big r; u128 c = 0;
    for (int i = 0; i < 4; i++) { c += (u128)a.w[i] + b.w[i]; r.w[i] = (uint64_t)c; c >>= 64; }
    return r;
}
static inline Big operator~(const Big &a) { return Big{ { ~a.w[0], ~a.w[1], ~a.w[2], ~a.w[3] } }; }
static inline Big operator-(const Big &a) { return ~a + big(1); }
static inline Big operator-(const Big &a, const Big &b) { return a + ~b + big(1); }
static inline Big &operator+=(Big &a, const Big &b) { return a = a + b; }
static inline bool operator==(const Big &a, const Big &b) { return !memcmp(a.w, b.w, sizeof a.w); }
static inline Big operator<<(const Big &a, int n) {
    if (n >= 256) return big();
    Big r = big();
    int k = n >> 6, s = n & 63;
    for (int i = 3; i >= k; i--) r.w[i] = a.w[i - k] << s | (s && i > k ? a.w[i - k - 1] >> (64 - s) : 0);
    return r;
}
static inline Big shift_down(const Big &a, int n, uint64_t top) {   // top: what comes in from above
    Big r;
    int k = n >> 6, s = n & 63;
    for (int i = 0; i < 4; i++) {
        uint64_t low = i + k < 4 ? a.w[i + k] : top, high = i + k + 1 < 4 ? a.w[i + k + 1] : top;
        r.w[i] = s ? low >> s | high << (64 - s) : low;
    }
    return r;
}
static inline Big operator>>(const Big &a, int n) { return n >= 256 ? big() : shift_down(a, n, 0); }        // as a number without a sign
static inline Big shift_signed(const Big &a, int n) { uint64_t top = a.below() ? ~0ull : 0; return n >= 256 ? Big{ { top, top, top, top } } : shift_down(a, n, top); }
static inline int bits_of(const Big &a) {                          // how many bits a number that is not below zero needs
    for (int i = 3; i >= 0; i--) if (a.w[i]) return i * 64 + 64 - __builtin_clzll(a.w[i]);
    return 0;
}
static inline double to_double(const Big &a) {
    if (a.below()) { Big n = -a; if (n.below()) return -std::ldexp(1.0, 255); return -to_double(n); }
    int n = bits_of(a);
    if (n <= 64) return (double)a.w[0];
    return std::ldexp((double)(a >> (n - 64)).w[0], n - 64);       // 64 bits are more than a double keeps
}
static inline Big from_double(double v) {                          // rounded to the nearest whole number
    double a = std::fabs(v);
    if (!(a >= 0.5)) return big();
    int e;
    double m = std::frexp(a, &e);                                  // a = m * 2^e, m from 0.5 to 1
    Big r;
    if (e <= 64) r = big((uint64_t)std::ldexp(m, e < 53 ? e : 53) << (e < 53 ? 0 : e - 53));
    else if (e > 255) r = Big{ { 0, 0, 0, 1ull << 62 } };
    else r = big((uint64_t)std::ldexp(m, 53)) << (e - 53);
    if (e < 53 && a - std::floor(a) >= 0.5) r = r + big(1);
    return v < 0 ? -r : r;
}

// Products need twice as many bits.
struct Wide { uint64_t w[8]; };
static inline Wide square(const Big &a) {                          // of a number that is not below zero
    Wide r; memset(&r, 0, sizeof r);
    for (int i = 0; i < 4; i++) {
        u128 c = 0;
        for (int j = 0; j < 4; j++) { c += (u128)a.w[i] * a.w[j] + r.w[i + j]; r.w[i + j] = (uint64_t)c; c >>= 64; }
        r.w[i + 4] = (uint64_t)c;
    }
    return r;
}
static inline void add(Wide &a, const Wide &b) { u128 c = 0; for (int i = 0; i < 8; i++) { c += (u128)a.w[i] + b.w[i]; a.w[i] = (uint64_t)c; c >>= 64; } }
static inline void take(Wide &a, const Wide &b) { u128 c = 1; for (int i = 0; i < 8; i++) { c += (u128)a.w[i] + (uint64_t)~b.w[i]; a.w[i] = (uint64_t)c; c >>= 64; } }
static inline double to_double(const Wide &a) {
    bool below = a.w[7] >> 63;
    Wide n = a;
    if (below) { Wide zero; memset(&zero, 0, sizeof zero); take(zero, a); n = zero; }
    double v = 0;
    for (int i = 7; i >= 0; i--) v += std::ldexp((double)n.w[i], 64 * i);
    return below ? -v : v;
}
// How long is this vector? Exact to a unit or two: a double gives the first 16 digits, and what is left of the square gives the next ones, again and again.
static inline Big length_of(const Big v[3]) {
    Wide sum; memset(&sum, 0, sizeof sum);
    double about = 0;
    for (int i = 0; i < 3; i++) {
        Big a = v[i].below() ? -v[i] : v[i];
        add(sum, square(a));
        double d = to_double(a);
        about = std::hypot(about, d);
    }
    if (about < 1) return big();
    Big l = from_double(about);
    for (int go = 0; go < 6; go++) {
        Wide rest = sum;
        take(rest, square(l));
        double more = to_double(rest) / (2 * to_double(l));
        if (!(std::fabs(more) >= 0.5)) break;
        l += from_double(more);
    }
    return l;
}
// a * u, where u has 192 bits after the point and lies from 0 to 1.
static inline Big times(const Big &a, const Big &u) {
    bool below = a.below();
    Big n = below ? -a : a;
    uint64_t r[8] = { 0 };
    for (int i = 0; i < 4; i++) {
        u128 c = 0;
        for (int j = 0; j < 4; j++) { c += (u128)n.w[i] * u.w[j] + r[i + j]; r[i + j] = (uint64_t)c; c >>= 64; }
        r[i + 4] = (uint64_t)c;
    }
    Big v = Big{ { r[3], r[4], r[5], r[6] } };
    return below ? -v : v;
}
