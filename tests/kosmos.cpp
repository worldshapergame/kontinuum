// Tests of the exact part of the kosmos (native/kosmos.cpp, native/file.cpp), without a graphics chip: places, zoom, strokes, and the file. For tests/run.py, which gives it an empty folder.
#include "../native/kosmos.h"
#include <chrono>
#include <cstdarg>
#include <string>
#include <sys/stat.h>
#include <unistd.h>
extern "C" {
void k_update(int32_t, int64_t, const void *, int64_t) {}
void k_camera(int32_t, const void *) {}
void k_kosmos_new(void); bool k_kosmos_open(const uint8_t *, int64_t); const Kosmos *k_kosmos(void); void k_kosmos_view(void);
void k_kosmos_size(int32_t, int32_t, double); void k_kosmos_move(double, double, double, double, double); void k_kosmos_tick(double); void k_kosmos_send(int32_t, double, double);
void k_kosmos_zoom(double, double, double, double, double, bool); void k_kosmos_zoomed(void); void k_kosmos_home(void); int32_t k_kosmos_brush(int32_t, double, double, double, bool);
double k_kosmos_tell(int32_t); double k_kosmos_cast(double, double); int64_t k_kosmos_lines(void);
int32_t k_file_open(Bytes); void k_file_add(void); void k_file_save(bool); void k_file_close(void); int64_t k_file_journal(void); int64_t k_file_bytes(void); bool k_file_fine(void);
}
static int wrong, asked;
static void right(bool is, const char *what, ...) {
    va_list a; va_start(a, what);
    asked++; wrong += !is;
    printf(is ? "  right: " : "  WRONG: "); vprintf(what, a); printf("\n");
    va_end(a);
}
static double now() { return std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now().time_since_epoch()).count(); }
static void stroke(double x, double y, double size, bool carve, int points = 40) {
    k_kosmos_brush(0, x, y, size, carve);
    for (int i = 0; i < points; i++) k_kosmos_brush(1, x + i * 5, y + 20 * std::sin(i * 0.15), size, carve);
    k_kosmos_brush(2, 0, 0, size, carve);
}
static bool same(const Stroke &a, const Stroke &b) {
    if (a.carve != b.carve || a.size != b.size || a.points.size() != b.points.size()) return false;
    for (size_t i = 0; i < a.points.size(); i++) for (int k = 0; k < 3; k++) if (!(a.points[i].at[k] == b.points[i].at[k])) return false;
    return true;
}
static bool same(const Kosmos &a, const Kosmos &b) {
    if (a.strokes.size() != b.strokes.size()) return false;
    for (size_t i = 0; i < a.strokes.size(); i++) if (!same(a.strokes[i], b.strokes[i])) return false;
    return true;
}
static std::vector<uint8_t> bytes_of(const char *path) { std::vector<uint8_t> v; if (FILE *f = fopen(path, "rb")) { int c; while ((c = fgetc(f)) != EOF) v.push_back((uint8_t)c); fclose(f); } return v; }
static void write_to(const char *path, const std::vector<uint8_t> &v) { FILE *f = fopen(path, "wb"); if (f) { fwrite(v.data(), 1, v.size(), f); fclose(f); } }
static bool there(const char *path) { struct stat s; return !stat(path, &s); }
static const char *PATH = "test.kosmos", *JOURNAL = "test.kosmos.journal", *DAMAGED = "test.kosmos.damaged";
static int32_t open_it() { static char path[] = "test.kosmos"; Bytes b; b.data = (uint8_t *)path; b.len = (int64_t)strlen(path); return k_file_open(b); }
static int32_t open_again() { k_file_close(); return open_it(); }

