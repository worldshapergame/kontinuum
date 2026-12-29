// Is there stone in the picture where the sky should be? On your phone itself, while you play. No test on a computer can say what another graphics chip does.
// The chip hands over what every eighth pixel of a picture sees. The processor keeps that, with the place of the eye, and asks the exact rule about it, a few pixels with each picture, so no picture is late
// because of it. While you zoom it takes a picture every 0.05 s and works through them afterwards. "Copy report" in the kosmos has the numbers (play.goose).
// Up to 0.2.3 a zoom was not looked at: a pinch begins as a touch of the brush, and after each of those the check waited for half a second. What it did see of a zoom it called "quiet". It asked every
// 24th pixel, and it asked with the numbers of the zoom level of that later moment. So it said 0.00 % while there was stone in the sky. docs/16-SKY-WHILE-ZOOMING.md
import std;
import math;
import phone;
import rays;
import far;
import kosmos;
import numbers;
namespace witness;

let STEP: i32 = 8;                          // every 8th pixel in both directions
let SPOTS: i64 = 13; let MOST: i64 = 12;    // so many pictures may wait, and in which spots their eyes are kept
let EACH: i64 = 3;                          // of one kind
let LONGEST = 0.0004;                       // seconds of one picture while you move
let QUIET = 0.0012;                         // and while you do not
let KINDS: i64 = 8;
let NAMES: const u8[:][8] = ["your kosmos, quiet", "your kosmos, turning fast", "walk mode, quiet", "walk mode, turning fast", "while zooming in, slowly", "while zooming in, fast", "while zooming out, slowly", "while zooming out, fast"];
let ROUND: i32 = 12; let ROUNDS: i32 = 250; // a ray goes so many steps, then it looks at the clock. After so many rounds nobody knows
let BESIDE_X: f64[5] = [0, 1, -1, 0, 0]; let BESIDE_Y: f64[5] = [0, 0, 0, 1, -1];
let SLOW = 2.5;                             // doublings a second. More is fast
struct Seen { pictures: f64 = 0, bad: f64 = 0, places: f64 = 0, stone: f64 = 0, sky: f64 = 0, unsure: f64 = 0, worst: f64 = 0, worst_sky: f64 = 0, asked: f64 = 0, off: f64 = 0, worst_off: f64 = 0 }
var seen: Seen[8];

struct Shot { eye: kosmos::Eye, spot: i32, kind: i64 }
var shots: Shot[>..]; var first: i64 = 0;   // the pictures that wait. `first`: the one that it is busy with
var what: bool[>..];                        // of all of them, one after the other: does this pixel see the sky?
var deep: f64[>..];                         // and how far away is what it sees? Up to 0.2.6 nobody asked that: black blotches of stone that was in the wrong place grew, and the report said 0.10 % (docs/19)
let OFF = 1.5;                              // so many times too far or too near is the wrong place
var from: i64 = 0;                          // where the first one begins there
var asked: bool = false; var wait: i32 = 0; // the chip hands one over: so many pictures until it is there
var copied: i64 = 0;                        // so many lines of it are here
var pause: i32 = 0;                         // pictures until the next look
var free: i64 = 0;                          // the next spot
var lost: f64 = 0;                          // pictures that nobody could look at any more, because the stone had changed
var listed: bool = false; var placed: bool = false;                               // of the first one: the list is made, the anchor is there
var queue: i32[>..]; var next: i64 = 0;     // the places to ask, and how far it is
var ray: i64 = 0; var rounds: i32 = 0; var begin_at: f64 = 0;                     // of this place: the pixel itself or one beside it, and how far this ray is
var mark: bool[>..];                        // those that are on this list
var now: Seen;

