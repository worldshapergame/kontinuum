// Stage 1: the kosmos file. It does not store what the kosmos looks like, but what your hands did (docs/05-KOSMOS-FILE.md): each stroke, and at the end where the eye is.
//
// Every number is packed bit by bit. For each kind of bit the file learns how often it is 1, and a bit that is easy to guess costs less than a bit (an "arithmetic coder"). The reader learns
// the same things in the same order, so it always knows what the writer knew. One piece of code does both.
//     4 bytes   "KSM" and the version of the rules, 1
//     4 bytes   a check sum of the rest
//     packed    for each stroke: 1, carve or add, how large, where it begins (from the last one), its points. Then 0, the start number, the eye.
import std;
import math;
import rays;
import far;
import kosmos;
namespace kept;

extern fn write_file(path: const u8[:], data: const u8[:]) = "k_file_write";       // comes back at once: a thread stores it (native/keep.c)
extern fn wait(path: const u8[:]) -> bool = "k_file_wait";                         // until it is stored. false: that did not work
extern fn bad(path: const u8[:]) -> bool = "k_file_bad";                           // could it not be stored the last time?
extern fn file_size(path: const u8[:]) -> i64 = "k_file_size";                     // -1: there is none. -2: it cannot be read
extern fn read_file(path: const u8[:], out: u8[>..]&) = "k_file_read";
extern fn put_away(path: const u8[:], to: const u8[:]) -> bool = "k_file_away";

let RULES: u8 = 1;                          // the version of the rules that made this kosmos. An old one has to look the same for ever
let HEAD: i64 = 8;

struct Coder {
    reading: bool, low: u32, high: u32, code: u32, at: i64,                     // the bits that are not sure yet. at: the next byte to read
    chance: u16[1400],                                                          // how likely each kind of bit is 1, of 65536
    last: i32[10],                                                              // how long the last number of each kind was
    size: i32, grid: i32                                                        // of the last stroke
}
fn fresh(reading: bool) -> Coder {
    var c = Coder { reading, 0, 0xffffffff, 0, HEAD, [32768; 1400], [0; 10], 0, 0 };
    return c;
}
var bytes: u8[>..];                         // the packed part so far, with the head in front
var now: Coder = fresh(false);              // after the strokes that are packed already
var packed: i32 = 0;                        // so many
struct Mark { state: Coder, bytes: i64, strokes: i32 }
var marks: Mark[>..];                       // every 32 strokes, to go back to when one is taken away
let OFTEN: i32 = 32;
let LAST: i32 = 8;                          // a spot (kosmos.goose has 0 to 7): where the last stroke began
let HERE: i32 = 9; let THERE: i32 = 10;

fn next_byte(c: Coder&, from: const u8[:]) -> u32 { let b: u32 = if c.at < from.len { from[c.at] } else { 255 }; c.at += 1; return b; }

