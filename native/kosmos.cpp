// The kosmos file (docs/05-KOSMOS-FILE.md): what the hands did, not what the world looks like. The rules make the world again from that.
//
//   name.kosmos    "KOSM", version, then everything as one packed number (below), then a check number (CRC-32)
//   name.journal   strokes that are newer than that file: each is added at once when the finger leaves the screen. "KOSJ", the check number of the file it belongs to, then
//                  for each stroke: length (2 bytes), the packed stroke, a check number
//
// Now and then, and when the game is closed, the whole file is written anew: completely, under another name, and only then it takes the place of the old one. A crash or an empty
// battery can cost the last moment, but never a kosmos. All writing is done by a thread of its own, so no picture waits for the memory of the phone.
#include "places.h"
#include "gpu.h"
#include <errno.h>
#include <math.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

enum { VERSION = 1, RULE = 1 };                 // RULE: the rule that makes the stone (relief.glsl). An old kosmos must look the same for ever, so old rules stay in the game
enum { EYE = 64, HOME = 70, HAND = 71, LAST = 72 };          // places, see kosmos.goose. LAST: the end of the last stroke

// ── Packing ─────────────────────────────────────────────────────────────────────────────

// A list of bytes that grows.
struct List {
    uint8_t *data = NULL; size_t len = 0, room = 0;
    void push(uint8_t b) { if (len == room) { room = room ? 2 * room : 256; data = (uint8_t *)realloc(data, room); } data[len++] = b; }
    void add(const void *from, size_t n) { for (size_t i = 0; i < n; i++) push(((const uint8_t *)from)[i]); }
    void add32(uint32_t v) { for (int i = 0; i < 4; i++) push((uint8_t)(v >> 8 * i)); }
    void clear() { len = 0; }
    void end() { free(data); data = NULL; len = room = 0; }
};
static uint32_t get32(const uint8_t *p) { return p[0] | (uint32_t)p[1] << 8 | (uint32_t)p[2] << 16 | (uint32_t)p[3] << 24; }
static uint32_t check_number(const uint8_t *p, size_t n) {
    uint32_t c = ~0u;
    for (size_t i = 0; i < n; i++) { c ^= p[i]; for (int k = 0; k < 8; k++) c = c >> 1 ^ (c & 1 ? 0xedb88320u : 0); }
    return ~c;
}

