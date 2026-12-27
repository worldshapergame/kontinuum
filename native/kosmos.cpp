// Stage 1: what a person did to a kosmos, and the file that keeps it. The file holds the seed of the rule and the strokes of the hand, nothing else of the stone: so it has a
// few KB, however large the kosmos is. Nothing is rounded off: the points of a stroke lie on a grid from the beginning, and that is what is seen, too.
//
//   file:  "KOSMOS" 1 byte version, 1 byte rule | length of the rest (4 bytes) | the rest, packed | CRC-32 of everything before (4 bytes)
//
// It is written anew after each stroke, beside the old one, and takes its name when it is safe on the disk. The file before that stays as "<name>.before".
#include "stone.hpp"
#include <fcntl.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/stat.h>
#include <unistd.h>

enum { VERSION = 1, RULE = 1, VIEW = 24 };
static double view[VIEW];                                          // how the person looked: src/stone.goose knows what each number means
char kosmos_path[512];                                             // the starter sets it

// ── Strokes ─────────────────────────────────────────────────────────────────────────────

static int log2_of(double v) { int e; frexp(v, &e); return e - 1; }
static Big snapped(const Big &a, int grid) { return whole_of(a + big(0.5, grid), grid); }

static void add_point(const Place &from_middle) { points.push({ strokes.len - 1, from_middle }); strokes[strokes.len - 1].count++; }

// The hand touches the stone at a named place with a brush of `radius` metres.
extern "C" void k_stroke_begin(bool carve, int32_t which, double radius) {
    if (!(radius > 0)) return;
    int grid = METRE + log2_of(radius) - 3;                        // so the radius is 8 to 15 steps
    if (grid < 0) grid = 0;
    int steps = (int)floor(ldexp(radius, METRE - grid) + 0.5);
    if (steps < 8) steps = 8;
    if (steps > 15) steps = 15;
    strokes.push({ grid, (uint8_t)steps, carve, points.len, 0 });
    const Place p = named[which] - middle_of_planet();
    add_point({ snapped(p.x, grid), snapped(p.y, grid), snapped(p.z, grid) });
    const Place at = points[points.len - 1].at + middle_of_planet();
    set_touch(at, at, ldexp(steps, grid - METRE), carve);
}
// It moves on. 0: not far enough for a new point. 1: a new point. 2: so far that this has to be a new stroke.
extern "C" int32_t k_stroke_go(int32_t which) {
    if (!strokes.len) return 2;
    Stroke &s = strokes[strokes.len - 1];
    const Place p = named[which] - middle_of_planet(), last = points[points.len - 1].at;
    const Vec v = real(p - last, s.grid);
    const double far = size_of(v);
    if (far < 0.5 * s.radius) return 0;
    if (far > 32.0 * s.radius) return 2;
    add_point({ snapped(p.x, s.grid), snapped(p.y, s.grid), snapped(p.z, s.grid) });
    const Place at = points[points.len - 1].at;
    if (!memcmp(&at, &last, sizeof at)) { points.len--; s.count--; return 0; }
    set_touch(last + middle_of_planet(), at + middle_of_planet(), ldexp(s.radius, s.grid - METRE), s.carve);
    return 1;
}
extern "C" double k_stroke_radius(void) { return strokes.len ? ldexp(strokes[strokes.len - 1].radius, strokes[strokes.len - 1].grid - METRE) : 0; }

// ── Packing: a range coder that learns how likely each bit is ───────────────────────────

struct Packer {                                                    // the same code writes and reads, so the two can never differ
    bool reads;
    List<uint8_t> *out;
    const uint8_t *in, *end;
    u32 range = 0xffffffffu, code = 0;
    u64 low = 0;
    uint8_t cache = 0;
    i64 waiting = 1;
    bool broken = false;
    uint16_t chance[8][192];

