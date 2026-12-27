// The kosmos file. It holds no stone, only the rule (one number, the seed), the place of the eye and what the hand did. All the rest is worked out again from that, bit for bit.
//
// "KOSMOS", a version, and then blocks: how long, a checksum, what it is, and the packed numbers. While one plays, each finished stroke becomes a block at the end: nothing that
// is already written is touched, so a phone that dies loses at most the stroke that was being drawn. When the kosmos is closed, all of it is packed anew as one block into a
// second file, which then takes the place of the first one.
//
// The packing guesses each bit from the ones like it before (a range coder with learning chances, as in LZMA). A point of a stroke takes about one byte that way.
#include "deep.h"
#include <algorithm>
#include <atomic>
#include <condition_variable>
#include <mutex>
#include <string>
#include <thread>
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <sys/stat.h>
#include <unistd.h>
extern "C" {
#include "gpu.h"
}

namespace {

typedef uint16_t Chance;                                           // that the next bit is 0, of 4,096
struct Chances {                                                   // for numbers of every size: how many digits they have, then the first digits. The rest is noise
    Chance digits[96], first[96][8], sign[3];
    Chances() { Chance *c = digits; for (size_t i = 0; i < sizeof *this / sizeof *c; i++) c[i] = 2048; }
};
struct Models { Chances small, count, size, place, step[3], word; Chance adds = 2048, same = 2048; };

struct Packer {
    std::vector<uint8_t> out;
    uint64_t low = 0; uint32_t range = 0xffffffffu; uint8_t kept = 0; uint64_t waiting = 1;
    void shift() {
        if ((uint32_t)low < 0xff000000u || (low >> 32)) {
            uint8_t carry = (uint8_t)(low >> 32);
            do { out.push_back((uint8_t)(kept + carry)); kept = 0xff; } while (--waiting);
            kept = (uint8_t)(low >> 24);
        }
        waiting++; low = (low & 0x00ffffffu) << 8;
    }
    bool good() const { return true; }
    int bit(Chance &c, int b) {
        uint32_t at = (range >> 12) * c;
        if (!b) { range = at; c = (Chance)(c + ((4096 - c) >> 4)); } else { low += at; range -= at; c = (Chance)(c - (c >> 4)); }
        while (range < 1u << 24) { range <<= 8; shift(); }
        return b;
    }
    int plain(int b) { range >>= 1; if (b) low += range; while (range < 1u << 24) { range <<= 8; shift(); } return b; }
    std::vector<uint8_t> done() { for (int i = 0; i < 5; i++) shift(); out.erase(out.begin()); while (!out.empty() && !out.back()) out.pop_back(); return std::move(out); }
};
struct Unpacker {
    const uint8_t *in; size_t n, at = 0; uint32_t code = 0, range = 0xffffffffu;
    Unpacker(const uint8_t *data, size_t size) : in(data), n(size) { for (int i = 0; i < 4; i++) code = code << 8 | next(); }
    uint8_t next() { return at < n ? in[at++] : (at++, (uint8_t)0); }
    bool good() const { return at < n + 64; }                       // the zeros at the end are not in the file
    int bit(Chance &c, int) {
        uint32_t to = (range >> 12) * c; int b = code >= to;
        if (!b) { range = to; c = (Chance)(c + ((4096 - c) >> 4)); } else { code -= to; range -= to; c = (Chance)(c - (c >> 4)); }
        while (range < 1u << 24) { range <<= 8; code = code << 8 | next(); }
        return b;
    }
    int plain(int) { range >>= 1; int b = code >= range; if (b) code -= range; while (range < 1u << 24) { range <<= 8; code = code << 8 | next(); } return b; }
};

// The same words for packing and unpacking, so that the two can never disagree: `v` goes in, and what comes out of the file comes back.
template <class T> uint64_t whole(T &t, Chances &c, uint64_t v) {
    int digits = v ? 64 - __builtin_clzll(v) : 0, d = 0;
    while (d < 64 && t.bit(c.digits[d], d < digits)) d++;
    if (d < 2) return (uint64_t)d;
    uint64_t r = 1; int node = 1;
    for (int i = d - 2, k = 0; i >= 0; i--, k++) {
        int b = (int)(v >> i & 1);
        if (k < 2) { b = t.bit(c.first[d][node], b); node = node * 2 + b; } else b = t.plain(b);
        r = r << 1 | (uint64_t)b;
    }
    return r;
}
template <class T> int64_t number(T &t, Chances &c, int64_t v) {
    uint64_t m = whole(t, c, (uint64_t)(v < 0 ? -v : v));
    if (!m) return 0;
    return t.bit(c.sign[0], v < 0) ? -(int64_t)m : (int64_t)m;
}
template <class T> void big(T &t, Models &m, Big &b, int least) {    // everything down to 2^least units
    bool minus = t.bit(m.place.sign[1], below_zero(b)) != 0;
    Big p = below_zero(b) ? -b : b, r = big_zero();
    int digits = (int)whole(t, m.place, (uint64_t)std::max(0, highest_bit(p) - least + 1));
    if (digits > LIMBS * 32) digits = LIMBS * 32;
    for (int i = digits - 1; i >= 0; i--) if (t.plain((int)(bits_at(p, least + i) & 1))) add_whole(r, 1, least + i, false);
    b = minus ? -r : r;
}
template <class T> void look(T &t, Models &m, Kosmos &k) {
    k.unit = (int)number(t, m.size, k.unit);
    if (k.unit < -(POINT - 64) || k.unit > WHOLE * 32 - 24) k.unit = 0;
    for (int i = 0; i < 3; i++) big(t, m, k.eye[i], k.unit);
    double *d = k.look.right;
    for (int i = 0; i < 9; i++) d[i] = (double)number(t, m.place, llround(d[i] * 0x1p22)) * 0x1p-22;
    k.size = exp2((double)number(t, m.place, llround(log2(k.size > 0 ? k.size : 1) * 4096)) / 4096);
}
template <class T> bool stroke(T &t, Models &m, Stroke &s, const Stroke *before) {
    s.adds = t.bit(m.adds, s.adds) != 0;
    s.size = (int)number(t, m.size, before ? s.size - before->size : s.size) + (before ? before->size : 0);
    if (s.grid() < -POINT || s.size > WHOLE * 32 * 4) return false;
    for (int i = 0; i < 3; i++) {                                    // most strokes begin near the end of the last one
        Big from = before ? before->start[i] : big_zero(), gone = s.start[i] - from;
        int least = before ? std::min(s.grid(), before->grid()) : s.grid();
        big(t, m, gone, least);
        s.start[i] = from + gone;
    }
    size_t n = (size_t)whole(t, m.count, s.points.size());
    if (n < 1 || n > MOST_POINTS) return false;
    if (s.points.empty()) s.points.push_back(Point{ { 0, 0, 0 } });
    int64_t step[3] = { 0, 0, 0 };
    for (size_t i = 1; i < n; i++) {                                // a hand goes on the way it went
        if (i == s.points.size()) s.points.push_back(Point{ { 0, 0, 0 } });       // only as many as there really are, whatever a damaged file says
        for (int k = 0; k < 3; k++) {
            int64_t last = s.points[i - 1].at[k], now = last + step[k] + number(t, m.step[k], s.points[i].at[k] - last - step[k]);
            if (now > INT32_MAX || now < INT32_MIN || !t.good()) return false;
            s.points[i].at[k] = (int32_t)now;
            step[k] = now - last;
        }
    }
    return t.good();
}

uint32_t checksum(const uint8_t *data, size_t n) {
    uint32_t c = ~0u;
    for (size_t i = 0; i < n; i++) { c ^= data[i]; for (int k = 0; k < 8; k++) c = c >> 1 ^ (c & 1 ? 0xedb88320u : 0); }
    return ~c;
}
enum { ALL = 1, STROKE = 2, LOOK = 3, HEAD = 8 };
const uint8_t begins[HEAD] = { 'K', 'O', 'S', 'M', 'O', 'S', 0, 1 };
void add_block(std::vector<uint8_t> &to, int what, const std::vector<uint8_t> &data) {
    std::vector<uint8_t> all = data;
    all.push_back((uint8_t)what);
    uint32_t n = (uint32_t)all.size(), sum = checksum(all.data(), all.size());
    for (int i = 0; i < 4; i++) to.push_back((uint8_t)(n >> (8 * i)));
    for (int i = 0; i < 4; i++) to.push_back((uint8_t)(sum >> (8 * i)));
    to.insert(to.end(), all.begin(), all.end());
}
std::vector<uint8_t> packed_look() { Packer p; Models m; look(p, m, kosmos); return p.done(); }

// ── The disk ────────────────────────────────────────────────────────────────────────────

// Writing may take long, and a picture must never wait for it. So another thread does it, one thing after the other.
struct Job { std::string path; std::vector<uint8_t> data; bool all; };
std::vector<Job> &jobs = *new std::vector<Job>;                     // never taken down: the other thread still waits on them when the program ends
std::mutex &lock = *new std::mutex;
std::condition_variable &called = *new std::condition_variable, &finished = *new std::condition_variable;
bool busy, alive;
std::string path_now;
std::atomic<int64_t> bytes_now;
std::atomic<bool> failed;

bool write_all(int f, const std::vector<uint8_t> &d) {
    size_t at = 0;
    while (at < d.size()) { ssize_t n = write(f, d.data() + at, d.size() - at); if (n < 0 && errno == EINTR) continue; if (n <= 0) return false; at += (size_t)n; }
    return fsync(f) == 0;
}
void do_job(const Job &j) {
    if (j.all) {
        std::string next = j.path + ".new";
        int f = open(next.c_str(), O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0600);
        bool good = f >= 0 && write_all(f, j.data);
        if (f >= 0) good = !close(f) && good;
        if (good) good = rename(next.c_str(), j.path.c_str()) == 0;
        if (good) {                                                 // the folder must know the new name too
            std::string folder = j.path.substr(0, j.path.find_last_of('/') == std::string::npos ? 0 : j.path.find_last_of('/'));
            int d = open(folder.empty() ? "." : folder.c_str(), O_RDONLY | O_CLOEXEC);
            if (d >= 0) { fsync(d); close(d); }
        }
        if (!good) failed = true;
    } else {
        int f = open(j.path.c_str(), O_WRONLY | O_APPEND | O_CLOEXEC);
        if (f < 0 || !write_all(f, j.data)) failed = true;
        if (f >= 0) close(f);
    }
}
void work_on() {
    std::unique_lock<std::mutex> hold(lock);
    for (;;) {
        called.wait(hold, [] { return !jobs.empty(); });
        std::vector<Job> mine;
        mine.swap(jobs);
        busy = true;
        hold.unlock();
        for (const Job &j : mine) do_job(j);
        hold.lock();
        busy = false;
        finished.notify_all();
    }
}
void give(std::vector<uint8_t> data, bool all) {
    if (path_now.empty()) return;
    std::lock_guard<std::mutex> hold(lock);
    if (!alive) { alive = true; std::thread(work_on).detach(); }
    if (all) bytes_now = (int64_t)data.size(); else bytes_now += (int64_t)data.size();
    jobs.push_back({ path_now, std::move(data), all });
    called.notify_one();
}

}   // namespace

