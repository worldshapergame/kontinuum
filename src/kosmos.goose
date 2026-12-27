// The kosmos: what the hand has made, and where the eye was. It is one small file (docs/05-KOSMOS-FILE.md).
// The land is not in it: the rules make that again. In it are the strokes, one after the other, each a few bytes long. What is made is always read back from those
// bytes, also at the moment when it is made. So what one sees and what is saved cannot differ.
import std;
import math;
import phone;
import rays;
import fly;
namespace kosmos;

extern fn file_write(name: const u8[:], what: const u8[:]) = "k_file_write";      // comes back at once, another thread writes
extern fn file_done() -> bool = "k_file_done";
extern fn file_read(name: const u8[:], out: u8[>..]&) -> bool = "k_file_read";
extern fn file_aside(name: const u8[:]) = "k_file_aside";

let FILE = "first.kosmos";
let FORMAT: u8 = 1;                         // of these bytes
let RULES: u8 = 1;                          // of the land and the strokes: another number means that the same strokes would look different
let ADDS: u8 = 1; let DOT: u8 = 2; let SAME: u8 = 4; let ON: u8 = 8;             // the first byte of a stroke. DOT: it goes nowhere. SAME: as thick as the last one. ON: begins where the last one ended

var strokes: u8[>..<];                      // the bytes of all of them
var newest: i64 = 0;                        // where the last one begins, and where in it stands to where it goes
var newest_to: i64 = 0;
struct Pen { bit: i32, size: i32, end: i32[3] }             // the last stroke: how thick, and its end, in 2^(bit - 3) steps from the mark
var pen: Pen;

// ── Numbers as few bytes ────────────────────────────────────────────────────────────────

fn put_number(out: u8[>..<]&, v: i64) {     // small ones, also below 0, take one byte
    var n = ((v << 1) ^ (v >> 63)) as! u64;
    while n > 127 { out.push(((n & 127) | 128) as! u8); n = n >> 7; }
    out.push(n as! u8);
}
struct Reader { at: i64, bad: bool }
fn byte(from: const u8[:], r: Reader&) -> u8 {
    if r.at >= from.len { r.bad = true; return 0; }
    r.at += 1;
    return from[r.at - 1];
}
fn number(from: const u8[:], r: Reader&) -> i64 {
    var n: u64 = 0;
    for i in 10 {
        let b = byte(from, r);
        n = n | (((b & 127) as u64) << (7 * i) as! u32);
        if b < 128 { return ((n >> 1) as! i64) ^ -((n & 1) as! i64); }
    }
    r.bad = true;
    return 0;
}

// ── Strokes ─────────────────────────────────────────────────────────────────────────────

struct Thick { bit: i32, size: i32 }
fn thick(metres: f64) -> Thick {            // not thicker than 300 km: one touch from far away must not eat the whole moon. the nearest radius that a stroke can have: 8 to 15 eighths of a power of two
    let l = phone::bit_of(min(metres, 0.32 * fly::STONE));
    let bit = floor(l);
    return Thick { bit as i64 as! i32, clamp(floor((pow(2.0, l - bit) - 1) * 8 + 0.5), 0, 7) as i64 as! i32 };
}
fn radius(t: Thick) -> f64 { return pow(2.0, t.bit - phone::bit_of(1)) * (8 + t.size) / 8; }

