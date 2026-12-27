// The kosmos file (docs/05-KOSMOS-FILE.md): what the hands did, and where the eye was. Packed with an adaptive coder for single yes-or-no questions: it learns how likely each answer
// is, and an answer that was likely costs next to nothing. New strokes go to the end, so saving costs no more when the kosmos has grown large. A thread of its own writes: first a
// new file, completely, and only then it takes the place of the old one. So a crash or an empty battery can not destroy a kosmos.
#include "world.h"
#include <condition_variable>
#include <cstdio>
#include <cstring>
#include <mutex>
#include <string>
#include <thread>
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>

namespace {
using world::Piece;

const uint8_t MARK[4] = { 'K', 'O', 'S', 1 };                       // the last one: the version of this file, and of the rules of the stone

// ── Packing ─────────────────────────────────────────────────────────────────────────────

struct Chance { uint16_t p = 2048; };                               // of 4096: how likely a 0 is
struct Pack {                                                       // the coder of LZMA, which is free to use
    std::vector<uint8_t> out;
    uint64_t low = 0;
    uint32_t range = ~0u;
    uint8_t held = 0;
    int64_t many = 1;
    void shift() {
        if ((uint32_t)low < 0xff000000u || low >> 32) {
            uint8_t carry = (uint8_t)(low >> 32), next = held;
            do { out.push_back((uint8_t)(next + carry)); next = 0xff; } while (--many);
            held = (uint8_t)(low >> 24);
        }
        many++;
        low = (low & 0x00ffffffu) << 8;
    }
    int bit(Chance &c, int b) {
        uint32_t part = (range >> 12) * c.p;
        if (b) { low += part; range -= part; c.p = (uint16_t)(c.p - (c.p >> 4)); } else { range = part; c.p = (uint16_t)(c.p + ((4096 - c.p) >> 4)); }
        while (range < 1u << 24) { shift(); range <<= 8; }
        return b;
    }
    int even(int b) { range >>= 1; if (b) low += range; while (range < 1u << 24) { shift(); range <<= 8; } return b; }          // 0 and 1 are equally likely
    void finish() { for (int i = 0; i < 5; i++) shift(); }
};
struct Unpack {
    const uint8_t *in, *end;
    uint32_t code = 0, range = ~0u;
    Unpack(const uint8_t *from, const uint8_t *to) : in(from), end(to) { for (int i = 0; i < 5; i++) code = code << 8 | next(); }
    uint8_t next() { return in < end ? *in++ : (in++, 0); }
    bool over() const { return in > end + 8; }                      // more was read than there is
    int bit(Chance &c, int) {
        uint32_t part = (range >> 12) * c.p;
        int b = code >= part;
        if (b) { code -= part; range -= part; c.p = (uint16_t)(c.p - (c.p >> 4)); } else { range = part; c.p = (uint16_t)(c.p + ((4096 - c.p) >> 4)); }
        while (range < 1u << 24) { code = code << 8 | next(); range <<= 8; }
        return b;
    }
    int even(int) { range >>= 1; int b = code >= range; if (b) code -= range; while (range < 1u << 24) { code = code << 8 | next(); range <<= 8; } return b; }
};

// The same functions pack and unpack: `v` goes in, and what comes out is what the file says. So the two can not differ.
struct Number { Chance zero, minus, more[64], top[64]; };           // first how many digits, then the digits. Small ones are cheap
template <class C> int64_t number(C &c, Number &n, int64_t v) {
    if (!c.bit(n.zero, v != 0)) return 0;
    int minus = c.bit(n.minus, v < 0);
    uint64_t u = (uint64_t)(minus ? -v : v), got = 1;
    int digits = 0;
    while (digits < 62 && c.bit(n.more[digits], u >> digits > 1)) digits++;
    for (int i = digits - 1; i >= 0; i--) { int b = (int)(u >> i & 1); got = got << 1 | (uint64_t)(i == digits - 1 ? c.bit(n.top[digits], b) : c.even(b)); }
    return minus ? -(int64_t)got : (int64_t)got;
}
template <class C> Big large(C &c, Number &n, const Big &v) {       // a whole number with any many digits
    Big u = v.negative() ? v.minus() : v;
    int digits = 0;
    if (!v.zero()) { digits = u.high() * 64; while (digits > 0 && !(u.bits(digits - 1) & 1)) digits--; }
    digits = (int)number(c, n, digits);
    if (digits <= 0 || digits > 100000 || c.even(0) != 0) return Big();
    int minus = c.even(v.negative());
    Big got;
    for (int i = digits; i > 0;) {
        int part = std::min(i, 32);
        i -= part;
        uint64_t w = u.bits(i) & ((1ull << part) - 1), x = 0;
        for (int k = part - 1; k >= 0; k--) x = x << 1 | (uint64_t)c.even((int)(w >> k & 1));
        got = got.times2(part) + Big::whole((int64_t)x);
    }
    return minus ? got.minus() : got;
}

struct Model { Chance go_on, starts[2], add, same_size; Number size, far, digits, step[3], next[3]; Piece last{}; int64_t was[3] = { 0, 0, 0 }; bool any = false; };
template <class C> bool piece(C &c, Model &m, Piece &p) {           // false: that was the last one
    if (!c.bit(m.go_on, 1)) return false;
    p.starts = c.bit(m.starts[m.any && m.last.starts], p.starts) != 0;
    if (p.starts) {
        p.add = c.bit(m.add, p.add) != 0;
        p.size = m.last.size + (int)number(c, m.size, p.size - m.last.size);
        int g = world::grid_of(p.size);
        for (int k = 0; k < 3; k++) {                               // where it begins, from the end of the stroke before
            Big from = m.last.b.x[k].cut(g);
            p.a.x[k] = from + large(c, m.digits, (p.a.x[k] - from).times2(-g)).times2(g);
        }
        m.was[0] = m.was[1] = m.was[2] = 0;
    } else { p.add = m.last.add; p.size = m.last.size; p.a = m.last.b; }
    int g = world::grid_of(p.size);
    for (int k = 0; k < 3; k++) {
        int64_t way = (int64_t)(p.b.x[k] - p.a.x[k]).times2(-g).num(), guess = m.was[k] / 2;
        way = guess + number(c, p.starts ? m.step[k] : m.next[k], way - guess);
        p.b.x[k] = p.a.x[k] + Big::whole(way).times2(g);
        m.was[k] = way;
    }
    m.last = p; m.any = true;
    return true;
}

// ── The kosmos that is open ─────────────────────────────────────────────────────────────

const int VIEW = 95, HOME = 94;                                     // free places of world.cpp: where the eye is, and where you stand in your own size
struct { std::string path; Pack pack; Model model; size_t packed = 0; double look[9] = {}; } open_one;

void bytes(std::vector<uint8_t> &to, const void *from, size_t n) { const uint8_t *b = (const uint8_t *)from; to.insert(to.end(), b, b + n); }
uint32_t sum_of(const uint8_t *b, size_t n) {                       // CRC-32
    uint32_t c = ~0u;
    for (size_t i = 0; i < n; i++) { c ^= b[i]; for (int k = 0; k < 8; k++) c = c >> 1 ^ (0xedb88320u & (0u - (c & 1))); }
    return ~c;
}
// Where the eye is: its unit, its place, and which way it looks. Only as exact as one can see.
template <class C> void view(C &c, double look[9]) {
    Number n, digits;
    for (int i : { VIEW, HOME }) {
        int U = (int)number(c, n, world::unit_of(i));
        world::set_unit(i, U);
        for (Big &x : world::free_place(i).x) x = large(c, digits, x.times2(-U).cut(0)).times2(U);
        world::place_changed(i);
    }
    for (int k = 0; k < 9; k++) look[k] = (double)number(c, n, (int64_t)std::llround(look[k] * 65536)) / 65536;
}
// The whole file as it would be now.
std::vector<uint8_t> whole_file() {
    for (; open_one.packed < world::pieces(); open_one.packed++) { Piece p = world::piece(open_one.packed); piece(open_one.pack, open_one.model, p); }
    std::vector<uint8_t> all(MARK, MARK + 4);
    Pack head;
    double look[9];
    memcpy(look, open_one.look, sizeof look);
    view(head, look);
    head.finish();
    uint16_t n = (uint16_t)head.out.size();
    bytes(all, &n, 2);
    bytes(all, head.out.data(), head.out.size());
    Pack rest = open_one.pack;                                      // it goes on later, so a copy is finished
    Chance go_on = open_one.model.go_on;
    rest.bit(go_on, 0);
    rest.finish();
    bytes(all, rest.out.data(), rest.out.size());
    uint32_t sum = sum_of(all.data(), all.size());
    bytes(all, &sum, 4);
    return all;
}

// ── The thread that writes ──────────────────────────────────────────────────────────────

struct Writer {
    std::mutex lock;
    std::condition_variable wake;
    std::string path;
    std::vector<uint8_t> data;
    bool waits = false, busy = false, started = false;
    int64_t size = 0, failed = 0;

