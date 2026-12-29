// Stage 1: the endless stone. One bare planet with a sun. You zoom from a grain of its ground out to galaxy distance, and carve and add stone at every size. docs/13-KOSMOS-MODE.md
// Here: where the eye is and how the fingers move it, the hand with the brush, and one picture. The stone itself: native/place.cpp and shaders/kosmos/.
import std;
import math;
import phone;
import rays;
import hold;
import far;
namespace kosmos;

// Spots: places with thousands of digits (far.goose).
let EYE: i32 = 0; let DRAWN: i32 = 1; let BEFORE: i32 = 2; let ANCHOR: i32 = 3; let PLANET: i32 = 4; let BASE: i32 = 5; let SPARE: i32 = 6; let SUN: i32 = 7; let WORK: i32 = 11; let START: i32 = 12;

let METRE = 11.0;                           // 2^11 units
let RADIUS = 1945600000.0;                  // units: 950 km
let RADIUS_LOG = 30.857560;                 // its logarithm. All sizes here are logarithms to base 2 of half millimetres, because no usual number can hold them
let SUN_FAR = 1.496e11;                     // metres
let SMALLEST: i32 = -3990; let LARGEST: i32 = 300;       // of `low`: the numbers would reach a little farther. docs/01
let STANDING = 1.7;                         // metres

struct You {
    right: rays::Vec, up: rays::Vec, ahead: rays::Vec,                          // which way the eye looks
    low: i32,                               // the picture counts in units of 2^low
    near: f64,                              // so far to the next stone, in these units
    out: rays::Vec,                         // the way away from it
    size: f64                               // how far the eye wants to be from the stone: the size of everything it does. A logarithm
}
var you: You;
var anchor_low: i32 = 100000;
var anchored: bool = false; var sent: bool = false;         // is the anchor right for the strokes and the eye? Does the graphics chip know it?

fn log2_(x: f64) -> f64 { return log(x) / log(2.0); }
fn two(e: f64) -> f64 { return exp(clamp(e, -1000, 1000) * log(2.0)); }
fn length(v: rays::Vec) -> f64 { return sqrt(rays::dot(v, v)); }
fn turned(v: rays::Vec, axis: rays::Vec, angle: f64) -> rays::Vec { return v * cos(angle) + rays::cross(axis, v) * sin(angle) + axis * (rays::dot(axis, v) * (1 - cos(angle))); }

// The way from the middle of the planet to the eye, and how far that is, as a logarithm.
fn from_planet(spot: i32) -> rays::Vec, f64 {
    let e = max(you.low, 0);
    let v = far::way(spot, PLANET, e);
    let l = length(v);
    return v / max(l, 1e-300), log2_(max(l, 1e-300)) + e;
}

// ── Where the stone is ──────────────────────────────────────────────────────────────────

// Works out how far the next stone is, and in which units to count: so that it is about 4,000 to 16,000 of them away.
fn measure() {
    for go in 40 {
        var gone = 0.0;
        if anchor_low == you.low { gone = length(far::way(EYE, ANCHOR, you.low)); }
        if !anchored || anchor_low != you.low || gone > 0.3 * abs(you.near) {
            far::copy_spot(ANCHOR, EYE);
            far::anchor(ANCHOR, you.low);
            anchor_low = you.low; anchored = true; sent = false;
        }
        var n: f64[3] = [0; 3];
        you.near = far::field(EYE, n);
        let l = length(far::vec(n));
        you.out = if l > 0 { far::vec(n) / l } else { you.up };
        let off = log2_(max(abs(you.near), 1));
        if off > 11.5 && off < 14.5 { return; }
        let want = clamp(2 * floor((clamp(off, 1, 900) + you.low - 13) / 2 + 0.5) as i64, SMALLEST, LARGEST) as! i32;
        if want == you.low { return; }
        you.low = want;
    }
}
fn near_in(units: i32) -> f64 { return you.near * two(you.low - units); }
fn reach() -> f64 { return log2_(max(you.near, 1)) + you.low; }                 // how far the next stone is, as a logarithm

// The eye must not be inside the stone, and not much nearer to it than it wants to be.
fn keep_out() {
    for go in 60 {
        measure();
        let least = two(clamp(you.size - 1 - you.low, 2, 900));                 // half of that, in units
        if you.near >= least * 0.98 { return; }
        far::move(EYE, you.out * min(max(1.05 * least - you.near, 0.02 * least), 1e15), you.low);
    }
}

// ── The way the eye moves ───────────────────────────────────────────────────────────────

// Down is where the planet is. When the eye has moved over the ball, it turns with it.
fn follow_the_ball(old: rays::Vec, share: f64) {
    let up, far_off = from_planet(EYE);
    let axis = rays::cross(old, up);
    let s = length(axis);
    if s > 1e-15 {
        let angle = atan2(s, rays::dot(old, up)) * share;
        let a = axis / s;
        you.right = turned(you.right, a, angle); you.up = turned(you.up, a, angle); you.ahead = turned(you.ahead, a, angle);
    }
    square();
}
fn square() {                               // the three directions stay at right angles
    you.ahead = rays::unit(you.ahead);
    you.right = rays::unit(you.right - you.ahead * rays::dot(you.right, you.ahead));
    you.up = rays::cross(you.right, you.ahead);
}
// How much the eye stands on the ground (1) or looks at a ball in space (0).
fn on_ground() -> f64 { let h = you.size - RADIUS_LOG; return 1 - smoothstep(-4.0, -1.0, h); }

// The head is held straight: no leaning to the side near the ground.
fn straighten(share: f64) {
    let up, far_off = from_planet(EYE);
    let right = rays::cross(you.ahead, up);
    let l = length(right);
    if l < 0.05 { return; }
    let want = right / l;
    let angle = atan2(rays::dot(rays::cross(you.right, want), you.ahead), rays::dot(you.right, want));
    you.right = turned(you.right, you.ahead, angle * share);
    square();
}

