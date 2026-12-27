// The kosmos file (docs/05-KOSMOS-FILE.md), part of native/deep.cpp. It holds what the hand did and where the body and the eye are, nothing about how the world looks.
// All of it goes through one coder, forwards when it is written and backwards when it is read, so both ways cannot differ: an arithmetic coder of single bits. It guesses each bit
// from those like it before. A bit that it guesses well costs almost nothing.
//   6 bytes "KOSMOS", 1 byte: version of the file, 1 byte: version of the rule of the ground, 4 bytes: a sum over the rest that finds broken files, then the bits:
//   for each stroke: 1, what it does, its size, its first point as steps from the first point of the stroke before, how many points, and each as the change of its step.
//   Then 0, the body and the eye, and some numbers of the view.
enum { FILE_VERSION = 1, RULE_VERSION = 1, HEAD = 12, VIEW = 16 };
static float view_numbers[VIEW];                                          // what src/kosmos.goose wants to find again
void k_view_put(int32_t i, double v) { if (i >= 0 && i < VIEW) view_numbers[i] = (float)v; }
double k_view_get(int32_t i) { return i >= 0 && i < VIEW ? view_numbers[i] : 0; }

struct Guess { uint16_t p = 1 << 15; uint8_t seen = 0; };                  // how likely the next bit is a 0, of 65536
struct Coder {
    bool writes = true, bad = false;
    u64 low = 0; uint32_t range = ~0u, code = 0;
    uint8_t *data = nullptr; int64_t len = 0, room = 0, at = 0;
    Guess more, size_same, op, length[24][64], sign[24], second[24][64];

    void byte(uint8_t b) {
        if (len == room) { room = room ? room * 2 : 4096; data = (uint8_t *)realloc(data, (size_t)room); }
        data[len++] = b;
    }
    void carry() { for (int64_t i = len - 1; i >= 0 && ++data[i] == 0; i--) {} }
    void next() {                                                         // while the highest byte is sure
        while (range < 1u << 24) {
            range <<= 8;
            if (writes) { byte((uint8_t)(low >> 24)); low = low << 8 & 0xffffffffu; }
            else { bad = bad || at > len + 4; code = code << 8 | (at < len ? data[at] : 0); at++; }
        }
    }
    void bit(bool &b, uint32_t zero) {                                     // zero: the part of the range that means 0
        if (writes) { if (b) { low += zero; range -= zero; if (low >> 32) { carry(); low &= 0xffffffffu; } } else range = zero; }
        else { b = code >= zero; if (b) { code -= zero; range -= zero; } else range = zero; }
        next();
    }
    void bit(bool &b, Guess &g) {
        bit(b, (uint32_t)((u64)range * g.p >> 16));
        const int slow = g.seen < 30 ? g.seen + 3 : 32;                    // it learns fast at first
        if (g.seen < 30) g.seen++;
        int p = g.p + ((b ? 0 : 65536) - g.p) / slow;
        g.p = (uint16_t)(p < 256 ? 256 : p > 65280 ? 65280 : p);
    }
    void raw(u64 &v, int bits) { if (!writes) v = 0; for (int i = bits - 1; i >= 0; i--) { bool b = v >> i & 1; bit(b, range >> 1); if (!writes) v |= (u64)b << i; } }
    void number(int64_t &v, int kind) {                                    // how many bits it has, then those
        u64 m = v < 0 ? (u64)-v : (u64)v, n = m ? 64 - (u64)__builtin_clzll(m) : 0, tree = 1;
        for (int i = 5; i >= 0; i--) { bool b = n >> i & 1; bit(b, length[kind][tree]); tree = tree * 2 + b; }
        n = tree & 63;
        bool minus = v < 0;
        if (n) bit(minus, sign[kind]);
        if (n > 1) {
            bool b = m >> (n - 2) & 1;
            bit(b, second[kind][n]);
            u64 rest = m & (((u64)1 << (n - 2)) - 1);
            raw(rest, (int)n - 2);
            m = (u64)1 << (n - 1) | (u64)b << (n - 2) | rest;
        } else m = n;
        if (!writes) v = minus ? -(int64_t)m : (int64_t)m;
    }
    void large(Big &a, int e, int kind) {                                  // a whole number of steps of 2^e, with all its digits
        bool minus = writes && less0(a);
        Big t;
        if (writes) { copy(t, a); if (minus) turn(t); } else clear(t);
        int top = 0;
        if (writes) { if (top_of(t, &top) == 0) top = e; }
        int64_t bits = top - e;
        number(bits, kind);
        if (bits < 0 || e < -below() || bits > 64 * LIMBS) { bad = true; return; }
        bit(minus, sign[kind + 1]);
        for (int64_t k = bits; k > 0; k -= 32) {
            const int many = k < 32 ? (int)k : 32, from = e + (int)k - many;
            u64 part = writes ? bits_of(t, from) & (((u64)1 << many) - 1) : 0;
            raw(part, many);
            if (!writes) add_whole(t, part, false, from);
        }
        if (!writes) { if (minus) turn(t); copy(a, t); }
    }
    void end() { for (int i = 0; i < 4; i++) { byte((uint8_t)(low >> 24)); low = low << 8 & 0xffffffffu; } while (len && !data[len - 1]) len--; }       // zeros at the end need no place
    void begin_read(const uint8_t *from, int64_t n) { writes = false; data = const_cast<uint8_t *>(from); len = n; for (int i = 0; i < 4; i++) { code = code << 8 | (at < len ? data[at] : 0); at++; } }
};

