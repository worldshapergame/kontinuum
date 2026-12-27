// The file of a kosmos: a start number, where the body and the eye are, and what the hands did. No stone at all: the rule makes it again (docs/05-KOSMOS-FILE.md).
// Every number is written as small as it is: a point of a stroke says only how it differs from what one would expect after the last two. Then all of it is packed with a
// range coder that learns while it writes: what comes often takes less than a bit.
#include "place.h"
#include <math.h>
#include <pthread.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <fcntl.h>
#include <unistd.h>

typedef uint8_t u8;
typedef uint32_t u32;
typedef uint64_t u64;

namespace {
enum { FORMAT = 1, RULES = 1, HEAD = 16 };                              // RULES: of the stone. When they change, the old ones stay in the game
const char MARK[7] = "KOSMOS";

// ── Packing: each bit is written with how likely it was ─────────────────────────────────
enum Kind { FLAGS, THICK, LENGTH, HIGH_BYTE, BYTE, NEAR = 5, NEAR_MORE = 8, LOOKS = 11, KINDS = 12 };      // NEAR, NEAR_MORE: one for x, y and z
struct Odds { uint16_t of[KINDS][256]; void clear() { for (auto &k : of) for (auto &o : k) o = 1024; } };
struct Writer {
    u8 *out; int64_t most, size = 0;
    u64 low = 0; u32 range = 0xffffffff, held = 0; u64 waiting = 1; Odds odds;
    Writer(u8 *o, int64_t m) : out(o), most(m) { odds.clear(); }
    void put(u32 b) { if (size < most) out[size] = (u8)b; size++; }
    void shift() {
        if (low < 0xff000000ull || low >> 32) {
            u32 more = (u32)(low >> 32);
            put(held + more);
            while (--waiting) put(0xff + more);
            held = (u32)(low >> 24) & 0xff;
            waiting = 0;
        }
        waiting++;
        low = (low & 0x00ffffff) << 8;
    }
    void byte(int kind, u32 b) {
        for (u32 i = 7, at = 1; i < 8; i--) {
            uint16_t &o = odds.of[kind][at];
            u32 bit = b >> i & 1, part = (range >> 11) * o;
            if (!bit) { range = part; o = (uint16_t)(o + ((2048 - o) >> 4)); } else { low += part; range -= part; o = (uint16_t)(o - (o >> 4)); }
            while (range < 1u << 24) { range <<= 8; shift(); }
            at = at * 2 + bit;
        }
    }
    void end() { for (int i = 0; i < 5; i++) shift(); }
};
struct Reader {
    const u8 *in; int64_t size, at = 0;
    u32 range = 0xffffffff, code = 0; Odds odds; bool bad = false;
    Reader(const u8 *i, int64_t n) : in(i), size(n) { odds.clear(); for (int k = 0; k < 5; k++) code = code << 8 | next(); }
    u32 next() { if (at < size) return in[at++]; if (at++ > size + 8) bad = true; return 0; }
    u32 byte(int kind) {
        u32 v = 1;
        while (v < 256) {
            uint16_t &o = odds.of[kind][v];
            u32 part = (range >> 11) * o;
            if (code < part) { range = part; o = (uint16_t)(o + ((2048 - o) >> 4)); v = v * 2; } else { code -= part; range -= part; o = (uint16_t)(o - (o >> 4)); v = v * 2 + 1; }
            while (range < 1u << 24) { range <<= 8; code = code << 8 | next(); }
        }
        return v & 255;
    }
};
// The same words for both ways: `x` is written, or it gets what was read.
struct Both {
    Writer *w; Reader *r;
    void byte(int kind, u32 &b) { if (w) w->byte(kind, b); else b = r->byte(kind); }
    void near(int axis, int64_t &v) {                                    // a small number, 7 bits at a time
        u64 z = (u64)v << 1 ^ (u64)(v >> 63), back = 0;
        for (int i = 0; i < 10; i++) {
            u32 b = (u32)(z & 127) | (z >> 7 ? 128 : 0);
            byte(i ? NEAR_MORE + axis : NEAR + axis, b);
            back |= (u64)(b & 127) << (7 * i);
            if (!(b & 128)) break;
            z >>= 7;
        }
        v = (int64_t)(back >> 1) ^ -(int64_t)(back & 1);
    }
    void far(u64 v[4]) {                                                 // any whole number of 256 bits, below 0 too
        u8 d[32];
        bool minus = v[3] >> 63;
        memcpy(d, v, 32);
        if (minus) for (u8 &x : d) x = (u8)~x;
        u32 n = 32;
        while (n && !d[n - 1]) n--;
        u32 head = n | (minus ? 64 : 0);
        byte(LENGTH, head);
        n = head & 63;
        if (n > 32) { n = 0; if (r) r->bad = true; }
        for (u32 i = 0; i < 32; i++) { u32 b = i < n ? d[i] : 0; if (i < n) byte(i + 1 == n ? HIGH_BYTE : BYTE, b); d[i] = (u8)b; }
        if (head & 64) for (u8 &x : d) x = (u8)~x;
        memcpy(v, d, 32);
    }
};

// ── Places as whole numbers ─────────────────────────────────────────────────────────────
void less(u64 out[4], const u64 a[4], const u64 b[4]) { u64 c = 0; for (int i = 0; i < 4; i++) { unsigned __int128 t = (unsigned __int128)a[i] - b[i] - c; out[i] = (u64)t; c = (u64)(t >> 64) & 1; } }
void plus(u64 out[4], const u64 a[4], const u64 b[4]) { unsigned __int128 c = 0; for (int i = 0; i < 4; i++) { c += (unsigned __int128)a[i] + b[i]; out[i] = (u64)c; c >>= 64; } }
void down(u64 v[4], int by) {                                            // keeps the sign
    u64 r[4], fill = v[3] >> 63 ? ~0ull : 0;
    for (int i = 0; i < 4; i++) { int k = i + by / 64, s = by % 64; u64 a = k < 4 ? v[k] : fill, b = k + 1 < 4 ? v[k + 1] : fill; r[i] = s ? a >> s | b << (64 - s) : a; }
    memcpy(v, r, 32);
}
void up(u64 v[4], int by) {
    u64 r[4];
    for (int i = 0; i < 4; i++) { int k = i - by / 64, s = by % 64; u64 a = k >= 0 ? v[k] : 0, b = k >= 1 ? v[k - 1] : 0; r[i] = s ? a << s | b >> (64 - s) : a; }
    memcpy(v, r, 32);
}
u32 sum_of(const u8 *d, int64_t n) { u32 h = 2166136261u; for (int64_t i = 0; i < n; i++) h = (h ^ d[i]) * 16777619u; return h; }

void look(Both &b, Look &l, const Place &from) {
    for (int i = 0; i < 3; i++) { u64 d[4]; less(d, l.at.v[i], from.v[i]); b.far(d); plus(l.at.v[i], from.v[i], d); }
    for (int i = 0; i < 6; i++) {                                        // two directions, a 30,000th exact
        double &v = i < 3 ? l.right[i] : l.ahead[i - 3];
        u32 q = (u32)(int)floor(fmin(fmax(v, -1), 1) * 32000 + 32768.5), hi = q >> 8, lo = q & 255;
        b.byte(LOOKS, hi); b.byte(LOOKS, lo);
        v = ((double)(hi << 8 | lo) - 32768) / 32000;
    }
    u32 unit = (u32)l.unit;
    b.byte(LOOKS, unit);
    l.unit = (int32_t)unit;
}
// One piece of a stroke. Flags: 1: it carves. 2: it begins where the last one ended. 4: only a point. Above that: how much thicker it is than the last one, in steps of 1/16; 31: it says how thick.
struct Last { Place b; double radius_bit; int64_t step[3]; };
void piece(Both &c, int &kind, double &radius_bit, Place &a, Place &b, Last &last) {
    int thicker = (int)floor((radius_bit - last.radius_bit) * 16 + 0.5) + 15, grid = piece_grid(radius_bit);
    Place from = last.b;
    auto on_grid = [&](Place &p) { for (auto &v : p.v) { down(v, grid); up(v, grid); } };
    on_grid(from);
    u32 flags = (kind == 2 ? 1 : 0) | (memcmp(&a, &from, sizeof a) ? 0 : 2) | (memcmp(&a, &b, sizeof a) ? 0 : 4) | (u32)(thicker >= 0 && thicker < 31 ? thicker : 31) << 3;
    c.byte(FLAGS, flags);
    kind = flags & 1 ? 2 : 1;
    if (flags >> 3 == 31) {
        u32 q = (u32)(int)floor(radius_bit * 16 + 0.5), hi = q >> 8, lo = q & 255;
        c.byte(THICK, hi); c.byte(THICK, lo);
        radius_bit = (hi << 8 | lo) / 16.0;
    } else radius_bit = last.radius_bit + ((int)(flags >> 3) - 15) / 16.0;
    grid = piece_grid(radius_bit);
    from = last.b;
    on_grid(from);
    if (!(flags & 2)) { for (int i = 0; i < 3; i++) { u64 d[4]; less(d, a.v[i], from.v[i]); down(d, grid); c.far(d); up(d, grid); plus(a.v[i], from.v[i], d); } }
    else a = from;
    bool goes_on = (flags & 2) && (flags >> 3) == 15;                      // then it goes about as far as the last one, in the same direction
    for (int i = 0; i < 3; i++) {
        u64 d[4] = {0, 0, 0, 0};
        if (!(flags & 4)) {
            less(d, b.v[i], a.v[i]);
            down(d, grid);
            int64_t v = (int64_t)d[0] - (goes_on ? last.step[i] : 0);
            c.near(i, v);
            v += goes_on ? last.step[i] : 0;
            d[0] = (u64)v; d[1] = d[2] = d[3] = v < 0 ? ~0ull : 0;
        }
        last.step[i] = (int64_t)d[0];
        up(d, grid);
        plus(b.v[i], a.v[i], d);
    }
    last.b = b; last.radius_bit = radius_bit;
}
}