std::vector<uint8_t> packed(const Kosmos &k) {
    Packer p; Models m;
    Kosmos copy = k;
    whole(p, m.word, copy.seed);
    look(p, m, copy);
    whole(p, m.count, copy.strokes.size());
    for (size_t i = 0; i < copy.strokes.size(); i++) stroke(p, m, copy.strokes[i], i ? &copy.strokes[i - 1] : nullptr);
    std::vector<uint8_t> out(begins, begins + HEAD);
    add_block(out, ALL, p.done());
    return out;
}

// What can be read, is read: a block that was cut off, or everything after one that is damaged, is left out.
bool unpacked(const uint8_t *data, size_t n, Kosmos &k) {
    if (n < HEAD || memcmp(data, begins, HEAD)) return false;
    size_t at = HEAD;
    bool any = false;
    while (at + 9 <= n) {
        uint32_t size = 0, sum = 0;
        for (int i = 0; i < 4; i++) { size |= (uint32_t)data[at + (size_t)i] << (8 * i); sum |= (uint32_t)data[at + 4 + (size_t)i] << (8 * i); }
        at += 8;
        if (size < 1 || size > n - at || checksum(data + at, size) != sum) break;
        int what = data[at + size - 1];
        Unpacker u(data + at, size - 1); Models m;
        at += size;
        if (what == ALL) {
            Kosmos r = {};
            r.seed = (uint32_t)whole(u, m.word, 0);
            look(u, m, r);
            size_t count = (size_t)whole(u, m.count, 0);
            if (count > MOST_RUNS) break;
            bool good = true;
            for (size_t i = 0; i < count && good; i++) { r.strokes.push_back({}); good = stroke(u, m, r.strokes.back(), i ? &r.strokes[i - 1] : nullptr); if (!good) r.strokes.pop_back(); }
            k = std::move(r); any = true;
            if (!good) break;
        } else if (what == STROKE && any) {
            Stroke s = {};
            if (!stroke(u, m, s, nullptr)) break;
            k.strokes.push_back(std::move(s));
        } else if (what == LOOK && any) look(u, m, k);
        else break;
    }
    return any;
}

