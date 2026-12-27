// Is a kosmos the same after it was saved and opened again, to the last bit? And what happens to a file that was cut off or damaged? For tests/run.py.
#include "../native/places.h"
#include "../native/gpu.h"
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string>
#include <unistd.h>
#include <vector>

extern "C" {
void k_deep_start(const double *to_sun, double far, double wide);
void k_place_local(int32_t id, double x, double y, double z);
void k_place_go(int32_t id, const double *by, int32_t e);
void k_place_same(int32_t to, int32_t from);
void k_place_snap(int32_t id, int32_t e);
int32_t k_kosmos_open(Bytes name);
void k_kosmos_view(double *to);
void k_kosmos_save(const double *from);
bool k_kosmos_add(void);
int64_t k_kosmos_bytes(int32_t of_journal);
void k_kosmos_close(void);
int32_t k_kosmos_trouble(void);
}
void *gpu_mapped(int) { return NULL; }
void trouble(const char *, ...) {}

static std::string folder;
static int wrong;
static double dice(void) { return drand48() * 2 - 1; }
static Bytes name_of(const std::string &s) { return { (uint8_t *)s.data(), (int64_t)s.size() }; }
static void expect(bool ok, const char *what) { if (!ok) { printf("WRONG: %s\n", what); wrong++; } }

struct Copy { Axis a[3], b[3]; double size; int kind; bool joined; };
static std::vector<Copy> all(void) {
    std::vector<Copy> v;
    for (int i = 0; piece_at(i); i++) { Piece *p = piece_at(i); Copy c; memset(&c, 0, sizeof c); memcpy(c.a, p->a.a, sizeof c.a); memcpy(c.b, p->b.a, sizeof c.b); c.size = p->size; c.kind = p->kind; c.joined = p->joined; v.push_back(c); }
    return v;
}
static bool same(const std::vector<Copy> &a, const std::vector<Copy> &b) {
    if (a.size() != b.size()) return false;
    for (size_t i = 0; i < a.size(); i++) if (memcmp(a[i].a, b[i].a, sizeof a[i].a) || memcmp(a[i].b, b[i].b, sizeof a[i].b) || a[i].size != b[i].size || a[i].kind != b[i].kind || a[i].joined != b[i].joined) return false;
    return true;
}
// A stroke as a hand makes it: it goes on in about the same direction and trembles a little.
static void draw(double size, int points) {
    int g = (int)floor(size) - 3, kind = drand48() < 0.5 ? 1 : 2;
    double way[3] = { dice(), dice(), dice() }, first[3] = { dice() * 60, dice() * 60, dice() * 60 };
    k_place_go(71, first, g + 3);
    k_place_snap(71, g);
    k_place_same(72, 71);
    if (points == 1) k_stroke(kind, size, 71, 71, 0);
    for (int i = 1; i < points; i++) {
        double by[3];
        for (int k = 0; k < 3; k++) { way[k] += 0.4 * dice(); by[k] = way[k] * 0.8; }
        k_place_go(72, by, g + 3);
        k_place_snap(72, g);
        k_stroke(kind, size, 71, 72, i > 1);
        k_place_same(71, 72);
    }
}
// As the game does it when a finger leaves the screen.
static double view[12] = { 1, 0, 0, 0, 1, 0, 0, 0, -1, 11.7, 0, 0 };
static void add(void) { if (k_kosmos_add()) k_kosmos_save(view); }
static std::vector<uint8_t> read_file(const std::string &f) { std::vector<uint8_t> v; FILE *h = fopen(f.c_str(), "rb"); if (h) { int c; while ((c = fgetc(h)) != EOF) v.push_back((uint8_t)c); fclose(h); } return v; }
static void write_file(const std::string &f, const std::vector<uint8_t> &v) { FILE *h = fopen(f.c_str(), "wb"); if (!v.empty()) fwrite(v.data(), 1, v.size(), h); fclose(h); }