fn bit(c: Coder&, from: const u8[:], kind: i64, b: bool) -> bool {
    let p = c.chance[kind] as u32;
    let wide = c.high - c.low;
    let mid = c.low + (wide >> 16) * p + (((wide & 0xffff) * p) >> 16);
    let is = if c.reading { c.code <= mid } else { b };
    if is { c.high = mid; c.chance[kind] = (p + ((65535 - p) >> 4)) as! u16; }
    else { c.low = mid + 1; c.chance[kind] = (p - (p >> 4)) as! u16; }
    while ((c.low ^ c.high) & 0xff000000) == 0 {
        if c.reading { c.code = c.code << 8 | next_byte(c, from); } else { bytes.push((c.high >> 24) as! u8); }
        c.low = c.low << 8; c.high = c.high << 8 | 255;
    }
    return is;
}
fn plain(c: Coder&, from: const u8[:], many: i32, v: u32) -> u32 {              // bits that nobody can guess
    var out: u32 = 0;
    for i: i32 in 0..many {
        let k = 1399;
        c.chance[k] = 32768;
        let b = bit(c, from, k, ((v >> (many - 1 - i)) & 1) != 0);
        out = out << 1 | (if b { 1 } else { 0 });
    }
    return out;
}
// A whole number with its sign. kind: 0 to 9. What is learned: how long it is, seen from how long the last one of its kind was, then its first bits.
fn number(c: Coder&, from: const u8[:], kind: i64, v: i64) -> i64 {
    let of = abs(v);
    var long: i32 = 0;
    while long < 40 && (of >> long) != 0 { long += 1; }
    let at = 140 * kind + min(c.last[kind] as i64, 11) / 2 * 14;                // 6 cases of 14 lengths
    var n: i32 = 0;
    while n < 40 && bit(c, from, at + min(n as i64, 13), n < long) { n += 1; }
    c.last[kind] = n;
    if n == 0 { return 0; }
    let minus = bit(c, from, 140 * kind + 84, v < 0);
    var out: i64 = 1;
    for i: i32 in 1..n {
        let b = ((of >> max(long - 1 - i, 0)) & 1) != 0;
        let is = if i < 3 { bit(c, from, 140 * kind + 85 + min(n as i64, 13) * 3 + (if i == 1 { 0 } else { 1 + (out & 1) }), b) } else { plain(c, from, 1, if b { 1 } else { 0 }) != 0 };
        out = out << 1 | (if is { 1 } else { 0 });
    }
    return if minus { -out } else { out };
}
// A place: the way to it from the last one, exact to 2^grid units. It has as many digits as it needs.
fn place(c: Coder&, from: const u8[:], kind: i64, spot: i32, last: i32, grid: i32) {
    if !c.reading { far::copy_spot(THERE, spot); far::take(THERE, last); }
    else { far::copy_spot(spot, last); }
    for axis: i32 in 0..3 {
        let long = number(c, from, kind, far::top(THERE, axis, grid)) as! i32;
        if long == 0 { continue; }
        let minus = plain(c, from, 1, if far::minus(THERE, axis) { 1 } else { 0 }) != 0;
        var left = long;
        while left > 0 {                    // from the top down, the first bit is always 1
            let many = min(left, 24);
            left -= many;
            let w = plain(c, from, many, far::bits(THERE, axis, grid + left) & ((1 << many) - 1));
            if c.reading { far::put_bits(spot, axis, grid + left, w, minus); }
        }
    }
}

let KIND = 1390; let MORE = 1391;           // bits of their own
// Stroke i, or when reading the next one.
fn stroke(c: Coder&, from: const u8[:], i: i32) {
    let kind: i32 = if bit(c, from, KIND, !c.reading && far::stroke(i, 0) != 0) { 1 } else { 0 };
    let size = c.size + number(c, from, 0, if c.reading { 0 } else { far::stroke(i, 1) - c.size }) as! i32;
    let grid = grid_of(size);
    if !c.reading { far::stroke_spot(i, HERE); }
    let common = if c.size == 0 && c.grid == 0 { grid } else { min(grid, c.grid) };
    place(c, from, 1, HERE, LAST, common);
    if c.reading { far::begin_stroke(kind, size, grid, HERE); far::point(0, 0, 0, false); }
    far::copy_spot(LAST, HERE);
    c.size = size; c.grid = grid;
    let points = 1 + number(c, from, 2, if c.reading { 0 } else { far::stroke(i, 3) - 1 }) as! i32;
    var p: i64[3] = [0; 3]; var step: i64[3] = [0; 3];
    for k: i32 in 1..points {               // each point goes on about as the last one did
        for a: i32 in 0..3 {
            let d = if c.reading { 0 } else { far::stroke_point(i, k, a) - p[a] };
            let n = number(c, from, 3 + a, if k == 1 { d } else { d - step[a] * 3 / 4 });
            step[a] = if k == 1 { n } else { n + step[a] * 3 / 4 };
            p[a] += step[a];
        }
        if c.reading { far::point(p[0] as! i32, p[1] as! i32, p[2] as! i32, false); }
    }
}
fn grid_of(size: i32) -> i32 { return (size >> 2) - 1; }                        // about an eighth of the brush