void remember(const Stroke &s) {
    if (path_now.empty()) return;
    Packer p; Models m;
    Stroke copy = s;
    stroke(p, m, copy, nullptr);
    std::vector<uint8_t> out;
    add_block(out, STROKE, p.done());
    give(std::move(out), false);
}

extern "C" {

// 0: there is no such file (or none that can be read), 1: it was opened. Afterwards all changes go into it.
int32_t k_kosmos_open(Bytes path) {
    path_now.assign((const char *)path.data, (size_t)path.len);
    bytes_now = 0; failed = false;
    FILE *f = fopen(path_now.c_str(), "rb");
    if (!f) return 0;
    std::vector<uint8_t> data;
    uint8_t part[65536];
    for (size_t n; (n = fread(part, 1, sizeof part, f)) > 0;) data.insert(data.end(), part, part + n);
    fclose(f);
    Kosmos k = {};
    if (!unpacked(data.data(), data.size(), k)) {                   // never write over something that is not ours
        path_now += ".other";
        return 0;
    }
    kosmos.seed = k.seed; kosmos.unit = k.unit; kosmos.size = k.size; kosmos.look = k.look; kosmos.strokes = std::move(k.strokes);
    memcpy(kosmos.eye, k.eye, sizeof kosmos.eye);
    bytes_now = (int64_t)data.size();
    all_new();
    return 1;
}
void k_kosmos_look(void) { std::vector<uint8_t> out; add_block(out, LOOK, packed_look()); give(std::move(out), false); }        // only where one is and looks
void k_kosmos_save(void) { give(packed(kosmos), true); }            // all of it, anew
void k_kosmos_wait(void) { std::unique_lock<std::mutex> hold(lock); finished.wait(hold, [] { return jobs.empty() && !busy; }); }
void k_kosmos_leave(void) { k_kosmos_wait(); path_now.clear(); }
int64_t k_kosmos_bytes(void) { return failed ? -1 : bytes_now.load(); }
void k_remove(Bytes path) { remove(std::string((const char *)path.data, (size_t)path.len).c_str()); }
uint32_t k_kosmos_seed(void) { return kosmos.seed; }
}
