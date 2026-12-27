// Stage 1: the endless stone. One bare planet and its sun. You go where you like, from a grain of the ground out to where the sun is one star, and nothing ever loads.
// The hand carves and adds stone. All of it is a file of a few KB (docs/05-KOSMOS-FILE.md). The controls are those of walk mode, and two fingers zoom.
import std;
import math;
import numbers;
import phone;
import rays;
import hold;
import walk;
namespace kosmos;

extern fn touch(what: i32) -> f64 = "k_touch";     // what the hand does (native/hand.h): the numbers below
let TOOL = 0;                               // 0: looks, 1: carves, 2: adds
let BRUSH = 1;                              // how wide the brush is, half of it, of the width of the picture
let PINCH = 2; let PINCH_X = 3; let PINCH_Y = 4;       // how far two fingers went apart since the last time, log2; and the middle between them
let HELD = 5;                               // 1: the button for zooming in is held, -1: out
struct Dab { tool: f64, brush: f64, x: f64, y: f64 }            // a finger with a tool, and where: 0 to 1, from the upper left
extern fn drew(to: Dab&) -> i32 = "k_drew";                         // the next thing that it did: one of these
let NOTHING = 0; let HERE = 1; let GONE = 2;
let AT_ONCE = 12;                           // so many of them in one picture, at most
extern fn which(path: u8[>..]&) -> u32 = "k_which";                 // the file that the person chose, and the number for a new kosmos
extern fn tell(what: i32, v: f64) = "k_tell";                       // for the words on the screen (android/java/KosmosActivity.java):
let WIDE = 0; let FAST = 1; let FPS = 2; let IN_TIME = 3; let BYTES = 4; let STROKES = 5; let ENDED = 6;      // metres that the picture is wide; metres a second; pictures a second; per cent; the file; how many there are; 1: no farther in, -1: no farther out

let PERSON = 1.7;                           // metres: how high the eye is above the ground, for a hand of size 1
let ZOOM = 3.32;                            // log2 a second, with the button held: ten times larger every second
let ROOMY = 6.0;                            // who zooms never stands more than so many times higher over the stone than a person with such a hand would. Or, after some rounds in and out, one hangs in the sky and cannot walk
let CLOSEST = 0.4;                          // of the height of the eye: nearer than that the stone pushes the eye away
let SUN_RADIUS = 1425408000000.0;           // units
let FARTHEST = 270;                         // one step is 2^this units, at most: 10^77 metres

var size: f64 = 1;                          // how large the hand is. 1: a person
var zoomed: f64 = 0;                        // log2 a second, smoothed
var stirred: bool = false;                  // the eye moved since its place was written down
var speed: f64 = 0;                         // metres a second
var held_for: f64 = 0;
var ended: f64 = 0;                         // the numbers end here: 1 for in, -1 for out
var drawing: bool = false;
var dab: Dab = Dab { 0, 0, 0, 0 };          // the newest
var bright_log: f64 = 0;                    // log2 of the exposure
var want_before: f64 = 0; var star_before: i32 = -1;        // which ball was the only light in the picture before, -1: none
var made_seed: u32 = 0;
var last_stone: f64 = 0;                    // share of the picture that shows stone

fn vec(v: f64[3]) -> rays::Vec { return rays::Vec { v[0], v[1], v[2] }; }
fn two_to(e: f64) -> f64 { return pow(2.0, e); }
fn step() -> f64 { return two_to(rays::world.here.unit) / rays::UNIT; }        // metres
fn turned(v: rays::Vec, axis: rays::Vec, a: f64) -> rays::Vec {           // around an axis that is 1 long
    return v * cos(a) + rays::cross(axis, v) * sin(a) + axis * (rays::dot(axis, v) * (1 - cos(a)));
}
fn turn_view(axis: rays::Vec, a: f64) { let v = &rays::world.view; v.right = turned(v.right, axis, a); v.up = turned(v.up, axis, a); v.ahead = turned(v.ahead, axis, a); }

