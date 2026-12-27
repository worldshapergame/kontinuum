// Whole numbers of 256 and 512 bits, and places made of three of them. For native/place.cpp only.
#pragma once
#include "place.h"
#include <math.h>
#include <stddef.h>
#include <string.h>
#include <stdio.h>

typedef unsigned __int128 u128;
typedef uint64_t u64;
typedef uint32_t u32;

// ── Whole numbers of 256 and 512 bits ───────────────────────────────────────────────────
namespace {
struct I4 { u64 d[4]; };                                             // the top bit is the sign
struct I8 { u64 d[8]; };

I4 operator+(const I4 &a, const I4 &b) { I4 r; u128 c = 0; for (int i = 0; i < 4; i++) { c += (u128)a.d[i] + b.d[i]; r.d[i] = (u64)c; c >>= 64; } return r; }
I4 operator~(const I4 &a) { return {{~a.d[0], ~a.d[1], ~a.d[2], ~a.d[3]}}; }
I4 operator-(const I4 &a) { return ~a + I4{{1, 0, 0, 0}}; }
I4 operator-(const I4 &a, const I4 &b) { return a + -b; }
bool below_zero(const I4 &a) { return a.d[3] >> 63; }
I4 size_of(const I4 &a) { return below_zero(a) ? -a : a; }
int top_of(const u64 *d, int n) { for (int i = n - 1; i >= 0; i--) if (d[i]) return i * 64 + 63 - __builtin_clzll(d[i]); return -1; }
u64 bits(const u64 *d, int n, int at) {                              // 64 bits from bit `at` on. Outside of the number there are zeros
    if (at <= -64 || at >= n * 64) return 0;
    if (at < 0) return d[0] << -at;
    int i = at >> 6, s = at & 63;
    return s ? d[i] >> s | (i + 1 < n ? d[i + 1] << (64 - s) : 0) : d[i];
}
I4 up_by(const I4 &a, int s) { I4 r; for (int i = 0; i < 4; i++) r.d[i] = bits(a.d, 4, i * 64 - s); return r; }      // only for numbers that are not below 0, or stay in 256 bits
I4 down_by(const I4 &a, int s) { return s <= 0 ? up_by(a, -s) : below_zero(a) ? ~up_by(~a, -s) : up_by(a, -s); }
double plain(const u64 *d, int n, int bit) {                          // d * 2^-bit as a fraction
    int t = top_of(d, n);
    return t < 0 ? 0 : ldexp((double)bits(d, n, t - 63), t - 63 - bit);
}
double plain(const I4 &a, int bit) { return below_zero(a) ? -plain((-a).d, 4, bit) : plain(a.d, 4, bit); }
I4 whole(double x, int bit) {                                         // x * 2^bit, without what is smaller than one
    if (!(fabs(x) > 0)) return {{0, 0, 0, 0}};
    int e;
    double m = frexp(fabs(x), &e);
    I4 r = up_by(I4{{(u64)ldexp(m, 53), 0, 0, 0}}, e - 53 + bit);
    return x < 0 ? -r : r;
}
I8 times(const I4 &a, const I4 &b) {                                  // both not below 0
    I8 r = {{0}};
    for (int i = 0; i < 4; i++) {
        if (!a.d[i]) continue;
        u64 c = 0;
        for (int j = 0; j < 4; j++) { u128 t = (u128)a.d[i] * b.d[j] + r.d[i + j] + c; r.d[i + j] = (u64)t; c = (u64)(t >> 64); }
        r.d[i + 4] = c;
    }
    return r;
}
void add_to(I8 &r, const I8 &a) { u128 c = 0; for (int i = 0; i < 8; i++) { c += (u128)r.d[i] + a.d[i]; r.d[i] = (u64)c; c >>= 64; } }
void take_from(I8 &r, const I8 &a) { u64 c = 0; for (int i = 0; i < 8; i++) { u128 t = (u128)r.d[i] - a.d[i] - c; r.d[i] = (u64)t; c = (u64)(t >> 64) & 1; } }
I4 divided(I8 n, const I4 &by) {                                      // the answer must fit into 256 bits. By the way that one learns in school, with digits of 64 bits
    int t = top_of(by.d, 4);
    if (t < 0) return {{~0ull, ~0ull, ~0ull, ~0ull >> 1}};
    int size = t / 64 + 1, s = 63 - (t & 63);
    u64 b[4] = {0}, a[9] = {0};
    for (int i = 0; i < size; i++) b[i] = bits(by.d, 4, i * 64 - s);
    for (int i = 0; i < 9; i++) a[i] = bits(n.d, 8, i * 64 - s);
    I4 q = {{0, 0, 0, 0}};
    for (int j = 8 - size; j >= 0; j--) {
        u128 high = (u128)a[j + size] << 64 | a[j + size - 1], digit = a[j + size] >= b[size - 1] ? (u128)~0ull : high / b[size - 1], rest = high - digit * b[size - 1];
        while (size > 1 && !(rest >> 64) && digit * b[size - 2] > (rest << 64 | a[j + size - 2])) { digit--; rest += b[size - 1]; }
        u64 c = 0, borrow = 0;
        for (int i = 0; i < size; i++) {
            u128 p = (u128)(u64)digit * b[i] + c;
            c = (u64)(p >> 64);
            u128 d = (u128)a[i + j] - (u64)p - borrow;
            a[i + j] = (u64)d; borrow = (u64)(d >> 64) & 1;
        }
        u128 d = (u128)a[j + size] - c - borrow;
        a[j + size] = (u64)d;
        if (d >> 64) {
            digit--;
            u128 e = 0;
            for (int i = 0; i < size; i++) { e += (u128)a[i + j] + b[i]; a[i + j] = (u64)e; e >>= 64; }
            a[j + size] += (u64)e;
        }
        if (j < 4) q.d[j] = (u64)digit;
    }
    return q;
}
I4 root(const I8 &n) {                                                // the square root: from 53 right bits to 106, 212 and all
    int t = top_of(n.d, 8);
    if (t < 0) return {{0, 0, 0, 0}};
    int half = t / 2;
    I4 s = whole(sqrt(plain(n.d, 8, 2 * half)), half);
    for (int good = 50; good < half + 2; good *= 2) {
        I4 q = divided(n, s);
        u128 c = 0;
        u64 sum[5];
        for (int i = 0; i < 4; i++) { c += (u128)s.d[i] + q.d[i]; sum[i] = (u64)c; c >>= 64; }
        sum[4] = (u64)c;
        for (int i = 0; i < 4; i++) s.d[i] = bits(sum, 5, i * 64 + 1);
    }
    return s;
}
struct At { I4 v[3]; };
At at(const Place *p) { At a; memcpy(&a, p, sizeof a); return a; }
void put(Place *p, const At &a) { memcpy(p, &a, sizeof a); }
At operator+(const At &a, const At &b) { return {{a.v[0] + b.v[0], a.v[1] + b.v[1], a.v[2] + b.v[2]}}; }
At operator-(const At &a, const At &b) { return {{a.v[0] - b.v[0], a.v[1] - b.v[1], a.v[2] - b.v[2]}}; }
I4 far(const At &a) {                                                 // how long
    I8 sum = {{0}};
    for (int i = 0; i < 3; i++) { I4 s = size_of(a.v[i]); add_to(sum, times(s, s)); }
    return root(sum);
}
At steps(const double v[3], double bit) {                             // v is in units of 2^bit steps
    int b = (int)floor(bit);
    double f = exp2(bit - b);
    return {{whole(v[0] * f, b), whole(v[1] * f, b), whole(v[2] * f, b)}};
}
void fraction(double out[3], const At &a, double bit) {
    int b = (int)floor(bit);
    double f = exp2(b - bit);
    for (int i = 0; i < 3; i++) out[i] = plain(a.v[i], b) * f;
}
double dot(const double *a, const double *b) { return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]; }
}