// Turns the head: radians to the right and up.
fn turn_head(x: f64, y: f64) {
    let up, far_off = from_planet(EYE);
    let now = asin(clamp(rays::dot(you.ahead, up), -1, 1));
    let high = clamp(now + y, -1.553, 1.553) - now;
    you.up = turned(you.up, you.right, high); you.ahead = turned(you.ahead, you.right, high);
    you.right = turned(you.right, up, -x); you.up = turned(you.up, up, -x); you.ahead = turned(you.ahead, up, -x);
    square();
}
// Goes round the planet: radians seen from its middle, to the right and up on the screen.
fn go_round(x: f64, y: f64) {
    let e = max(you.low, 0);
    let v = far::way(EYE, PLANET, e);
    let angle = sqrt(x * x + y * y);
    if angle < 1e-12 { return; }
    let axis = (you.up * x - you.right * y) / angle;
    far::copy_spot(EYE, PLANET);
    far::move(EYE, turned(v, axis, angle), e);
    you.right = turned(you.right, axis, angle); you.up = turned(you.up, axis, angle); you.ahead = turned(you.ahead, axis, angle);
    square();
}

// Over the ground: `far_off` units (a logarithm) along `way`.
fn glide(way: rays::Vec, far_off: f64) {
    let up, high = from_planet(EYE);
    let flat = way - up * rays::dot(way, up);
    let l = length(flat);
    if l < 1e-9 { return; }
    let go = flat / l;
    let angle = two(far_off - high);
    if angle < 1e-7 { far::move(EYE, go * two(far_off - you.low), you.low); }
    else {
        let e = max(you.low, 0);
        let v = far::way(EYE, PLANET, e);
        far::copy_spot(EYE, PLANET);
        far::move(EYE, turned(v, rays::cross(up, go), angle % (2 * PI)), e);
    }
    follow_the_ball(up, 1);
    keep_out();
}

// The direction of a place on the screen, 0 to 1 to the right and down.
fn look_through(x: f64, y: f64) -> rays::Vec {
    let high = 2 * tan(25.0 * PI / 180); let wide = high * rays::world.most_width / rays::world.most_height;
    return rays::unit(you.ahead + you.right * ((x - 0.5) * wide) - you.up * ((y - 0.5) * high));
}
fn pixel() -> f64 { return 2 * tan(25.0 * PI / 180) / rays::world.most_height; }

// Goes closer to what is at this place of the screen (`by` below 0) or away from it. by: a logarithm, -1 is half the way.
var nearer: f64 = 0;                         // doublings since the last plan
fn zoom(x: f64, y: f64, by: f64) {
    if by == 0 { return; }
    nearer += max(-by, 0);
    measure();
    let old_up, high = from_planet(EYE);
    let was = you.near;
    var d = look_through(x, y);
    let list = far::list(d);
    var t = far::trace(EYE, list, pixel(), 1e30, 2147483647);
    if t < 0 || far::hit() == 1 {           // nothing there, or only the sun: the planet, or the stone below
        t = was; d = you.out * -1;
    }
    let share = two(by) - 1;                 // of the way to it
    if by > 0 {                             // never back through a ridge: what stands in front of the eye then would only show some pictures later. It goes up along it instead
        let back = far::list(d * -1);
        let behind = far::trace(EYE, back, pixel(), 2 * t * share, 2147483647);
        if behind >= 0 && far::hit() != 1 { t = min(t, 0.5 * behind / share); }
    }
    far::copy_spot(START, EYE); let out = you.out; let size = you.size;
    far::move(EYE, d * (-t * share), you.low);
    let wanted = two(clamp(by, -60, 60)) * was; let units = you.low;
    measure();
    if by > 0 {                             // away: the ground has to get farther, too, wherever one looks. Never nearer, not even a little: many small steps make a movement
        let enough = max(0.8 * wanted, 0.999 * was);
        for go in 6 {
            let here = you.near * two(you.low - units);
            if here >= enough { break; }
            far::move(EYE, old_up * (wanted - here), units);
            measure();
        }
        // There may be stone behind the eye, too. Until 0.2.3 it could end inside of it, and then it was 10^-7 m from the stone in one picture: everything had to be made new, with holes and blur.
        if near_in(units) < enough {
            far::copy_spot(EYE, START); far::move(EYE, out * (was * share), units); measure();      // away from the nearest stone. That is not the way of the fingers, but it is a small step
            var step = wanted; var go = 0;
            while near_in(units) < enough && go < 40 {                               // it is shut in: up, through the stone, until there is room
                if go == 0 { far::copy_spot(EYE, START); }
                far::move(EYE, old_up * step, units); measure();
                step *= 1.3; go += 1;
            }
        }
    }
    you.size = max(reach(), size + by - 1);  // a ridge that goes by, or stone where the eye should be, does not make it tiny: keep_out moves it away
    let ground = on_ground();
    follow_the_ball(old_up, ground);
    straighten(min(ground, abs(by)));
    if by > 0 && ground < 1 {               // in space it looks back at the planet
        let up, off = from_planet(EYE);
        let want = up * -1;
        let axis = rays::cross(you.ahead, want);
        let s = length(axis);
        if s > 1e-6 {
            let angle = atan2(s, rays::dot(you.ahead, want)) * min(1.5 * by * (1 - ground), 1);
            let a = axis / s;
            you.right = turned(you.right, a, angle); you.up = turned(you.up, a, angle); you.ahead = turned(you.ahead, a, angle);
            square();
        }
    }
}

