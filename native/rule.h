// Places as three plain numbers, and the rule of the stone: a ball with waves on it, each half as long as the one before. The same rule is in shaders/relief.glsl, for the chip.
// Whoever wants other stone changes both. Only native/deep.cpp uses this file.
#pragma once
#include "deep.h"

namespace {

struct V { double x, y, z; };
inline V operator+(V a, V b) { return { a.x + b.x, a.y + b.y, a.z + b.z }; }
inline V operator-(V a, V b) { return { a.x - b.x, a.y - b.y, a.z - b.z }; }
inline V operator*(V a, double f) { return { a.x * f, a.y * f, a.z * f }; }
inline double dot(V a, V b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
inline double far_of(V a) { double m = fmax(fabs(a.x), fmax(fabs(a.y), fabs(a.z))); if (!(m > 0)) return 0; V b = a * (1 / m); return m * sqrt(dot(b, b)); }
inline V way(V a) { double l = far_of(a); return l > 0 ? a * (1 / l) : V{ 0, 0, 1 }; }
inline double clamp(double v, double a, double b) { return v < a ? a : v > b ? b : v; }
inline V number_of(const Big a[3], int e) { return { ::number_of(a[0], e), ::number_of(a[1], e), ::number_of(a[2], e) }; }
struct Place { Big p[3]; };
inline Place take(const Big a[3], const Big b[3]) { return { { a[0] - b[0], a[1] - b[1], a[2] - b[2] } }; }

// ── The rule ────────────────────────────────────────────────────────────────────────────

struct Body { Big middle[3], from[3]; double radius; int longest; uint32_t salt; };        // from: where its waves are counted from
Body bodies[2];                                                    // the moon and the sun. All places are counted from a corner of the root, a cube of 2^50 units that holds both
bool sun_there;
inline double height_of(int k) { return k >= 22 ? 0.012 : 0.05; }   // of a wave, for each unit of its length

inline int chance(uint32_t x, uint32_t y, uint32_t z, uint32_t k) {
    uint32_t h = x * 0x8da6b343u ^ y * 0xd8163841u ^ z * 0xcb1ab31fu ^ k * 0x9e3779b9u;
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 13;
    return (int)(h & 0xffff);
}
struct Wave { uint32_t c[3]; double f[3], v, g[3], h[6]; };         // which cube of its grid, where in it; its height, slope and bend, all for a wave that is 1 long. h: xx yy zz xy xz yz
inline double wave_at(const uint32_t c[3], const double f[3], uint32_t k, double size, Wave *all) {
    const double to = 2.0 / 65535 * size;
    double a = chance(c[0], c[1], c[2], k) * to - size, b = chance(c[0] + 1, c[1], c[2], k) * to - size, e = chance(c[0], c[1] + 1, c[2], k) * to - size, g = chance(c[0] + 1, c[1] + 1, c[2], k) * to - size;
    double h = chance(c[0], c[1], c[2] + 1, k) * to - size, i = chance(c[0] + 1, c[1], c[2] + 1, k) * to - size, j = chance(c[0], c[1] + 1, c[2] + 1, k) * to - size, l = chance(c[0] + 1, c[1] + 1, c[2] + 1, k) * to - size;
    double k1 = b - a, k2 = e - a, k3 = h - a, k4 = a - b - e + g, k5 = a - e - h + j, k6 = a - b - h + i, k7 = -a + b + e - g + h - i - j + l;
    double x = f[0] * f[0] * (3 - 2 * f[0]), y = f[1] * f[1] * (3 - 2 * f[1]), z = f[2] * f[2] * (3 - 2 * f[2]);
    if (all) {
        double dx = 6 * f[0] * (1 - f[0]), dy = 6 * f[1] * (1 - f[1]), dz = 6 * f[2] * (1 - f[2]);
        double sx = k1 + k4 * y + k6 * z + k7 * y * z, sy = k2 + k5 * z + k4 * x + k7 * z * x, sz = k3 + k6 * x + k5 * y + k7 * x * y;
        all->g[0] = dx * sx; all->g[1] = dy * sy; all->g[2] = dz * sz;
        all->h[0] = (6 - 12 * f[0]) * sx; all->h[1] = (6 - 12 * f[1]) * sy; all->h[2] = (6 - 12 * f[2]) * sz;
        all->h[3] = dx * dy * (k4 + k7 * z); all->h[4] = dx * dz * (k6 + k7 * y); all->h[5] = dy * dz * (k5 + k7 * x);
    }
    return a + k1 * x + k2 * y + k3 * z + k4 * x * y + k5 * y * z + k6 * z * x + k7 * x * y * z;
}
inline double bend(const double h[6], V d) { return 0.5 * (h[0] * d.x * d.x + h[1] * d.y * d.y + h[2] * d.z * d.z) + h[3] * d.x * d.y + h[4] * d.x * d.z + h[5] * d.y * d.z; }

// out[i] = how high the place is over the smooth ball, minus all waves that are 2^stops[i] units long or longer. Right down to 2^least units, whatever that is.
// `stops` go from long to short. With 100 waves and 6 words it takes about as long as a ray.
void exact(const Big place[3], const Body &b, int least, const int *stops, int many, Big *out) {
    Place middle = take(place, b.middle), p = take(place, b.from);
    Big high = length_of(middle.p, least) - big_of(b.radius), fine = big_zero(), coarse = big_zero();
    int at = 0;
    auto keep = [&](int below) { for (; at < many && stops[at] > below; at++) out[at] = high - (divided(fine, 20u * 65535u) + divided(coarse, 250u * 65535u)); };
    for (int k = b.longest; at < many; k--) {
        keep(k);
        if (at == many) break;
        int n = (k - least + 31) / 32 + 1;
        if (n < 2) n = 2;
        if (n > LIMBS) n = LIMBS;
        uint32_t c[3];
        Fix u[3];
        for (int i = 0; i < 3; i++) {
            c[i] = bits_at(p.p[i], k);
            Fix f, two, three;
            for (int j = 0; j < n; j++) f.w[j] = bits_at(p.p[i], k - 32 * (n - j));
            f.w[n] = 0;
            times(f.w, f.w, n, two.w); times(two.w, f.w, n, three.w);
            times_small(two.w, 3, n, two.w); times_small(three.w, 2, n, three.w);
            minus(two.w, three.w, n, u[i].w);
        }
        Fix x[4], y[2], z;
        for (int i = 0; i < 4; i++) {
            uint32_t cy = c[1] + (i & 1), cz = c[2] + (i >> 1);
            int a = chance(c[0], cy, cz, (uint32_t)k + b.salt), d = chance(c[0] + 1, cy, cz, (uint32_t)k + b.salt) - a;
            Fix t;
            times_small(u[0].w, (uint32_t)abs(d), n, t.w);
            memset(&x[i], 0, sizeof(uint32_t) * (size_t)(n + 1));
            x[i].w[n] = (uint32_t)a;
            if (d < 0) minus(x[i].w, t.w, n, x[i].w); else plus(x[i].w, t.w, n);
        }
        between(x[0].w, x[1].w, u[1].w, n, y[0].w); between(x[2].w, x[3].w, u[1].w, n, y[1].w); between(y[0].w, y[1].w, u[2].w, n, z.w);
        Big &sum = k >= 22 ? coarse : fine;                         // heights are 3/250 and 1/20 of the length
        if (k >= 22) times_small(z.w, 3, n, z.w);
        add_fix(sum, z.w, n, k + 1, false);
        add_whole(sum, k >= 22 ? 3 * 65535 : 65535, k, true);
    }
}

}