int main(int, char **args) {
    folder = args[1];
    double sun[3] = { 0.6, 0.64, 0.48 };
    k_deep_start(sun, 3e14, 1.4e12);
    std::string file = folder + "/one.kosmos", journal = file + ".journal";
    unlink(file.c_str()); unlink(journal.c_str());
    k_place_local(64, 1e9, 1.5e9, 7.4e8); k_place_local(70, 1e9, 1.5e9, 7.4e8); k_place_same(71, 64);
    expect(k_kosmos_open(name_of(file)) == 0, "a new kosmos is new");
    k_kosmos_save(view); k_kosmos_close();
    printf("a new kosmos: %d bytes\n", (int)k_kosmos_bytes(0));
    expect(k_kosmos_bytes(0) < 1000, "a new kosmos is under 1 KB");
    // Strokes of a hand at the usual size, then deeper and deeper.
    srand48(1);
    int pieces = 0;
    for (int i = 0; i < 100; i++) { draw(8.25, 1 + (int)(drand48() * 12)); if (i % 7 == 0) k_kosmos_add(); }
    k_kosmos_add(); k_kosmos_close();
    pieces = k_strokes();
    std::vector<Copy> before = all();
    printf("100 strokes of %d pieces: %d bytes in the journal", pieces, (int)k_kosmos_bytes(1));
    expect((size_t)k_kosmos_bytes(1) == read_file(journal).size(), "the journal is as long as it says");
    expect(k_kosmos_open(name_of(file)) == 1 && same(before, all()), "the strokes in the journal are the same");
    k_kosmos_save(view); k_kosmos_close();
    printf(", %d bytes in the file, %.1f for each stroke\n", (int)k_kosmos_bytes(0), (k_kosmos_bytes(0) - 50) / 100.0);
    expect(read_file(journal).empty(), "the journal is gone when all is in the file");
    expect(k_kosmos_open(name_of(file)) == 1 && same(before, all()), "the strokes in the file are the same");
    for (int depth = 0; depth < 40; depth++) { draw(8.25 - depth * 97.5, 2 + (int)(drand48() * 5)); k_kosmos_add(); }
    draw(29.5, 4); draw(-3900.25, 3);
    k_kosmos_add();
    before = all();
    double from[3] = { 0.3, 0.2, 0.1 };
    k_place_same(64, 71); k_place_go(64, from, -3890); view[9] = -3890;
    Place eye = places[64];
    k_kosmos_save(view); k_kosmos_close();
    printf("with 42 more, down to 10^-1177 m: %d bytes\n", (int)k_kosmos_bytes(0));
    k_place_local(64, 0, 0, 0);
    expect(k_kosmos_open(name_of(file)) == 1 && same(before, all()), "deep strokes are the same");
    double off = 0, seen[12];
    for (int i = 0; i < 3; i++) for (int k = 0; k < 61; k++) off += eye.a[i].w[k] != places[64].a[i].w[k];
    k_kosmos_view(seen);
    expect(off == 0, "the eye is where it was"); expect(fabs(seen[0] - 1) < 1e-4 && fabs(seen[8] + 1) < 1e-4 && fabs(seen[9] + 3890) < 1, "it looks where it looked");
    // A file that is cut off or damaged must be found out, and must never bring the game down.
    draw(5, 3); k_kosmos_add(); draw(5, 6); k_kosmos_add(); k_kosmos_close();
    std::vector<uint8_t> whole = read_file(file), more = read_file(journal);
    size_t old = before.size();
    int kept = 0;
    for (size_t n = 0; n < more.size(); n++) {                    // the battery ended while the journal was written
        write_file(file, whole); write_file(journal, std::vector<uint8_t>(more.begin(), more.begin() + (long)n));
        expect(k_kosmos_open(name_of(file)) == 1 && all().size() >= old, "a journal that was cut off costs only its last stroke");
        kept += all().size() > old;
    }
    expect(kept > 0, "what is whole in a journal is used");
    // It goes on after that: what is drawn now must not end up behind the torn place, where nobody reads it.
    for (size_t n = 9; n < more.size(); n += 7) {
        write_file(file, whole); write_file(journal, std::vector<uint8_t>(more.begin(), more.begin() + (long)n));
        k_kosmos_open(name_of(file));
        draw(5, 2); add(); draw(5, 4); add(); k_kosmos_close();
        before = all();
        expect(k_kosmos_open(name_of(file)) == 1 && same(before, all()), "strokes after a torn journal are kept");
    }
    // The memory of the phone is full for a while (here: the folder is away): first for a stroke, then for the whole file, then for both at once.
    std::string away = folder + "-away";
    for (int go = 0; go < 3; go++) {
        k_kosmos_save(view); k_kosmos_close();
        rename(folder.c_str(), away.c_str());
        draw(5, 3); if (go > 0) k_kosmos_save(view); if (go != 1) k_kosmos_add();
        k_kosmos_close();
        expect(k_kosmos_trouble() != 0, "it says that it cannot write");
        rename(away.c_str(), folder.c_str());
        draw(5, 2); add(); draw(5, 2); add(); k_kosmos_close();
        before = all();
        expect(k_kosmos_trouble() == 0, "it writes again");
        expect(k_kosmos_open(name_of(file)) == 1 && same(before, all()), "nothing is lost when the memory was full for a while");
    }
    { std::vector<uint8_t> v = whole; v[20] ^= 4; write_file(file, v); write_file(journal, more); }
    expect(k_kosmos_open(name_of(file)) == -1 && read_file(journal + ".broken") == more, "the journal of a damaged file is kept, too");
    unlink(journal.c_str());
    for (int go = 0; go < 400; go++) {
        std::vector<uint8_t> v = whole;
        if (go < 200) v.resize((size_t)(drand48() * (double)v.size())); else v[(size_t)(drand48() * (double)v.size())] ^= (uint8_t)(1 << (int)(drand48() * 8));
        write_file(file, v);
        int how = k_kosmos_open(name_of(file));
        if (how == 1) { expect(false, "a damaged file is found out"); break; }
        if (how == -1) expect(read_file(file + ".broken") == v, "a damaged file is kept");
    }
    // A damaged file whose check number is right, as from a mistake in another version: anything may come out, but no crash.
    for (int go = 0; go < 300; go++) {
        std::vector<uint8_t> v = whole;
        for (int k = 0; k < 3; k++) v[5 + (size_t)(drand48() * (double)(v.size() - 9))] = (uint8_t)(drand48() * 256);
        uint32_t c = ~0u;
        for (size_t i = 0; i + 4 < v.size(); i++) { c ^= v[i]; for (int k = 0; k < 8; k++) c = c >> 1 ^ (c & 1 ? 0xedb88320u : 0); }
        c = ~c;
        for (int i = 0; i < 4; i++) v[v.size() - 4 + (size_t)i] = (uint8_t)(c >> 8 * i);
        write_file(file, v);
        k_kosmos_open(name_of(file));
    }
    expect(k_kosmos_trouble() == 0, "everything could be written");
    printf(wrong ? "%d wrong\n" : "all right\n", wrong);
    return wrong != 0;
}