// A late picture made the next step of the zoom larger, so more of the next picture was new, and it came later still. In a corner of many strokes that ended at 2 to 13 pictures a second, and most pixels
// were copies of copies: black grains grew with each doubling (docs/19). So one picture never goes farther than this, and what is left of the movement of the fingers follows in the next ones.
let ONE_STEP = 0.07;                        // doublings, on a chip that makes 120 pictures a second: 8.4 in a second
var to_go: f64 = 0;
fn in_steps(by: f64) -> f64 {
    let most = ONE_STEP * max(hold::goal / 7, 1);
    if by * to_go < 0 { to_go = 0; }         // the other way: at once
    to_go = clamp(to_go + by, -1.5, 1.5);
    let now = clamp(to_go, -most, most);
    to_go -= now;
    return now;
}

// ── The picture ─────────────────────────────────────────────────────────────────────────

struct Pipes { move: i32, settle: i32, fill: i32, thick: i32, ray: i32, sun: i32, scout: i32, plan: i32, make: i32, redo: i32, sweep: i32, drop: i32, beyond: i32, light: i32, bounce: i32, shade: i32, compare: i32, peek: i32 }
var pipes: Pipes;
struct Eye { right: rays::Vec, up: rays::Vec, ahead: rays::Vec, size: f64, width: i32, height: i32, low: i32 }
var eyes: Eye[64];
let RING = 16;                              // rays::eyes are used from here on
var sunward: rays::Vec;                     // the way from the planet to the sun
var forget_all: bool = true;                // the tree is empty: make a new one
var waking: i32 = 0;                        // so many pictures more in which the stone around the eye is made at once, from the largest cells down
var light_takes: f64 = 0;                   // ms that these rays take now
var light_share: f64 = 1;                   // how many of the wished light rays that bounce are sent
let STEPS_AT = 160;                         // where steps is, in words
let LATE_AT = 216;                          // where late_x is in CONTROL
let LIGHT_AT = 48 + 49 * 16 + 80 + 16;       // where their groups are counted in `State`
var changes: i32 = 0;                       // places that change with the next picture
let ROUNDS: i32 = 11; let MOST_ROUNDS: i32 = 48;          // sizes of stone that the brush may change in one picture
var at_most: f64 = 8000;                    // nodes that the brush may work out in one round: what fits into the time
var rounds: i32 = 11;                       // for the changes of now
let ADDS: i32 = 1; let PAIR: i32 = 2; let QUIET: i32 = 4;                         // how: see shaders/kosmos/places.glsl
// Stone changes with the next picture: a ball that goes from one place to the other, seen from DRAWN in units of 2^low.
fn change(one: const f64[3]&, two: const f64[3]&, r: f64, how: i32) {
    if changes >= 4 { return; }
    if !(r < 1e12) { forget_all = true; return; }                               // seen from so near, it is all there is: a new tree is quicker
    far::edit(changes, one, two, r, how);
    changes += 1;
    let v = far::vec(one);
    let near = max(length(v) - 1.1 * r, you.near);                               // the finest cells there are a pixel wide
    rounds = max(rounds, clamp(ceil(log2_(max(4 * r / (near * pixel()), 1)) / 2) + 5, ROUNDS, MOST_ROUNDS) as i64 as! i32);
}

// Work for the next pictures: pieces of strokes whose stone has to be worked out again. The rule knows them already; the tree follows, some parts with each picture, so that no picture is late.
struct Work { one: rays::Vec, two: rays::Vec, r: f64, low: i32, how: i32, at: i32, parts: i32 }      // seen from the spot WORK, in 2^low units
var works: Work[>..];
var next_work: i64 = 0;
var at_once: f64 = 1500;                    // nodes for one part, about: what a tenth of a picture has time for
var settle_takes: f64 = 0; var again_takes: f64 = 0;       // ms to settle a pixel, and to work out one node again for the brush. Both are measured together: without a brush one learns the first
var redone: f64 = 0;                        // so many nodes the last changes took
fn has_work() -> bool { return next_work < works.len; }
// When the eye went much nearer since then, such a piece is all there is, wherever one looks: nobody can work on it from here. It waits until the eye comes back. Until then only the stone right around the
// eye is made again, once. Up to 0.2.5 all stone was thrown away instead, and in the next picture once more, as long as work was waiting: whoever placed something and then zoomed far into it gave the graphics
// chip 90 times the work of a usual picture, again and again, until it gave up. docs/18-FAR-ZOOM.md
let TOO_NEAR = 16384.0;                     // so many times nearer
var resting: bool = false;                  // all work waits for that
fn can_work() -> bool {
    for i in next_work..works.len { if two(works[i].low - you.low) < TOO_NEAR { if i != next_work { let w = works[i]; works[i] = works[next_work]; works[next_work] = w; } return true; } }
    return false;
}
fn later(piece: i32, how: i32) {
    if !has_work() { works.clear(); next_work = 0; far::copy_spot(WORK, DRAWN); }
    var one: f64[3] = [0; 3]; var two: f64[3] = [0; 3];
    let r = far::piece(piece, WORK, you.low, one, two);
    let a = far::vec(one); let b = far::vec(two);
    let dot_size = max(min(length(a), length(b)) - r, you.near) * pixel();
    let r_dots = min(r / dot_size, 2000); let long = min(length(b - a) / dot_size, 20000);
    let nodes = 0.34 * (PI * r_dots * long + 2 * PI * r_dots * r_dots);         // a node for each three dots: those at the end are 1 to 4 dots wide
    let parts = clamp(ceil(nodes / at_once), 1, 60) as i64 as! i32;
    works.push(Work { a, b, r, you.low, how, 0, parts });
}
fn work_on() {
    for go in 2 {
        if changes >= 4 || !can_work() { return; }
        let w = &works[next_work];
        let k = two(w.low - you.low);
        let from = far::way(WORK, DRAWN, you.low);
        let a = far::list(from + w.one * k); let b = far::list(from + w.two * k);
        let part = w.parts - 1 - w.at;                                          // from the end to the beginning: it goes back the way it came
        change(a, b, w.r * k, w.how + 8 * part + 512 * w.parts);
        w.at += 1;
        if w.at >= w.parts { next_work += 1; }
        if (w.how & QUIET) != 0 { return; }
    }
}