// The view stays level: the right hand never points up or down.
fn level(up: rays::Vec) {
    let v = &rays::world.view;
    v.ahead = rays::unit(v.ahead);
    var r = rays::cross(v.ahead, up);
    let l = sqrt(rays::dot(r, r));
    if l > 0.001 { r = r / l; } else { r = rays::unit(v.right - v.ahead * rays::dot(v.right, v.ahead)); }
    if rays::dot(r, v.right) < 0 && l < 0.05 { r = r * -1.0; }
    v.right = r;
    v.up = rays::cross(r, v.ahead);
}
// The way through a point of the picture, 0 to 1 from the upper left.
fn way(x: f64, y: f64) -> rays::Vec {
    let v = &rays::world.view;
    let s = 2 * tan(25.0 * PI / 180);        // how high the picture is, one step deep
    return rays::unit(v.ahead + v.right * ((x - 0.5) * s * rays::world.most_width / rays::world.most_height) - v.up * ((y - 0.5) * s));
}
fn go(v: rays::Vec) { phone::eye_move(v.x, v.y, v.z); }

fn begin(seed: u32) {                       // a new kosmos: where Stage 0 began, on the ground, with the sun low
    let w = &rays::world;
    w.free = true;
    let up = rays::unit(rays::Vec { 0.3, 0.8, 0.52 });
    let side = rays::unit(rays::cross(rays::Vec { 0, 0, 1 }, up));
    let ahead = rays::cross(up, side);
    let sun = rays::unit(up * 0.22 + side * 0.85 + ahead * 0.3);
    phone::deep_new(seed, true, sun.x, sun.y, sun.z);
    w.view.right = side; w.view.ahead = rays::unit(ahead - up * 0.18); w.view.up = rays::cross(side, w.view.ahead);
    let high = 14000.0 * rays::UNIT;         // no hill is higher
    phone::eye_set(up.x * (rays::RADIUS + high), up.y * (rays::RADIUS + high), up.z * (rays::RADIUS + high));
    rays::look(0, w.pose);
    for i in 40 {                            // down to the ground, always most of the way
        let far = phone::ray(-up.x, -up.y, -up.z, 0, 1000000000000.0, 0.0001, false);
        let want = PERSON / step();
        if far < 0 || abs(far - want) < 0.02 * want { break; }
        go(up * -(if far > 4 * want { 0.8 * far } else { far - want }));
        rays::look(0, w.pose);
    }
    size = 1;
    settle_down();
}
fn settle_down() {                          // nothing moves
    zoomed = 0; speed = 0; held_for = 0; drawing = false; bright_log = 0; star_before = -1;
    rays::world.exposure = 1; rays::world.starlight = 0.004; rays::world.around = 0.05; rays::world.tiles = 0.1;
    rays::world.sun = vec(rays::world.here.sun);
}
fn keep_look() {
    let v = &rays::world.view;
    let l = phone::Look { [v.right.x, v.right.y, v.right.z], [v.up.x, v.up.y, v.up.z], [v.ahead.x, v.ahead.y, v.ahead.z] };
    phone::look_keep(l, size);
    stirred = false;
}
// Opens the file, or begins a new kosmos in it.
fn open(path: const u8[:], seed: u32) -> bool {
    begin(seed);
    made_seed = seed;
    if phone::kosmos_open(path) == 0 { keep_look(); phone::kosmos_save(); return false; }
    var l = phone::Look { [0; 3], [0; 3], [0; 3] };
    size = phone::look_kept(l);
    let v = &rays::world.view;
    v.right = vec(l.right); v.up = vec(l.up); v.ahead = vec(l.ahead);
    rays::look(0, rays::world.pose);
    settle_down();
    level(vec(rays::world.here.up));
    return true;
}

// ── Moving ──────────────────────────────────────────────────────────────────────────────

fn middle_far() -> f64 { let h = &rays::world.here; return h.high + (if h.near == 0 { rays::RADIUS } else { SUN_RADIUS }) * two_to(-h.unit); }       // steps to the middle of the nearer ball

