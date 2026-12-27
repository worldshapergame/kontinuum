// Is the endless ground the same from everywhere? Works out the field at places around the eye as the graphics chip does (shaders/stone/bands.glsl), only from what a band holds,
// and then goes there and asks again with all digits. `tests/run.py numbers` builds and runs it.
#include "../native/deep.h"
#include <chrono>
#include <math.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
static Band bands[4 * BANDS];
static Piece *given = (Piece *)calloc(PIECES + 4096, sizeof(Piece));
extern "C" uint8_t *k_mapped(int32_t buffer) { return buffer == 7 ? (uint8_t *)bands : (uint8_t *)given; }
void trouble(const char *how, ...) { va_list a; va_start(a, how); vprintf(how, a); va_end(a); printf("\n"); }

static float chance(uint32_t x, uint32_t y, uint32_t z, uint32_t k) {
    uint32_t h = x * 0x8da6b343u ^ y * 0xd8163841u ^ z * 0xcb1ab31fu ^ k * 0x9e3779b9u;
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 13;
    return (float)(h & 0xffffu) * (2.0f / 65535.0f) - 1.0f;
}
static float wave(const Band &b, const int *p, const float *more, int k) {
    uint32_t c[3]; float u[3];
    for (int i = 0; i < 3; i++) {
        uint32_t x = (uint32_t)p[i] + b.low[i], high = b.high[i] + (x < b.low[i]);
        if (p[i] < 0) high--;
        c[i] = k < 32 ? x >> k | (k ? high << (32 - k) : 0) : high;
        float f = ((float)(x & ((1u << k) - 1u)) + more[i]) * exp2f((float)-k);
        u[i] = f * f * (3 - 2 * f);
    }
    uint32_t o = b.low[3] + (uint32_t)k;
    float v[8];
    for (uint32_t i = 0; i < 8; i++) v[i] = chance(c[0] + (i & 1), c[1] + (i >> 1 & 1), c[2] + (i >> 2), o);
    float a[4], d[2];
    for (int i = 0; i < 4; i++) a[i] = v[i] + (v[i + 4] - v[i]) * u[2];
    for (int i = 0; i < 2; i++) d[i] = a[i * 2] + (a[i * 2 + 1] - a[i * 2]) * u[0];
    return (d[0] + (d[1] - d[0]) * u[1]) * b.size[k];
}
static float dot(const float *a, const float *b) { return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]; }
// at: from the eye. Below 0: inside the stone. With waves down to 2^least units
static float field(const Band &b, const float *at, int least) {
    float D = sqrtf(dot(at, at));
    int K = (int)ceilf(log2f(fmaxf(D, 1))) + 10;
    K = K < 23 ? 23 : K > 30 ? 30 : K;
    int p[3]; float more[3];
    for (int i = 0; i < 3; i++) { float x = at[i] + b.part[i]; p[i] = b.eye[i] + (int)floorf(x); more[i] = x - floorf(x); }
    float sum = 0, part[8] = { 0 }, U = b.part[3];
    for (int k = least; k <= K; k++) { sum += wave(b, p, more, k); if (((k + (int)b.low[3]) & 3) == 0) part[k >> 2] = sum; }
    float v[3], s[3], f;
    for (int i = 0; i < 3; i++) s[i] = b.up[i] + at[i] * b.up[3];
    float rise = (2 * dot(at, b.up) + dot(at, at) * b.up[3]) / (sqrtf(dot(s, s)) + 1);
    f = b.high[3] == BASE_EMPTY ? 1e30f : b.high[3] == BASE_SOLID ? -1e30f : (b.lean[K - 23][3] + rise * U - dot(b.lean[K - 23], at) - sum) / U;      // the shaders leave it as it is: where it is 0 matters
    for (int j = 0; j < (int)b.hand[1]; j++) {
        Piece q = given[b.hand[0] + j / GROUP * (GROUP + 1) + j % GROUP + 1];
        uint32_t what; memcpy(&what, &q.c[2], 4);
        float x[3], *lean = NULL; int cut = (int)(what >> 8) - 64;
        for (int i = 0; i < 3; i++) x[i] = (float)(b.eye[i] - (1 << 23)) + b.part[i] + at[i];
        if (what & 4) { int h = (int)q.c[3]; q = given[b.hand[3] + h * 4]; lean = given[b.hand[3] + h * 4 + 1].a + 4 * (K - 23); cut = (int)q.a[3]; for (int i = 0; i < 3; i++) x[i] = at[i]; }
        float e = dot(q.b, x), low = q.b[3], high = low - q.c[0], on = fminf(low, 0) + fmaxf(high, 0), side[3], n[3], a2 = dot(q.a, q.a) + on * on;
        float beyond = (low < 0 && low + e < 0) || (high > 0 && high + e > 0) ? e : fminf(low + e, 0) + fmaxf(high + e, 0) - on;
        for (int i = 0; i < 3; i++) { side[i] = x[i] - q.b[i] * e; n[i] = q.a[i] + side[i] + q.b[i] * (on + beyond); }
        float base = lean ? lean[3] - dot(lean, at) : q.a[3];
        float d = base + (2 * dot(q.a, side) + dot(side, side) + beyond * (2 * on + beyond)) / (sqrtf(dot(n, n)) + sqrtf(a2));
        d -= (cut >= K ? sum : cut < least ? 0 : part[cut >> 2]) / U;
        if ((what & 3) == OP_CARVE) f = fmaxf(f, -d); else f = fminf(f, d);
    }
    return f;
    (void)v;
}
static double now() { return std::chrono::duration<double>(std::chrono::steady_clock::now().time_since_epoch()).count(); }
static int bad;
static double rnd() { return rand() / (double)RAND_MAX * 2 - 1; }
static uint32_t frame;
// The field from here at some places, and then from there.
static void check(const char *what, int tries, double ways) {
    double worst = 0, worst_way = 0, most_ms = 0;
    int many = 0;
    for (int t = 0; t < tries; t++) {
        int count = k_aim((int)frame++);
        int first = k_first_band(), unit = first * 8 - 3;
        double way = exp2(k_log_clear() - unit + (rnd() + 1) * ways), d[3] = { rnd(), rnd(), rnd() }, l = sqrt(d[0] * d[0] + d[1] * d[1] + d[2] * d[2]);
        int j = 0;
        for (int i = 0; i < 3; i++) d[i] *= way / l;
        while (d[0] * d[0] + d[1] * d[1] + d[2] * d[2] > 1048576.0 * 1048576.0 && j < count - 1) { for (int i = 0; i < 3; i++) d[i] /= 256; j++; }
        float at[3] = { (float)d[0], (float)d[1], (float)d[2] };
        for (int i = 0; i < 3; i++) d[i] = at[i];
        k_mark(MARK_PIVOT, -1, 0, 0, 0, 0);
        double size = sqrt(d[0] * d[0] + d[1] * d[1] + d[2] * d[2]);
        const Band &b = bands[((frame - 1) & 3) * BANDS + ((first + j) & 127)];
        double here = field(b, at, size > 4096 ? (int)log2(size) - 11 : 0);
        k_eye_go(d[0], d[1], d[2], unit + 8 * j);
        double start = now();
        k_aim((int)frame++);
        most_ms = fmax(most_ms, (now() - start) * 1e3);
        const float zero[3] = { 0, 0, 0 };
        double there = field(bands[((frame - 1) & 3) * BANDS + (k_first_band() & 127)], zero, 0) * exp2((k_first_band() - first - j) * 8);
        double off = fabs(here - there) / size;                          // both are near 0 only near the stone. A pixel is 0.0025
        if (fabs(there) < 4 * size) { many++; if (off > 0.05 && getenv("TELL")) printf("   here %g there %g way %g band %d, now %d of %d, log %g\n", here, there, size, first, k_first_band(), count, k_log_clear()); if (off > worst) { worst = off; worst_way = log2(size) + 8 * j; } }
        k_eye_toward(MARK_PIVOT, 1);
    }
    bool good = worst < 0.02 && many > tries / 8;
    bad += !good;
    printf("%-34s %s  worst %.5f of the way (2^%.1f), %d places, %.2f ms, %d digits, band %d, clear 2^%.2f\n", what, good ? "right" : "WRONG", worst, worst_way, many, most_ms, k_digits(), k_first_band(), k_log_clear());
}
static void closer(int deep) {                                             // down to the nearest stone, until it is 2^-deep units away
    double start = now();
    int k = 0;
    for (; k < 6000; k++) {
        k_aim((int)frame++);
        bool in = k_log_clear() < -1e8;
        double l = in ? k_log_inside() : k_log_clear();
        if (!in && l < -deep) break;
        Vec3 a = k_away();
        int e = (int)floor(l);
        double w = exp2(l - e) * (in ? 1.1 : -0.7);
        k_eye_go(a.x * w, a.y * w, a.z * w, e);
    }
    printf("  %d pictures, %.2f ms each\n", k, (now() - start) * 1e3 / k);
}
static void zoom(double octaves, double by) {                              // as the game does it: a little closer in each picture
    double most = 0, sum = 0, start = k_log_clear();
    int k = 0;
    for (; k_log_clear() > start - octaves && k < 200000; k++) {
        double l = k_log_clear(), t = now();
        Vec3 a = k_away();
        int e = (int)floor(l);
        double w = exp2(l - e) * (exp2(by) - 1);
        k_eye_go(a.x * w, a.y * w, a.z * w, e);
        k_eye_keep(l + by * 1.5, l + by * 0.5);
        if (!k_aim((int)frame++)) break;
        t = now() - t;
        sum += t; if (k > 100) most = fmax(most, t);
    }
    printf("  %d pictures from 2^%.1f to 2^%.1f, %.3f ms each, the longest %.3f\n", k, start, k_log_clear(), sum * 1e3 / k, most * 1e3);
}
static void keeping(const char *what, int strokes, int points) {            // like a trembling hand, at places and sizes that lie `octaves` apart
    int before = k_points();
    for (int i = 0; i < strokes; i++) {
        double c = k_log_clear(), dx = rnd(), dy = rnd(), dz = rnd(), vx = rnd(), vy = rnd(), vz = rnd();
        int e = (int)floor(c), size = (int)floor(c * 4) - 8 - (i % 3);
        k_mark(MARK_HAND, -1, dx, dy, dz, e);
        k_stroke(i & 1 ? OP_CARVE : OP_ADD, size);
        for (int j = 0; j < points; j++) { vx += rnd() * 0.2; vy += rnd() * 0.2; vz += rnd() * 0.2; dx += vx * 0.08; dy += vy * 0.08; dz += vz * 0.08; k_mark(MARK_HAND, -1, dx, dy, dz, e); k_stroke_on(); }
    }
    k_aim((int)frame++);
    k_view_put(0, 0.25); k_view_put(3, -7);
    if (getenv("TELL")) printf("   before: clear 2^%.3f inside 2^%.3f band %d digits %d\n", k_log_clear(), k_log_inside(), k_first_band(), k_digits());
    double body = k_log_far(MARK_BODY), start = now();
    int64_t len = 0, len2 = 0;
    uint8_t *file = k_pack(&len), *again = NULL;
    double t1 = now() - start;
    free(file); start = now(); file = k_pack(&len);
    double t2 = now() - start;
    int s = k_strokes(), p = k_points(), how = 0;
    start = now();
    how = k_unpack(file, len);
    double t3 = now() - start;
    bool good = how == 0 && s == k_strokes() && p == k_points() && fabs(body - k_log_far(MARK_BODY)) < 1e-3 && k_view_get(3) == -7;
    if (getenv("TELL")) printf("   how %d, strokes %d %d, points %d %d, body 2^%.6f 2^%.6f\n", how, s, k_strokes(), p, k_points(), body, k_log_far(MARK_BODY));
    k_aim((int)frame++);
    again = k_pack(&len2);
    good = good && len2 == len && !memcmp(file, again, (size_t)len);
    if (getenv("TELL")) printf("   again %lld bytes, was %lld, clear 2^%.3f\n", (long long)len2, (long long)len, k_log_clear()); if (getenv("TELL")) printf("   inside 2^%.3f band %d digits %d\n", k_log_inside(), k_first_band(), k_digits());
    int broken = 0;                                                        // a broken file is found out, and nothing else happens
    for (int i = 0; i < 200; i++) { int64_t at = 12 + rand() % (len - 12); uint8_t was = file[at]; file[at] ^= (uint8_t)(1 << rand() % 8); broken += k_unpack(file, len) == 1; file[at] = was; }
    good = good && broken == 200 && k_unpack(file, len / 2) == 1 && k_unpack(file, len) == 0;
    k_aim((int)frame++);
    bad += !good;
    printf("%-34s %s  %d strokes, %d points: %lld bytes, %.1f for each new point. %.2f ms to write, %.2f the next time, %.2f to read\n", what, good ? "right" : "WRONG", s, p, (long long)len, (double)len / (p - before), t1 * 1e3, t2 * 1e3, t3 * 1e3);
    free(file); free(again);
}
// Strokes at the body, then far in and back: is the stone at the body the same as before?
static void and_back(const char *what, double octaves) {
    k_mark(MARK_BODY, -1, 0, 0, 0, 0);
    for (int i = 0; i < 4; i++) k_aim((int)frame++);
    double c = k_log_clear();
    Vec3 a = k_away();
    int e = (int)floor(c);
    double w = exp2(c - e);
    for (int n = 0; n < 2; n++) {
        k_stroke(n ? OP_ADD : OP_CARVE, (int)floor(c * 4) - 8);
        for (int j = 0; j < 10; j++) { k_mark(MARK_HAND, -1, -a.x * w + (n ? 0.4 : -0.4), -a.y * w + j * 0.05, -a.z * w + j * 0.05, e); k_stroke_on(); }
        k_aim((int)frame++);
    }
    k_aim((int)frame++);
    enum { TRIES = 400 };
    static float before[TRIES], at[TRIES][3];
    int first = k_first_band(), hits = 0;
    uint32_t pieces = bands[((frame - 1) & 3) * BANDS + (first & 127)].hand[1];
    double unit = first * 8 - 3;
    for (int t = 0; t < TRIES; t++) {
        const double way[3] = { -a.x * w + rnd() * 0.6, -a.y * w + rnd() * 0.6, -a.z * w + rnd() * 0.6 };
        for (int i = 0; i < 3; i++) at[t][i] = (float)(way[i] * exp2(e - unit));
        before[t] = field(bands[((frame - 1) & 3) * BANDS + (first & 127)], at[t], 0);
    }
    int64_t len;
    free(k_pack(&len));                                                    // the game writes the file while one looks at it
    if (octaves > 0) zoom(octaves, -0.05);
    k_eye_toward(MARK_BODY, 1);
    for (int i = 0; i < 3; i++) k_aim((int)frame++);
    const Band &b = bands[((frame - 1) & 3) * BANDS + (first & 127)];
    double worst = 0;
    for (int t = 0; t < TRIES; t++) { double off = fabs(field(b, at[t], 0) - before[t]) / exp2(c - unit); if (off > worst) worst = off; hits += off > 0.001; }
    bool good = worst < 0.001 && b.hand[1] == pieces;
    bad += !good;
    printf("%-34s %s  worst %.5f of the way, %d of %d places, band %d and %d, pieces %u and %u\n", what, good ? "right" : "WRONG", worst, hits, TRIES, first, k_first_band(), pieces, b.hand[1]);
}
int main() {
    setvbuf(stdout, NULL, _IOLBF, 0);
    k_begin_again();
    double u[3] = { 0.3, 0.8, 0.52 }, l = sqrt(u[0] * u[0] + u[1] * u[1] + u[2] * u[2]), R = 1945600000.0;
    for (double &x : u) x /= l;
    k_eye_put(u[0] * R, u[1] * R, u[2] * R);
    k_eye_up(1.7 * 2048, 0);
    k_mark(MARK_BODY, -1, 0, 0, 0, 0);
    int count = k_aim(0);
    printf("eye %.3f m above the ball, %.3f m above the ground, first band %d of %d\n", (exp2(k_log_far(MARK_PLANET)) - R) / 2048, exp2(k_log_clear()) / 2048, k_first_band(), count);
    check("standing", 400, 9);
    k_eye_up(3e8, 0); check("300 km high", 100, 2);
    k_eye_toward(MARK_BODY, 1);
    for (int go = 0; go < 5; go++) {                                      // closer and closer to a place on the ground
        static const int deep[5] = { 20, 60, 200, 700, 1500 };
        closer(deep[go]);
        char name[64]; snprintf(name, sizeof name, "2^-%d units close", deep[go]);
        check(name, 200, go ? 11 : 9);
        k_eye_keep(-deep[go] - 0.5, -deep[go] + 0.5);
        if (go > 1) zoom(5, -1 / 36.0);
    }
    k_eye_toward(MARK_BODY, 1);
    // A hole, a hill beside it, and into the hole
    k_aim((int)frame++);
    Vec3 a = k_away();
    double c = exp2(k_log_clear());
    k_mark(MARK_HAND, -1, -a.x * c, -a.y * c, -a.z * c, 0);
    k_stroke(OP_CARVE, 36);                                              // 512 units
    for (int i = 1; i < 20; i++) { k_mark(MARK_HAND, -1, -a.x * c + 170 * i, -a.y * c, -a.z * c + 40 * i, 0); k_stroke_on(); }
    k_mark(MARK_HAND, -1, -a.x * c + 900, -a.y * c, -a.z * c + 900, 0);
    k_stroke(OP_ADD, 38);
    check("over a hole and a hill", 600, 4);
    k_mark(MARK_PIVOT, -1, -a.x * (c + 300), -a.y * (c + 300), -a.z * (c + 300), 0);
    k_eye_toward(MARK_PIVOT, 1);
    check("inside the hole", 400, 5);
    for (int go = 0; go < 4; go++) {
        static const int deep[4] = { 6, 20, 90, 300 };
        closer(deep[go]);
        char name[64]; snprintf(name, sizeof name, "its wall, 2^-%d units close", deep[go]);
        check(name, 200, 9);
    }
    keeping("kept, very deep", 3, 20);
    k_eye_toward(MARK_BODY, 1); k_aim((int)frame++);
    keeping("kept, a building", 300, 25);
    and_back("written, and still there", 0); and_back("a little in and back", 3); and_back("far in and back", 40);
    k_eye_toward(MARK_SUN, 0.99); check("near the sun", 100, 1);
    k_eye_go(1, 0.5, 0.2, 100); k_aim((int)frame++);
    printf("2^100 units away: first band %d, clear 2^%.1f, sun 2^%.1f\n", k_first_band(), k_log_clear(), k_log_far(MARK_SUN));
    return bad != 0;
}