// Walk mode: the light comes from here now. The sun is no body in the tree then, or each of its steps would leave a hole in the old one. It is far outside, and shade.comp draws it.
var along: bool = false;
let SUN_ROUND = 0.00465;                    // its radius over its distance
fn light_from(way: rays::Vec) {
    if !along { let off = 10000 * SUN_FAR; far::set_sun(way.x * off, way.y * off, way.z * off); far::sun(SUN); anchored = false; }
    along = true; sunward = way; rays::world.sun = way;
}

// The careful way to start: five shaders as they were in 0.2.2, which ran on the phone of the owner. native/start.c says when, docs/17-THE-START.md why.
var careful: bool = false; var telling: bool = false;       // telling: a test wants to know how long the longest ray is
fn usual_or(name: const u8[:]) -> i32 { if telling && name[2] != 'm' && name[4] != 'd' { let other = str(name, if careful { "_simple_told" } else { "_told" }); return phone::pipe(other[..]); } if careful { let other = str(name, "_simple"); return phone::pipe(other[..]); } return phone::pipe(name); }

var times: i32 = 1;                         // a test on software may ask for pictures that are so many times as wide and high
fn open(software: bool) -> bool {
    let morning = rays::unit(rays::unit(rays::Vec { 0.3, 0.8, 0.52 }) * 0.32 + rays::unit(rays::Vec { 0.8, -0.2, -0.3 }) * 0.8);
    along = false; sunward = morning;
    far::set_sun(morning.x * SUN_FAR, morning.y * SUN_FAR, morning.z * SUN_FAR);
    far::planet(PLANET); far::sun(SUN);
    far::forget_strokes();
    anchored = false; forget_all = true; changes = 0;
    hold::smallest = 8;
    let w = &rays::world;
    w.sun = sunward;
    w.most_width = if software { 128 * times } else { 512 };
    w.most_height = if software { 280 * times } else { 1112 };
    w.room = w.most_width * w.most_height;
    w.places = [0, w.room];
    rays::set_size(w.most_width);
    w.turn = 1; w.eye = RING; w.slot = 0; w.check_at = 0; w.scout_at = 0;
    let n = w.room as i64;
    w.most = if software { min(1048576 * times * times, 8388608) } else { 8388608 };       // nodes: 128 MB, and more than that no phone has to give in one piece
    let lists = 272384 + (w.most * 1.36) as i64;                          // see `State` in shaders/kosmos/places.glsl
    let fine = phone::buffer(phone::NODES, w.most * 16, false) && phone::buffer(phone::SEEN, n * 24, false) && phone::buffer(phone::CONTROL, 1024, true)
        && phone::buffer(phone::WISHES, 1048576 * 16, false) && phone::buffer(phone::FAR, far::eye_bytes(), true) && phone::buffer(phone::LOOK, far::rule_bytes(), true)
        && phone::buffer(phone::LIGHT, 65536 * 16 + 9216 * 36, false)
        && phone::buffer(phone::BLOCKS, n * 4, false) && phone::buffer(phone::LARGE, lists + 65536, false) && phone::buffer(phone::LIST, n * 20 + n / 8, false)
        && phone::buffer(phone::TOLD, 16777216, true) && phone::buffer(phone::CAMERAS, 64 * 160, true)
        && phone::pictures(w.most_width, w.most_height, if software { 240 * times } else { 960 }, if software { 520 * times } else { 2080 });
    guard fine else { return false; }
    pipes = Pipes { move: phone::pipe("k_move"), settle: phone::pipe("k_settle"), fill: usual_or("k_fill"), thick: phone::pipe("k_thick"), ray: usual_or("k_ray"), sun: usual_or("k_sun"), scout: phone::pipe("k_scout"),
        plan: phone::pipe("k_plan"), make: usual_or("k_make"), redo: usual_or("k_redo"), sweep: phone::pipe("k_sweep"), drop: phone::pipe("k_drop"), beyond: phone::pipe("k_beyond"), light: phone::pipe("k_light"), bounce: if telling { phone::pipe("k_bounce_told") } else { phone::pipe("k_bounce") }, shade: phone::pipe("k_shade"),
        compare: phone::pipe("k_compare"), peek: phone::pipe("k_peek") };
    let p = pipes;
    guard min(min(min(p.move, min(p.settle, p.fill)), min(p.thick, p.ray)), min(min(min(p.sun, p.scout), min(p.plan, p.make)), min(min(min(p.redo, p.beyond), min(p.sweep, min(p.light, p.bounce))), min(min(p.drop, p.shade), min(p.compare, p.peek))))) >= 0 else { return false; }
    guard phone::begin() else { return false; }
    phone::open_picture();
    return phone::end();
}