// Arithmetic coding, one yes or no after the other, as in LZMA: each question remembers how often the answer was yes, and an answer that was expected costs much less than one bit.
struct Chance { uint16_t p = 2048; uint8_t seen = 0; };          // p: of 4096, that the answer is no
struct Coder {
    bool writes;
    List *out = NULL;
    const uint8_t *in = NULL; size_t left = 0;
    uint64_t low = 0; uint32_t range = ~0u, code = 0; uint8_t cache = 0; uint64_t waiting = 1;
    bool bad = false;                                             // the file ended too early
    explicit Coder(List *to) : writes(true), out(to) {}
    Coder(const uint8_t *from, size_t n) : writes(false), in(from), left(n) { for (int i = 0; i < 5; i++) code = code << 8 | next(); }
    uint8_t next() { if (!left) { bad = true; return 0; } left--; return *in++; }
    void shift() {
        if ((uint32_t)low < 0xff000000u || low >> 32) {
            uint8_t carry = (uint8_t)(low >> 32), c = cache;
            do { out->push((uint8_t)(c + carry)); c = 0xff; } while (--waiting);
            cache = (uint8_t)(low >> 24);
        }
        waiting++;
        low = (uint64_t)((uint32_t)low << 8);
    }
    bool bit(Chance &c, bool v) {
        uint32_t bound = (range >> 12) * c.p;
        int speed = c.seen < 4 ? (c.seen++, c.seen + 1) : 5;      // it learns fast at first: most kosmoses are small
        if (writes) { if (v) { low += bound; range -= bound; } else range = bound; }
        else { v = code >= bound; if (v) { code -= bound; range -= bound; } else range = bound; }
        if (v) c.p = (uint16_t)(c.p - ((c.p - 32) >> speed)); else c.p = (uint16_t)(c.p + ((4064 - c.p) >> speed));
        while (range < 1u << 24) { range <<= 8; if (writes) shift(); else code = code << 8 | next(); }
        return v;
    }
    uint32_t plain(uint32_t v, int n) {                           // n bits that nobody can guess
        uint32_t r = 0;
        while (n--) {
            range >>= 1;
            bool b;
            if (writes) { b = v >> n & 1; if (b) low += range; } else { b = code >= range; if (b) code -= range; }
            r = r << 1 | b;
            while (range < 1u << 24) { range <<= 8; if (writes) shift(); else code = code << 8 | next(); }
        }
        return r;
    }
    void end() { if (writes) for (int i = 0; i < 5; i++) shift(); }
};
// Whole numbers of any size: how many bits, then the highest ones with what was learned, the rest as they are.
struct Size { Chance more[13], bits[13][64]; };
static int size_of(Coder &c, Size &s, int v) {                    // 0 to 8190
    int n = 0;
    if (c.writes) while ((v + 1) >> (n + 1)) n++;
    int k = 0;
    while (k < 12 && c.bit(s.more[k], k < n)) k++;
    int r = 1;
    for (int i = k - 1; i >= 0; i--) { bool b = c.bit(s.bits[k][r < 64 ? r : 63], (v + 1) >> i & 1); r = r << 1 | b; }
    return r - 1;
}
struct Whole { Size size; Chance top[4], minus; };                // for whole numbers with a sign, up to some thousand bits: `Long` below
struct Long { bool minus; int n; uint32_t w[2 * WORDS]; };        // n bits, the lowest word first
static void whole(Coder &c, Whole &m, Long &v) {
    if (!c.writes) { memset(&v, 0, sizeof v); }
    v.n = size_of(c, m.size, v.n);
    if (v.n > 32 * 2 * WORDS) { c.bad = true; v.n = 0; }
    if (!v.n) return;
    v.minus = c.bit(m.minus, v.minus);
    int at = v.n - 1;                                             // the highest bit is 1
    auto put = [&](int i, uint32_t b) { v.w[i >> 5] = (v.w[i >> 5] & ~(1u << (i & 31))) | b << (i & 31); };
    if (!c.writes) put(at, 1);
    if (at > 0) { at--; put(at, c.bit(m.top[v.n < 6 ? v.n - 2 < 3 ? v.n - 2 : 3 : 3], v.w[at >> 5] >> (at & 31) & 1)); }
    while (at > 0) {
        int n = at > 16 ? 16 : at;
        at -= n;
        uint32_t x = 0;
        if (c.writes) for (int i = n - 1; i >= 0; i--) x = x << 1 | (v.w[(at + i) >> 5] >> ((at + i) & 31) & 1);
        x = c.plain(x, n);
        if (!c.writes) for (int i = 0; i < n; i++) put(at + i, x >> i & 1);
    }
}
static int small(Coder &c, Whole &m, int v) {                     // an ordinary whole number
    Long l;
    memset(&l, 0, sizeof l);
    if (c.writes) { l.minus = v < 0; uint32_t a = (uint32_t)abs(v); l.w[0] = a; while (l.n < 32 && a >> l.n) l.n++; }
    whole(c, m, l);
    return l.minus ? -(int)l.w[0] : (int)l.w[0];
}

// The way from one place to another along one axis, in steps of 2^g units. Both are multiples of that.
static void between(Long &v, const Axis &from, const Axis &to, int g) {
    uint32_t a[2 * WORDS + 2], b[2 * WORDS + 2];
    int n = (128 - g + 31) / 32;
    if (n > 2 * WORDS) n = 2 * WORDS;
    for (int i = 0; i < n; i++) { a[i] = (uint32_t)bits(from, g + 32L * i); b[i] = (uint32_t)bits(to, g + 32L * i); }
    int64_t c = 0;
    memset(&v, 0, sizeof v);
    for (int i = 0; i < n; i++) { c += (int64_t)b[i] - a[i]; v.w[i] = (uint32_t)c; c >>= 32; }
    if (c < 0) { v.minus = true; uint64_t k = 1; for (int i = 0; i < n; i++) { k += (uint32_t)~v.w[i]; v.w[i] = (uint32_t)k; k >>= 32; } }
    for (int i = n - 1; i >= 0; i--) if (v.w[i]) { v.n = 32 * i + 32 - __builtin_clz(v.w[i]); break; }
}
static void walk_on(Axis &p, const Long &v, int g) {
    for (int i = 0; i < (v.n + 31) / 32; i++) if (v.w[i]) go(p, v.minus ? -(double)v.w[i] : (double)v.w[i], g + 32L * i);
}
static void rounded(Place &p, int g) {                            // down to multiples of 2^g
    for (int i = 0; i < 3; i++) for (int k = 0; k < WORDS; k++) {
        long low = 64L * (1 - k);
        if (low >= g) continue;
        p.a[i].w[k] = low + 64 <= g ? 0 : p.a[i].w[k] >> (g - low) << (g - low);
    }
    p.used = count_used(p);
}
static int grid_of(double size) { return (int)floor(size) - 3; }  // points of a stroke lie on a grid of at most an eighth of its radius

