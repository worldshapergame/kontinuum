// Tests of native/big.h, native/world.cpp and native/file.cpp alone, without a graphics chip. tests/run.py numbers builds and starts it; it takes some seconds.
#include "../native/world.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <ctime>
#include <random>
#include <string>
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
struct Text { const uint8_t *data; int64_t len; };
int32_t k_kosmos_open(Text path, double look[9]);
void k_kosmos_look(const double look[9]);
void k_kosmos_save(void);
void k_kosmos_saved(void);
int64_t k_kosmos_size(void);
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

// Many strokes: leaving out the blocks that are far away must change nothing.
namespace world { extern bool look_at_all; }
using world::look_at_all;
static void many_strokes() {
    k_pieces_clear();
    const double u[3] = { 0.6, 0.64, 0.48 };
    double p[6];
    k_place_on_ball(72, u, 0); k_place_planet(72, p);
    double down[3] = { -u[0] * p[5], -u[1] * p[5], -u[2] * p[5] };
    k_place_move(72, down);
    std::uniform_real_distribution<double> d(-1, 1);
    for (int stroke = 0; stroke < 300; stroke++) {
        k_place_copy(73, 72);
        double wide = stroke % 3 ? 9000 : 90000, v[3] = { d(dice) * wide, d(dice) * wide, d(dice) * wide };
        k_place_move(73, v);
        int size = 32 + (int)(dice() % 20);                         // 2^8 to 2^13 units
        for (int i = 0; i < 12; i++) {
            k_place_copy(74, 73);
            double w[3] = { d(dice) * 1500, d(dice) * 1500, d(dice) * 1500 };
            k_place_move(74, w);
            k_piece_add(73, 74, size, stroke % 4 == 0, i == 0);
            k_place_copy(73, 74);
        }
    }
    int inside = 0;
    for (int i = 0; i < 3000; i++) {
        double wide = i % 2 ? 12000 : 90000, v[3] = { d(dice) * wide, d(dice) * wide, d(dice) * wide }, a[3], b[3];
        k_place_copy(5, 72); k_place_move(5, v);
        k_place_set_unit(5, (int)(dice() % 12) - 8);
        k_place_table(5);
        double quick = k_place_above(5, a);
        look_at_all = true; double slow = k_place_above(5, b); look_at_all = false;
        inside += slow < 0;
        check(quick == slow && a[0] == b[0] && a[1] == b[1] && a[2] == b[2], "many strokes, quick and slow", quick, slow);
    }
    printf("%d pieces: 3000 places, %d of them inside of the stone, the same with and without far blocks\n", (int)k_pieces(), inside);
    timespec from, to;
    double t[2];
    for (int all = 0; all < 2; all++) {
        look_at_all = all; clock_gettime(CLOCK_MONOTONIC, &from);
        double a[3];
        for (int i = 0; i < 300; i++) { k_place_set_unit(5, i % 2); k_place_above(5, a); }
        clock_gettime(CLOCK_MONOTONIC, &to);
        t[all] = ((to.tv_sec - from.tv_sec) * 1e3 + (to.tv_nsec - from.tv_nsec) * 1e-6) / 300;
    }
    look_at_all = false;
    printf("asking for the nearest stone: %.4f ms, piece by piece %.4f ms\n", t[0], t[1]);
    k_pieces_clear();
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

// Strokes like those of a hand, at every size, into a file and back: every digit must be the same.
static void files(const char *folder) {
    std::string path = std::string(folder) + "/test.kosmos";
    remove(path.c_str());
    Text name = { (const uint8_t *)path.data(), (int64_t)path.size() };
    double look[9] = { 0.1, 0.2, 0.3, -0.4, 0.5, -0.6, 0.7, 0.8, 0.9 }, got[9];
    check(k_kosmos_open(name, look) == 0, "a new kosmos");
    const double up[3] = { 0.29997, 0.80012, 0.51944 };
    double l = std::sqrt(up[0] * up[0] + up[1] * up[1] + up[2] * up[2]), u[3] = { up[0] / l, up[1] / l, up[2] / l };
    std::vector<int64_t> sizes;
    int strokes = 0, points = 0;
    for (int U : { 0, 0, 0, 0, -10, -10, -40, -200, 16 }) for (int stroke = 0; stroke < 12; stroke++) {
        strokes++;
        k_place_on_ball(80, u, 270000);
        k_place_set_unit(80, U);
        std::uniform_real_distribution<double> d(-1, 1);
        double at[3] = { d(dice) * 9000, d(dice) * 9000, d(dice) * 9000 }, way[3] = { d(dice), d(dice), d(dice) };
        k_place_move(80, at);
        int size = 4 * U + 32 + (int)(dice() % 8);                  // 2^8 to 2^10 of its units
        double r = std::pow(2.0, size / 4.0 - U);
        for (int i = 0; i < 40; i++) {                              // it bends slowly and trembles a little
            points++;
            k_place_copy(81, 80);
            double v[3];
            for (int k = 0; k < 3; k++) { way[k] += d(dice) * 0.25; v[k] = (way[k] * 0.4 + d(dice) * 0.03) * r; }
            k_place_move(80, v);
            k_piece_add(i ? 81 : 80, 80, size, stroke % 3 == 0, i == 0);
        }
        k_kosmos_look(look);
        k_kosmos_save();
        k_kosmos_saved();
        sizes.push_back(k_kosmos_size());
    }
    std::vector<world::Piece> was;
    for (size_t i = 0; i < world::pieces(); i++) was.push_back(world::piece(i));
    check(k_kosmos_open(name, got) == 1, "opening it again");
    check(world::pieces() == was.size(), "as many pieces", (double)world::pieces(), (double)was.size());
    for (size_t i = 0; i < std::min(was.size(), world::pieces()); i++) {
        world::Piece a = was[i], b = world::piece(i);
        bool fine = a.size == b.size && a.add == b.add && a.starts == b.starts;
        for (int k = 0; k < 3; k++) fine = fine && (a.a.x[k] - b.a.x[k]).zero() && (a.b.x[k] - b.b.x[k]).zero();
        check(fine, "the same piece", (double)i);
    }
    for (int k = 0; k < 9; k++) check(std::fabs(look[k] - got[k]) < 1e-4, "the same view");
    printf("the file: %d strokes with %d points are %d pieces and %d bytes: %.1f for each stroke. The first stroke alone: %d bytes\n", strokes, points, (int)was.size(), (int)sizes.back(), (double)(sizes.back() - sizes[0]) / (strokes - 1), (int)sizes[0]);
    // A damaged file must not be taken for a good one, and must not be written over.
    FILE *f = fopen(path.c_str(), "r+b");
    fseek(f, 700, SEEK_SET); int c = fgetc(f); fseek(f, 700, SEEK_SET); fputc(c ^ 4, f); fclose(f);
    check(k_kosmos_open(name, got) == -1, "a damaged file");
    k_kosmos_save(); k_kosmos_saved();
    f = fopen(path.c_str(), "rb"); fseek(f, 700, SEEK_SET); check(fgetc(f) == (c ^ 4), "the damaged file is still there"); fclose(f);
    // And what was made after that must still be there the next time: it is in the file beside it.
    k_piece_add(80, 80, 40, 1, 1); k_kosmos_save(); k_kosmos_saved();
    check(k_kosmos_open(name, got) == 1 && world::pieces() == 1, "the kosmos beside the damaged one", (double)world::pieces(), 1);
    remove(path.c_str()); remove((path + ".beside").c_str());
}

int main(int n, char **args) {
    numbers();
    places();
    strokes();
    many_strokes();
    files(n > 1 ? args[1] : ".");
    if (wrong) printf("%d WRONG\n", wrong); else puts("numbers, places, strokes and files are right");
    return wrong != 0;
}
