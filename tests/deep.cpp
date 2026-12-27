// The processor keeps what it knows about long waves, large strokes and the way to the sun from picture to picture (native/deep.cpp). Is that the same as when all of it is
// worked out anew? And how long does it take? A finger zooms in, turns, carves and adds on the way. For tests/run.py.
#include "../native/deep.cpp"
#include <stdio.h>
#include <time.h>
static char *memory[32];
void *gpu_mapped(int at) { if (!memory[at]) memory[at] = (char *)calloc(1, (size_t)96 << 20); return memory[at]; }
void trouble(const char *, ...) {}
static double now(void) { timespec t; clock_gettime(CLOCK_THREAD_CPUTIME_ID, &t); return (double)t.tv_sec * 1e3 + (double)t.tv_nsec * 1e-6; }
static void unit(double v[3]) { double l = sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2]); for (int i = 0; i < 3; i++) v[i] /= l; }
static void forget(void) {
    for (Known &b : blocks) b.fine = false;
    above_ball.fine = false; way_is_new = true; seen_changes = -1;
    for (Side &x : sides) x.of = NULL;
}
// usage: deep <depth> <every> [seed]: down to 2^-depth units, with a stroke in every so many pictures (0: none)
int main(int argc, char **argv) {
    int depth = argc > 1 ? atoi(argv[1]) : 600, every = argc > 2 ? atoi(argv[2]) : 50;
    srand48(argc > 3 ? atoi(argv[3]) : 1);
    double up[3] = { 0.3, 0.8, 0.52 }, sun_dir[3] = { 0.67, 0.16, 0.5 }, d[3], n[3];
    unit(up); unit(sun_dir);
    k_deep_start(sun_dir, 149597870700.0 * 2048, 695700000.0 * 2048);
    k_pixel(0.00083);
    double h = RADIUS + k_ground(up[0] * RADIUS, up[1] * RADIUS, up[2] * RADIUS, up[0], up[1], up[2]) + 3400;
    k_place_local(1, up[0] * h, up[1] * h, up[2] * h);
    for (int i = 0; i < 3; i++) d[i] = 0.3 * drand48() - up[i];
    unit(d);
    int e = k_look(1), pictures = 0, wrong = 0, checked = 0, late = 0, ways = 0;
    double off = 0, off_stroke = 0, ms = 0, most = 0, off_way = 0;
    for (; e > -depth && pictures < 60000; pictures++) {
        double far = k_cast(d, 0.00083, -1, n);
        if (far <= 0) {                                                                // a hole: look down again
            for (int i = 0; i < 3; i++) d[i] = 0.5 * d[i] - 0.5 * s.planet_n[i];
            unit(d);
            if (k_cast(d, 0.00083, -1, n) <= 0) for (int i = 0; i < 3; i++) d[i] = -s.planet_n[i];
            far = k_cast(d, 0.00083, -1, n);
            if (far <= 0) {
                printf("WRONG: no stone below the eye at 2^%d after %d pictures\n", e, pictures);
                if (getenv("MORE")) {
                    for (double t = 1; t < 1e30; t *= 4) { double r[3] = { d[0] * t, d[1] * t, d[2] * t }; printf("  %.3g: %.6g\n", t, field(r, 0.0017 * t, all_of_them, many, n)); }
                    for (int m = 0; m < many; m++) printf("  %d kind %d size %.2f length %.3f v %.6g v0 %.6g 1/ih %.6g along %.4g first %d\n", m, sheets[m].kind & 3, sheets[m].size, sheets[m].length, sheets[m].v, sheets[m].v0, 1 / sheets[m].ih, sheets[m].along, sheets[m].kind >> 2);
                }
                return 1;
            }
        }
        double by[3], to[3];
        for (int i = 0; i < 3; i++) { by[i] = d[i] * far * 0.06; to[i] = d[i] * far; }
        double t0 = now();
        if (every && pictures % every == every / 2) {
            k_place_same(5, 1); k_place_go(5, to, e); k_place_same(6, 5);
            double more[3] = { far * 0.3 * (drand48() - 0.5), far * 0.3 * (drand48() - 0.5), far * 0.3 * (drand48() - 0.5) };
            k_place_go(6, more, e);
            k_stroke(1 + (int)(lrand48() % 2), log2(far * (0.02 + 0.13 * drand48())) + e, 5, 6, 0);
        }
        k_place_go(1, by, e);
        int now_e = s.e0;
        k_keep_out(1, 1100, now_e);
        e = k_look(1);
        k_scene(16 + pictures % 8);
        double took = now() - t0;
        k_cuts_done();
        ms += took; most = fmax(most, took); late += took > 4;
        if (pictures % 23 == 7) {                                                      // the same, all of it anew
            Scene *a = (Scene *)gpu_mapped(SCENES) + 16 + pictures % 8, *b = (Scene *)gpu_mapped(SCENES) + 40;
            static Near was[STROKES];
            memcpy(was, sheets, (size_t)many * sizeof *was);
            double v = s.v[0], slope = s.g[0][0];
            forget();
            k_look_fixed(1, e);
            k_scene(40);
            checked++;
            double x = fmax(fabs(s.v[0] - v) - 1e-11 * fabs(v), 0), y = fabs(a->sun_block - b->sun_block);
            off = fmax(off, fmax(x, fabs(s.g[0][0] - slope) * 100));
            if (x > 0.05) { wrong++; if (wrong < 5) printf("WRONG at 2^%d: the ground is %.4f units off\n", e, x); }
            if (y > 0.5) { ways++; off_way = fmax(off_way, y); }
            for (int m = 0; m < many; m++) {
                double z = fabs(was[m].v0 - sheets[m].v0);
                if (fabs(sheets[m].v0) > 1e6) continue;                                // its surface is not in sight
                off_stroke = fmax(off_stroke, z);
                if (z > 0.05) { wrong++; if (wrong < 5) printf("WRONG at 2^%d: stroke %d is %.4f units off\n", e, m, z); }
            }
        }
    }
    printf("down to 2^%d, %d pictures, %d strokes: %.2f ms for each, the slowest %.2f, %.2f %% over 4 ms. %d compared: ground %.4f units off, strokes %.4f, way to the sun %d times (%.1f)\n",
           e, pictures, many, ms / pictures, most, 100.0 * late / pictures, checked, off, off_stroke, ways, off_way);
    if (ways > checked / 20) { printf("WRONG: the way to the sun is not the same\n"); wrong++; }
    return wrong != 0;
}