struct Model {
    Whole first[3], step[3], size, points, other;
    Chance more, kind[3];
    int was_kind = 0, was_size = 0;
};
// One stroke: its kind, how large it is, and its points, each seen from the one before. Reading adds it to the world. Gives back its pieces.
static int stroke(Coder &c, Model &m, Place &last, int at) {
    Piece *p = c.writes ? piece_at(at) : NULL;
    int count = 0;
    if (p) for (count = 1; piece_at(at + count) && piece_at(at + count)->joined; count++) {}
    bool dot = p && count == 1 && !memcmp(p->a.a, p->b.a, sizeof p->a.a);
    int points = p ? dot ? 1 : count + 1 : 0;
    int kind = c.bit(m.kind[m.was_kind], p && p->kind == 2) ? 2 : 1;
    m.was_kind = kind;
    int size4 = p ? (int)lrint(p->size * 4) : 0;
    size4 = m.was_size += small(c, m.size, size4 - m.was_size);
    points = small(c, m.points, points);
    int g = grid_of(size4 / 4.0);
    if (c.bad || points < 1 || points > STROKES + 1 || g < 128 - 64 * WORDS || size4 > 4 * 40) { c.bad = true; return 0; }
    rounded(last, g);
    for (int i = 0; i < points; i++) {
        Place to = last;
        for (int k = 0; k < 3; k++) {
            Long v;
            if (p) between(v, last.a[k], (i == 0 ? p->a : piece_at(at + i - 1)->b).a[k], g);
            whole(c, (i ? m.step : m.first)[k], v);
            walk_on(to.a[k], v, g);
        }
        to.used = count_used(to);
        if (c.bad) return 0;
        if (!p && (i > 0 || points == 1)) {
            places[HAND] = last; places[LAST] = to;
            if (points == 1) places[HAND] = to;
            if (k_stroke(kind, size4 / 4.0, HAND, LAST, i > 1) < 0) return count;
            count++;
        }
        last = to;
    }
    return count;
}

// ── The view ────────────────────────────────────────────────────────────────────────────

static double view_now[12];                                       // see `Seen` in kosmos.goose: right, up, ahead (9 numbers), log2 of how far the ground is, in units, and two unused ones
struct ViewModel { Whole a[3], b, c; };
static void view(Coder &c, ViewModel &m) {
    int e = c.writes ? (int)floor(view_now[9]) - 14 : 0;           // finer than that nobody can see where the eye is
    if (c.writes && e < 128 - 64 * WORDS) e = 128 - 64 * WORDS;
    e = small(c, m.b, e);
    view_now[9] = e + 14.5;
    for (int which = 0; which < 2; which++) {
        Place to = planet, from = places[which ? HOME : EYE];
        int g = which ? 0 : e;                                    // home: to half a millimetre
        rounded(from, g);
        for (int k = 0; k < 3; k++) {
            Long v;
            if (c.writes) between(v, planet.a[k], from.a[k], g);
            whole(c, m.a[k], v);
            if (!c.writes) walk_on(to.a[k], v, g);
        }
        to.used = count_used(to);
        if (!c.writes && !c.bad) places[which ? HOME : EYE] = to;
    }
    for (int i = 0; i < 9; i++) if (i < 3 || i > 5) {              // the third direction follows from the other two
        int v = (int)c.plain(c.writes ? (uint32_t)lrint((view_now[i] * 0.5 + 0.5) * 65535) : 0, 16);
        if (!c.writes) view_now[i] = v / 65535.0 * 2 - 1;
    }
}

// ── The thread that writes ──────────────────────────────────────────────────────────────

struct Job { char path[600]; uint8_t *data; size_t len; bool adds; char then_remove[600]; Job *next; };
static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t wake = PTHREAD_COND_INITIALIZER, idle = PTHREAD_COND_INITIALIZER;
static Job *jobs, **last_job = &jobs;
static bool started, busy;
static int failed;                                                // errno of the last thing that could not be written
static bool whole_next;                                           // the journal is torn, or belongs to another file: nothing may be added to it, the next thing to write is the whole file