// What the last pictures cost, for hold.goose. A ray for bounced light is two rays: one to somewhere, one from there to the sun.
let FOR_LIGHT = 0.08;                       // so much of the time may bounced light take
fn light_jobs(turn: i32) -> f64 { return phone::word(phone::TOLD, 512 + (turn & 7) as i64 * 16 + 14); }
fn learned(h: hold::Hold&, ms: const f64[:], turn: i32, pixels: f64, room: f64) {
    let jobs = light_jobs(turn);
    var c = rays::count_of(turn);
    c.load = (hold::RAY * c.rays + c.suns + c.scouts + 2 * jobs) as i64;           // everything that was really done, and not what was planned
    var parts: f64[7] = [0; 7];
    for x, i in ms { parts[i] = x; }
    hold::came = came[(turn & 7) as i64]; hold::between = asked_rule[(turn & 7) as i64]; hold::cracks = asked_cracks[(turn & 7) as i64];
    hold::steps = phone::word(phone::TOLD, 640 + (turn & 7) as i64 * 2); hold::fill_steps = phone::word(phone::TOLD, 641 + (turn & 7) as i64 * 2);
    let again = phone::word(phone::TOLD, 512 + (turn & 7) as i64 * 16 + 15) as f64;       // what the brush took is no work for pixels: it comes and goes
    // Up to 0.2.2 a node of the brush had the price of any other. Where many strokes met it took far longer, so the pixels seemed to be dear, and while you carved the picture got small and coarse.
    if again < 1 { settle_takes += (ms[1] / pixels - settle_takes) * (if settle_takes == 0 { 1.0 } else { 0.1 }); }
    else if again > 100 && settle_takes > 0 { let price = max(ms[1] - settle_takes * pixels, 0) / again; again_takes += (price - again_takes) * (if price > again_takes { 0.5 } else { 0.1 }); }
    parts[1] = if again < 1 || again_takes == 0 { max(ms[1] - again * h.node, 0.5 * ms[1]) } else { min(ms[1], settle_takes * pixels) };
    redone = max(again, redone * 0.95);
    hold::learned(h, parts[..], c, pixels, room);
    if h.node > 0 { at_most = clamp(0.7 * (hold::goal - h.last - pixels * h.pixel - 0.25 * hold::goal) / max(h.node, again_takes), 500, 8000); at_once = clamp(0.1 * hold::goal / max(h.node, again_takes), 250, 1500); }     // the last round has most of them, 70 %. A quarter of the time stays for rays and other nodes
    light_takes = max(2 * jobs * h.ray, light_takes * 0.8);                          // in one picture there can be twice as many as in the next
    let wished = jobs / max(light_sent[(turn & 7) as i64], 0.01);
    light_share = clamp(FOR_LIGHT * hold::goal / max(2 * wished * h.ray, 0.000001), 0.1, 1);
    hold::lights = 2 * wished * light_share;
}

// How much the next picture may do. To be asked when the eye has moved already: how much of the picture a turn makes new is known before it is drawn, and then the rays for that are in the plan.
// Up to 0.2.0 the control learned of a turn three pictures later.
var came: f64[8]; var asked_rule: f64[8]; var asked_cracks: f64[8]; var light_sent: f64[8]; var hurry: f64 = 1;
var anew_at: i32 = 0;
fn plan(h: hold::Hold&) -> rays::Share {
    let e = eyes[rays::world.eye];
    let deep = max(rays::dot(e.ahead, you.ahead), 0.1);
    let x = abs(rays::dot(e.right, you.ahead)) / deep / max(e.size * e.width, 1e-9); let y = abs(rays::dot(e.up, you.ahead)) / deep / max(e.size * e.height, 1e-9);
    hold::coming = 1 - (1 - min(x, 1)) * (1 - min(y, 1));
    if !(hold::coming > 0.001) { hold::coming = 0; }
    hold::opening = 1 - two(-2 * min(nearer, 1)); nearer = 0;                      // how much of it a zoom tears open, as well
    came[(rays::world.turn & 7) as i64] = hold::coming;
    if !h.known && far::strokes() > 3 { h.rule = 6 * hold::RULE; }                // where strokes are, the first pictures of the first zoom must not learn that from being late
    let s = hold::choose(h);
    came[(rays::world.turn & 7) as i64] += s.anew / 65536.0;
    asked_rule[(rays::world.turn & 7) as i64] = s.between / 65536.0; asked_cracks[(rays::world.turn & 7) as i64] = s.cracks;
    hurry = if s.between < 65536 { 0.25 } else { 1.0 };                           // the bounced light can wait while the eye turns fast
    return s;
}

// Puts the eye above the ground of a new kosmos.
fn stand(at: rays::Vec, metres: f64) {
    let up = rays::unit(at);
    let side = rays::unit(rays::cross(rays::Vec { 0, 0, 1 }, up));
    you = You { side, up, rays::cross(up, side), 0, 1e6, up, 20 };
    far::copy_spot(EYE, PLANET);
    far::move(EYE, up * (RADIUS * 1.01), 0);
    anchored = false;
    measure();
    for go in 200 {                         // down to the ground
        let want = metres * 2048 * two(-you.low);
        if abs(you.near - want) < 0.01 * want { break; }
        far::move(EYE, up * ((want - you.near) * 0.8), you.low);
        measure();
    }
    you.size = reach();
}

