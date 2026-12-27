// Stage 1, without a graphics chip: long numbers, the rule, strokes, and the file. tests/run.py numbers starts it. Gives back how many things were wrong.
#include "../native/stone.hpp"
#include <stdio.h>
#include <stdlib.h>
#include <sys/stat.h>
#include <time.h>

uint8_t *gpu_memory(int32_t) { static uint8_t *m = (uint8_t *)calloc(1, 4 << 20); return m; }
extern "C" {
double k_deep_look(int32_t, int32_t, const Vec *, const Vec *, const Vec *, double);
double k_deep_number(int32_t, int32_t);
void k_place_go(int32_t, const Vec *); void k_place_copy(int32_t, int32_t); void k_place_start(int32_t); void k_place_on_ground(int32_t, double);
double k_field(int32_t, Vec *); double k_ray(const Vec *, double, bool, int32_t, Vec *);
void k_stroke_begin(bool, int32_t, double); int32_t k_stroke_go(int32_t); double k_stroke_radius(void);
void k_kosmos_new(uint32_t); int32_t k_kosmos_load(void); int32_t k_kosmos_save(bool); int32_t k_kosmos_pack(void); double k_kosmos_number(int32_t); void k_kosmos_set_view(int32_t, double); double k_kosmos_view(int32_t);
}
extern char kosmos_path[512];
static int wrong;
static void must(bool fine, const char *what, double a = 0, double b = 0) { printf("%s %s", fine ? "right" : "WRONG", what); if (a || b) printf(" (%.6g, %.6g)", a, b); printf("\n"); wrong += !fine; }
static double seconds() { timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return (double)t.tv_sec + (double)t.tv_nsec * 1e-9; }