// Reads one stroke and makes it. `again`: the newest one, which goes to another place now.
fn play(from: const u8[:], r: Reader&, again: bool) -> bool {
    let first = byte(from, r);
    if (first & SAME) == 0 {
        let v = number(from, r);
        if v < 64 || v > 8 * 924 + 7 { r.bad = true; }
        pen.bit = (v / 8) as! i32; pen.size = (v % 8) as! i32;
    }
    if r.bad { return false; }
    if (first & ON) != 0 { if !again { for i: i32 in 0..3 { phone::mark_by(i, pen.bit - 3, pen.end[i as i64]); } } }
    else {
        for i: i32 in 0..3 {
            let n = byte(from, r) as i64;
            if n < 1 || n > 128 || r.at + n > from.len { r.bad = true; return false; }
            if !again { phone::mark_go(i, pen.bit - 3, from[r.at..r.at + n]); }
            r.at += n;
        }
    }
    pen.end = [0, 0, 0];
    newest_to = r.at;
    if (first & DOT) == 0 { for i in 3 { pen.end[i] = clamp(number(from, r), -1000000000, 1000000000) as! i32; } }
    if r.bad { return false; }
    let start: i32[3] = [0, 0, 0];
    return phone::stroke(if (first & ADDS) != 0 { 1 } else { -1 }, pen.bit, pen.size, start, pen.end);
}
fn play_newest(again: bool) -> bool {
    var r = Reader { newest, false };
    if again { phone::stroke_back(); }
    let number_of = phone::strokes();
    if !play(strokes[..], r, again) { return false; }
    if rays::edited < 0 || number_of < rays::edited { rays::edited = number_of; }
    return true;
}
fn forget_newest(n: i64) { strokes.resize(n); newest = n; }           // it could not be made: there are too many

// A ball at a place, seen from the eye, in metres.
fn dot(adds: bool, t: Thick, at: rays::Vec) -> bool {
    let same = strokes.len > 0 && t.bit == pen.bit && t.size == pen.size;
    let p: f64[3] = [at.x, at.y, at.z];
    let old = strokes.len;
    newest = old;
    strokes.push(DOT | (if adds { ADDS } else { 0 }) | (if same { SAME } else { 0 }));
    if !same { put_number(strokes, t.bit as i64 * 8 + t.size); }
    for i: i32 in 0..3 {
        var way: u8[>..] = [];
        phone::mark_way(i, p[i as i64], t.bit - 3, way);
        if way.len == 0 { strokes.resize(old); return false; }
        strokes.push(way.len as! u8);
        strokes.append(way[..]);
    }
    if !play_newest(false) { forget_newest(old); return false; }
    return true;
}
// Where a place is, in eighths of the thickness from the beginning of the newest stroke.
fn steps_to(at: rays::Vec) -> rays::Vec { return rays::Vec { phone::mark_to(0, at.x, pen.bit - 3), phone::mark_to(1, at.y, pen.bit - 3), phone::mark_to(2, at.z, pen.bit - 3) }; }
fn whole(v: f64) -> i64 { return clamp(floor(v + 0.5), -1.0e9, 1.0e9) as i64; }
// The newest stroke goes to here instead.
fn draw_to(to: rays::Vec) -> bool {
    strokes[newest] = strokes[newest] & (255 - DOT);
    strokes.resize(newest_to);
    put_number(strokes, whole(to.x)); put_number(strokes, whole(to.y)); put_number(strokes, whole(to.z));
    return play_newest(true);
}
// One more piece begins where the newest one ended.
fn go_on(to: rays::Vec) -> bool {
    let old = strokes.len;
    let adds = strokes[newest] & ADDS;
    let end = rays::Vec { pen.end[0], pen.end[1], pen.end[2] };
    newest = old;
    strokes.push(ON | SAME | adds);
    let v = to - end;
    put_number(strokes, whole(v.x)); put_number(strokes, whole(v.y)); put_number(strokes, whole(v.z));
    if !play_newest(false) { forget_newest(old); return false; }
    return true;
}

// ── The hand ────────────────────────────────────────────────────────────────────────────

// A finger that draws gives one place after the other. They become few straight pieces: a piece grows as long as all places on its way lie within a tenth of the thickness.
let NEAR = 0.8;                             // eighths of the thickness
let SHORT = 4.0; let LONG = 32.0;           // and so long a piece is at least and at most
struct Hand { down: bool, broken: bool, wide: f64, place: rays::Vec }
var hand: Hand;
var passed: rays::Vec[>..<];                // the places since the newest piece began, in its steps