int main() {
    k_kosmos_size(384, 840, 2 * std::tan(25 * 3.14159265358979 / 180) / 834);
    for (const char *p : { PATH, JOURNAL, DAMAGED, "test.kosmos.journal.damaged" }) unlink(p);
    printf("the file\n");
    right(open_again() == 0 && k_kosmos()->strokes.empty(), "no file: a new kosmos");
    right(std::fabs(k_kosmos_tell(4) - 1.7) < 0.02, "one stands %.3f m over the ground", k_kosmos_tell(4));
    for (int s = 0; s < 40; s++) stroke(60 + s * 6, 500 + s * 3, 40, s % 2);
    k_file_save(true);
    Kosmos before = *k_kosmos();
    int64_t many = k_kosmos_lines();
    right(before.strokes.size() == 40 && k_file_bytes() < 4096, "40 strokes, %lld lines: the file has %lld bytes", (long long)many, (long long)k_file_bytes());
    right((int64_t)bytes_of(PATH).size() == k_file_bytes(), "so many are on the disk");
    double sees = k_kosmos_cast(192, 600);
    right(open_again() == 1 && same(before, *k_kosmos()) && k_kosmos_lines() == many, "closed and opened: the same strokes, point for point");
    right(k_kosmos_cast(192, 600) == sees || std::fabs(k_kosmos_cast(192, 600) / sees - 1) < 1e-6, "and the same view: the stone ahead is %.9g away, before %.9g", k_kosmos_cast(192, 600), sees);

    // The phone takes the game away before the file is written: the journal has the strokes.
    std::vector<uint8_t> old = bytes_of(PATH);
    for (int s = 0; s < 3; s++) { stroke(100 + 40 * s, 640, 30, true); k_file_add(); }
    before = *k_kosmos();
    k_file_close();
    right(bytes_of(PATH) == old && there(JOURNAL), "three strokes more are in the journal: %zu bytes", bytes_of(JOURNAL).size());
    right(open_it() == 1 && same(before, *k_kosmos()), "opened without having been saved: nothing is lost");
    k_file_close();
    right(!there(JOURNAL) && bytes_of(PATH) != old, "and now it is in the file");
    // The journal ends in the middle of a stroke.
    old = bytes_of(PATH);
    open_it();
    for (int s = 0; s < 3; s++) { stroke(100 + 40 * s, 700, 30, false); k_file_add(); }
    before = *k_kosmos();
    k_file_close();
    std::vector<uint8_t> journal = bytes_of(JOURNAL), cut(journal.begin(), journal.end() - 7);
    write_to(JOURNAL, cut);
    before.strokes.pop_back();
    right(open_it() == 1 && same(before, *k_kosmos()), "the end of the journal is cut off: only the last stroke is lost");
    stroke(150, 640, 30, true); k_file_add();
    before = *k_kosmos();
    right(open_again() == 1 && same(before, *k_kosmos()), "and a stroke after that is not lost behind the break");
    // Adding while a save is on its way
    bool fine = true;
    for (int s = 0; s < 20; s++) { stroke(100 + s * 5, 600, 20, s & 1, 4); k_file_save(false); stroke(120 + s * 5, 620, 20, s & 1, 4); k_file_add(); before = *k_kosmos(); fine = open_again() == 1 && same(before, *k_kosmos()) && fine; }
    right(fine, "20 times a stroke while the file is being written: none is lost");
    // Every single damaged byte is noticed, and the damaged file stays.
    k_file_save(true); k_file_close();
    old = bytes_of(PATH);
    int noticed = 0;
    for (size_t i = 0; i < old.size(); i++) { std::vector<uint8_t> v = old; v[i] ^= (uint8_t)(1 << i % 8); noticed += !k_kosmos_open(v.data(), (int64_t)v.size()); }
    for (size_t i = 0; i < old.size(); i++) noticed += !k_kosmos_open(old.data(), (int64_t)i);
    right(noticed == 2 * (int)old.size(), "%d of %zu damaged or cut files were noticed", noticed, 2 * old.size());
    std::vector<uint8_t> bad = old; bad[old.size() / 2] ^= 4;
    write_to(PATH, bad);
    right(open_again() == 2 && k_kosmos()->strokes.empty() && bytes_of(DAMAGED) == bad, "a damaged file: a new kosmos, and the damaged one stays beside it");
    k_file_close();
    // Nonsense must never hang or crash it, whatever its checksum says.
    double start = now();
    uint32_t dice = 1;
    for (int i = 0; i < 20000; i++) { std::vector<uint8_t> v(1 + i % 300); for (auto &b : v) { dice = dice * 1664525u + 1013904223u; b = (uint8_t)(dice >> 24); } Stroke s; unpack_stroke(v.data(), v.size(), start_of_strokes(), s); }
    right(now() - start < 5000, "20,000 strokes of nonsense: %.0f ms", now() - start);

    printf("places and zoom\n");
    k_kosmos_new();
    start = now();
    for (int i = 0; i < 100; i++) { k_kosmos_move(0.01, 0.02, 0, 0, 0); k_kosmos_tick(1 / 120.); k_kosmos_send(i & 63, 1, 48); }
    double each = (now() - start) / 100;
    right(each < 3, "a picture costs the processor %.3f ms while walking", each);
    for (int s = 0; s < 40; s++) stroke(60 + s * 6, 500 + s * 3, 40, s % 2);
    start = now();
    double near = 1e9, last = 1e9;
    int stuck = 0;
    for (int i = 0; i < 3600; i++) {
        k_kosmos_zoom(192, 500, 0.95, 0, 0, i == 0); k_kosmos_tick(1 / 120.); k_kosmos_send(i & 63, 1, 48);
        near = std::fmin(near, k_kosmos_tell(4));
        if (i % 100 == 99) { if (near >= last && near > 1e-37) stuck++; last = near; }
    }
    right(near < 1e-37 && !stuck, "zoomed in to %.2g m without getting stuck", near);
    right((now() - start) / 2220 < 4, "a picture costs the processor %.3f ms while zooming, with %lld lines", (now() - start) / 2220, (long long)k_kosmos_lines());
    for (int i = 0; i < 2450; i++) { k_kosmos_zoom(192, 420, 1.085, 0, 0, i == 0); k_kosmos_tick(1 / 120.); k_kosmos_send(i & 63, 1, 48); }
    right(k_kosmos_tell(10) > 1e26, "and out again to %.2g m over the ground", k_kosmos_tell(10));
    k_kosmos_home();
    for (int i = 0; i < 600; i++) k_kosmos_tick(1 / 120.);
    right(std::fabs(k_kosmos_tell(4) - 1.7) < 0.3 && std::fabs(k_kosmos_tell(6) - 1) < 1e-3, "the way home ends %.2f m over the ground", k_kosmos_tell(4));
    // The body stays where it stood, however one zooms, also in many small steps. Only its own feet move it.
    auto body = [] { k_kosmos_view(); return k_kosmos()->body; };
    auto one_place = [](const Place &a, const Place &b) { return std::memcmp(&a, &b, sizeof a) == 0; };
    auto wait = [](int n) { for (int i = 0; i < n; i++) k_kosmos_tick(1 / 120.); };
    wait(60);
    Place stood = body();
    double saw = k_kosmos_cast(192, 420);
    bool stays = true, back = true;
    for (double step : { 1.3, 1.02, 0.8, 0.99 }) {
        for (int pinch = 0; pinch < 12; pinch++) { for (int i = 0; i < 4; i++) { k_kosmos_zoom(192, 500, step, 0, 0, i == 0); wait(1); } k_kosmos_zoomed(); wait(5); }
        k_kosmos_zoom(192, 500, 1, 0.1, 0.05, true); k_kosmos_zoomed(); wait(5);
        stays = stays && one_place(body(), stood);
        k_kosmos_home(); wait(600);
        back = back && one_place(body(), stood) && one_place(k_kosmos()->eye, stood) && std::fabs(k_kosmos_cast(192, 420) / saw - 1) < 1e-9;
    }
    right(stays && back, "zooming in small steps and around does not move the body, and the way home ends exactly there");
    k_kosmos_zoom(192, 500, 1.2, 0, 0, true); k_kosmos_zoomed(); wait(5);
    for (int i = 0; i < 60; i++) { k_kosmos_move(0, 0.05, 0, 0, 0); k_kosmos_tick(1 / 120.); }
    Place walked = body();
    k_kosmos_zoom(192, 500, 3, 0, 0, true); k_kosmos_zoom(192, 500, 3, 0, 0, false); k_kosmos_zoomed(); wait(5);
    k_kosmos_home(); wait(600);
    right(!one_place(walked, stood) && one_place(body(), walked), "but walking does, and home is then the new place");
    // A stroke of the smallest things and one from space, in the same file
    for (int i = 0; i < 900; i++) { k_kosmos_zoom(192, 500, 0.95, 0, 0, i == 0); k_kosmos_tick(1 / 120.); }
    stroke(100, 500, 40, true); double small = k_kosmos_tell(4);
    for (int i = 0; i < 1120; i++) { k_kosmos_zoom(192, 500, 1.05, 0, 0, i == 0); k_kosmos_tick(1 / 120.); }
    stroke(100, 500, 40, true, 10);
    before = *k_kosmos();
    std::vector<uint8_t> data = pack(before);
    bool opens = k_kosmos_open(data.data(), (int64_t)data.size());
    right(before.strokes.size() == 42 && opens && same(before, *k_kosmos()), "%zu strokes, one from %.2g m and one from far away (2^%.0f and 2^%.0f units): %zu bytes, the same after opening", before.strokes.size(), small,
          before.strokes[40].size / 8.0, before.strokes[41].size / 8.0, data.size());
    std::vector<uint8_t> again = pack(*k_kosmos());
    right(again == data, "and packed again: the same %zu bytes", again.size());
    // The ground must stay where it is while the eye moves. Going a tenth of the way straight to a place, it has to be a tenth nearer: from 1 m down to the smallest things, over the ball and over strokes.
    {
        double worst = 0, at = 0;
        k_kosmos_new();
        for (int over = 0; over < 2; over++) {
            if (over) { k_kosmos_new(); stroke(100, 500, 120, false); }
            for (int i = 0; i < 1600; i++) {
                double before_ = k_kosmos_cast(192, 500) * std::ldexp(1, (int)k_kosmos_tell(7) - 160);
                k_kosmos_zoom(192, 500, 0.95, 0, 0, i == 0);
                double after = k_kosmos_cast(192, 500) * std::ldexp(1, (int)k_kosmos_tell(7) - 160), off = std::fabs(after / before_ / 0.95 - 1);
                if (after > 1e-37 && off > worst) { worst = off; at = after; }
            }
        }
        right(worst < 0.02, "the ground stays where it is while the eye comes closer: at most %.2g of the way off, at %.2g m", worst, at);
    }
    printf("%d of %d right\n", asked - wrong, asked);
    return wrong != 0;
}
