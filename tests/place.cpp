// Tests of native/place.cpp without a graphics chip: long numbers, and the ground far below anything a usual number can hold. tests/run.py places
#include "../native/place.cpp"
#include <initializer_list>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>
extern "C" void k_write(int32_t, int64_t, Bytes) {}
struct V { double v[3]; V(double a, double b, double c) : v{ a, b, c } {} operator const double *() const { return v; } };
static int wrong;
#define CHECK(c, ...) do { if (!(c)) { wrong++; printf("WRONG " __VA_ARGS__); printf("  (%s)\n", #c); } } while (0)
static double now(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return (double)t.tv_sec + 1e-9 * (double)t.tv_nsec; }

// Down to the nearest stone, exact to 2^low units, with new anchors on the way.
static void down_to(int spot, int from, int low) {
    for (int e = from; ; e -= 6) {
        if (e < low) e = low;
        for (int go = 0; go < 200; go++) {
            k_anchor(spot, e - 10);
            double n[3], f = k_field(spot, n), l = sqrt(n[0] * n[0] + n[1] * n[1] + n[2] * n[2]);
            if (fabs(f) < 100) break;
            if (go % 20 == 19) { k_spot_add(spot, V{ 700.0 * go, -900.0 * go, 400.0 * go }, e - 10); continue; }        // caught in a hollow, where no way leads down: a little to the side
            k_spot_add(spot, V{ -n[0] / l * f * 0.7, -n[1] / l * f * 0.7, -n[2] / l * f * 0.7 }, e - 10);
        }
        if (e == low) return;
    }
}
static void to_ground(int spot, const double *up, int low) {
    k_spot_planet(spot);
    k_spot_add(spot, V{ up[0] * planet.radius, up[1] * planet.radius, up[2] * planet.radius }, 0);
    down_to(spot, 22, low);
}

// The same place seen from two anchors must be equally far from the ground, at every depth. This is what makes a zoom without an end stay in one piece.
static void on_the_ground(const double *up, int low) {
    double t = now();
    to_ground(0, up, low);
    double took = now() - t;
    k_spot_copy(1, 0); k_spot_copy(2, 0);
    k_spot_add(1, V{ 3000, 500, -1000 }, low); k_spot_add(2, V{ -900, 2500, 1700 }, low);        // around the ground
    double probe[3] = { 2100, 900, 700 }, n1[3], n2[3];
    k_spot_copy(3, 0); k_spot_add(3, probe, low);
    k_anchor(1, low); double one = k_field(3, n1);
    t = now(); for (int i = 0; i < 20; i++) k_anchor(2, low); double each = (now() - t) / 20;
    double two = k_field(3, n2);
    printf("2^%d units: %.6f and %.6f units from the ground; lean %.5f %.5f; found in %.1f ms, an anchor takes %.3f ms\n", low, one, two, n1[0], n2[0], took * 1e3, each * 1e3);
    CHECK(fabs(one - two) < 0.3 && fabs(n1[0] - n2[0]) < 1e-3, "two anchors do not agree at 2^%d", low);
}
// Carve a groove, and look at its wall from far too close, from two anchors.
static void in_a_groove(const double *up, int low) {
    k_strokes_forget();
    to_ground(0, up, -8);
    k_stroke_begin(0, 37, 8, 0);                                                     // radius 5 * 2^9 units, about a metre
    k_stroke_point(0, 0, 0, false); k_stroke_point(12, 5, 3, false); k_stroke_point(20, -4, 1, false);
    k_spot_copy(4, 0);
    k_spot_add(4, V{ up[0] * -1900, up[1] * -1900, up[2] * -1900 }, 0);              // near its bottom, and from there down to the wall
    down_to(4, 10, low);
    k_spot_copy(1, 4); k_spot_copy(2, 4); k_spot_copy(3, 4);
    k_spot_add(1, V{ 3000, 500, -1000 }, low); k_spot_add(2, V{ -900, 2500, 1700 }, low); k_spot_add(3, V{ 2100, 900, 700 }, low);
    double n1[3], n2[3];
    int w1, w2;
    k_anchor(1, low); double x1[3]; k_spot_between(3, 1, low, x1); double one = field(x1, 1, 1 << 30, n1, &w1);
    k_anchor(2, low); double x2[3]; k_spot_between(3, 2, low, x2); double two = field(x2, 1, 1 << 30, n2, &w2);
    printf("wall of a groove, 2^%d units: %.6f and %.6f units away; piece %d %d; lean %.5f %.5f\n", low, one, two, w1, w2, n1[0], n2[0]);
    CHECK(fabs(one - two) < 0.3 && w1 == w2 && w1 >= 2, "two anchors do not agree on a stroke at 2^%d", low);
    k_strokes_forget();
}