static void done(const Job &j) {
    pthread_mutex_lock(&lock);
    bool no_use = j.adds && whole_next;                           // nobody could read it there. The stroke is still in memory, and the whole file will hold it
    pthread_mutex_unlock(&lock);
    if (no_use) return;
    char other[610];
    snprintf(other, sizeof other, j.adds ? "%s" : "%s.new", j.path);
    FILE *f = fopen(other, j.adds ? "ab" : "wb");
    bool ok = f && fwrite(j.data, 1, j.len, f) == j.len && fflush(f) == 0 && fsync(fileno(f)) == 0;
    int why = errno;
    if (f && fclose(f) != 0) ok = false;
    if (ok && !j.adds) { ok = rename(other, j.path) == 0; why = errno; }
    if (ok && j.then_remove[0]) unlink(j.then_remove);
    pthread_mutex_lock(&lock);
    failed = ok ? 0 : why ? why : EIO;
    if (!ok) whole_next = true; else if (!j.adds) whole_next = false;
    pthread_mutex_unlock(&lock);
}
static void *writer(void *) {
    pthread_mutex_lock(&lock);
    for (;;) {
        while (!jobs) { busy = false; pthread_cond_broadcast(&idle); pthread_cond_wait(&wake, &lock); }
        busy = true;
        Job *j = jobs;
        jobs = j->next;
        if (!jobs) last_job = &jobs;
        pthread_mutex_unlock(&lock);
        done(*j);
        free(j->data); free(j);
        pthread_mutex_lock(&lock);
    }
    return NULL;
}
static void write_it(const char *path, const List &what, bool adds, const char *then_remove) {
    Job *j = (Job *)calloc(1, sizeof *j);
    snprintf(j->path, sizeof j->path, "%s", path);
    if (then_remove) snprintf(j->then_remove, sizeof j->then_remove, "%s", then_remove);
    j->data = (uint8_t *)malloc(what.len + 1); memcpy(j->data, what.data, what.len); j->len = what.len; j->adds = adds;
    pthread_mutex_lock(&lock);
    if (!started) { pthread_t t; started = pthread_create(&t, NULL, writer, NULL) == 0; if (started) pthread_detach(t); }
    if (started) { *last_job = j; last_job = &j->next; busy = true; pthread_cond_signal(&wake); }
    pthread_mutex_unlock(&lock);
    if (!started) { done(*j); free(j->data); free(j); }
}

// ── For the game (src/kosmos.goose) ─────────────────────────────────────────────────────

static char path[600], journal[600];
static uint32_t belongs;                                          // the check number of the file that the journal goes with
static size_t file_bytes, journal_bytes;
static int saved;                                                 // so many pieces are in the file or in the journal

static bool read_all(const char *name, List &to) {
    FILE *f = fopen(name, "rb");
    if (!f) return false;
    uint8_t part[4096];
    size_t n;
    while ((n = fread(part, 1, sizeof part, f)) > 0) to.add(part, n);
    fclose(f);
    return true;
}
static void last_place(Place &last) {                             // where the last saved stroke ended
    Piece *p = piece_at(saved - 1);
    last = p ? p->b : planet;
}
static void write_whole(void) {
    static List out;
    out.clear();
    out.add("KOSM", 4);
    out.push(VERSION);
    Coder c(&out);
    Model m;
    ViewModel v;
    small(c, m.other, RULE);
    small(c, m.other, 0);                                        // the start number of the world: there is one planet so far
    view(c, v);
    Place last = planet;
    int n = k_strokes(), at = 0;
    while (at < n) { c.bit(m.more, true); at += stroke(c, m, last, at); }
    c.bit(m.more, false);
    c.end();
    while (out.len > 5 && !out.data[out.len - 1]) out.len--;      // zeros at the end are read back as zeros
    belongs = check_number(out.data, out.len);
    out.add32(belongs);
    write_it(path, out, false, journal);
    file_bytes = out.len; journal_bytes = 0; saved = n;
}