    Packer(List<uint8_t> *to, const uint8_t *from, const uint8_t *until) : reads(!to), out(to), in(from), end(until) {
        for (auto &c : chance) for (uint16_t &p : c) p = 1024;
        if (reads) for (int i = 0; i < 5; i++) code = code << 8 | next();
    }
    uint8_t next() { if (in == end) { broken = true; return 0; } return *in++; }
    void shift() {
        if ((u32)low < 0xff000000u || low >> 32) {
            uint8_t b = cache;
            do { out->push((uint8_t)(b + (uint8_t)(low >> 32))); b = 0xff; } while (--waiting);
            cache = (uint8_t)(low >> 24);
        }
        waiting++;
        low = (low & 0x00ffffff) << 8;
    }
    void finish() { if (!reads) for (int i = 0; i < 5; i++) shift(); }
    int bit(uint16_t &p, int b) {
        const u32 split = (range >> 11) * p;
        if (reads) b = code >= split;
        if (!b) { range = split; p = (uint16_t)(p + ((2048 - p) >> 4)); }
        else { if (reads) code -= split; else low += split; range -= split; p = (uint16_t)(p - (p >> 4)); }
        while (range < 1u << 24) { range <<= 8; if (reads) code = code << 8 | next(); else shift(); }
        return b;
    }
    int plain(int b) { uint16_t half = 1024; return bit(half, b); }
    u64 number(int kind, u64 v) {                                  // how many digits, then the digits. The first two after the leading one are learned, too
        uint16_t *p = chance[kind];
        int n = 0;
        if (!reads) while (n < 64 && v >> n) n++;
        int k = 0;
        while (bit(p[k], k < n)) if (++k == 64) break;
        if (k == 0) return 0;
        u64 r = 1;
        for (int i = k - 2; i >= 0; i--) {
            const int b = (int)(v >> i & 1);
            r = r << 1 | (u64)(i == k - 2 ? bit(p[64 + k], b) : i == k - 3 && k < 32 ? bit(p[128 + 2 * k + (int)(r & 1)], b) : plain(b));
        }
        return r;
    }
    i64 whole(int kind, i64 v) { const u64 u = number(kind, v < 0 ? (u64)(-v) * 2 - 1 : (u64)v * 2); return u & 1 ? -(i64)(u >> 1) - 1 : (i64)(u >> 1); }
    void large(Big &v, int grid) {                                 // a whole number of steps of 2^grid, as long as it is
        Big a = nothing();
        int less = 0, top = grid, low_end = grid;
        if (!reads) {
            less = negative(v);
            a = less ? minus(v) : v;
            top = low_end = -1;
            for (int i = grid; i < BITS; i++) if (a.d[i >> 6] >> (i & 63) & 1) { top = i + 1; if (low_end < 0) low_end = i; }
            if (top < 0) top = low_end = grid;
        }
        less = plain(less);
        const int digits = (int)number(5, (u64)(top - low_end));
        low_end = grid + (int)number(6, (u64)(low_end - grid));
        if (reads) { top = low_end + digits; if (top > BITS || top < low_end) { broken = true; v = a; return; } }
        for (int i = low_end; i < top; i++) if (plain((int)(a.d[i >> 6] >> (i & 63) & 1)) && reads) a.d[i >> 6] |= 1ull << (i & 63);
        if (reads) v = less ? minus(a) : a;
    }
    void large(Place &p, int grid) { large(p.x, grid); large(p.y, grid); large(p.z, grid); }
    void real_one(double &v) { u64 w; memcpy(&w, &v, 8); u64 r = 0; for (int i = 63; i >= 0; i--) r = r << 1 | (u64)plain((int)(w >> i & 1)); if (reads) memcpy(&v, &r, 8); }
};