// Along the ground, and the view turns with it: down is always down.
fn along_the_ball(go_to: rays::Vec, steps: f64) {
    let up = vec(rays::world.here.up); let far = middle_far();
    let a = steps / far;
    let flat = rays::unit(go_to - up * rays::dot(go_to, up));
    go(flat * (if a < 0.001 { steps } else { far * sin(a) }) - up * (if a < 0.001 { steps * a / 2 } else { far * (1 - cos(a)) }));
    turn_view(rays::unit(rays::cross(up, flat)), a);
}

// What is in this direction? steps, below 0: nothing. When a ball looks small, it is enough to point near it, and from very far away everywhere: so one always finds home again.
struct Aim { way: rays::Vec, far: f64 }
fn aim_at(d: rays::Vec) -> Aim {
    let far = phone::ray(d.x, d.y, d.z, 0, 1000000000000000000000000000000.0, rays::world.size, false);
    if far > 0 { return Aim { d, far }; }
    let h = &rays::world.here;
    let up = vec(h.up); let sun = vec(h.sun);
    // Where are the two balls? From where one is, the sun lies in the direction from the moon to the sun, but for the way that one is away from the moon.
    let near = up * -1.0; let near_far = middle_far();
    let across = 306376438600000.0 * two_to(-h.unit);
    let there = near * near_far + (if h.near == 0 { sun } else { sun * -1.0 }) * across;       // to the middle of the other ball
    let other_far = sqrt(rays::dot(there, there)); let other = there / other_far;
    let moon = if h.near == 0 { near } else { other }; let its_sun = if h.near == 0 { other } else { near };
    let to_moon = rays::dot(d, moon); let to_sun = rays::dot(d, its_sun);
    let small_moon = h.pixels[0] < 60; let small_sun = h.pixels[1] < 60;
    let apart = rays::dot(moon, its_sun) < 0.99995;                              // more than 7 pixels
    if small_sun && to_sun > 0.997 && (to_sun > to_moon || !small_moon) && apart { return Aim { its_sun, (if h.near == 0 { other_far } else { near_far }) - SUN_RADIUS * two_to(-h.unit) }; }
    if small_moon { return Aim { moon, max((if h.near == 0 { near_far } else { other_far }) - rays::RADIUS * two_to(-h.unit), 1) }; }
    return Aim { d, -1 };
}

fn fitting() -> f64 { return max(rays::world.here.clear, 0) * step() / (PERSON * ROOMY); }        // the smallest hand for this place
// Zooms by 2^by around a point of the picture.
fn zoom(by: f64, x: f64, y: f64) {
    let f = pow(2.0, by);
    let up = vec(rays::world.here.up);
    let v = &rays::world.view;
    ended = 0;
    if by > 0 {
        let a = aim_at(way(x, y));
        if a.far <= 0 { return; }
        if rays::world.here.unit <= LOWEST_UNIT + 4 { ended = 1; return; }            // 10^-274 metres
        let dist = a.far * (1 - 1 / f);
        go(a.way * min(dist, max(a.far - 200, 0)));
        // A ball that one only points near comes to the middle.
        let off = rays::cross(v.ahead, a.way); let l = sqrt(rays::dot(off, off));
        if l > 0.0001 && rays::world.here.pixels[0] < 60 && rays::world.here.near == 0 { turn_view(off / l, asin(min(l, 1)) * min(6 * by, 1)); }
        size = max(max(size / f, min(size, fitting())), 0.0000000000001 * step());
    } else {
        // Back, and up at the same time, and the same place stays in the middle. So one rises from the ground until the whole ball is before one.
        if rays::world.here.unit >= FARTHEST { ended = -1; return; }
        let grow = 1 / f - 1;
        var a = aim_at(v.ahead);
        let clear = max(abs(rays::world.here.clear), 1);
        if a.far <= 0 || a.far > 50 * clear { a = Aim { v.ahead, 50 * clear }; if rays::dot(v.ahead, up) > -0.05 { a.far = 8 * clear; } }
        let down = max(-rays::dot(v.ahead, up), 0);
        let back = v.ahead * (-a.far * grow) + up * (max(a.far * 0.35, clear) * grow * (1 - down));
        let there = v.ahead * a.far - back;                                      // the same place, seen from the new one
        let inside = phone::height(back.x, back.y, back.z) < 0.5 * clear;
        if inside { go(up * (clear * grow)); }
        else {
            go(back);
            let d = rays::unit(there); let off = rays::cross(v.ahead, d); let l = sqrt(rays::dot(off, off));
            if l > 0.000001 { turn_view(off / l, asin(min(l, 1))); }
        }
        // High above the ball the view goes to its middle.
        let high = rays::world.here.high / max(middle_far(), 1);
        if high > 0.05 { let off = rays::cross(v.ahead, up * -1.0); let l = sqrt(rays::dot(off, off)); if l > 0.0001 { turn_view(off / l, min(asin(min(l, 1)), 1.0) * min(-by * high * 1.2, 1)); } }
        size = max(size / f, min(size / (f * f), fitting()));
    }
}
let LOWEST_UNIT = -900;