// A sun or planet, for the case that it is too small for the tree: where it is in the picture. half: half its width, a logarithm.
fn show_dot(which: i32, spot: i32, half: f64, bright: f64) {
    let w = &rays::world;
    let e = max(you.low, 0);
    let v = far::way(spot, DRAWN, e);
    let deep = rays::dot(v, you.ahead);
    let l = length(v);
    if deep <= 0.05 * l { return; }
    far::dot(which, rays::dot(v, you.right) / deep / w.size + w.width / 2.0, w.height / 2.0 - rays::dot(v, you.up) / deep / w.size, two(half - e - log2_(l)) / w.size, bright);
}
// A ray that goes down more steeply than this can only end at stone: the planet is behind it, however deep it is carved. ray.comp uses that, and no such pixel ever gets the black of the sky. Gives the most
// that such a ray may go up, for each unit of its way; -2: nobody can say, for the eye is down in the planet.
let HILLS = 6e6;                            // no valley is deeper than 3 km below the middle height: all waves together are less
var carved: f64 = 0; var carved_by: i32 = 0; // how deep all grooves together can be, and of how many strokes that is
fn only_stone(far_off: f64) -> f64 {          // far_off: from the middle of the planet, a logarithm
    let n = far::strokes();
    if n != carved_by {
        carved = 0; carved_by = n;
        for i in n { let size = far::stroke(i, 1); carved += (8.0 + 2 * (size & 3)) * two((size >> 2) - 1.0) * 1.1; }
    }
    let core = (1 - (HILLS + carved) / RADIUS) * 0.998 * two(RADIUS_LOG - far_off);       // the part of the planet that is stone for certain, from here
    return if core <= 0 || core >= 1 { -2.0 } else { -sqrt(1 - core * core) };
}
// The camera of the next picture.
fn aim() {
    let w = &rays::world;
    let before = w.eye;
    w.eye = if before == 63 { RING } else { before + 1 };
    far::copy_spot(BEFORE, DRAWN);
    let none: f64[3] = [0; 3];
    far::round_to(DRAWN, EYE, none, 0, you.low);
    eyes[w.eye] = Eye { you.right, you.up, you.ahead, w.size, w.width, w.height, you.low };
    rays::eyes[w.eye].width = w.width; rays::eyes[w.eye].height = w.height;
    let a = eyes[before]; let b = eyes[w.eye];
    let up, far_off = from_planet(EYE);
    var c = phone::Camera { [far::bits_of(up.x), far::bits_of(up.y), far::bits_of(up.z), far::bits_of(only_stone(far_off))], rays::small(b.right, 0), rays::small(b.up, 0), rays::small(b.ahead, b.size), .. };
    let gone = far::way(BEFORE, DRAWN, b.low);
    let k = two(a.low - b.low);              // the last picture counted in other units
    let x = b.right / b.size + b.ahead * (b.width / 2.0); let y = b.ahead * (b.height / 2.0) - b.up / b.size;
    let from_x = a.right * a.size; let from_y = a.up * -a.size;
    let from = a.ahead - from_x * (a.width / 2.0) - from_y * (a.height / 2.0);
    c.move[0] = rays::small(rays::Vec { rays::dot(x, from_x), rays::dot(x, from_y), rays::dot(x, from) } * k, rays::dot(x, gone));
    c.move[1] = rays::small(rays::Vec { rays::dot(y, from_x), rays::dot(y, from_y), rays::dot(y, from) } * k, rays::dot(y, gone));
    c.move[2] = rays::small(rays::Vec { rays::dot(b.ahead, from_x), rays::dot(b.ahead, from_y), rays::dot(b.ahead, from) } * k, rays::dot(b.ahead, gone));
    if a.size > 0 {
        let old_x = a.right / a.size + a.ahead * (a.width / 2.0); let old_y = a.ahead * (a.height / 2.0) - a.up / a.size;
        let to_x = b.right * b.size; let to_y = b.up * -b.size;
        let to = b.ahead - to_x * (b.width / 2.0) - to_y * (b.height / 2.0);
        c.back[0] = rays::small(rays::Vec { rays::dot(old_x, to_x), rays::dot(old_x, to_y), rays::dot(old_x, to) }, 0);
        c.back[1] = rays::small(rays::Vec { rays::dot(old_y, to_x), rays::dot(old_y, to_y), rays::dot(old_y, to) }, 0);
        c.back[2] = rays::small(rays::Vec { rays::dot(a.ahead, to_x), rays::dot(a.ahead, to_y), rays::dot(a.ahead, to) }, 0);
        rays::turned_by(rays::dot(old_x, b.ahead), rays::dot(old_y, b.ahead), max(rays::dot(a.ahead, b.ahead), 0.1), a.width, a.height);
        rays::drift_x = rays::follow(rays::drift_x, rays::turned_x); rays::drift_y = rays::follow(rays::drift_y, rays::turned_y);
    }
    phone::camera(w.eye as! i32, c);
    far::dot(0, 0, 0, 0, 0); far::dot(1, 0, 0, 0, 0);
    if along {
        let deep = rays::dot(sunward, you.ahead);
        if deep > 0.05 { far::dot(0, rays::dot(sunward, you.right) / deep / w.size + w.width / 2.0, w.height / 2.0 - rays::dot(sunward, you.up) / deep / w.size, SUN_ROUND / w.size, 2); }      // 2: draw all of it
    } else { show_dot(0, SUN, 40.3444, 1); }
    let sunny = 0.5 - 0.5 * rays::dot(up * -1, sunward);                        // which part of the planet is lit, seen from here
    show_dot(1, PLANET, RADIUS_LOG, 0.25 + 0.75 * sunny);
}

// The first view gives its work to the chip in short pieces, one after the other, and writes down which one is next. No piece can be so long that the phone takes it for a hanging chip, and when one hangs
// all the same, the next start knows which. Up to 0.2.4 a whole first picture was one piece.
// For the tests: the longest ray and all steps of each piece of work of a first view.
struct Piece { name: u8[..24], which: i32, longest: f64, all: f64, ms: f64 }
var pieces: Piece[>..]; var piece_from: f64 = 0;
fn told_part(name: const u8[:]) {
    let a = phone::TOLD;
    pieces.push(Piece { name, which, max(max(phone::word(a, 64), phone::word(a, 68)), max(phone::word(a, 72), phone::word(a, 76))) as f64, phone::word(a, 65) as f64 + phone::word(a, 69) + phone::word(a, 73), (phone::now() - piece_from) * 1000 });
    for j in 16 { phone::set_word(a, 64 + j, 0); }
    piece_from = phone::now();
}
var opened_again: i32 = 0;                  // so often the chip stopped since this start of the app (src/play.goose)
var by_parts: bool = false; var broken: bool = false; var which: i32 = 0;
fn part(name: const u8[:]) -> bool {        // everything since the last one. false: it did not work
    if !by_parts || only_asks && which > 2 { return true; }                  // those tiny pictures are one piece each
    let where = if opened_again > 0 { str(which, ", ", name, ", opened again ", opened_again, " times") } else { str(which, ", ", name) };
    phone::note("first view", where[..]);
    if phone::end() && phone::begin() { if telling { told_part(name); } return true; }
    broken = true;
    return false;
}

