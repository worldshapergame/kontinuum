// The first day of a kosmos, and its file. A piece of far.cpp.

// ── The first day ───────────────────────────────────────────────────────────────────────

extern "C" void k_world(int32_t sun) {
    drop_parts(0);
    strokes.count = trail.count = 0; deeps.count = 0;
    hand.on = false;
    changes = 0;
    here.eye = -1; here.finest = 0; here.live = 0;
    if (sunny) for (int i = 0; i < SUNS; i++) sunny[i].on = false;
    for (int i = 0; i < 2; i++) anchors[i].on = anchors[i].ready = false;
    all_new = true;
    for (int i = 0; i < SLOTS; i++) window[i].on = false;
    n = WORDS;
    double high = 0;
    for (int k = 0; k <= LONGEST; k++) high += height(k) * 0x1p-16 * ldexp(1.0, k - OCTAVE);
    relief_top = PLANET + high + 1;
    Long at[3];
    memset(at, 0, sizeof at);
    for (int a = 0; a < 3; a++) add_whole(at[a], MIDDLE, 0);
    Part &planet = new_part();
    put_place(planet, at, 0);
    planet.size = (u32)PLANET; planet.waves = LONGEST + 1; planet.kind = ADD;
    // The sun stands where it stood in Stage 0, seen from the place where one begins.
    double up[3] = { 0.3, 0.8, 0.52 }, side[3], ahead[3], l = length(up);
    for (int a = 0; a < 3; a++) up[a] /= l;
    side[0] = -up[1]; side[1] = up[0]; side[2] = 0;
    l = length(side);
    for (int a = 0; a < 3; a++) side[a] /= l;
    ahead[0] = up[1] * side[2] - up[2] * side[1]; ahead[1] = up[2] * side[0] - up[0] * side[2]; ahead[2] = up[0] * side[1] - up[1] * side[0];
    for (int a = 0; a < 3; a++) sun_way[a] = up[a] * 0.22 + side[a] * 0.85 + ahead[a] * 0.3;
    l = length(sun_way);
    for (int a = 0; a < 3; a++) sun_way[a] /= l;
    has_sun = sun != 0;
    Part &s = new_part();
    for (int a = 0; a < 3; a++) add_whole(at[a], (i64)(sun_way[a] * SUN_FAR), 0);
    put_place(s, at, 10);
    s.size = (u32)(SUN_SIZE / 1024); s.waves = -100000; s.kind = GLOWS;
    memcpy(home, parts[0].at, 0);
    memset(home, 0, sizeof home);
}

// ── The kosmos file ─────────────────────────────────────────────────────────────────────

// It holds what the hands did, not what the world looks like. Every number is written with as few bits as its usual size needs: a coder that learns while it writes (the way
// of LZMA: each yes or no costs less, the better it was foreseen).
struct Bin { uint8_t *data; size_t count, room; };
static void push(Bin &b, uint8_t v) { if (b.count == b.room) { b.room = b.room ? 2 * b.room : 4096; b.data = (uint8_t *)realloc(b.data, b.room); } b.data[b.count++] = v; }