// One picture further. dt: seconds.
fn move(dt: f64) {
    let w = &rays::world;
    let up = vec(w.here.up);
    level(up);
    let v = &w.view;
    // looking around
    let pitch = asin(clamp(rays::dot(v.ahead, up), -1, 1));
    let turn = walk::finger(4); let tilt = clamp(pitch + walk::finger(5), -1.55, 1.55) - pitch;
    turn_view(up, -turn); turn_view(v.right, tilt);
    if abs(turn) + abs(tilt) > 0 { stirred = true; }

    // the stick and the arrows, as in walk mode; everything is as large as the hand
    let per = size / step();                 // steps, for a metre of a person
    let m = walk::pushed(dt);
    let ahead = rays::unit(rays::cross(up, v.right));
    let flat = v.right * m.right + ahead * m.ahead;
    var went = 0.0;                          // steps
    if m.flat > 0 && rays::dot(flat, flat) > 0 {
        let most = 0.25 * middle_far();      // a quarter of the way around in one picture is enough
        went = min(m.flat * dt * per, most);
        along_the_ball(rays::unit(flat), went);
    }
    if abs(m.lift) > 0 { go(up * clamp(m.lift * dt * per, -0.9 * max(w.here.clear, 0), 0.5 * middle_far())); }
    speed = max(m.flat, abs(m.lift)) * size;
    if speed > 0 { stirred = true; }

    // two fingers, or the buttons
    let held = touch(HELD);
    held_for = if held != 0 { held_for + dt } else { 0.0 };
    zoomed += (held * ZOOM * (if held_for > 4 { 1.8 } else { 1.0 }) - zoomed) * min(1.0, 9 * dt);
    let pinch = clamp(touch(PINCH), -0.6, 0.6);
    if abs(pinch) > 0 { zoom(pinch, touch(PINCH_X), touch(PINCH_Y)); stirred = true; }
    if abs(zoomed) > 0.002 { zoom(zoomed * dt, 0.5, 0.5); stirred = true; }

    // The stone keeps the eye at a distance. Softly for who stands or walks, at once for who runs: or one would run into the next hill.
    let least = min(CLOSEST * PERSON * per, 12000);
    if w.here.clear < least && m.lift >= 0 { go(up * ((least - w.here.clear) * min(1.0, 8 * dt + went / least))); }
}