int main() {
    // Long numbers: what goes in comes out, at both ends.
    double worst = 0;
    for (int e = -260; e < 34; e += 7) { const double v = 1.2345678901234567 * pow(10, e); worst = fmax(worst, fabs(real(big(v, METRE), METRE) / v - 1)); worst = fmax(worst, fabs(real(big(-v, METRE), METRE) / -v - 1)); }
    must(worst < 1e-11, "a length from 10^-260 to 10^33 m comes out as it went in", worst);
    const Big huge = big(1e33, METRE), tiny = big(1e-260, METRE);
    must(fabs(real((huge + tiny) - huge, METRE) / 1e-260 - 1) < 1e-11, "10^33 m + 10^-260 m - 10^33 m = 10^-260 m");

    snprintf(kosmos_path, sizeof kosmos_path, "test.kosmos");
    remove(kosmos_path); remove("test.kosmos.before");
    k_kosmos_new(7);
    must(k_kosmos_load() == 0, "no file: nothing to load");
    k_place_start(EYE);
    k_place_on_ground(EYE, 1.7);
    Vec n, up = { 0.3, 0.8, 0.52 };
    const Vec down = up * (-1 / size_of(up)), right = { 1, 0, 0 }, back = { 0, 0, 1 };
    must(fabs(k_field(EYE, &n) - 1.7) < 0.01, "the eye stands 1.7 m above the stone", k_field(EYE, &n));

    // The field changes as its slope says, and it is the same from near and from far.
    const double t = k_ray(&down, 1.7, false, FOCUS, &n);
    must(t > 0.8 && t < 2.6, "a ray straight down meets the stone", t);
    double was = 1.7;
    int misses = 0;
    for (int i = 0; i < 230 && was > 1e-240; i++) {                // into the depth: always a tenth of the way is left, as the fingers do it
        k_field(EYE, &n);
        const Vec way = n * (-1 / size_of(n));
        const double far = k_ray(&way, was, false, FOCUS, &n);
        if (!(far > 0)) { misses++; const Vec back_out = way * (-0.3 * was); k_place_go(EYE, &back_out); was *= 1.3; continue; }
        const Vec by = way * (0.9 * far);
        k_place_go(EYE, &by);
        was = 0.1 * far;
    }
    must(misses < 12, "rays into the depth that met nothing", misses);
    must(was < 1e-150, "so deep the zoom goes, metres above the stone", was);
    const double from = seconds();
    for (int i = 0; i < 20; i++) k_deep_look(16 + i, i & 3, &right, &up, &back, 0.001);
    printf("      there the processor needs %.3f ms for a picture\n", (seconds() - from) * 50);

    // Strokes.
    k_place_start(EYE);
    k_place_on_ground(EYE, 1.7);
    k_place_copy(HAND, EYE);
    const double hit = k_ray(&down, 1.7, false, HAND, &n);
    must(hit > 0, "the hand finds the stone", hit);
    k_stroke_begin(true, HAND, 0.1);
    const double deeper = k_ray(&down, hit, false, FOCUS, &n);
    must(fabs(deeper - hit - 0.1) < 0.03, "a carved ball of 10 cm: the stone is 10 cm deeper", hit, deeper);
    const double same = k_ray(&down, hit, true, FOCUS, &n);
    must(fabs(same - hit) < 0.004, "without the newest stroke it is where it was", hit, same);
    int more = 0;
    for (int i = 0; i < 40; i++) { const Vec by = { 0.03, 0, 0.001 * i }; k_place_go(HAND, &by); more += k_stroke_go(HAND) == 1; }
    must(more >= 15 && more <= 30, "a hand that moves on gives new points", more);
    const double r = 1e-30;
    const Vec by = down * -r;
    k_place_copy(HAND, FOCUS); k_place_go(HAND, &by);
    k_stroke_begin(false, HAND, r);                                // a grain of stone, 10^-30 m large
    k_place_copy(EYE, HAND);
    must(fabs(k_field(EYE, &n) / r + 0.5) < 0.2, "a ball of 10^-30 m, added: its middle is stone", k_field(EYE, &n) / r);

    // The file: everything comes back to the last bit.
    for (int s = 0; s < 60; s++) {
        k_place_copy(HAND, FOCUS);
        const Vec go = { 0.37 * (s % 9), 0.11 * (s % 5), 0.29 * (s % 7) };
        k_place_go(HAND, &go);
        k_stroke_begin(s & 1, HAND, 0.04 + 0.01 * (s % 6));
        for (int i = 0; i < 25; i++) { const Vec step = { 0.02 * cos(i * 0.2 + s), 0.004 * sin(i), 0.02 * sin(i * 0.2 + s) }; k_place_go(HAND, &step); k_stroke_go(HAND); }
    }
    for (int i = 0; i < 24; i++) k_kosmos_set_view(i, i / 7.0);
    const int bytes = k_kosmos_save(true), many = strokes.len, dots = points.len;
    List<Stroke> s0; List<Point> p0;
    for (int i = 0; i < many; i++) s0.push(strokes[i]);
    for (int i = 0; i < dots; i++) p0.push(points[i]);
    const Place eye = named[EYE];
    const double field = k_field(EYE, &n);
    k_kosmos_new(99);
    named[EYE] = { nothing(), nothing(), nothing() };
    must(k_kosmos_load() == 1, "the file is there and whole");
    bool fine = strokes.len == many && points.len == dots && seed == 7 && !memcmp(&eye, &named[EYE], sizeof eye) && k_kosmos_view(5) == 5 / 7.0;
    for (int i = 0; fine && i < many; i++) fine = strokes[i].grid == s0[i].grid && strokes[i].radius == s0[i].radius && strokes[i].carve == s0[i].carve && strokes[i].first == s0[i].first && strokes[i].count == s0[i].count;
    for (int i = 0; fine && i < dots; i++) fine = points[i].stroke == p0[i].stroke && !memcmp(&points[i].at, &p0[i].at, sizeof(Place));
    for (int i = 0, told = 0; !fine && i < dots && told < 4; i++) if (points[i].stroke != p0[i].stroke || memcmp(&points[i].at, &p0[i].at, sizeof(Place))) { told++; const Vec v = real(points[i].at - p0[i].at, strokes[p0[i].stroke].grid); printf("      point %d of stroke %d (%d), first %d, grid %d %d: off by %g %g %g steps\n", i, p0[i].stroke, points[i].stroke, s0[p0[i].stroke].first, s0[p0[i].stroke].grid, strokes[p0[i].stroke].grid, v.x, v.y, v.z); }
    if (!fine) printf("      strokes %d of %d, points %d of %d, seed %u, eye %d, view %d\n", strokes.len, many, points.len, dots, seed, !memcmp(&eye, &named[EYE], sizeof eye), k_kosmos_view(5) == 5 / 7.0);
    must(fine, "every bit came back");
    const double field_after = k_field(EYE, &n);
    must(fabs(field_after / field - 1) < 1e-4, "the stone at the eye is the same, but for detail that is too fine to matter from there", field, field_after - field);
    struct stat about;
    stat(kosmos_path, &about);
    must(about.st_size == bytes && k_kosmos_number(0) == bytes, "the file is as large as the app says", bytes);
    printf("      %d strokes with %d points: %d bytes, %.2f for each point\n", many, dots, bytes, (double)bytes / dots);
    must(bytes < 12000, "a few KB");

    // Damage is noticed, and the file before it helps.
    k_kosmos_save(true);
    FILE *f = fopen(kosmos_path, "r+b"); fseek(f, 100, SEEK_SET); fputc(0x55 ^ fgetc(f), f); fclose(f);
    must(k_kosmos_load() == 2 && points.len == dots, "one wrong byte: the file before it is taken");
    f = fopen("test.kosmos.before", "r+b"); fseek(f, 100, SEEK_SET); const int c = fgetc(f); fseek(f, 100, SEEK_SET); fputc(0x55 ^ c, f); fclose(f);
    must(k_kosmos_load() == -1, "both wrong: it says so");
    for (u32 i = 0; i < 3000; i++) {                               // any rubbish must not crash it
        List<uint8_t> t;
        k_kosmos_new(1); k_kosmos_pack();
        f = fopen(kosmos_path, "wb"); const char *head = "KOSMOS\1\1"; fwrite(head, 1, 8, f);
        const u32 n2 = 40 + i % 200; uint8_t junk[400]; for (u32 k = 0; k < n2; k++) junk[k] = (uint8_t)((i * 2654435761u >> (k % 24)) * (k + 1) >> 3);
        fwrite(&n2, 4, 1, f); fwrite(junk, 1, n2, f); fclose(f);
        u32 check = ~0u; { FILE *g = fopen(kosmos_path, "rb"); int b; while ((b = fgetc(g)) != EOF) { check ^= (u32)b; for (int k = 0; k < 8; k++) check = check >> 1 ^ (0xedb88320u & (0u - (check & 1))); } fclose(g); check = ~check; }
        f = fopen(kosmos_path, "ab"); fwrite(&check, 4, 1, f); fclose(f);
        k_kosmos_load();
        if (points.len) k_field(EYE, &n);
    }
    must(true, "3,000 files full of rubbish: nothing crashed");
    printf("%d wrong\n", wrong);
    return wrong != 0;
}