struct Coder {
    bool writes;
    Bin *out;
    const uint8_t *in, *end;
    u64 low = 0; u32 range = 0xffffffffu, code = 0; uint8_t cache = 0; u64 waiting = 1; bool first = true;
    void shift(void) {
        if ((u32)low < 0xff000000u || (low >> 32)) {
            uint8_t carry = (uint8_t)(low >> 32), c = cache;
            do { if (!first) push(*out, (uint8_t)(c + carry)); first = false; c = 0xff; } while (--waiting);
            cache = (uint8_t)(low >> 24);
        }
        waiting++;
        low = (low & 0x00ffffffu) << 8;
    }
    void begin(void) { if (!writes) for (int i = 0; i < 4; i++) code = code << 8 | next(); }
    uint8_t next(void) { return in < end ? *in++ : 0; }
    int bit(uint16_t &chance_of_0, int v) {
        u32 part = (range >> 11) * chance_of_0;
        if (writes) { if (v) { low += part; range -= part; } else range = part; }
        else { v = code >= part; if (v) { code -= part; range -= part; } else range = part; }
        chance_of_0 = (uint16_t)(v ? chance_of_0 - (chance_of_0 >> 4) : chance_of_0 + ((2048 - chance_of_0) >> 4));
        while (range < (1u << 24)) { range <<= 8; if (writes) shift(); else code = code << 8 | next(); }
        return v;
    }
    u32 raw(u32 v, int count) {                                       // bits that nobody can foresee
        u32 got = 0;
        for (int i = count - 1; i >= 0; i--) {
            range >>= 1;
            int b = (int)(v >> i & 1);
            if (writes) { if (b) low += range; }
            else { b = code >= range; if (b) code -= range; }
            got = got << 1 | (u32)b;
            while (range < (1u << 24)) { range <<= 8; if (writes) shift(); else code = code << 8 | next(); }
        }
        return got;
    }
    void finish(void) { for (int i = 0; i < 5; i++) shift(); }
};
struct Model { uint16_t size[14][2], tree[64], high[64][4], sign; };    // how many bits a number has, its first two bits, and its sign
static void fresh(Model &m) { uint16_t *p = (uint16_t *)&m; for (size_t i = 0; i < sizeof m / 2; i++) p[i] = 1024; }
static u32 number(Coder &c, Model &m, u32 v) {                          // 0 and more
    int size = 0;
    if (c.writes) while (size < 32 && v >> size) size++;
    int node = 1;
    for (int i = 5; i >= 0; i--) node = node << 1 | c.bit(m.tree[node & 63], size >> i & 1);
    size = node & 63;
    if (size <= 1) return (u32)size;
    int left = size - 1, k = 1;
    u32 got = 1;
    for (int i = 0; i < 2 && left > 0; i++, left--) { int b = c.bit(m.high[size][k], (int)(v >> (left - 1) & 1)); k = k << 1 | b; got = got << 1 | (u32)b; }
    if (left > 0) got = got << left | c.raw(v & ((left < 32 ? 1u << left : 0) - 1), left);
    return got;
}
static int32_t signed_number(Coder &c, Model &m, int32_t v) {
    u32 size = number(c, m, v < 0 ? 0u - (u32)v : (u32)v);
    if (!size) return 0;
    return c.bit(m.sign, v < 0) ? (int32_t)(0u - size) : (int32_t)size;
}
// A long number: how many 16 bit pieces, and the pieces. Its last bit is worth 2^unit.
static void long_number(Coder &c, Model &m, Long &v, int unit) {
    int keep = n;
    n = WORDS;
    bool minus_it = below(v);
    if (c.writes && minus_it) turn_sign(v);
    int size = 0;                                                       // bits
    if (c.writes) for (int i = 0; i < WORDS; i++) if (v.w[i]) { size = 128 - 64 * i - __builtin_clzll(v.w[i]) - unit; break; }
    size = (int)number(c, m, (u32)(size < 0 ? 0 : size));
    if (size) minus_it = c.bit(m.sign, minus_it);
    Long got;
    memset(&got, 0, sizeof got);
    for (int done = 0; done < size;) {                                  // from the largest bit down. The first one is a 1, everybody knows that
        int many = size - done < 16 ? size - done : 16, at = unit + size - done;       // these bits are worth 2^(at - 1) and less
        u32 piece = c.writes ? (u32)(bits(v.w, WORDS, 128 - at) >> (64 - many)) : 0;
        piece = done ? c.raw(piece, many) : 1u << (many - 1) | (many > 1 ? c.raw(piece & ((1u << (many - 1)) - 1), many - 1) : 0);
        add_whole(got, (i64)piece, at - many);
        done += many;
    }
    if (minus_it) turn_sign(got);
    v = got;
    n = keep;
}