// Carving and adding: a ball that follows the finger over the stone. It feels only the stone that was there before this stroke, so it does not dig deeper and deeper.
fn rub() {
    if dab.tool < 0.5 { return; }
    let d = way(dab.x, dab.y);
    let far = phone::ray(d.x, d.y, d.z, 0, 1000000000000000000.0, rays::world.size, drawing);
    if far < 0 { return; }
    let wide = 2 * tan(25.0 * PI / 180) * rays::world.most_width / rays::world.most_height;       // the picture, one step deep
    if !drawing { phone::stroke_begin(dab.tool > 1.5, dab.brush * wide * far); drawing = true; }
    phone::stroke_to(d.x * far, d.y * far, d.z * far);
}
// All that the finger did since the last picture, one thing after the other. true: there may be more.
fn draw() -> bool {
    for i in AT_ONCE {
        let is = drew(dab);
        if is == NOTHING { if i == 0 && drawing { rub(); } return false; }      // the finger rests, but the eye may have moved
        if is == HERE { rub(); }
        else if drawing { phone::stroke_end(); drawing = false; }
    }
    return true;
}

fn in_view(d: rays::Vec) -> bool {
    let v = &rays::world.view; let z = rays::dot(d, v.ahead) * rays::world.size * 0.5;
    return z > 0 && abs(rays::dot(d, v.right)) < z * rays::world.width && abs(rays::dot(d, v.up)) < z * rays::world.height;
}
// The eye gets used to dark and bright. told: of the newest finished picture.
fn adapt(dt: f64) {
    let sum = phone::word(phone::TOLD, 496) as f64; let count = phone::word(phone::TOLD, 497) as f64;
    let h = &rays::world.here;
    last_stone = count / rays::world.pixels;
    var want = 0.0; var star: i32 = -1;
    if last_stone > 0.002 {
        let light = sum / count - 20;         // log2, of the stone in the picture
        want = if light > 1 { -light } else { clamp(-0.8 * (light + 1.7), -1, 9) };
    } else {
        let ways = [vec(h.up) * -1.0, vec(h.away)];                                // only points of light are left: the brightest one that is in the picture
        var most = 0.0;
        for b: i32 in 0..2 { if h.lights[b] > most && in_view(ways[b]) { most = h.lights[b]; star = if b == 0 { h.near } else { 1 - h.near }; } }
        if star >= 0 { want = clamp(log(3 / most) / log(2.0), -12, 900); }
    }
    if star >= 0 && star == star_before { bright_log += want - want_before; }       // how its light changes with the way is known: no need to get used to it
    want_before = want; star_before = star;
    bright_log += (want - bright_log) * min(1.0, 3 * dt);
    rays::world.exposure = pow(2.0, bright_log);
    let c = rays::count_of(rays::world.turn - 3);
    if c.light_of > 8 { rays::world.around += (c.light / 256.0 / c.light_of - rays::world.around) * min(1.0, 2 * dt); }
}

// Everything that happens between two pictures.
fn next(s: const rays::Share&, dt: f64, tell: bool) {
    move(dt);
    draw();
    adapt(dt);
    rays::go_to(rays::world.pose);
    rays::world.sun = vec(rays::world.here.sun);
    rays::picture(s, false, tell);
}
// Every ray from zero. It needs the first levels of the tree, from the whole kosmos down to the stone around the eye. All finer stone comes with the pictures after it.
fn first_picture() {
    rays::go_to(rays::world.pose);
    rays::world.sun = vec(rays::world.here.sun);
    if !phone::begin() { return; }
    rays::start_tree();
    opening = 0;
    let hand = rays::world.here.strokes > 0;                                     // only the tree knows what the hand did. So near a stroke it has to be fine before anyone sees it
    if !hand { rays::picture(rays::Share { wishes: rays::world.room / 28, .. }, true, false); }
    phone::end();
    if !hand { opening = 1; first_light(); return; }
    // From the whole moon down to a groove are 25 steps of the tree and more, and each picture makes one. So first with very few pixels, that costs next to nothing. Then all of them,
    // and after that only those that are not finished.
    let wide = rays::world.width; let start = phone::now();
    let patience = if phone::gpu_software() { 10.0 } else { 1.0 };               // seconds for each of the three: nobody shall wait long. A chip made of software is only there for tests
    for large in 3 {
        rays::set_size(if large == 0 { rays::world.most_width / 8 } else if large == 1 { rays::world.most_width / 4 } else { wide });
        for round in 60 {
            if phone::stopped() || !phone::begin() { return; }
            if opening > 0 { rays::go_to(rays::world.pose); }
            rays::picture(rays::Share { wishes: rays::world.room / 2, .. }, round == 0, false);
            if !phone::end() { return; }
            opening += 1;
            let c = rays::count_of(rays::world.turn - 1);
            if c.missing <= rays::world.pixels / (if large == 2 { 500 } else { 50 }) || c.wishes == 0 || phone::now() - start > (large + 1) * patience { break; }
        }
    }
    first_light();
}
// The light from the stone around: where only one ray has asked for it, a patch is far too bright or too dark. So each patch asks many times before anyone sees the picture. Meanwhile
// the eye gets used to the light that is there.
let ROUNDS_OF_LIGHT = 16;
let LOOK_AGAIN = 5000;                      // of 65536 pixels in each of them, and four times as many where the light is that of a neighbour and a shadow ends: there it was only a guess
fn first_light() {
    let usual = rays::world.tiles;
    for i in ROUNDS_OF_LIGHT {
        adapt(0.2);
        rays::world.tiles = 1;
        rays::go_to(rays::world.pose);
        if phone::stopped() || !phone::begin() { break; }
        rays::picture(rays::Share { check: LOOK_AGAIN, wishes: rays::world.room / 28, .. }, false, false);
        if !phone::end() { break; }
        opening += 1;
    }
    rays::world.tiles = usual;
}
var opening: i64 = 0;                       // pictures that were made for it, in this program