    void loop() {
        std::unique_lock<std::mutex> l(lock);
        for (;;) {
            wake.wait(l, [&] { return waits; });
            std::string p = path;
            std::vector<uint8_t> d;
            d.swap(data);
            waits = false; busy = true;
            l.unlock();
            bool fine = write(p, d);
            l.lock();
            busy = false;
            if (fine) size = (int64_t)d.size(); else failed++;
            wake.notify_all();
        }
    }
    static bool write(const std::string &path, const std::vector<uint8_t> &d) {
        std::string fresh = path + ".new", folder = path.substr(0, path.find_last_of('/') + 1);
        int f = ::open(fresh.c_str(), O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0600);
        if (f < 0) return false;
        size_t done = 0;
        while (done < d.size()) { ssize_t n = ::write(f, d.data() + done, d.size() - done); if (n <= 0) break; done += (size_t)n; }
        bool fine = done == d.size() && fsync(f) == 0;
        fine = close(f) == 0 && fine;
        if (!fine || rename(fresh.c_str(), path.c_str())) { unlink(fresh.c_str()); return false; }
        int where = ::open(folder.empty() ? "." : folder.c_str(), O_RDONLY | O_CLOEXEC);
        if (where >= 0) { fsync(where); close(where); }             // and the folder knows its new name
        return true;
    }
    void send(const std::string &p, std::vector<uint8_t> &&d) {
        std::lock_guard<std::mutex> l(lock);
        if (!started) { std::thread([this] { loop(); }).detach(); started = true; }
        path = p; data = std::move(d); waits = true;                // if one still waits, this one is newer
        wake.notify_all();
    }
    void finish() { std::unique_lock<std::mutex> l(lock); wake.wait(l, [&] { return !waits && !busy; }); }
} *writer = new Writer;                                             // it lives as long as the app
}  // namespace