static void pack(Packer &k) {                                      // everything that is in the file
    seed = (uint32_t)k.number(7, seed);
    k.large(named[BODY], 0);
    k.large(named[EYE], 0);
    for (double &v : view) k.real_one(v);
    const int many = (int)k.number(0, (u64)strokes.len);
    int grid = METRE;
    Place last = { nothing(), nothing(), nothing() };
    i64 before[3] = { 0, 0, 0 };
    if (k.reads) { strokes.clear(); points.clear(); }
    if (many < 0 || many > 1 << 26) k.broken = true;
    for (int i = 0; i < many && !k.broken; i++) {
        Stroke s = k.reads ? Stroke{ 0, 0, false, points.len, 0 } : strokes[i];
        s.grid = (int)((u32)grid + (u32)k.whole(1, s.grid - grid));
        s.radius = (uint8_t)(8 + k.number(2, (u64)(s.radius - 8)));
        s.carve = k.bit(k.chance[2][191], s.carve);
        const int count = (int)k.number(3, (u64)(s.count));
        if (k.broken || s.grid < 0 || s.grid > METRE + 64 || s.radius > 15 || count < 1) { k.broken = true; break; }
        if (k.reads) { strokes.push(s); strokes[i].count = 0; }
        grid = s.grid;
        for (int j = 0; j < count && !k.broken; j++) {
            Place at = k.reads ? Place{ nothing(), nothing(), nothing() } : points[s.first + j].at;
            const Place from = { snapped(last.x, grid), snapped(last.y, grid), snapped(last.z, grid) };
            Place step = at - from;
            if (j == 0) { k.large(step, grid); before[0] = before[1] = before[2] = 0; }
            else {                                                 // a hand moves on about as before
                Big *const axis[3] = { &step.x, &step.y, &step.z };
                for (int a = 0; a < 3; a++) {
                    const i64 v = k.reads ? 0 : (i64)limb_at(*axis[a], grid);
                    const i64 now = (i64)((u64)before[a] + (u64)k.whole(4, v - before[a]));
                    if (now < -512 || now > 512) { k.broken = true; break; }     // no hand did that: see k_stroke_go
                    before[a] = now;
                    if (k.reads) *axis[a] = big((double)now, grid);
                }
            }
            if (k.reads) { at = from + step; points.push({ i, at }); strokes[i].count++; }
            last = at;
        }
    }
}

static u32 crc(const uint8_t *p, i64 n) {
    u32 c = ~0u;
    for (i64 i = 0; i < n; i++) { c ^= p[i]; for (int k = 0; k < 8; k++) c = c >> 1 ^ (0xedb88320u & (0u - (c & 1))); }
    return ~c;
}
static void put_word(List<uint8_t> &to, u32 w) { for (int i = 0; i < 4; i++) to.push((uint8_t)(w >> 8 * i)); }
static u32 word_at(const uint8_t *p) { return (u32)p[0] | (u32)p[1] << 8 | (u32)p[2] << 16 | (u32)p[3] << 24; }

// ── The file ────────────────────────────────────────────────────────────────────────────

static List<uint8_t> file_now;                                     // as it is in the memory
static i64 file_bytes;                                             // as it is on the disk
static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t news = PTHREAD_COND_INITIALIZER, done = PTHREAD_COND_INITIALIZER;
static List<uint8_t> to_write;
static bool writes, has_work, failed;

static bool write_file(const uint8_t *data, i64 n) {
    char fresh[600], before[600];
    snprintf(fresh, sizeof fresh, "%s.new", kosmos_path);
    snprintf(before, sizeof before, "%s.before", kosmos_path);
    const int f = open(fresh, O_WRONLY | O_CREAT | O_TRUNC, 0600);
    if (f < 0) return false;
    i64 at = 0;
    while (at < n) { const ssize_t w = write(f, data + at, (size_t)(n - at)); if (w <= 0) break; at += w; }
    const bool fine = at == n && fsync(f) == 0;
    if (close(f) != 0 || !fine) return false;
    rename(kosmos_path, before);                                   // at every moment there is a whole file, under one of the two names
    return rename(fresh, kosmos_path) == 0;
}
static void *writer(void *) {                                      // a thread of its own: a picture must never wait for the disk
    List<uint8_t> mine;
    pthread_mutex_lock(&lock);
    for (;;) {
        while (!has_work) { writes = false; pthread_cond_broadcast(&done); pthread_cond_wait(&news, &lock); }
        const List<uint8_t> t = mine; mine = to_write; to_write = t;
        has_work = false;
        pthread_mutex_unlock(&lock);
        const bool fine = write_file(mine.data, mine.len);
        pthread_mutex_lock(&lock);
        failed = !fine;
        if (fine) file_bytes = mine.len;
    }
}