// ── Playing on the phone ────────────────────────────────────────────────────────────────

let GOAL = 7.0; let LEAST_GOAL = 5.5;       // ms for a picture (hold::goal): as in Stage 0, and on a phone that gets too warm
let WARM = 0.9; let COOL = 0.8;             // of the warmth at which the phone slows down by itself (1). Above WARM each picture gets less work, until the phone is COOL again
fn cooler(warm: f64, slowed: bool) {        // once a second. A warm phone gets less work, a little at a time, before it slows down by itself. Below 0: it does not say how warm it is
    if warm > WARM || slowed { hold::goal = max(hold::goal - 0.02, LEAST_GOAL); } else if warm < COOL { hold::goal = min(hold::goal + 0.02, GOAL); }
}
let WRITE_EVERY = 20.0;                     // seconds: so often the place of the eye goes into the file. A stroke is written at once

var report: u8[>..] = [];                   // for the person, who can copy it: what was measured, minute by minute
fn put(v: f64, decimals: i64) { numbers::put(report, v, decimals); }

// The pictures of one minute, or of one second.
struct Pictures { count: i64 = 0, in_time: i64 = 0, longest: f64 = 0, from: f64 = 0, to: f64 = 0 }
fn shown(p: Pictures&, t: f64) {
    if p.from == 0 { p.from = t; } else {
        let gap = t - p.to;
        p.count += 1; p.longest = max(p.longest, gap);
        if gap < 0.0125 { p.in_time += 1; }
    }
    p.to = t;
}
fn fps(p: const Pictures&) -> f64 { return if p.to > p.from { p.count / (p.to - p.from) } else { 0.0 }; }
fn share(p: const Pictures&) -> f64 { return if p.count > 0 { 100.0 * p.in_time / p.count } else { 0.0 }; }
fn after(p: const Pictures&) -> Pictures { return Pictures { from: p.to, to: p.to, .. }; }        // the next minute begins where this one ends

let PIECES = 400;                           // of a 20th of a millisecond: how often a picture took so long
var spread: i32[400] = [0; 400];
fn took(share: f64) -> f64 {
    var all = 0; for x in spread { all += x; }
    var sum = 0;
    for x, i in spread { sum += x; if sum > 0 && sum >= share * all { return (i + 0.5) / 20; } }
    return 0;
}