struct Before { int size = 0, op = 1; Place home; bool there = false; };   // the stroke before
// One stroke, in both directions. s: when it is written
static bool stroke_through(Coder &c, Before &b, const Stroke *s) {
    int64_t size = s ? s->size - b.size : 0, many = s ? s->many - 1 : 0;
    bool same = size == 0, op = s && s->op == OP_CARVE;
    c.bit(same, c.size_same);
    if (!same) c.number(size, 0);
    size += b.size;
    c.bit(op, c.op);
    c.number(many, 1);
    if (c.bad || size < -4 * 64 * LIMBS || size > 400 || many < 0 || many > 100000000) return false;
    const int e = grid_of((int)size);
    digits_at_least(e);
    Place way;
    for (int i = 0; i < 3; i++) {
        Big h, was;
        clear(h);
        if (b.there) copy(was, b.home.x[i]); else copy(was, middle.x[i]);
        floor_to(was, e);
        if (s) { memcpy(h.w, s->home + i * s->digits, sizeof(u64) * (size_t)(s->digits < used ? s->digits : used)); copy(way.x[i], h); sub(way.x[i], was); }
        c.large(way.x[i], e, 2);
        copy(h, was); add(h, way.x[i]);
        clear(b.home.x[i]); copy(b.home.x[i], h);
    }
    if (c.bad) return false;
    b.size = (int)size; b.there = true;
    const int32_t zero[3] = { 0, 0, 0 };
    if (!s) add_point(new_stroke(op ? OP_CARVE : OP_ADD, (int)size, b.home), zero);
    int64_t step[3] = { 0, 0, 0 };
    int32_t p[3] = { 0, 0, 0 };
    int calm = 0;                                                         // how much the last step changed: small changes come together
    for (int64_t j = 1; j <= many; j++) {
        int64_t most = 0;
        for (int i = 0; i < 3; i++) {
            int64_t v = s ? (int64_t)s->points[j][i] - s->points[j - 1][i] - step[i] : 0;
            c.number(v, 4 + 3 * calm + i);
            step[i] += v; p[i] += (int32_t)step[i];
            most = llabs((long long)v) > most ? llabs((long long)v) : most;
        }
        if (c.bad) return false;
        if (!s) add_point(strokes[stroke_count - 1], p);
        calm = j == 1 ? 3 : most < 2 ? 0 : most < 4 ? 1 : 2;
    }
    return true;
}
static void rest_through(Coder &c) {                                       // the body, the eye and the view
    Place *const both[2] = { &body, &eye };
    for (Place *p : both) {
        const Place &from = p == &body ? middle : body;
        Place way;
        between(*p, from, way);
        int64_t e = 0;
        if (c.writes) {                                                    // so many digits that nobody sees a difference
            e = p == &body ? -8 : (int64_t)floor(clear_far != 0 ? log2(fabs(clear_far)) + unit_of(first_band) - 16 : 0);
            if (e > -8) e = -8;
            if (e < -below()) e = -below();
        }
        c.number(e, 17);
        if (e < -64 * (LIMBS - WHOLE) || e > 0) { c.bad = true; return; }
        digits_at_least((int)e);
        if (!c.writes && p == &eye) first_band = (int)floor((double)(e + 4 - FIRST_UNIT) / 8);       // where to begin to look: else the eye would lose its last digits
        for (int i = 0; i < 3; i++) {
            if (c.writes) floor_to(way.x[i], (int)e); else clear(way.x[i]);
            c.large(way.x[i], (int)e, 18);
            if (c.bad) return;
            if (!c.writes || p == &body) { clear(p->x[i]); copy(p->x[i], from.x[i]); add(p->x[i], way.x[i]); }       // the eye is counted from the body as it is in the file
        }
    }
    for (float &v : view_numbers) { uint32_t w; memcpy(&w, &v, 4); u64 b = w; bool zero = !w; c.bit(zero, c.more); if (!zero) c.raw(b, 32); else b = 0; w = (uint32_t)b; memcpy(&v, &w, 4); }
}
static uint32_t sum_of(const uint8_t *d, int64_t n) { uint32_t h = 2166136261u; for (int64_t i = 0; i < n; i++) h = (h ^ d[i]) * 16777619u; return h; }