extern "C" int32_t k_kosmos_pack(void) {                            // gives back how many bytes the file has
    file_now.clear();
    for (int i = 0; i < 6; i++) file_now.push((uint8_t)"KOSMOS"[i]);
    file_now.push(VERSION); file_now.push(RULE);
    List<uint8_t> rest;
    Packer k(&rest, nullptr, nullptr);
    pack(k);
    k.finish();
    put_word(file_now, (u32)rest.len);
    for (int i = 0; i < rest.len; i++) file_now.push(rest[i]);
    put_word(file_now, crc(file_now.data, file_now.len));
    __builtin_free(rest.data);
    return file_now.len;
}
extern "C" int32_t k_kosmos_save(bool wait) {
    k_kosmos_pack();
    if (!kosmos_path[0]) return file_now.len;
    static bool started;
    pthread_mutex_lock(&lock);
    if (!started) { pthread_t t; started = pthread_create(&t, nullptr, writer, nullptr) == 0; if (started) pthread_detach(t); }
    to_write.clear();
    for (int i = 0; i < file_now.len; i++) to_write.push(file_now[i]);
    has_work = writes = true;
    pthread_cond_signal(&news);
    while (wait && writes && started) pthread_cond_wait(&done, &lock);
    pthread_mutex_unlock(&lock);
    return file_now.len;
}

static int read_from(const char *path) {                           // 1: here it is. 0: there is none. -1: it is damaged. -2: a newer app wrote it
    const int f = open(path, O_RDONLY);
    if (f < 0) return 0;
    struct stat about;
    int result = -1;
    if (fstat(f, &about) == 0 && about.st_size >= 16 && about.st_size < 1 << 28) {
        const i64 n = about.st_size;
        uint8_t *data = (uint8_t *)malloc((size_t)n);
        i64 at = 0;
        while (data && at < n) { const ssize_t r = read(f, data + at, (size_t)(n - at)); if (r <= 0) break; at += r; }
        if (data && at == n && !memcmp(data, "KOSMOS", 6) && word_at(data + n - 4) == crc(data, n - 4)) {
            if (data[6] > VERSION || data[7] > RULE) result = -2;
            else if ((i64)word_at(data + 8) + 16 == n) {
                Packer k(nullptr, data + 12, data + n - 4);
                pack(k);
                result = k.broken ? -1 : 1;
                if (result == 1) file_bytes = n;
                else { strokes.clear(); points.clear(); }
            }
        }
        free(data);
    }
    close(f);
    return result;
}
extern "C" void k_kosmos_new(uint32_t s) {
    seed = s;
    strokes.clear(); points.clear();
    memset(view, 0, sizeof view);
    places_changed();
}
extern "C" int32_t k_kosmos_load(void) {                            // as read_from; 2: the newest file was damaged, this is the one before
    const int one = read_from(kosmos_path);
    places_changed();
    if (one == 1 || one == -2) return one;                         // 0 and a file before it: the phone stopped between two names
    char before[600];
    snprintf(before, sizeof before, "%s.before", kosmos_path);
    const int two = read_from(before);
    places_changed();
    return two == 1 ? 2 : one;
}
extern "C" void k_kosmos_aside(void) {                              // a file that this app cannot read is never written over
    char aside[600];
    snprintf(aside, sizeof aside, "%s.unread", kosmos_path);
    rename(kosmos_path, aside);
}
extern "C" double k_kosmos_view(int32_t i) { return i >= 0 && i < VIEW ? view[i] : 0; }
extern "C" void k_kosmos_set_view(int32_t i, double v) { if (i >= 0 && i < VIEW) view[i] = v; }
extern "C" double k_kosmos_number(int32_t what) {                   // 0: bytes on the disk. 1: strokes. 2: points. 3: seed. 4: 1 if the last try to write did not work
    double v = 0;
    pthread_mutex_lock(&lock);
    switch (what) {
        case 0: v = (double)file_bytes; break;
        case 1: v = strokes.len; break;
        case 2: v = points.len; break;
        case 3: v = seed; break;
        case 4: v = failed; break;
    }
    pthread_mutex_unlock(&lock);
    return v;
}