// A ray that is too long for one piece of work goes on in the next one (shaders/ray.comp, docs/18-FAR-ZOOM.md). No ray is left on nearly every picture, and then these cost next to nothing.
let GOES_ON_AT = 256;                       // where goes_on is in CONTROL
// One list of rays. While you play it is one piece of work, because the plan keeps it short. In the first view nobody knows yet how long the rays are: there the list goes to the chip in short pieces, as many
// rays at once as take 5 to 20 ms. Up to 0.2.6 all rays of a small picture were one piece. Deep in a corner these were 92 million steps, two or three seconds, and Android starts a chip anew after about two.
var rays_took: f64 = 0;                      // seconds for the rays of the last picture, without what it takes to hand over a piece
var bunch: i32 = 4;                       // groups of 64 rays in a piece
fn list_of(pipe: i32, p: const phone::Push&, at: i64, name: const u8[:]) -> bool {
    if !by_parts || only_asks { phone::run_counted(pipe, p, phone::CONTROL, at); phone::then(); return part(name); }
    let all = phone::word(phone::CONTROL, at / 4) as! i32;
    var r = p; var from: i32 = 0;
    while from < all {
        let many = min(bunch, all - from);
        r.scout_at = 64 * from;
        phone::run(pipe, r, many, 1); phone::then();
        let begun = phone::now();
        let where = str(name, ", ", from, " of ", all);
        if !part(where[..]) { return false; }
        let took = phone::now() - begun;
        rays_took += max(took - 0.0004, 0.00001);
        if took > 0.02 { bunch = max(bunch / 2, 1); } else if took < 0.005 && many == bunch { bunch = min(2 * bunch, 64); }
        from += many;
    }
    return true;
}
let MORE_RAYS: i32 = 7; let MORE_LATE: i32 = 11; let MORE_LIGHT: i32 = 2;           // all together with one more for each: 24 at most
fn go_on(pipe: i32, p: const phone::Push&, first: i32, many: i32) -> bool {
    var r = p;
    if only_asks { return true; }
    for i in 0..many {
        r.scouts_x = first + i;
        r.flags = p.flags + 1024 + (if i == many - 1 { 2048 } else { 0 });
        if !list_of(pipe, r, GOES_ON_AT + 16 * (first + i) as i64, "long rays") { return false; }
    }
    return true;
}

// One picture from here, from the one before. `fresh`: there is none before. Between phone::begin and phone::end, or phone::frame and phone::show.
fn picture(share: rays::Share, fresh: bool) {
    let w = &rays::world;
    if !sent { far::send_rule(); sent = true; }
    let rests = has_work() && !can_work();
    if rests && !resting { waking = max(waking, 1); }
    resting = rests;
    if forget_all { waking = 2; }
    else if phone::word(phone::CONTROL, 20) > 26 { waking = 1; }                 // some pictures ago the nodes around the eye were still far larger than what is near
    if waking > 0 && changes == 0 {         // as if a brush had touched everything around: rays alone would need a picture for every size of cell, and there are 27 of them
        let here = far::list(rays::Vec { 0, 0, 0 });
        far::edit(0, here, here, you.near * 0.1, 0);
        changes = 1; rounds = MOST_ROUNDS;
    }
    if forget_all { works.clear(); next_work = 0; }
    if changes == 0 { work_on(); }
    waking = max(waking - 1, 0);
    far::send_eye((w.eye & 7) as! i32, DRAWN, you.low, changes, (w.turn >> 5) & 63, w.size);
    let before = if w.eye == RING { 63 } else { w.eye - 1 };
    var p = rays::sunlight(rays::push(w.eye, before));
    let q = &pipes;
    p.holes = share.holes; p.poor = share.poor; p.check = share.check; p.check_at = w.check_at; p.wishes = share.wishes; p.fine = share.fine as f32;
    p.room = if share.room > 0 { share.room } else { 2 * w.room };
    p.shift_x = rays::shift_x; p.shift_y = rays::shift_y;
    p.flags = (if fresh { 8 + 16 } else { 8 }) + (if forget_all { 1 } else { 0 });
    if forget_all { phone::fill(phone::NODES, 0, 0); phone::fill(phone::LIGHT, 0, 0); phone::then(); }
    phone::stamp();
    phone::fill(phone::BLOCKS, 0x7fffffff, w.pixels); phone::then();
    phone::run(q.plan, p, 1, 1); phone::then();
    if !fresh { phone::run(q.move, p, (p.was_width + 7) / 8, (p.was_height + 7) / 8); }
    phone::run_counted(q.sweep, p, phone::LARGE, 16);
    phone::then(); phone::stamp();
    if !part("plan") { return; }
    var some = p;
    some.lead_x = share.anew; some.lead_y = anew_at; anew_at = (anew_at + share.anew) & 65535;
    rays::all(q.settle, some);
    phone::run_counted(q.drop, p, phone::LARGE, 32);
    phone::then();
    if !part("settle") { return; }
    if changes > 0 {                        // the brush: the stone that it touches is worked out again, from the largest cells to the smallest
        var r = p;
        r.lead_y = rounds; r.wishes = if rounds == MOST_ROUNDS { 24000 } else { at_most as i64 as! i32 };    // so many nodes in each round. What is too much is forgotten, and rays ask for it where it is seen
        for i: i32 in 0..rounds { r.lead_x = i; phone::run_counted(q.redo, r, phone::LARGE, 48 + 16 * i as i64); phone::then(); if (i & 3) == 3 && !part("stone around the eye") { return; } }
        r.flags = 128;
        phone::run(q.plan, r, 1, 1); phone::then();
        if !part("stone around the eye") { return; }
    }
    phone::stamp();
    let ahead = rays::lead(share.scouts);
    if ahead.groups_x + ahead.groups_y > 0 {
        var s = p;
        s.lead_x = ahead.x; s.lead_y = ahead.y; s.scouts_x = ahead.groups_x; s.scout_at = w.scout_at;
        phone::run(q.scout, s, ahead.groups_x + ahead.groups_y, 1);
        w.scout_at = (w.scout_at + ahead.groups_x + ahead.groups_y) & 1048575;
    }
    phone::run(q.beyond, p, 1, 1);
    phone::run_counted(q.thick, p, phone::CONTROL, 160); phone::then();
    if !part("scout") { return; }
    var see = p;
    see.check = share.most;
    if only_asks { see.flags += 4096 + 2048; }
    if !list_of(q.ray, see, 32, "rays") || !go_on(q.ray, see, 0, MORE_RAYS) { return; }
    var b = see;
    b.reach = share.cracks as f32; b.lead_x = share.between; b.lead_y = min(share.late, w.room / 4);            // more would reach into the list of light rays
    if !list_of(q.fill, b, rays::FILL_AT, "fill") { return; }
    b.lead_x = share.purse; b.flags += 512; // and the rays of the second round: where stone and sky meet in a new place
    b.scouts_x = MORE_RAYS + 1;
    if !list_of(q.ray, b, LATE_AT, "late rays") || !go_on(q.ray, b, MORE_RAYS + 1, MORE_LATE) { return; }
    phone::stamp();
    var sunny = see;
    sunny.scouts_x = MORE_RAYS + MORE_LATE + 2;
    if !list_of(q.sun, sunny, 48, "sun") || !careful && !go_on(q.sun, sunny, sunny.scouts_x, MORE_LIGHT) { return; }
    var l = p;
    l.reach = (light_share * hurry) as f32; light_sent[(w.turn & 7) as i64] = light_share * hurry;
    phone::run(q.light, l, (w.width / 8 + 7) / 8, (w.height / 8 + 7) / 8); phone::then();
    phone::run_counted(q.bounce, l, phone::LARGE, LIGHT_AT); phone::then(); phone::stamp();
    if !part("light") { return; }
    var m = p;
    m.flags = 4;
    phone::run(q.plan, m, 1, 1); phone::then();
    phone::run_counted(q.make, m, phone::CONTROL, 16); phone::then(); phone::stamp();
    if !part("make") { return; }
    rays::all(q.shade, p); phone::then();
    phone::stamp();
    w.check_at = (w.check_at + share.check) & 65535;
    rays::next();
    if by_parts { let where = str(which, ", colour"); phone::note("first view", where[..]); }
    forget_all = false; changes = 0; rounds = ROUNDS;
}