// Without a word: numbers, waves and speed. With one: a depth, for example -300. So several can run side by side.
int main(int n, char **args) {
    // numbers
    Long x, y, z;
    memset(&x, 0, sizeof x); memset(&y, 0, sizeof y);
    add_double(x, 1234.5678, 0); add_double(y, -0.001234, 0);
    CHECK(fabs(to_double(x, 0) - 1234.5678) < 1e-12, "to_double");
    CHECK(fabs(to_double(y, 0) + 0.001234) < 1e-18, "to_double below zero");
    times(z, x, y, 0);
    CHECK(fabs(to_double(z, 0) - 1234.5678 * 0.001234) < 1e-14, "times %g", to_double(z, 0));
    z = y; times_small(z, -7); CHECK(fabs(to_double(z, 0) - 0.008638) < 1e-17, "times_small");
    part_of(z, 7); CHECK(fabs(to_double(z, 0) - 0.001234) < 1e-17, "part_of");
    shift(z, -300); CHECK(fabs(to_double(z, -300) - 0.001234) < 1e-17, "shift");
    z = x; add_double(z, 1.0, -3000); sub(z, x); CHECK(to_double(z, -3000) == 1.0, "a tiny step beside a large number");
    CHECK(bits(x, 0) == 1234 && bits(y, 0) == 0xffffffffu, "bits");

    k_rule_sun(1.496e11 * 0.6, 1.496e11 * 0.8, 0);
    // The exact wave against the smooth one. They differ by a millionth of a millionth.
    double up[3] = { 0.3 / 1.0008, 0.8 / 1.0008, 0.52 / 1.0008 };
    double len = sqrt(up[0] * up[0] + up[1] * up[1] + up[2] * up[2]);
    for (double &u : up) u /= len;
    if (n > 1) {
        on_the_ground(up, atoi(args[1]));
        in_a_groove(up, atoi(args[1]));
        return wrong != 0;
    }
    to_ground(0, up, -8);
    k_anchor(0, -8);
    printf("on the ground, off by %g units\n", ldexp(a.planet_z, -8));
    for (int i = 2; i <= a.waves; i++) {
        double s[3] = { 0, 0, 0 }, o[3] = { 0, 0, 0 }, v = wave_near(i, o, s), w = (a.sum[i + 1] - a.sum[i]);
        CHECK(fabs(v - w) < ldexp(1e-11, i) + 1e-3 && fabs(s[0] - (a.lean[i + 1][0] - a.lean[i][0])) < 1e-5, "wave %d: %.12g %.12g, slope %g %g", i, v, w, s[0], a.lean[i + 1][0] - a.lean[i][0]);
    }
    // A stroke through the bits and back, as in the file
    k_spot_clear(5);
    for (int x2 = 0; x2 < 3; x2++) for (int b = -200; b < 40; b += 32) k_spot_put(5, x2, b, k_spot_bits(0, x2, b), false);
    double d[3]; k_spot_between(5, 0, -190, d);
    CHECK(fabs(d[0]) < 1 && fabs(d[1]) < 1 && fabs(d[2]) < 1, "bits: %g %g %g", d[0], d[1], d[2]);
    // speed of a ray, and of many strokes
    k_strokes_forget();
    to_ground(0, up, -8); k_spot_copy(1, 0); k_spot_add(1, V{ up[0] * 3400, up[1] * 3400, up[2] * 3400 }, 0);
    for (int s = 0; s < 2000; s++) {
        k_spot_copy(6, 0); k_spot_add(6, V{ (s * 7919ll % 4001 - 2000) * 20.0, (s * 104729ll % 4001 - 2000) * 20.0, (s * 1299709ll % 4001 - 2000) * 20.0 }, 0);
        k_stroke_begin(s & 1, 24, 5, 6);
        for (int p = 0; p < 6; p++) k_stroke_point(p * 5, p * p, -p, false);
    }
    double t = now(); k_anchor(1, 0); double with = now() - t;
    t = now(); k_rule_send(); double sent = now() - t;
    double ray[3] = { -up[0] * 0.6 + up[1] * 0.8, -up[1] * 0.6 - up[0] * 0.8, -up[2] * 0.6 };
    for (int i = 0; i < 300; i++) {                                                  // with and without the boxes around many pieces: exactly the same
        double p[3] = { (i * 7919ll % 4001 - 2000) * 25.0, (i * 104729ll % 4001 - 2000) * 25.0, (i * 1299709ll % 4001 - 2000) * 25.0 }, n1[3], n2[3];
        double one = k_field_at(p, 1, n1);
        int levels = box_levels; box_levels = 0;
        double two = k_field_at(p, 1, n2);
        box_levels = levels;
        CHECK(one == two && n1[0] == n2[0], "boxes: %g and %g", one, two);
    }
    // Strokes that come while the eye stands still, some of them taken back again, several at once. It must be as if all of them had been there when the anchor was made.
    int all_pieces = bit_count;
    k_strokes_forget(); k_anchor(1, 0);
    for (int s = 0; s < 400; s++) {
        k_spot_copy(6, 0); k_spot_add(6, V{ (s * 7919ll % 401 - 200) * 20.0, (s * 104729ll % 401 - 200) * 20.0, (s * 1299709ll % 401 - 200) * 20.0 }, 0);
        k_stroke_begin(s & 1, 24, 5, 6);
        for (int p = 0; p < 1 + s % 6; p++) { k_stroke_point(p * 5, p * p, -p, false); if (p) k_stroke_point(p * 5 + 1, p * p, -p, true); }
        for (int p = 0; s % 7 == 3 && p < 8; p++) k_stroke_take();
        if (s % 5 < 2) continue;
        k_anchor_strokes();
        double p[3] = { (s * 7919ll % 401 - 200) * 25.0, (s * 104729ll % 401 - 200) * 25.0, (s * 1299709ll % 401 - 200) * 25.0 }, n1[3], n2[3];
        for (int go = 0; go < 2; go++) {
            double one = k_field_at(p, 1, n1);
            int levels = box_levels; box_levels = 0;
            double two = k_field_at(p, 1, n2);
            box_levels = levels;
            CHECK(near_count == bit_count && one == two, "boxes of new strokes, stroke %d: %g and %g", s, one, two);
            if (s % 11) break;
            static Piece old[4000];
            memcpy(old, near_pieces, sizeof(Piece) * (size_t)near_count);
            if (!go) place_pieces(false);
            for (int i = 0; i < near_count; i++) CHECK(old[i].z == near_pieces[i].z && old[i].hi == near_pieces[i].hi && old[i].n[0] == near_pieces[i].n[0], "new strokes: piece %d of %d after stroke %d", i, near_count, s);
        }
    }
    // From very far away the planet is a ball without a detail.
    k_strokes_forget();
    for (int e = 40; e <= 300; e += 20) {
        k_spot_planet(7); k_spot_add(7, V{ 0.6, -0.48, 0.64 }, e);
        k_anchor(7, e - 13);
        double n1[3], f = k_field(7, n1), l = sqrt(n1[0] * n1[0] + n1[1] * n1[1] + n1[2] * n1[2]), want = ldexp(1, 13) - ldexp(planet.radius, 13 - e);
        CHECK(fabs(f / want - 1) < 1e-3 && fabs(n1[0] / l - 0.6) < 1e-3 && fabs(n1[1] / l + 0.48) < 1e-3, "from 2^%d units away: %g and not %g, %g %g", e, f, want, n1[0] / l, n1[1] / l);
    }
    // Many strokes again, as before.
    for (int s = 0; s < 2000; s++) {
        k_spot_copy(6, 0); k_spot_add(6, V{ (s * 7919ll % 4001 - 2000) * 20.0, (s * 104729ll % 4001 - 2000) * 20.0, (s * 1299709ll % 4001 - 2000) * 20.0 }, 0);
        k_stroke_begin(s & 1, 24, 5, 6);
        for (int p = 0; p < 6; p++) k_stroke_point(p * 5, p * p, -p, false);
    }
    k_anchor(1, 0);
    CHECK(bit_count == all_pieces, "pieces: %d and not %d", bit_count, all_pieces);
    t = now(); double hit = 0; for (int i = 0; i < 20; i++) hit = k_trace(1, ray, 0.0008, 1e9, 1 << 30); double traced = (now() - t) / 20;
    printf("%d pieces: anchor %.2f ms, to the chip %.2f ms; a ray %.3f ms, %g units\n", bit_count, with * 1e3, sent * 1e3, traced * 1e3, hit);
    printf(wrong ? "%d WRONG\n" : "all right\n", wrong);
    return wrong != 0;
}