fn hand_down(adds: bool, t: Thick, at: rays::Vec) { hand = Hand { true, !dot(adds, t, at), radius(t), at }; passed.clear(); }
fn hand_moves(at: rays::Vec, last: bool) {
    if !hand.down || hand.broken { return; }
    let to = steps_to(at);
    let from_end = to - rays::Vec { pen.end[0], pen.end[1], pen.end[2] };
    let new = sqrt(rays::dot(from_end, from_end));
    if new < (if last { 1.0 } else { SHORT }) { return; }
    let l = sqrt(rays::dot(to, to));
    var straight = l <= LONG && l > 0.5;
    if straight { for p in passed { let on = rays::dot(p, to) / l; let off = p - to * (on / l); if sqrt(rays::dot(off, off)) > NEAR || on < -NEAR || on > l + NEAR { straight = false; } } }
    if straight { passed.push(to); hand.broken = !draw_to(to); }
    else {
        hand.broken = !go_on(to);
        passed.clear();
        passed.push(to - (to - from_end));   // from the new beginning
    }
    hand.place = at;
}
fn hand_up() { hand.down = false; }

// ── The file ────────────────────────────────────────────────────────────────────────────

fn small_number(out: u8[>..<]&, v: f64) { put_number(out, floor(v * 32767 + 0.5) as i64); }        // from -1 to 1
fn sum_of(from: const u8[:]) -> u32 { var h: u32 = 2166136261; for b in from { h = (h ^ b) * 16777619; } return h; }
fn bytes(out: u8[>..<]&) {
    out.clear();
    out.append("KOSM"); out.push(FORMAT); out.push(RULES);
    var eye: u8[>..] = [];
    phone::eye_save(eye);
    put_number(out, eye.len); out.append(eye[..]);
    small_number(out, fly::ahead.x); small_number(out, fly::ahead.y); small_number(out, fly::ahead.z);
    small_number(out, fly::top.x); small_number(out, fly::top.y); small_number(out, fly::top.z);
    put_number(out, floor(log2(fly::way) * 256) as i64);
    put_number(out, strokes.len); out.append(strokes[..]);
    let h = sum_of(out[..]);
    for i in 4 { out.push(((h >> (8 * i) as! u32) & 255) as! u8); }                // if one bit is wrong, it is found
}
var file: u8[>..<];
fn save() { bytes(file); file_write(FILE, file[..]); }
fn start_new() { strokes.clear(); newest = 0; newest_to = 0; pen = Pen { 0, 0, [0, 0, 0] }; phone::strokes_clear(); phone::mark_middle(); rays::edited = -1; }

// Makes everything as it is in these bytes. False: they are not a kosmos, and there is an empty one now.
fn open(from: const u8[:]) -> bool {
    start_new();
    if from.len < 16 || from[..4] != "KOSM" || from[4] != FORMAT || from[5] != RULES { return false; }
    var h: u32 = 0;
    for i in 4 { h = h | (from[from.len - 4 + i] as u32) << (8 * i) as! u32; }
    if sum_of(from[..from.len - 4]) != h { return false; }
    var r = Reader { 6, false };
    let n = number(from, r);
    if r.bad || n < 1 || r.at + n > from.len || !phone::eye_load(from[r.at..r.at + n]) { return false; }
    r.at += n;
    var v: f64[7] = [0; 7];
    for i in 7 { v[i] = number(from, r); }
    let long = number(from, r);
    if r.bad || long < 0 || r.at + long + 4 != from.len { return false; }
    let ahead = rays::Vec { v[0], v[1], v[2] }; let top = rays::Vec { v[3], v[4], v[5] };
    if rays::dot(ahead, ahead) < 1 || rays::dot(top, top) < 1 { return false; }
    fly::ahead = rays::unit(ahead); fly::side = rays::unit(rays::cross(fly::ahead, rays::unit(top))); fly::top = rays::cross(fly::side, fly::ahead);
    fly::way = pow(2.0, v[6] / 256);
    strokes.append(from[r.at..r.at + long]);
    var s = Reader { 0, false };
    while s.at < strokes.len {
        newest = s.at;
        if !play(strokes[..], s, false) { start_new(); return false; }
    }
    return true;
}
fn load() -> bool {
    var from: u8[>..] = [];
    if !file_read(FILE, from) { return false; }
    if open(from[..]) { return true; }
    file_aside(FILE);
    return false;
}