struct Book { Model kind, unit, size, count, first, step[3], view; };
struct Before { int unit, kind; u32 size; Long at[3]; };                // the stroke before this one: the next is usually like it and near it
static void begin_book(Book &b, Before &o) {
    fresh(b.kind); fresh(b.unit); fresh(b.size); fresh(b.count); fresh(b.first); fresh(b.view);
    for (int a = 0; a < 3; a++) fresh(b.step[a]);
    memset(&o, 0, sizeof o);
    o.size = 8;
    int keep = n; n = WORDS;
    for (int a = 0; a < 3; a++) add_whole(o.at[a], MIDDLE, 0);
    n = keep;
}
static bool code_stroke(Coder &c, Book &b, Before &o, Stroke &s, Long *begin, int32_t (*points)[3], int room) {
    s.kind = (int)number(c, b.kind, (u32)(s.kind ^ o.kind)) ^ o.kind;
    s.unit = signed_number(c, b.unit, s.unit - o.unit) + o.unit;
    s.size = (u32)(signed_number(c, b.size, (int32_t)s.size - (int32_t)o.size) + (int32_t)o.size);
    if (s.kind < 0 || s.kind > 1 || s.size < 1 || s.size > 64 || s.unit > 80 || s.unit < -64 * (WORDS - WHOLE)) return false;
    int keep = n;
    n = WORDS;
    for (int a = 0; a < 3; a++) {
        Long d = begin[a], old = o.at[a];
        for (int i = 0; i < WORDS; i++) {                               // the old place, as far as this unit can tell it
            int low = 64 * (1 - i), cut = s.unit - low;
            if (cut > 0) old.w[i] = cut >= 64 ? 0 : old.w[i] >> cut << cut;
        }
        if (c.writes) take(d, old);
        long_number(c, b.first, d, s.unit);
        if (!c.writes) { begin[a] = old; add(begin[a], d); }
    }
    n = keep;
    s.points = (int)number(c, b.count, (u32)s.points);
    if (s.points < 1 || s.points > room) return false;
    int32_t was[3] = { 0, 0, 0 };
    if (!c.writes) memset(points[0], 0, sizeof points[0]);
    for (int i = 1; i < s.points; i++) for (int a = 0; a < 3; a++) {    // each step, compared with the one before
        int32_t d = c.writes ? points[i][a] - points[i - 1][a] : 0;
        d = signed_number(c, b.step[a], d - was[a] / 2) + was[a] / 2;
        if (!c.writes) points[i][a] = points[i - 1][a] + d;
        was[a] = d;
    }
    o.unit = s.unit; o.kind = s.kind; o.size = s.size;
    n = WORDS;
    for (int a = 0; a < 3; a++) { o.at[a] = begin[a]; add_whole(o.at[a], points[s.points - 1][a], s.unit); }
    n = keep;
    return true;
}

static u32 crc(const uint8_t *p, size_t count) {
    u32 c = ~0u;
    for (size_t i = 0; i < count; i++) { c ^= p[i]; for (int k = 0; k < 8; k++) c = c >> 1 ^ (0xedb88320u & (0u - (c & 1))); }
    return ~c;
}
static void word32(Bin &b, u32 v) { for (int i = 0; i < 4; i++) push(b, (uint8_t)(v >> (8 * i))); }
static u32 read32(const uint8_t *p) { return (u32)p[0] | (u32)p[1] << 8 | (u32)p[2] << 16 | (u32)p[3] << 24; }

static char file_name[600];
static struct { bool on; Stand s; Long at[3]; int unit; } view;
static const uint8_t MARK[8] = { 'K', 'O', 'S', 'M', 'O', 'S', 1, 1 };   // the 1st 1: how the file is written, the 2nd: the rule that makes the stone. Old rules stay in the game

static bool read_all(const char *path, Bin &b) {
    b.count = 0;
    FILE *f = fopen(path, "rb");
    if (!f) return false;
    uint8_t part[4096];
    for (size_t got; (got = fread(part, 1, sizeof part, f)) > 0;) for (size_t i = 0; i < got; i++) push(b, part[i]);
    fclose(f);
    return true;
}
static void journal_name(char *to, size_t room) { snprintf(to, room, "%s.new", file_name); }
static i64 disk_main, disk_journal;                                    // bytes in the file, and in its journal

// Android may take many milliseconds until something is truly on the disk. No picture waits for that: a thread of its own writes the journal.
static struct {
    pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
    pthread_cond_t wake = PTHREAD_COND_INITIALIZER, done = PTHREAD_COND_INITIALIZER;
    Bin waits, now;
    bool on, busy, failed;
} writer;
static void *write_on(void *) {
    pthread_mutex_lock(&writer.lock);
    for (;;) {
        while (!writer.waits.count) { writer.busy = false; pthread_cond_broadcast(&writer.done); pthread_cond_wait(&writer.wake, &writer.lock); }
        writer.busy = true;
        Bin b = writer.waits; writer.waits = writer.now; writer.waits.count = 0; writer.now = b;
        char name[620];
        journal_name(name, sizeof name);
        pthread_mutex_unlock(&writer.lock);
        FILE *f = fopen(name, "ab");
        bool fine = f && fwrite(b.data, 1, b.count, f) == b.count && !fflush(f) && !fsync(fileno(f));
        if (f) fine = !fclose(f) && fine;
        pthread_mutex_lock(&writer.lock);
        if (!fine) writer.failed = true;
    }
}
static void write_later(const Bin &b) {
    pthread_mutex_lock(&writer.lock);
    if (!writer.on) { pthread_t t; writer.on = pthread_create(&t, NULL, write_on, NULL) == 0; if (writer.on) pthread_detach(t); else writer.failed = true; }
    for (size_t i = 0; i < b.count; i++) push(writer.waits, b.data[i]);
    writer.busy = writer.on;
    pthread_cond_signal(&writer.wake);
    pthread_mutex_unlock(&writer.lock);
}
static void write_wait(void) {                                         // until all of it is on the disk
    pthread_mutex_lock(&writer.lock);
    while (writer.on && (writer.busy || writer.waits.count)) pthread_cond_wait(&writer.done, &writer.lock);
    if (writer.failed) trouble("the journal cannot be written");
    writer.failed = false; writer.waits.count = 0;
    pthread_mutex_unlock(&writer.lock);
}
static void stroke_of(int which, Stroke &s, Long *begin, int32_t (*points)[3]) {
    s = strokes.list[which];
    memset(begin, 0, 3 * sizeof(Long));
    int words = stroke_place[which].words;
    for (int a = 0; a < 3; a++) memcpy(begin[a].w, deeps.word + stroke_place[which].at + (size_t)(a * words), sizeof(u64) * (size_t)words);
    memcpy(points, trail.step + s.first, sizeof(int32_t) * 3 * (size_t)s.points);
}
static int32_t some_points[4096][3];
// Every finished stroke is added to the journal at once: its length, the stroke, and a check. So a crash loses at most the stroke that was being made.
static void journal_stroke(int which) {
    if (!file_name[0]) return;
    static Bin b, all;
    b.count = all.count = 0;
    static Book book;
    static Before old;
    begin_book(book, old);
    Coder c = {};
    c.writes = true; c.out = &b;
    Stroke s;
    Long begin[3];
    stroke_of(which, s, begin, some_points);
    code_stroke(c, book, old, s, begin, some_points, 4096);
    c.finish();
    word32(all, (u32)b.count);
    for (size_t i = 0; i < b.count; i++) push(all, b.data[i]);
    word32(all, crc(b.data, b.count));
    disk_journal += (i64)all.count;
    write_later(all);
}