// The first view of a kosmos. A few tiny pictures with coarse rays make the stone, from the whole planet down to a pixel; they cost next to nothing. Then come the first two real ones,
// traced from nothing. Without this the first pictures would show the shadows of stone that is not finished yet, and these would go away only one pixel after the other.
// seconds: when it has to be there, finished or not. Gives back how many pictures it took, 0 when something did not work.
let LONG = 0.4;                             // seconds that a real one may take. If the small ones say that it would take longer, it is made smaller, and grows in the next pictures (hold.goose)
var only_asks: bool = false;                // the smallest pictures only make the tree
var slow: f64 = 0;                          // a test: the chip takes so many seconds for a pixel
fn first_view(seconds: f64) -> i32 {
    by_parts = true; broken = false; which = 0; bunch = 4;
    phone::patience(8);
    let many = first_pictures(seconds);
    by_parts = false; only_asks = false;
    phone::patience(20);
    return many;
}
fn first_picture(share: rays::Share, fresh: bool) -> bool {
    which += 1; bunch = 4; rays_took = 0;
    aim();
    if only_asks { let where = str(which, ", only the tree"); phone::note("first view", where[..]); }
    if !phone::begin() { return false; }
    picture(share, fresh);
    if broken || !phone::end() { return false; }
    if telling { told_part("the end"); }
    return true;
}
fn first_pictures(seconds: f64) -> i32 {
    let w = &rays::world;
    let begun = phone::now();
    let width = w.width; let small = w.most_width / 4; let tiny = max(w.most_width / 8, 32);
    // First only the tree. Up to 0.2.6 each ray of these pictures also asked the rule of the ground, through a tree that was not there yet: most of the work of a first view, for nothing.
    // The very first ones are 32 pixels wide on every chip: they go down from the whole planet to here, one size of cell in each picture.
    var size: i32 = 32;
    only_asks = true;
    loop {
        rays::set_size(size);
        if !first_picture(rays::Share { fine: size as f64 / width, wishes: 24000, .. }, true) { return 0; }
        let c = rays::count_of(w.turn - 1);
        if size < tiny && (which > 2 && c.missing <= 4 || which >= 14) { size = tiny; continue; }
        if which > 2 && c.missing <= 4 || phone::now() - begun > (if c.missing > 40 { 3 * seconds } else { seconds }) || which >= 24 { break; }
    }
    only_asks = false;
    rays::set_size(tiny);
    if !first_picture(rays::Share { fine: tiny as f64 / width, .. }, true) { return 0; }
    var took = max(rays_took, 0.0001);
    if slow > 0 { took = slow * tiny * tiny; }
    let whole = took * width * width / (tiny * tiny);
    var fits = width; var most: i32 = 2147483647;
    if (slow > 0 || !phone::gpu_software()) && whole > LONG { fits = clamp(width * sqrt(LONG / whole) / 32, max(small / 32, 1), max(width / 32, 1)) as i64 as! i32 * 32; }
    // And however long the rays are, no more steps than fit into that time: what is left then is drawn as the tree shows it.
    if slow > 0 || !phone::gpu_software() { most = clamp(phone::word(phone::CONTROL, STEPS_AT) * LONG / took, 200000, 100000000) as! i32; }
    rays::set_size(fits);
    for i in 2 { if !first_picture(rays::Share { poor: if i > 0 && whole > LONG { 16384 } else { 65536 }, most: if i > 0 { most / 2 } else { most }, .. }, i == 0) { return 0; } }
    return which;
}