// How wide the picture is where the stone in its middle is, in metres. Where there is only sky: as far away as the nearest stone.
fn wide() -> f64 {
    let v = rays::world.view.ahead;
    let far = phone::ray(v.x, v.y, v.z, 0, 1000000000000000000000000000000.0, rays::world.size, false);
    return 2 * tan(25.0 * PI / 180) * rays::world.most_width / rays::world.most_height * (if far > 0 { far } else { max(abs(rays::world.here.clear), 1) }) * step();
}

fn show() -> bool {
    var p = rays::push(rays::world.eye, rays::world.eye);
    p.reach = rays::world.exact as f32;
    return phone::show(false, p);
}

fn put_minute(name: const u8[:], p: const Pictures&, h: const hold::Hold&, from_screen: bool, least: i32) {
    report.append(name); report.append(": "); put(fps(p), 1); report.append(" a second, "); put(share(p), 1); report.append(" % in time, longest wait "); put(p.longest * 1000, 0);
    report.append(if from_screen { " ms\n    " } else { " ms [counted by the app]\n    " });
    put(took(0.5), 2); report.append(" ms a picture, slowest of 100 "); put(took(0.99), 2); report.append("; width "); report.append(str(rays::world.width, ", at least ", least)); report.append("; voxels up to "); put(h.fine, 1);
    report.append(" pixels; goal "); put(hold::goal, 1); report.append("; clock "); put(if h.colour > 0 { 100 * h.best / h.colour } else { 0.0 }, 0);
    report.append(" %; warmth "); let w = phone::ask(phone::ASK_WARMTH); if w < 0 { report.append("?"); } else { put(w, 2); }
    report.append("; slowed down "); put(max(phone::ask(phone::ASK_SLOWED), 0), 0);
    report.append("; memory "); put(100 * rays::live(), 0); report.append(" %; file "); report.append(str(size_of_it(), "\n"));
}

fn size_of_it() -> u8[>..] { let n = phone::strokes(); return str(phone::kosmos_bytes(), " bytes, ", n, if n == 1 { " stroke" } else { " strokes" }); }
// Everything is written, and nobody waits for the chip any more.
fn leave() {
    loop { if !draw() { break; } }
    if drawing { phone::stroke_end(); drawing = false; }
    keep_look();
    phone::kosmos_save(); phone::kosmos_leave();
    if phone::kosmos_bytes() < 0 { report.append("THE FILE COULD NOT BE WRITTEN\n"); } else { report.append(str("the file when it was closed: ", size_of_it(), "\n")); }
    phone::keep(report);
}

