// Tests of native/big.h, native/world.cpp and native/file.cpp alone, without a graphics chip. tests/run.py numbers builds and starts it; it takes some seconds.
#include "../native/world.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <random>
#include <vector>

extern "C" {
void k_place_on_ball(int32_t i, const double up[3], double high);
void k_place_copy(int32_t to, int32_t from);
void k_place_move(int32_t i, const double v[3]);
void k_place_set_unit(int32_t i, int32_t U);
void k_place_between(int32_t from, int32_t to, double out[3]);
void k_place_planet(int32_t i, double out[6]);
double k_place_above(int32_t i, double away[3]);
void k_place_table(int32_t eye);
void k_piece_add(int32_t from, int32_t to, int32_t size, bool add, bool starts);
void k_pieces_clear(void);
int64_t k_pieces(void);
}
static std::vector<char> memory[32];
void *gpu_shared(int32_t at, int64_t *size) {
    if (memory[at].empty()) memory[at].resize(8 << 20);
    *size = (int64_t)memory[at].size();
    return memory[at].data();
}
static int wrong;
static void check(bool fine, const char *what, double a = 0, double b = 0) { if (!fine) { wrong++; if (wrong < 20) printf("WRONG: %s (%g, %g)\n", what, a, b); } }

static std::mt19937_64 dice(7);
static __int128 some(int bits) { __int128 v = (__int128)(((unsigned __int128)dice() << 64) | dice()); return v >> (128 - bits); }
static Big big(__int128 v) { return Big::whole((int64_t)(v >> 40)).times2(40) + Big::whole((int64_t)((unsigned __int128)v & ((1ull << 40) - 1))); }
static bool same(const Big &b, __int128 v) { return b.bits(0) == (uint64_t)v && b.bits(64) == (uint64_t)(v >> 64); }

static void numbers() {
    for (int i = 0; i < 20000; i++) {
        __int128 a = some(20 + (int)(dice() % 80)), b = some(20 + (int)(dice() % 80));
        Big A = big(a), B = big(b);
        int k = (int)(dice() % 60), e = (int)(dice() % 900) - 450;
        check(same(A + B, a + b) && same(A - B, a - b), "sum");
        check(same(big(a >> 40) * big(b >> 40), (a >> 40) * (b >> 40)), "product");
        check(same(A.cut(k), (a >> k) * ((__int128)1 << k)) && (uint64_t)(a >> k) == A.bits(k) && same(A.times2(-k).times2(k), a), "moving digits");
        check(std::fabs(A.times2(e).num(e) - (double)a) <= std::fabs((double)a) * 1e-15, "as a double", (double)a, A.times2(e).num(e));
        check(Big::of((double)a / 3, e).num(e) == (double)a / 3, "from a double");
        Big far = B.times2(300);
        check(std::fabs((A.times2(-700) + far - far).num(-700) - (double)a) <= std::fabs((double)a) * 1e-15, "small beside large");
    }
}

// The height above the ground must not depend on the way one came, also where a double has far too few digits.
static void places() {
    const double up[3] = { 0.3000, 0.8000, 0.5196 };
    double l = std::sqrt(up[0] * up[0] + up[1] * up[1] + up[2] * up[2]), u[3] = { up[0] / l, up[1] / l, up[2] / l }, p[6], q[6], d[3];
    k_place_on_ball(70, u, 0);
    k_place_planet(70, p);
    printf("the ground is %.3f m above the smooth ball\n", -p[5] / 2048);
    for (int U = 0; U >= -900; U -= U > -60 ? 2 : 50) {             // go down until the eye is 4096 units above the ground, always finer
        k_place_set_unit(70, U);
        double grows = 1, moved = 0, was = 0;                       // how fast the height changes on the way
        for (int i = 0; i < 100; i++) {
            k_place_planet(70, p);
            if (std::fabs(4096 - p[5]) < 0.01) break;
            if (moved != 0 && (p[5] - was) / moved > 0.1) grows = (p[5] - was) / moved;
            moved = (4096 - p[5]) / grows; was = p[5];
            double v[3] = { u[0] * moved, u[1] * moved, u[2] * moved };
            k_place_move(70, v);
        }
        check(std::fabs(p[5] - 4096) < 0.02, "coming down to the ground", U, p[5]);
        // The same place, reached from another one: the exact part comes from another anchor.
        for (double far : { 3e4, 2e5, 5e6 }) {
            double v[3] = { far, -far * 0.3, far * 0.7 }, back[3] = { -v[0], -v[1], -v[2] };
            k_place_copy(71, 70); k_place_move(71, v); k_place_planet(71, q); k_place_move(71, back); k_place_planet(71, q);
            check(std::fabs(q[5] - p[5]) < 0.05, "the same place, another way", U, q[5] - p[5]);
            // and how it changes on a short way is how it leans
            double step[3] = { 40, 25, -30 }, a[3], b[3];
            double here = k_place_above(71, a);
            k_place_move(71, step);
            double there = k_place_above(71, b), lean = 0;
            for (int k = 0; k < 3; k++) lean += step[k] * (a[k] + b[k]) / 2;
            check(std::fabs(there - here) < 120 && std::fabs(there - here - lean) < 60, "a short way", there - here, lean);
        }
        k_place_between(70, 71, d);
        check(std::fabs(d[0] - 40) < 0.01 && std::fabs(d[1] - 25) < 0.01, "between two places", d[0], d[1]);
    }
}

// A carved ball: its surface must be where it is, at any depth of zoom.
static void strokes() {
    const double up[3] = { 0.29997, 0.80012, 0.51944 };
    double l = std::sqrt(up[0] * up[0] + up[1] * up[1] + up[2] * up[2]), u[3] = { up[0] / l, up[1] / l, up[2] / l }, p[6], a[3], b[3];
    k_place_on_ball(72, u, 0);
    k_place_planet(72, p);
    double down[3] = { -u[0] * p[5], -u[1] * p[5], -u[2] * p[5] };
    k_place_move(72, down);
    int size = 56;                                                  // 2^14 units: 8 m
    k_place_copy(73, 72);
    double side[3] = { 30000, 1000, -8000 };
    k_place_move(73, side);
    k_piece_add(72, 73, size, false, true);
    k_place_table(3);
    k_place_copy(3, 72); k_place_table(3);
    double at = k_place_above(3, a);
    check(at > 14000, "the middle of a hole is empty", at);
    for (int U = 0; U >= -400; U -= U > -60 ? 2 : 40) {             // to the bottom of the hole, always finer
        k_place_set_unit(3, U);
        double off = 0;
        for (int i = 0; i < 200; i++) {
            k_place_table(3);
            off = k_place_above(3, a);
            if (std::fabs(off - 4096) < 0.5) break;
            double v[3] = { -a[0] * (off - 4096) * 0.9, -a[1] * (off - 4096) * 0.9, -a[2] * (off - 4096) * 0.9 };
            k_place_move(3, v);
        }
        check(std::fabs(off - 4096) < 1, "coming to the wall of a hole", U, off);
        k_place_copy(4, 3);
        double v[3] = { 4e5, 3e5, -2e5 }, w[3] = { -4e5, -3e5, 2e5 };
        k_place_move(4, v); k_place_table(4); k_place_move(4, w); k_place_table(4);
        double again = k_place_above(4, b);
        check(std::fabs(again - off) < 0.2, "the same wall, another way", U, again - off);
    }
}

int main() {
    numbers();
    places();
    strokes();
    if (wrong) printf("%d WRONG\n", wrong); else puts("numbers, places and strokes are right");
    return wrong != 0;
}