// ── What Goose sees (src/places.goose) ──────────────────────────────────────────────────

struct Text { const uint8_t *data; int64_t len; };
extern "C" {
// Opens a kosmos. 0: there is none under this name, a new one begins. 1: here it is. -1: the file is damaged; it stays as it is.
int32_t k_kosmos_open(Text path, double look[9]) {
    writer->finish();
    world::clear_pieces();
    open_one.path.assign((const char *)path.data, (size_t)path.len);
    open_one.pack = Pack(); open_one.model = Model(); open_one.packed = 0;
    writer->size = 0; writer->failed = 0;
    FILE *f = fopen(open_one.path.c_str(), "rb");
    if (!f) return 0;
    std::vector<uint8_t> d;
    uint8_t part[4096];
    for (size_t n; (n = fread(part, 1, sizeof part, f)) > 0;) d.insert(d.end(), part, part + n);
    fclose(f);
    uint32_t sum = 0;
    uint16_t head = 0;
    if (d.size() >= 10) { memcpy(&sum, d.data() + d.size() - 4, 4); memcpy(&head, d.data() + 4, 2); }
    if (d.size() < 10 || memcmp(d.data(), MARK, 4) || sum != sum_of(d.data(), d.size() - 4) || (size_t)head + 10 > d.size()) {       // the damaged one stays as it is, and the one beside it takes over: a new one, or the one that began there the last time
        std::string beside = open_one.path + ".beside";
        return k_kosmos_open(Text{(const uint8_t *)beside.data(), (int64_t)beside.size()}, look) == 1 ? 1 : -1;
    }
    const uint8_t *from = d.data() + 6, *end = d.data() + d.size() - 4;
    Unpack first(from, from + head);
    view(first, look);
    Unpack rest(from + head, end);
    Model m;
    for (Piece p{}; !rest.over() && piece(rest, m, p);) world::add_piece(p);
    writer->size = (int64_t)d.size();
    return 1;
}
void k_kosmos_look(const double look[9]) { memcpy(open_one.look, look, sizeof open_one.look); }      // the way the eye looks. Its place is number 95, home is number 94
void k_kosmos_save(void) { if (!open_one.path.empty()) writer->send(open_one.path, whole_file()); }
void k_kosmos_saved(void) { writer->finish(); }                     // waits until it is
int64_t k_kosmos_size(void) { std::lock_guard<std::mutex> l(writer->lock); return writer->failed ? -1 : writer->size; }      // bytes. -1: it could not be written
}
