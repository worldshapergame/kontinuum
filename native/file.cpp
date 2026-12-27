// The kosmos file (docs/05-KOSMOS-FILE.md): what the hands did, packed as small as it gets. And the journal beside it, so that at most the last moment is lost.
#include "kosmos.h"
#include <cerrno>
#include <condition_variable>
#include <cstdlib>
#include <fcntl.h>
#include <mutex>
#include <string>
#include <thread>
#include <unistd.h>

namespace {

// ── Packing ─────────────────────────────────────────────────────────────────────────────

// Every bit costs the less, the better it was guessed from the bits of its kind before (a range coder, as in LZMA).
struct Guess { uint16_t p = 2048; };                               // of 4096: how likely a 0 is
struct Writer {
    std::vector<uint8_t> out;
    uint64_t low = 0; uint32_t range = 0xffffffffu; uint8_t held = 0; uint64_t waiting = 1;
    void shift() {
        if ((uint32_t)low < 0xff000000u || low >> 32) {
            uint8_t c = held;
            do { out.push_back((uint8_t)(c + (uint8_t)(low >> 32))); c = 0xff; } while (--waiting);
            held = (uint8_t)(low >> 24);
        }
        waiting++;
        low = (low & 0x00ffffffu) << 8;
    }
    void bit(Guess &g, int &b) {
        uint32_t half = (range >> 12) * g.p;
        if (!b) { range = half; g.p = (uint16_t)(g.p + ((4096 - g.p) >> 4)); } else { low += half; range -= half; g.p = (uint16_t)(g.p - (g.p >> 4)); }
        while (range < 1u << 24) { range <<= 8; shift(); }
    }
    void even(int &b) { range >>= 1; if (b) low += range; while (range < 1u << 24) { range <<= 8; shift(); } }
    std::vector<uint8_t> done() {
        for (int i = 0; i < 5; i++) shift();
        while (!out.empty() && !out.back()) out.pop_back();       // zeros at the end come back by themselves
        if (!out.empty()) out.erase(out.begin());                  // the first one is always 0
        return out;
    }
};
struct Reader {
    const uint8_t *data; size_t n, at = 0;
    uint32_t range = 0xffffffffu, code = 0;
    Reader(const uint8_t *d, size_t len) : data(d), n(len) { for (int i = 0; i < 4; i++) next(); }
    void next() { code = code << 8 | (at < n ? data[at] : 0); at++; }
    bool over() const { return at > n + 8; }                       // read far more than there was: not a kosmos
    void bit(Guess &g, int &b) {
        uint32_t half = (range >> 12) * g.p;
        if (code < half) { range = half; b = 0; g.p = (uint16_t)(g.p + ((4096 - g.p) >> 4)); } else { code -= half; range -= half; b = 1; g.p = (uint16_t)(g.p - (g.p >> 4)); }
        while (range < 1u << 24) { range <<= 8; next(); }
    }
    void even(int &b) { range >>= 1; b = code >= range; if (b) code -= range; while (range < 1u << 24) { range <<= 8; next(); } }
};
// Whole numbers: first how many bits, then the bits. One function for both ways, so that they can never differ.
struct Number { Guess sign, bits[512], top[257]; };
template <class C> void number(C &c, Number &g, Big &v, bool with_sign = true) {
    int below = v.below();
    Big a = below ? -v : v;
    int n = bits_of(a), tree = 1;
    if (with_sign) c.bit(g.sign, below);
    for (int i = 8; i >= 0; i--) { int b = n >> i & 1; c.bit(g.bits[tree], b); tree = tree * 2 + b; }
    n = tree - 512;
    if (n > 256) n = 256;
    Big r = big(n > 0);
    for (int i = n - 2; i >= 0; i--) {
        int b = (int)((a >> i).w[0] & 1);
        if (i == n - 2) c.bit(g.top[n], b); else c.even(b);
        r = (r << 1) + big((uint64_t)b);
    }
    v = below ? -r : r;
}
template <class C> void small(C &c, Number &g, int64_t &v) { Big b = v < 0 ? -big((uint64_t)-v) : big((uint64_t)v); number(c, g, b); v = b.below() ? -(int64_t)(-b).w[0] : (int64_t)b.w[0]; }
template <class C> void fraction(C &c, Number &g, double &v) { int64_t n = std::llround(v * 1048576); small(c, g, n); v = (double)n / 1048576; }

struct Guesses { Guess carve; Number size, first, many, step, place, view; };
Place rounded(const Place &p, int g) {
    Place r = p;
    if (g > 0) for (Big &a : r.at) a = (a + (big(1) << (g - 1))) >> g << g;
    return r;
}
template <class C> bool stroke(C &c, Guesses &g, Stroke &s, int &size, Place &before) {
    int carve = s.carve;
    c.bit(g.carve, carve); s.carve = carve;
    int64_t more = s.size - size, many = (int64_t)s.points.size();
    small(c, g.size, more); s.size = size = (int)(size + more);
    small(c, g.many, many);
    if (many < 1 || many > 1 << 20 || s.size < 0 || s.size > 8 * 250) return false;
    s.points.resize((size_t)many);
    int grid = grid_of(s.size);
    Place from = rounded(before, grid);
    for (size_t i = 0; i < s.points.size(); i++) {
        for (int k = 0; k < 3; k++) {
            Big d = shift_signed(s.points[i].at[k] - from.at[k], grid);
            number(c, i ? g.step : g.first, d);
            s.points[i].at[k] = from.at[k] + (d << grid);
        }
        from = s.points[i];
    }
    before = from;
    return true;
}
template <class C> void vec(C &c, Number &g, Vec &v) { fraction(c, g, v.x); fraction(c, g, v.y); fraction(c, g, v.z); }
template <class C> void place(C &c, Number &g, Place &p, const Place &from) { for (int i = 0; i < 3; i++) { Big d = p.at[i] - from.at[i]; number(c, g, d); p.at[i] = from.at[i] + d; } }
template <class C> bool all(C &c, Kosmos &k) {
    Guesses *g = new Guesses;
    int64_t rule = k.rule, many = (int64_t)k.strokes.size(), scale = std::llround(256 * std::log2(k.scale));
    small(c, g->view, rule); k.rule = (uint32_t)rule;
    place(c, g->place, k.body, start_of_strokes()); place(c, g->place, k.eye, k.body);
    vec(c, g->view, k.body_ahead); vec(c, g->view, k.body_up); vec(c, g->view, k.eye_ahead); vec(c, g->view, k.eye_up);
    small(c, g->view, scale); k.scale = std::exp2(scale / 256.0);
    small(c, g->many, many);
    bool fine = many >= 0 && many < 1 << 24 && rule == 1;
    if (fine) k.strokes.resize((size_t)many);
    int size = 0;
    Place before = start_of_strokes();
    for (size_t i = 0; fine && i < k.strokes.size(); i++) fine = stroke(c, *g, k.strokes[i], size, before);
    delete g;
    return fine;
}

uint32_t sum_of(const uint8_t *data, size_t n) {                   // CRC-32
    uint32_t c = ~0u;
    for (size_t i = 0; i < n; i++) { c ^= data[i]; for (int k = 0; k < 8; k++) c = c >> 1 ^ (c & 1 ? 0xedb88320u : 0); }
    return ~c;
}
const uint8_t MARK[4] = { 'K', 'O', 'S', 1 };                      // the last one: how the file is packed
void put_sum(std::vector<uint8_t> &v) { uint32_t s = sum_of(v.data(), v.size()); for (int i = 0; i < 4; i++) v.push_back((uint8_t)(s >> (8 * i))); }
bool right_sum(const uint8_t *data, size_t n) { if (n < 4) return false; uint32_t s = sum_of(data, n - 4); for (int i = 0; i < 4; i++) if (data[n - 4 + i] != (uint8_t)(s >> (8 * i))) return false; return true; }
}                                                                  // namespace