fn across(e: const kosmos::Eye&) -> i32 { return e.width / STEP; }
fn down(e: const kosmos::Eye&) -> i32 { return e.height / STEP; }
fn forget() {                               // the stone has changed since: what the chip handed over does not count
    lost += shots.len - first + (if asked { 1 } else { 0 });
    shots.clear(); first = 0; what.clear(); deep.clear(); from = 0; asked = false; copied = 0; listed = false; placed = false; pause = 0;
}
// Right after kosmos::picture. coming: how much of it was new because the eye turned. zoom: doublings a second, below 0: in.
fn look(walking: bool, coming: f64, zoom: f64) {
    pause -= 1;
    let zooming = abs(zoom) > 0.1;
    if asked || pause > (if zooming { 24 } else { 0 }) { return; }                // it was quiet, and now you zoom: do not wait any longer
    if !zooming && shots.len > first { return; }
    let w = &rays::world;
    let kind = if zooming { 4 + (if zoom > 0 { 2 } else { 0 }) + (if abs(zoom) > SLOW { 1 } else { 0 }) } else { (if walking { 2 } else { 0 }) + (if coming > 0.03 { 1 } else { 0 }) };
    var same: i64 = 0;
    for i in first..shots.len { if shots[i].kind == kind { same += 1; } }
    if same >= EACH || shots.len - first >= MOST { return; }                      // a long slow zoom leaves places for a fast one
    let spot = (SPOTS + free) as! i32; free = (free + 1) % MOST;
    if shots.len == first { shots.clear(); first = 0; what.clear(); deep.clear(); from = 0; copied = 0; }
    shots.push(Shot { kosmos::eyes[w.eye], spot, kind }); far::copy_spot(spot, kosmos::DRAWN);
    var p = rays::push(w.eye, w.eye);
    p.at_now = w.places[1 - w.slot]; p.lead_x = STEP;
    phone::run(kosmos::pipes.peek, p, (w.width / STEP + 8) / 8, (w.height / STEP + 8) / 8);
    asked = true; wait = 4; pause = if zooming { 6 } else { 30 };
}
// With each picture, after phone::frame. moving: there is little time. So it does one small thing after the other, and goes on with the next picture.
fn think(moving: bool) {
    let begun = phone::now(); let longest = if moving { LONGEST } else { QUIET };
    if asked {
        wait -= 1;
        if wait <= 0 {                      // the chip is ready with it. On some phones the processor reads this memory slowly
            let e = &shots[shots.len - 1].eye; let row = (e.width + STEP - 1) / STEP; let high = down(e) as i64;
            while copied < high {
                if phone::now() - begun > longest { return; }
                for x in across(e) { what.push((phone::word(phone::TOLD, 1024 + 2 * (copied * row + x) + 1) >> 30 & 1) != 0); deep.push(rays::float_of(phone::word(phone::TOLD, 1024 + 2 * (copied * row + x)))); }
                copied += 1;
            }
            asked = false; copied = 0;
        }
    }
    if first >= shots.len - (if asked { 1 } else { 0 }) { return; }
    if !listed { list(); return; }          // in a picture of its own
    if !placed && moving && shots[first].eye.low < -300 { return; }               // very deep the numbers are long, and the anchor takes some ms. That can wait until the hands are still
    far::other_anchor(); far::trace_careful(1); far::trace_steps(ROUND);
    if !placed { let shot = &shots[first]; far::anchor(shot.spot, shot.eye.low); placed = true; }
    else { while phone::now() - begun < longest { if !ask() { break; } } }
    far::trace_steps(400); far::trace_careful(0); far::other_anchor();
}
fn put(i: i64) { if !mark[i] { mark[i] = true; queue.push(i as! i32); } }
// The places to ask: where stone and sky meet, and one of 37 of all others. Stone in the sky that is large enough to see has such an edge.
fn list() {
    let e = &shots[first].eye; let wide = across(e) as i64; let high = down(e) as i64;
    mark.clear(); for i in wide * high { mark.push(false); }
    now = Seen { .. }; next = 0; ray = 0; rounds = 0; begin_at = 0; queue.clear();
    for y in high { for x in wide {
        let i = y * wide + x; let s = what[from + i];
        if x > 0 && what[from + i - 1] != s || x < wide - 1 && what[from + i + 1] != s || y > 0 && what[from + i - wide] != s || y < high - 1 && what[from + i + wide] != s || (x * 5 + y * 3) % 37 == 0 { put(i); }
    } }
    listed = true;
}
// One short piece of one ray. false: this picture is done.
fn ask() -> bool {
    let shot = &shots[first]; let e = &shot.eye;
    let wide = across(e) as i64; let high = down(e) as i64; let many = wide * high;
    if next >= queue.len {
        let s = &seen[shot.kind];
        s.pictures += 1; s.places += many; s.stone += now.stone; s.sky += now.sky; s.unsure += now.unsure; if now.stone > 0 { s.bad += 1; }
        s.worst = max(s.worst, 100 * now.stone / max(many, 1)); s.worst_sky = max(s.worst_sky, 100 * now.sky / max(many, 1));
        s.asked += now.asked; s.off += now.off; if now.asked > 9 { s.worst_off = max(s.worst_off, 100 * now.off / now.asked); }
        from += many; first += 1; listed = false; placed = false;
        return false;
    }
    let i = queue[next] as i64; let x = i % wide; let y = i / wide; let empty = what[from + i];
    let px = x * STEP + STEP / 2 + 0.5 + BESIDE_X[ray]; let py = y * STEP + STEP / 2 + 0.5 + BESIDE_Y[ray];
    let way = e.ahead + e.right * ((px - e.width / 2.0) * e.size) - e.up * ((py - e.height / 2.0) * e.size);
    let d = far::list(rays::unit(way));
    far::trace_on(begin_at);
    let t = far::trace(shot.spot, d, e.size, 1e30, 2147483647) / sqrt(rays::dot(way, way)); let sky = t < 0;
    if sky && far::hit() == -1 {            // it did not get far enough yet
        rounds += 1; begin_at = far::trace_gave_up();
        if rounds < ROUNDS { return true; }
        rounds = 0; begin_at = 0; if ray == 0 { now.unsure += 1; } ray = 0; next += 1;
        return true;
    }
    rounds = 0; begin_at = 0;
    if !sky && !empty && ray == 0 && far::hit() != 1 && (x * 5 + y * 3) % 37 == 0 { 
        now.asked += 1;
        let there = deep[from + i];
        if there > OFF * t || there * OFF < t {                                   // seen flat, the stone is soon much farther: so how high above it, or how deep in it, is that point?
            far::copy_spot(kosmos::SPARE, shot.spot); far::move(kosmos::SPARE, way * there, e.low);
            var n: f64[3] = [0; 3];
            if abs(far::field(kosmos::SPARE, n)) > 4 * e.size * there { now.off += 1; }
        }
    }
    if sky == empty { ray = 0; next += 1; return true; }                          // right, or a pixel beside it is: a picture may be off by a pixel at an edge
    if ray < 4 { ray += 1; return true; }
    ray = 0; next += 1;
    if empty { now.sky += 1; } else { now.stone += 1; }
    if x > 0 { put(i - 1); } if x < wide - 1 { put(i + 1); } if y > 0 { put(i - wide); } if y < high - 1 { put(i + wide); }         // around a wrong place there may be more
    return true;
}
fn tell(out: u8[>..]&) {
    out.append("\nSTONE IN THE SKY, looked at on this phone while you played, per cent of the picture:\n");
    for s, i in seen {
        if s.pictures == 0 { if i >= 4 { out.append(str(NAMES[i], ": not looked at yet\n")); } continue; }          // so nobody takes silence for a good result
        out.append(str(NAMES[i], ": ")); numbers::put(out, 100 * s.stone / s.places, 2); out.append(" %, worst picture "); numbers::put(out, s.worst, 2);
        out.append(str(" %, in ", s.bad as i64, " of ", s.pictures as i64, " pictures. Sky in the stone ")); numbers::put(out, 100 * s.sky / s.places, 2); out.append(" %, worst "); numbers::put(out, s.worst_sky, 2); out.append(" %");
        if s.unsure > 0 { out.append(", nobody knows "); numbers::put(out, 100 * s.unsure / s.places, 2); out.append(" %"); }
        if s.asked > 0 { out.append(". Stone in the wrong place "); numbers::put(out, 100 * s.off / s.asked, 1); out.append(" %, worst "); numbers::put(out, s.worst_off, 1); out.append(" %"); }
        out.push('\n');
    }
    if lost > 0 { out.append(str(lost as i64, " pictures not looked at, because the stone changed too soon\n")); }
}