// The eye: where it is, to a 16th of the finest unit of its picture, and where it looks.
fn eye(c: Coder&, from: const u8[:]) {
    let you = &kosmos::you;
    you.low = number(c, from, 6, you.low) as! i32;
    let grid = you.low - 4;
    far::copy_spot(HERE, kosmos::EYE);
    place(c, from, 7, HERE, LAST, grid);
    if c.reading { far::copy_spot(kosmos::EYE, HERE); }
    you.size = number(c, from, 8, (you.size * 4096) as i64) / 4096.0;
    direction(c, from, you.ahead); direction(c, from, you.up);
    if c.reading { you.right = rays::cross(you.ahead, you.up); kosmos::square(); }
}
fn direction(c: Coder&, from: const u8[:], w: rays::Vec&) {
    let x = plain(c, from, 16, whole(w.x)); let y = plain(c, from, 16, whole(w.y)); let z = plain(c, from, 16, whole(w.z));
    if c.reading { w.x = back(x); w.y = back(y); w.z = back(z); }
}
fn whole(v: f64) -> u32 { return clamp((v * 32767 + 32768.5) as i64, 0, 65535) as! u32; }
fn back(w: u32) -> f64 { return (w as f64 - 32768) / 32767; }

var table: u32[256] = [0; 256];
fn sum_of(b: const u8[:]) -> u32 {          // CRC-32
    if table[1] == 0 { for i in 256 { var c = i as! u32; for k in 8 { c = if (c & 1) != 0 { (c >> 1) ^ 0xedb88320 } else { c >> 1 }; } table[i] = c; } }
    var c: u32 = 0xffffffff;
    for x in b { c = (c >> 8) ^ table[(c ^ x) & 255]; }
    return ~c;
}

// ── Writing ─────────────────────────────────────────────────────────────────────────────

fn begin() {                                // nothing is packed yet
    bytes.clear();
    for i in HEAD { bytes.push(0); }
    now = fresh(false); packed = 0; marks.clear();
    far::planet(LAST);
}
// Packs the strokes that are finished. Costs only as much as the new ones.
fn follow(strokes: i32) {
    if strokes < packed {                   // some were taken away: back to a mark before them
        while marks.len > 0 && marks[marks.len - 1].strokes > strokes { marks.pop(); }
        if marks.len == 0 { begin(); }
        else {
            let m = &marks[marks.len - 1];
            now = m.state; bytes.resize(m.bytes); packed = m.strokes;
            far::stroke_spot(packed - 1, LAST);
        }
    }
    let none: u8[0] = [];
    while packed < strokes {
        bit(now, none[..], MORE, true);
        stroke(now, none[..], packed);
        packed += 1;
        if packed % OFTEN == 0 { marks.push(Mark { now, bytes.len, packed }); }
    }
}
// The whole file: the strokes so far, and the end of it. How many bytes.
var file: u8[>..];
var start: u32 = 0;                         // the start number of this kosmos
fn whole_file(strokes: i32) -> i64 {
    follow(strokes);
    var c = now;
    let long = bytes.len;
    let none: u8[0] = [];
    bit(c, none[..], MORE, false);
    plain(c, none[..], 32, start);
    eye(c, none[..]);
    bytes.push((c.low >> 24) as! u8);        // the reader takes 255 for everything after the end: that lies between low and high
    file.clear();
    file.append(bytes);
    bytes.resize(long);
    let head: u8[4] = [75, 83, 77, RULES];
    let sum = sum_of(file[HEAD..]);
    for i in 4 { file[i] = head[i]; file[4 + i] = (sum >> (8 * i as! u32) & 255) as! u8; }
    return file.len;
}

// ── Reading ─────────────────────────────────────────────────────────────────────────────

// Makes the kosmos of these bytes. false: this is not one, or it is damaged. Then nothing has changed.
fn from_file(b: const u8[:]) -> bool {
    if b.len < HEAD + 4 || b[0] != 75 || b[1] != 83 || b[2] != 77 || b[3] != RULES { return false; }
    var sum: u32 = 0;
    for i in 4 { sum = sum | (b[4 + i] as u32) << (8 * i as! u32); }
    if sum != sum_of(b[HEAD..]) { return false; }
    var c = fresh(true);
    for i in 4 { c.code = c.code << 8 | next_byte(c, b); }
    far::forget_strokes();
    far::planet(LAST);
    var many: i32 = 0;
    while bit(c, b, MORE, false) { stroke(c, b, many); many += 1; if c.at > b.len + 8 { return false; } }
    start = plain(c, b, 32, 0);
    far::start_number(start);
    eye(c, b);
    begin();
    return true;
}