std::vector<uint8_t> pack(const Kosmos &k) {
    Writer w;
    Kosmos copy = k;
    all(w, copy);
    std::vector<uint8_t> body = w.done(), out(MARK, MARK + 4);
    out.insert(out.end(), body.begin(), body.end());
    put_sum(out);
    return out;
}
bool unpack(const uint8_t *data, size_t n, Kosmos &to) {
    if (n < 12 || memcmp(data, MARK, 4) || !right_sum(data, n)) return false;
    Reader r(data + 4, n - 8);
    return all(r, to) && !r.over();
}
std::vector<uint8_t> pack_stroke(const Stroke &s, const Place &before) {
    Writer w;
    Guesses *g = new Guesses;
    Stroke copy = s;
    int size = 0;
    Place from = before;
    stroke(w, *g, copy, size, from);
    delete g;
    return w.done();
}
bool unpack_stroke(const uint8_t *data, size_t n, const Place &before, Stroke &to) {
    Reader r(data, n);
    Guesses *g = new Guesses;
    int size = 0;
    Place from = before;
    bool fine = stroke(r, *g, to, size, from);
    delete g;
    return fine && !r.over();
}

// ── The file ────────────────────────────────────────────────────────────────────────────

namespace {
bool read_file(const std::string &path, std::vector<uint8_t> &to) {
    FILE *f = fopen(path.c_str(), "rb");
    if (!f) return false;
    uint8_t piece[4096];
    to.clear();
    for (size_t n; (n = fread(piece, 1, sizeof piece, f)) > 0;) to.insert(to.end(), piece, piece + n);
    fclose(f);
    return true;
}
bool write_all(int f, const uint8_t *data, size_t n) {
    while (n) { ssize_t k = write(f, data, n); if (k < 0 && errno == EINTR) continue; if (k <= 0) return false; data += k; n -= (size_t)k; }
    return true;
}
// The new file is complete on the disk before it takes the place of the old one.
bool replace_file(const std::string &path, const std::vector<uint8_t> &data) {
    std::string fresh = path + ".new";
    int f = open(fresh.c_str(), O_WRONLY | O_CREAT | O_TRUNC, 0600);
    if (f < 0) return false;
    bool fine = write_all(f, data.data(), data.size()) && fsync(f) == 0;
    fine = close(f) == 0 && fine;
    if (!fine || rename(fresh.c_str(), path.c_str())) { unlink(fresh.c_str()); return false; }
    size_t slash = path.rfind('/');
    int folder = open(slash == std::string::npos ? "." : path.substr(0, slash).c_str(), O_RDONLY);
    if (folder >= 0) { fsync(folder); close(folder); }
    return true;
}

// Writing takes milliseconds, and no picture may wait for it: a thread of its own does it.
struct Keeper {
    std::mutex lock; std::condition_variable wake, done;
    std::thread thread;
    bool started = false, end = false, busy = false, failed = false;
    std::string path;
    std::vector<uint8_t> whole, more;                              // to be written: the whole file, or more of the journal
    bool has_whole = false;
    int64_t bytes = 0;
    void run() {
        std::unique_lock<std::mutex> hold(lock);
        while (true) {
            wake.wait(hold, [&] { return end || has_whole || !more.empty(); });
            if (!has_whole && more.empty()) return;
            busy = true;
            std::string to = path;
            bool fine = true;
            if (has_whole) {                                       // first the file, then the journal: a stroke that came in between is not in this file yet
                std::vector<uint8_t> data; data.swap(whole);
                has_whole = false;
                hold.unlock();
                fine = replace_file(to, data) && fine;
                if (fine) unlink((to + ".journal").c_str());       // everything in it is in the file now
                hold.lock();
                if (fine) bytes = (int64_t)data.size();
            }
            if (!has_whole && !more.empty()) {
                std::vector<uint8_t> data; data.swap(more);
                hold.unlock();
                int f = open((to + ".journal").c_str(), O_WRONLY | O_CREAT | O_APPEND, 0600);
                bool written = f >= 0 && write_all(f, data.data(), data.size()) && fsync(f) == 0;
                if (f >= 0) close(f);
                hold.lock();
                fine = fine && written;
            }
            failed = !fine;
            busy = false;
            done.notify_all();
        }
    }
    void start() { if (!started) { started = true; end = false; thread = std::thread([this] { run(); }); } }
    void wait() { std::unique_lock<std::mutex> hold(lock); if (started) done.wait(hold, [&] { return !busy && !has_whole && more.empty(); }); }
    void stop() { if (!started) return; { std::lock_guard<std::mutex> hold(lock); end = true; } wake.notify_all(); thread.join(); started = false; }
} keeper;
int64_t in_journal;
}                                                                  // namespace