extern "C" {
// Behind the mark: 1 byte: how it is written, 1 byte: the rules of the stone, 4 bytes: the start number, 4 bytes: how many pieces. At the end 4 bytes to see if it is whole.
int64_t kosmos_pack(uint8_t *out, int64_t most, const Look *looks, int many) {
    if (most < HEAD + 16) return 0;
    u32 start = place_started(), count = (u32)pieces_count();
    memcpy(out, MARK, 6); out[6] = FORMAT; out[7] = RULES; memcpy(out + 8, &start, 4); memcpy(out + 12, &count, 4);
    Writer w(out + HEAD, most - HEAD - 4);
    Both b = {&w, nullptr};
    Place from;
    place_middle(&from, 0);
    for (int i = 0; i < many; i++) { Look l = looks[i]; look(b, l, from); from = l.at; }
    Last last;
    place_middle(&last.b, 0);
    last.radius_bit = 0; memset(last.step, 0, sizeof last.step);
    for (u32 i = 0; i < count; i++) {
        double radius; Place p, q;
        int kind = piece_at((int)i, &radius, &p, &q);
        piece(b, kind, radius, p, q, last);
    }
    w.end();
    if (w.size > w.most) return 0;
    int64_t size = HEAD + w.size;
    u32 sum = sum_of(out, size);
    memcpy(out + size, &sum, 4);
    return size + 4;
}
int kosmos_unpack(const uint8_t *in, int64_t size, Look *looks, int many) {
    if (size < HEAD + 4 || memcmp(in, MARK, 6)) return 0;
    if (in[6] > FORMAT || in[7] > RULES) return -1;
    u32 start, count, sum;
    memcpy(&start, in + 8, 4); memcpy(&count, in + 12, 4); memcpy(&sum, in + size - 4, 4);
    if (sum != sum_of(in, size - 4) || count > PIECES) return 0;
    Reader r(in + HEAD, size - HEAD - 4);
    Both b = {nullptr, &r};
    place_start(start);
    pieces_clear();
    Place from;
    place_middle(&from, 0);
    for (int i = 0; i < many; i++) { memset(&looks[i], 0, sizeof looks[i]); look(b, looks[i], from); from = looks[i].at; }
    Last last;
    place_middle(&last.b, 0);
    last.radius_bit = 0; memset(last.step, 0, sizeof last.step);
    for (u32 i = 0; i < count && !r.bad; i++) {
        int kind = 1; double radius = 0; Place p = {}, q = {};
        piece(b, kind, radius, p, q, last);
        piece_add(kind, radius, &p, &q);
    }
    return r.bad ? 0 : 1;
}

// ── Files ───────────────────────────────────────────────────────────────────────────────
// A thread of its own writes, so that no picture waits for the memory of the phone. First a new file completely, then it takes the place of the old one. The one before stays
// as `.old`: whatever happens, one of them is whole.
static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t change = PTHREAD_COND_INITIALIZER;
static u8 *next_data;
static int64_t next_size;
static char next_path[600];
static bool started, busy, fine = true;

static bool write_all(const char *path, const u8 *d, int64_t n) {
    char fresh[620], old[620];
    snprintf(fresh, sizeof fresh, "%s.new", path); snprintf(old, sizeof old, "%s.old", path);
    int f = open(fresh, O_WRONLY | O_CREAT | O_TRUNC, 0600);
    if (f < 0) return false;
    int64_t done = 0;
    while (done < n) { ssize_t k = write(f, d + done, (size_t)(n - done)); if (k <= 0) break; done += k; }
    bool good = done == n && fsync(f) == 0;
    good = close(f) == 0 && good;
    if (!good) return false;
    rename(path, old);                                                  // there is none the first time
    return rename(fresh, path) == 0;
}
static void *writer(void *nothing) {
    (void)nothing;
    pthread_mutex_lock(&lock);
    for (;;) {
        while (!next_data) { busy = false; pthread_cond_broadcast(&change); pthread_cond_wait(&change, &lock); }
        u8 *d = next_data; int64_t n = next_size; char path[600];
        memcpy(path, next_path, sizeof path);
        next_data = nullptr;
        busy = true;
        pthread_mutex_unlock(&lock);
        bool good = write_all(path, d, n);
        free(d);
        pthread_mutex_lock(&lock);
        fine = good;
    }
}
typedef struct { const uint8_t *data; int64_t len; } Text;
static void path_of(char *out, size_t n, Text path) { snprintf(out, n, "%.*s", (int)path.len, (const char *)path.data); }
int64_t k_kosmos_save(Text path, const Look *looks, int32_t many) {      // its size. The file is there a moment later
    int64_t most = 4096 + (int64_t)pieces_count() * 40;
    u8 *d = (u8 *)malloc((size_t)most);
    int64_t n = d ? kosmos_pack(d, most, looks, many) : 0;
    if (!n) { free(d); return 0; }
    pthread_mutex_lock(&lock);
    if (!started) { pthread_t t; started = pthread_create(&t, nullptr, writer, nullptr) == 0; if (started) pthread_detach(t); }
    free(next_data);                                                    // the writer has not come to that one yet: this one is newer
    next_data = d; next_size = n; busy = true;
    path_of(next_path, sizeof next_path, path);
    pthread_cond_broadcast(&change);
    pthread_mutex_unlock(&lock);
    return n;
}
bool k_kosmos_wait(void) {                                              // until everything is written. False: the last one could not be written
    pthread_mutex_lock(&lock);
    while (started && busy) pthread_cond_wait(&change, &lock);
    bool good = fine;
    pthread_mutex_unlock(&lock);
    return good;
}
static int64_t read_one(const char *path, Look *looks, int many, int *how) {
    FILE *f = fopen(path, "rb");
    if (!f) return 0;
    fseek(f, 0, SEEK_END);
    long n = ftell(f);
    u8 *d = n > 0 && n < 1 << 26 ? (u8 *)malloc((size_t)n) : nullptr;
    fseek(f, 0, SEEK_SET);
    int now = d && fread(d, 1, (size_t)n, f) == (size_t)n ? kosmos_unpack(d, n, looks, many) : 0;
    free(d);
    fclose(f);
    if (*how != -1) *how = now;
    return now == 1 ? n : 0;
}
int64_t k_kosmos_load(Text path, Look *looks, int32_t many) {            // its size. 0: there is none. -1: there is one, but this version cannot read it. It is put aside, never overwritten
    char main_one[600], old[620];
    path_of(main_one, sizeof main_one, path); snprintf(old, sizeof old, "%s.old", main_one);
    k_kosmos_wait();
    int how = 2;
    int64_t n = read_one(main_one, looks, many, &how);
    if (n) return n;
    n = read_one(old, looks, many, &how);
    if (n) return n;
    pieces_clear();
    return how == 2 ? 0 : -1;
}
void k_kosmos_aside(Text path) {                                        // keeps the file under another name, so that a new one can begin
    char from[600], to[640];
    path_of(from, sizeof from, path);
    k_kosmos_wait();
    for (int i = 1; i < 10000; i++) {
        snprintf(to, sizeof to, "%s.%d", from, i);
        if (access(to, F_OK) == 0) continue;
        rename(from, to);
        snprintf(to, sizeof to, "%s.old", from);
        remove(to);                                                     // the one before that belongs to the same kosmos
        return;
    }
}

int kosmos_test(void) {
    int wrong = 0;
#define MUST(what) if (!(what)) { wrong++; printf("  WRONG: kosmos.cpp:%d: %s\n", __LINE__, #what); }
    static u8 file[1 << 20], again[1 << 20];
    static double radius[PIECES]; static Place from[PIECES], to[PIECES]; static int kinds[PIECES];
    pieces_clear();
    Look looks[2] = {}, back[2] = {};
    u64 seed = 99;
    auto dice = [&]() { seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17; return (double)(seed >> 12) / (double)(1ull << 52); };
    place_middle(&looks[0].at, 0);
    Vec3 by = {{0.3e6, 0.8e6, 0.5e6}};
    place_move(&looks[0].at, &by, STEP);
    looks[1].at = looks[0].at;
    by = {{1.234567, -0.7, 0.1}};
    place_move(&looks[1].at, &by, 96);
    for (int i = 0; i < 2; i++) { looks[i].right[0] = 1; looks[i].ahead[1] = 0.6; looks[i].ahead[2] = -0.8; looks[i].unit = i ? 86 : 150; }
    int64_t empty = kosmos_pack(file, sizeof file, looks, 2);
    MUST(empty > 0 && empty < 1024);
    MUST(kosmos_unpack(file, empty, back, 2) == 1);
    MUST(!memcmp(&back[0].at, &looks[0].at, sizeof(Place)) && !memcmp(&back[1].at, &looks[1].at, sizeof(Place)) && back[1].unit == 86);
    MUST(fabs(back[1].ahead[2] + 0.8) < 1e-4);
    // 40 strokes of a hand that trembles a little, at many sizes, from mountains to atoms.
    double sizes[4] = {178, 163, 150, 110};
    int n = 0;
    for (int s = 0; s < 40; s++) {
        Place p = looks[0].at;
        double size = sizes[s % 4] + dice(), way = dice() * 6.28, turn = (dice() - 0.5) * 0.3;
        Vec3 jump = {{dice() * 40 - 20, dice() * 40 - 20, dice() * 40 - 20}};
        place_move(&p, &jump, size);
        for (int i = 0; i < 12; i++) {
            Place q = p;
            Vec3 step = {{cos(way) * 0.7 + dice() * 0.08, sin(way) * 0.7 + dice() * 0.08, dice() * 0.2 - 0.1}};
            way += turn;
            if (i) place_move(&q, &step, size);
            MUST(piece_add(1 + s % 2, size + i * 0.01, &p, &q) == n);
            n++;
            p = q;
        }
    }
    for (int i = 0; i < n; i++) kinds[i] = piece_at(i, &radius[i], &from[i], &to[i]);
    int64_t size = kosmos_pack(file, sizeof file, looks, 2);
    MUST(size > 0 && kosmos_unpack(file, size, back, 2) == 1);
    MUST(pieces_count() == n);
    int other = 0;
    for (int i = 0; i < n; i++) { double r; Place p, q; int k = piece_at(i, &r, &p, &q); if (k != kinds[i] || r != radius[i] || memcmp(&p, &from[i], sizeof p) || memcmp(&q, &to[i], sizeof q)) other++; }
    MUST(other == 0);
    MUST(kosmos_pack(again, sizeof again, back, 2) == size && !memcmp(file, again, (size_t)size));       // and written once more it is the same file
    printf("  a new kosmos: %d bytes. With 40 strokes, %d pieces: %d bytes, %.1f for each piece\n", (int)empty, n, (int)size, (double)(size - empty) / n);
    // A damaged file is found out, whatever was changed.
    int missed = 0;
    for (int i = 0; i < 300; i++) { int64_t at = (int64_t)(dice() * (double)size); file[at] ^= (u8)(1 << (i & 7)); int how = kosmos_unpack(file, size, back, 2); if (how == 1) missed++; file[at] ^= (u8)(1 << (i & 7)); }
    for (int64_t cut = 0; cut < size; cut += 97) if (kosmos_unpack(file, cut, back, 2) == 1) missed++;
    MUST(missed == 0);
    // Written to the disk, and read again; with the newest file broken, the one before it is there.
    Text path = {(const u8 *)"kosmos.test", 11};
    MUST(kosmos_unpack(file, size, back, 2) == 1);
    MUST(k_kosmos_save(path, back, 2) == size && k_kosmos_wait());
    MUST(k_kosmos_save(path, back, 2) == size && k_kosmos_wait());
    MUST(k_kosmos_load(path, back, 2) == size && pieces_count() == n);
    FILE *f = fopen("kosmos.test", "wb");
    MUST(f != nullptr);
    if (f) { fwrite(file, 1, (size_t)size / 2, f); fclose(f); }
    MUST(k_kosmos_load(path, back, 2) == size && pieces_count() == n);
    k_kosmos_aside(path);
    MUST(k_kosmos_load(path, back, 2) == 0 && pieces_count() == 0);
    remove("kosmos.test.1");
    pieces_clear();
#undef MUST
    return wrong;
}
}