// 1: something did not work, `phone::trouble` says what. 2: the person left.
fn play(version: const u8[:]) -> i32 {
    let begun = phone::now();
    report.clear();
    var path: u8[>..] = [];
    let seed = which(path);
    report.append(str("KONTINUUM ", version, ", the endless stone\n"));
    phone::about(report);
    phone::keep(report);
    phone::say("Kosmos", "Opening …");
    if !phone::gpu_open() { return 1; }
    phone::gpu_about(report); report.push('\n');
    let software = phone::gpu_software();
    let known = phone::shaders_known();
    if software { report.append("THIS IS NOT A REAL GRAPHICS CHIP. The speeds below say nothing about a phone.\n"); }
    if !rays::open_for(software, true) || !phone::screen_open() { return 1; }
    phone::shaders_keep();
    let compiled = phone::now() - begun;
    hold::goal = if software { 250.0 } else { GOAL };
    phone::wish(2);
    walk::stand();
    walk::finger(4); walk::finger(5); touch(PINCH); loop { if drew(dab) == NOTHING { break; } }                // forget what the hand did before
    var h = hold::Hold { .. };
    rays::set_size(hold::first_size());      // it grows by itself where the chip is fast enough
    let old = open(path, seed);
    first_picture();
    phone::say("Kosmos", "");
    report.append(str("kosmos ", phone::kosmos_seed(), if old { ", opened: " } else { ", new: " }, size_of_it(), "\nready after ")); put(phone::now() - begun, 2);
    report.append(" s, of that the chip and its shaders "); put(compiled, 2); report.append(if known { " s (it knew the shaders)\n" } else { " s (it had to compile the shaders)\n" });
    phone::keep(report);

    let start = phone::now();
    var t = 0.0;                             // in whole 120ths of a second, so that the movement is even
    var k = 0;
    var pixels: f64[8] = [0; 8]; var rooms: f64[8] = [0; 8];                    // of the last eight pictures
    var second = Pictures { .. }; var minute = Pictures { .. }; var all = Pictures { .. };
    var minutes = 0; var least = rays::world.width; var written = start; var farthest_in = 1e300; var farthest_out = 0.0;
    for i in PIECES { spread[i] = 0; }
    phone::forget_shown();
    phone::hurry(true);                      // a fast chip, please (native/hurry.c)
    loop {
        if phone::stopped() { break; }
        if !phone::frame() { if phone::stopped() { break; } leave(); return 1; }
        if k >= 3 {                          // the picture three before this one is finished now
            let turn = rays::world.turn - 3;
            let i = (turn & 7) as i64;
            var ms: f64[7] = [0; 7]; var sum = 0.0;
            for j in 7 { ms[j] = phone::ms(j as! i32); sum += ms[j]; }
            hold::learned(h, ms, rays::count_of(turn), pixels[i], rooms[i]);
            spread[clamp((sum * 20) as i64, 0, PIECES - 1)] += 1;
        }
        let s = hold::choose(h);
        let now = phone::now() - start;
        let dt = clamp(floor((now - t) * 120 + 0.5), 1, 12) / 120;
        t += dt;
        if now - t > 0.2 { t = now; }        // it stood still for a while: do not run after the lost time
        next(s, dt, false);
        let i = ((rays::world.turn - 1) & 7) as i64;
        pixels[i] = rays::world.pixels; rooms[i] = if s.room > 0 { s.room } else { 1e9 };
        least = min(least, rays::world.width);
        if !show() { if phone::stopped() { break; } leave(); return 1; }
        k += 1;

        // What the person and the report want to know. The times are those at which the pictures really were on the screen, if the phone tells them.
        if phone::screen_clock() { loop { let at = phone::next_shown(); if at == 0 { break; } let x = at * 0.000000001; if x > second.to { shown(second, x); shown(minute, x); shown(all, x); } } }
        else { let x = phone::now(); shown(second, x); shown(minute, x); shown(all, x); }
        if k % 12 == 0 {
            let w = wide();
            farthest_in = min(farthest_in, w); farthest_out = max(farthest_out, w);
            tell(WIDE, w); tell(FAST, speed); tell(BYTES, phone::kosmos_bytes()); tell(STROKES, phone::strokes()); tell(ENDED, ended);
        }
        if second.to - second.from >= 1 {
            tell(FPS, fps(second)); tell(IN_TIME, share(second));
            second = after(second);
            if !software { cooler(phone::ask(phone::ASK_WARMTH), phone::ask(phone::ASK_SLOWED) >= 1); }
        }
        if stirred && !drawing && phone::now() - written > WRITE_EVERY { keep_look(); phone::kosmos_look(); written = phone::now(); }
        if minute.to - minute.from >= 60 {
            minutes += 1;
            put_minute(str("minute ", minutes), minute, h, phone::screen_clock(), least);
            phone::keep(report);
            minute = after(minute); least = rays::world.width;
            for i in PIECES { spread[i] = 0; }
        }
    }
    phone::idle();
    if minute.count > 0 { put_minute("the rest", minute, h, phone::screen_clock(), least); }
    report.append(str("ALL ", all.count, " pictures: ")); put(fps(all), 1); report.append(" a second, "); put(share(all), 1); report.append(" % in time, longest wait "); put(all.longest * 1000, 0); report.append(" ms\n");
    report.append("a faster chip, please: "); phone::hurried(report); report.push('\n');
    report.append(str("the narrowest view was 10^")); put(log(farthest_in) / log(10.0), 1); report.append(" m wide, the widest 10^"); put(log(max(farthest_out, 1e-300)) / log(10.0), 1); report.append(" m\n");
    leave();
    return 2;
}