// Strokes that are finished stay in this coder, so a kosmos with thousands of them is written as quickly as one with ten.
static Coder *kept;
static Before kept_before;
static int kept_strokes = 1;                                               // the first one is the sun
static void forget_kept() { if (kept) free(kept->data); delete kept; kept = nullptr; kept_strokes = 1; kept_before = Before(); }
// The whole file. It belongs to the caller: free().
uint8_t *k_pack(int64_t *len) {
    if (!kept) kept = new Coder();
    auto one = [](Coder &c, Before &b, int i) { bool more = true; c.bit(more, c.more); stroke_through(c, b, &strokes[i]); };
    for (; kept_strokes < stroke_count - 1; kept_strokes++) one(*kept, kept_before, kept_strokes);
    static Coder c;
    static Before b;
    c = *kept; b = kept_before;
    c.data = (uint8_t *)malloc((size_t)(kept->room ? kept->room : 4096)); c.room = kept->room ? kept->room : 4096;
    if (kept->len) memcpy(c.data, kept->data, (size_t)kept->len);
    for (int i = kept_strokes; i < stroke_count; i++) one(c, b, i);
    bool more = false;
    c.bit(more, c.more);
    rest_through(c);
    c.end();
    uint8_t *out = (uint8_t *)malloc((size_t)c.len + HEAD);
    memcpy(out, "KOSMOS", 6);
    out[6] = FILE_VERSION; out[7] = RULE_VERSION;
    const uint32_t h = sum_of(c.data, c.len);
    memcpy(out + 8, &h, 4);
    memcpy(out + HEAD, c.data, (size_t)c.len);
    *len = c.len + HEAD;
    free(c.data); c.data = nullptr;
    return out;
}
// 0: it is there. 1: it is broken, 2: it is from a newer version. Then the kosmos is a new one.
int32_t k_unpack(const uint8_t *from, int64_t len) {
    k_begin_again();
    if (len < HEAD || memcmp(from, "KOSMOS", 6)) return 1;
    if (from[6] > FILE_VERSION || from[7] > RULE_VERSION) return 2;
    uint32_t h;
    memcpy(&h, from + 8, 4);
    if (h != sum_of(from + HEAD, len - HEAD)) return 1;
    static Coder c;
    static Before b;
    c = Coder(); b = Before();
    c.begin_read(from + HEAD, len - HEAD);
    for (;;) {
        bool more = false;
        c.bit(more, c.more);
        if (!more || c.bad) break;
        if (!stroke_through(c, b, nullptr)) { c.bad = true; break; }
    }
    if (!c.bad) rest_through(c);
    if (c.bad) { k_begin_again(); return 1; }
    return 0;
}