// Opens a kosmos. 0: it is new. 1: it was read. -1: there is a file, but it is broken; it is kept beside the new one. -2: it was made by a newer version of the game.
extern "C" int32_t k_kosmos_open(Bytes name) {
    snprintf(path, sizeof path, "%.*s", (int)name.len, (const char *)name.data);
    snprintf(journal, sizeof journal, "%.*s.journal", (int)name.len, (const char *)name.data);
    k_strokes_end(0);
    saved = 0; file_bytes = journal_bytes = 0; belongs = 0;
    pthread_mutex_lock(&lock); whole_next = false; failed = 0; pthread_mutex_unlock(&lock);        // everything of the last kosmos is written: k_kosmos_close waited for it
    static List in;
    in.clear();
    if (!read_all(path, in)) return 0;
    int how = 1;
    if (in.len >= 5 && !memcmp(in.data, "KOSM", 4) && in.data[4] > VERSION) return -2;
    if (in.len < 10 || memcmp(in.data, "KOSM", 4) || check_number(in.data, in.len - 4) != get32(in.data + in.len - 4)) how = -1;
    else {
        size_t n = in.len - 4;
        file_bytes = in.len; belongs = get32(in.data + n);
        in.len = n;
        for (int i = 0; i < 16; i++) in.push(0);
        Coder c(in.data + 5, in.len - 5);
        Model m;
        ViewModel v;
        if (small(c, m.other, 0) != RULE) how = -2;
        small(c, m.other, 0);
        if (how == 1) view(c, v);
        Place last = planet;
        while (how == 1 && !c.bad && c.bit(m.more, false)) stroke(c, m, last, 0);
        if (c.bad) how = -1;
    }
    if (how == -1) {
        char aside[640];
        snprintf(aside, sizeof aside, "%s.broken", path);
        rename(path, aside);
        snprintf(aside, sizeof aside, "%s.broken", journal);
        rename(journal, aside);
        k_strokes_end(0);
        file_bytes = 0; belongs = 0;
        return how;
    }
    if (how == -2) { k_strokes_end(0); path[0] = 0; return how; }
    saved = k_strokes();
    // What happened after the file was written.
    in.clear();
    size_t at = 0;
    if (read_all(journal, in) && in.len >= 8 && !memcmp(in.data, "KOSJ", 4) && get32(in.data + 4) == belongs) {
        at = 8;
        while (at + 2 <= in.len) {
            size_t n = in.data[at] | (size_t)in.data[at + 1] << 8;
            if (at + 2 + n + 4 > in.len || check_number(in.data + at + 2, n) != get32(in.data + at + 2 + n)) break;             // it was cut off in the middle: the last moment is lost
            Coder c(in.data + at + 2, n);
            Model m;
            Place last;
            last_place(last);
            stroke(c, m, last, 0);
            saved = k_strokes();
            at += 2 + n + 4;
        }
        journal_bytes = at;
    }
    if (at != in.len) { pthread_mutex_lock(&lock); whole_next = true; pthread_mutex_unlock(&lock); }
    return 1;
}
extern "C" void k_kosmos_view(double *to) { memcpy(to, view_now, sizeof view_now); }
// Writes the whole file. `from`: the view.
extern "C" void k_kosmos_save(const double *from) { if (!path[0]) return; memcpy(view_now, from, sizeof view_now); write_whole(); }
// The newest strokes go into the journal at once. true: that is not possible, the whole file has to be written instead.
extern "C" bool k_kosmos_add(void) {
    if (!path[0]) return false;
    pthread_mutex_lock(&lock); bool whole = whole_next; pthread_mutex_unlock(&lock);
    if (whole) return true;
    static List out;
    out.clear();
    if (!journal_bytes) { out.add("KOSJ", 4); out.add32(belongs); }
    int n = k_strokes();
    while (saved < n) {
        static List one;
        one.clear();
        Coder c(&one);
        Model m;
        Place last;
        last_place(last);
        saved += stroke(c, m, last, saved);
        c.end();
        if (one.len > 65535) return true;
        out.push((uint8_t)one.len); out.push((uint8_t)(one.len >> 8));
        out.add(one.data, one.len);
        out.add32(check_number(one.data, one.len));
    }
    journal_bytes += out.len;
    write_it(journal, out, true, NULL);
    return false;
}
extern "C" int64_t k_kosmos_bytes(int32_t of_journal) { return (int64_t)(of_journal ? journal_bytes : file_bytes); }
extern "C" int32_t k_kosmos_trouble(void) { pthread_mutex_lock(&lock); int f = failed; pthread_mutex_unlock(&lock); return f; }
extern "C" void k_kosmos_close(void) {                            // waits until all of it is written
    pthread_mutex_lock(&lock);
    while (started && (jobs || busy)) pthread_cond_wait(&idle, &lock);
    pthread_mutex_unlock(&lock);
}