static void whole_float(Coder &c, Model &m, double &v) {                 // the view: 16 bits are plenty
    int32_t q = signed_number(c, m, (int32_t)floor(v * 32767 + 0.5));
    v = q / 32767.0;
}
static bool code_view(Coder &c, Book &b) {
    view.on = c.bit(b.view.sign, view.on);
    if (!view.on) return true;
    view.unit = signed_number(c, b.view, view.unit);
    if (view.unit > 80 || view.unit < -64 * (WORDS - WHOLE)) return false;
    int keep = n;
    n = WORDS;
    for (int a = 0; a < 3; a++) {
        Long d = view.at[a];
        for (int i = 0; i < WORDS; i++) { int cut = view.unit - 64 * (1 - i); if (cut > 0) d.w[i] = cut >= 64 ? 0 : d.w[i] >> cut << cut; }
        add_whole(d, -MIDDLE, 0);
        long_number(c, b.first, d, view.unit);
        add_whole(d, MIDDLE, 0);
        view.at[a] = d;
    }
    n = keep;
    for (int a = 0; a < 3; a++) { whole_float(c, b.view, view.s.ahead[a]); whole_float(c, b.view, view.s.up[a]); }
    return true;
}

extern "C" bool k_kosmos_open(Bytes path) {
    write_wait();
    snprintf(file_name, sizeof file_name, "%.*s", (int)path.len, (const char *)path.data);
    view.on = false;
    disk_main = disk_journal = 0;
    k_world(1);
    static Bin b;
    static Book book;
    static Before old;
    if (read_all(file_name, b)) {
        if (b.count < sizeof MARK + 4 || memcmp(b.data, MARK, sizeof MARK) || crc(b.data, b.count - 4) != read32(b.data + b.count - 4)) { trouble("%s is not a kosmos, or it is damaged", file_name); file_name[0] = 0; return false; }
        begin_book(book, old);
        Coder c = {};
        c.writes = false; c.in = b.data + sizeof MARK; c.end = b.data + b.count - 4;
        c.begin();
        bool fine = code_view(c, book);
        u32 count = fine ? number(c, book.count, 0) : 0;
        for (u32 i = 0; i < count && fine; i++) {
            Stroke s = {};
            Long begin[3];
            memset(begin, 0, sizeof begin);
            fine = code_stroke(c, book, old, s, begin, some_points, 4096);
            if (fine) keep_stroke(s, begin, some_points, s.points);
        }
        if (!fine) { trouble("%s cannot be read to its end", file_name); file_name[0] = 0; k_world(1); return false; }
    }
    char name[620];
    journal_name(name, sizeof name);
    disk_main = (i64)b.count;
    if (read_all(name, b)) for (size_t at = 0; at + 8 <= b.count;) {    // up to the first piece that is not whole: there the crash was
        size_t count = read32(b.data + at);
        if (count > b.count - at - 8 || crc(b.data + at + 4, count) != read32(b.data + at + 4 + count)) break;
        begin_book(book, old);
        Coder c = {};
        c.writes = false; c.in = b.data + at + 4; c.end = c.in + count;
        c.begin();
        Stroke s = {};
        Long begin[3];
        memset(begin, 0, sizeof begin);
        if (!code_stroke(c, book, old, s, begin, some_points, 4096)) break;
        keep_stroke(s, begin, some_points, s.points);
        at += count + 8;
        disk_journal = (i64)at;
    }
    for (int i = 0; i < strokes.count; i++) stroke_parts(i);
    changes = 0;
    return true;
}
extern "C" int64_t k_kosmos_save(int32_t index) {
    if (!file_name[0]) return -1;
    if (hand.on) k_hand_up();
    write_wait();
    if (index >= 0) {
        const Eye &eye = eyes[index & (EYES - 1)];
        view.on = true;
        memcpy(view.at, eye.at, sizeof view.at);
        for (int a = 0; a < 3; a++) { view.s.ahead[a] = eye.ahead[a]; view.s.up[a] = eye.up[a]; }
        view.unit = 16 * eye.finest + eye.zoom;                          // a 256th of the way to the nearest stone
        if (view.unit < -64 * (WORDS - WHOLE)) view.unit = -64 * (WORDS - WHOLE);
    }
    static Bin b;
    b.count = 0;
    static Book book;
    static Before old;
    begin_book(book, old);
    for (size_t i = 0; i < sizeof MARK; i++) push(b, MARK[i]);
    Coder c = {};
    c.writes = true; c.out = &b;
    code_view(c, book);
    number(c, book.count, (u32)strokes.count);
    for (int i = 0; i < strokes.count; i++) {
        Stroke s;
        Long begin[3];
        stroke_of(i, s, begin, some_points);
        code_stroke(c, book, old, s, begin, some_points, 4096);
    }
    c.finish();
    word32(b, crc(b.data, b.count));
    // The new file is complete on the disk before it takes the place of the old one. Only then the journal is not needed any more.
    char name[620], journal[620];
    snprintf(name, sizeof name, "%s.part", file_name);
    journal_name(journal, sizeof journal);
    FILE *f = fopen(name, "wb");
    if (!f) { trouble("the kosmos cannot be written"); return -1; }
    bool fine = fwrite(b.data, 1, b.count, f) == b.count && !fflush(f) && !fsync(fileno(f));
    fine = !fclose(f) && fine;
    if (!fine || rename(name, file_name)) { trouble("the kosmos cannot be written"); return -1; }
    unlink(journal);
    disk_main = (i64)b.count; disk_journal = 0;
    return (i64)b.count;
}
extern "C" int64_t k_kosmos_size(void) { return disk_main + disk_journal; }
// Puts a file that cannot be read beside the new one, so that nothing is ever thrown away.
extern "C" void k_kosmos_aside(Bytes path) {
    char from[600], to[640];
    for (int i = 0; i < 2; i++) {
        snprintf(from, sizeof from, "%.*s%s", (int)path.len, (const char *)path.data, i ? ".new" : "");
        for (int k = 1; k < 1000; k++) { snprintf(to, sizeof to, "%s.damaged%d", from, k); if (access(to, F_OK)) break; }
        rename(from, to);
    }
}
extern "C" bool k_kosmos_view(Stand *out) {
    memset(out, 0, sizeof *out);
    if (!view.on) return false;
    for (int a = 0; a < 3; a++) { out->ahead[a] = view.s.ahead[a]; out->up[a] = view.s.up[a]; }
    double l = length(out->ahead);
    for (int a = 0; a < 3; a++) out->ahead[a] /= l;
    double *u = out->up, *f = out->ahead, *r = out->right;
    r[0] = f[1] * u[2] - f[2] * u[1]; r[1] = f[2] * u[0] - f[0] * u[2]; r[2] = f[0] * u[1] - f[1] * u[0];
    l = length(r);
    if (l < 1e-6) return false;
    for (int a = 0; a < 3; a++) r[a] /= l;
    u[0] = r[1] * f[2] - r[2] * f[1]; u[1] = r[2] * f[0] - r[0] * f[2]; u[2] = r[0] * f[1] - r[1] * f[0];
    return true;
}
extern "C" bool k_kosmos_return(int32_t index, const Stand *s) {
    if (!view.on) return false;
    Eye &eye = eyes[index & (EYES - 1)];
    memcpy(eye.at, view.at, sizeof eye.at);
    place_eye(eye, s);
    here.eye = -1;
    here.finest = (int)floor((view.unit + 8 - 13) / 16.0);
    return true;
}