extern "C" {
void k_kosmos_new(void);
bool k_kosmos_open(const uint8_t *data, int64_t n);
void k_kosmos_view(void);
void k_file_save(bool wait);
const Kosmos *k_kosmos(void);

// Opens this file, or begins a new kosmos if there is none. 0: new, 1: opened, 2: there is a file, but it is damaged: it stays beside as .damaged, and a new one begins.
int32_t k_file_open(Bytes path) {
    keeper.stop();
    keeper.path.assign((const char *)path.data, (size_t)path.len);
    keeper.failed = false; keeper.bytes = 0; in_journal = 0;
    std::vector<uint8_t> data;
    int32_t how = 0;
    if (read_file(keeper.path, data)) {
        how = k_kosmos_open(data.data(), (int64_t)data.size()) ? 1 : 2;
        keeper.bytes = (int64_t)data.size();
        if (how == 2) { rename(keeper.path.c_str(), (keeper.path + ".damaged").c_str()); rename((keeper.path + ".journal").c_str(), (keeper.path + ".journal.damaged").c_str()); }
    } else k_kosmos_new();
    std::vector<uint8_t> journal;
    if (how != 2 && read_file(keeper.path + ".journal", journal) && !journal.empty()) {        // the game ended before the file was written: what the journal knows comes back
        Kosmos k = *k_kosmos();
        size_t at = 0, had = k.strokes.size();
        Place before = k.strokes.empty() ? start_of_strokes() : k.strokes.back().points.back();
        while (at + 10 <= journal.size()) {
            size_t n = journal[at] | (size_t)journal[at + 1] << 8, number = journal[at + 2] | (size_t)journal[at + 3] << 8 | (size_t)journal[at + 4] << 16;
            Stroke s;
            if (at + 5 + n + 4 > journal.size() || !right_sum(&journal[at], n + 9)) break;     // the last one was cut off
            if (number == k.strokes.size()) {                      // else it is in the file already
                if (!unpack_stroke(&journal[at + 5], n, before, s)) break;
                before = s.points.back();
                k.strokes.push_back(s);
            }
            at += n + 9;
        }
        if (k.strokes.size() > had) {
            std::vector<uint8_t> whole = pack(k);
            k_kosmos_open(whole.data(), (int64_t)whole.size());
            how = 1;
        }
        k_file_save(false);                                        // into the file with it. A journal with a broken end must not grow: nothing behind the break would be found
    }
    return how;
}
// The newest stroke goes to the journal.
void k_file_add(void) {
    const Kosmos *k = k_kosmos();
    if (k->strokes.empty()) return;
    size_t number = k->strokes.size() - 1;
    Place before = number ? k->strokes[number - 1].points.back() : start_of_strokes();
    std::vector<uint8_t> data = pack_stroke(k->strokes.back(), before), one;
    if (data.size() > 65535) return;
    one = { (uint8_t)data.size(), (uint8_t)(data.size() >> 8), (uint8_t)number, (uint8_t)(number >> 8), (uint8_t)(number >> 16) };
    one.insert(one.end(), data.begin(), data.end());
    put_sum(one);
    { std::lock_guard<std::mutex> hold(keeper.lock); keeper.more.insert(keeper.more.end(), one.begin(), one.end()); }
    in_journal += (int64_t)one.size();
    keeper.start();
    keeper.wake.notify_all();
}
// The whole file. `wait`: until it is on the disk.
void k_file_save(bool wait) {
    k_kosmos_view();
    std::vector<uint8_t> data = pack(*k_kosmos());
    { std::lock_guard<std::mutex> hold(keeper.lock); keeper.whole.swap(data); keeper.has_whole = true; keeper.more.clear(); }
    in_journal = 0;
    keeper.start();
    keeper.wake.notify_all();
    if (wait) keeper.wait();
}
int64_t k_file_journal(void) { return in_journal; }
int64_t k_file_bytes(void) { std::lock_guard<std::mutex> hold(keeper.lock); return keeper.bytes; }
int64_t k_file_would_be(void) { return (int64_t)pack(*k_kosmos()).size(); }
bool k_file_fine(void) { std::lock_guard<std::mutex> hold(keeper.lock); return !keeper.failed; }
void k_file_close(void) { keeper.stop(); }
}
