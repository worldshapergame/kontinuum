// Stage 1: the endless stone. One planet, its sun, a hand and an eye. The fingers come from android/java/KosmosActivity.java, or from a script in the tests (src/pc.goose).
// Nothing loads: the first picture shows what is there, coarse for a moment, and the same goes for every place and every size that one comes to later.
import std;
import math;
import phone;
import numbers;
import place;
import rays;
import hold;
import kosmos;
import walk;
namespace play;

extern fn finger(what: i32) -> f64 = "k_pad";
extern fn tell(which: i32, text: const u8[:]) = "k_tell_text";      // 0: how large the view is, 1: a small line below it, 2: the report
extern fn folder(out: u8[>..]&) = "k_folder";                       // where the app may keep files

// What the fingers do. TURN and ZOOM add up until they are read.
let STICK_X = 0; let STICK_Y = 1; let UP = 2; let DOWN = 3;
let TURN_X = 4; let TURN_Y = 5;             // radians, right and up
let ZOOM = 6; let ZOOM_X = 7; let ZOOM_Y = 8;       // how many times larger, as a natural logarithm; and where on the screen, -1 to 1, right and up
let TOOL = 9;                               // 0: the finger looks around, 1: it adds stone, 2: it carves
let TOUCH = 10; let TOUCH_X = 11; let TOUCH_Y = 12;
let HOME = 13; let NEW = 14;                // tapped: back to the body; a new kosmos
let HOLD = 15;                              // the buttons + and -: 1, -1
let TEST = 16;                              // tapped: ten minutes of play without a person, or the end of them
var keys: f64[18] = [0; 18];

let FASTEST = 4.0;                          // times e^this a second larger, while + is held
var zooming: f64 = 0; var held: f64 = 0; var waiting: f64 = 0;       // the speed of that now; for how long the button is held; what a pinch still has to do
var to_right: f64 = 0; var to_ahead: f64 = 0; var rise: f64 = 0; var quick: f64 = 0; var more: f64 = 0;      // as in walk mode
var calm: i64 = 0;                          // pictures since the last stroke
var changed: bool = false;                  // something is not in the file yet
var moved: bool = false;
var jumped: bool = false;                   // the eye is somewhere else at once: the picture before is of no use
var other: bool = true;                     // and it is another kosmos: the tree has to be made anew, too
var deepest: f64 = 1000; var farthest: f64 = 0;      // the nearest and the farthest that the stone was, as logarithms

fn begin_again() {
    pace = 1; zooming = 0; held = 0; waiting = 0; to_right = 0; to_ahead = 0; rise = 0; quick = log(walk::SLOWEST); more = 0; calm = 0; changed = false; moved = false; jumped = true;
    deepest = 1000; farthest = 0;
    rays::strokes_new = 0; rays::strokes_fresh = 0;
    kosmos::stroke.on = false; kosmos::hover = 0;
}

// One picture's worth of time goes by.
fn act(dt: f64, now: f64) {
    let v = &kosmos::view;
    if keys[HOME] > 0 { kosmos::view = kosmos::body; kosmos::with_body = true; kosmos::hover = 0; zooming = 0; waiting = 0; jumped = true; moved = true; }

    // Larger and smaller. Pinching follows the fingers, + and - go towards the middle of the picture.
    held = if keys[HOLD] != 0 { held + dt } else { 0.0 };
    zooming += (keys[HOLD] * min(1.2 + held, FASTEST) * pace - zooming) * min(1.0, 8 * dt);
    waiting += keys[ZOOM];
    let pinched = clamp(waiting * min(1.0, 25 * dt), -2 * FASTEST * pace * dt, 2 * FASTEST * pace * dt);
    waiting -= pinched;
    let by = clamp(pinched + zooming * dt, -0.7, 0.7);
    if abs(by) > 0.00001 {
        let with_buttons = abs(zooming * dt) > abs(pinched);
        kosmos::zoom(v, exp(by), if with_buttons { 0.0 } else { keys[ZOOM_X] }, if with_buttons { 0.0 } else { keys[ZOOM_Y] });
        kosmos::lean(v, by, 1.5 * dt);
        kosmos::level(v, min(1.0, 6 * dt));
        kosmos::hover = 0; kosmos::with_body = false; moved = true;
    }

    if keys[TURN_X] != 0 || keys[TURN_Y] != 0 {
        if kosmos::in_space(v) { kosmos::pull(v, keys[TURN_X] / DRAG, keys[TURN_Y] / DRAG); kosmos::with_body = false; } else { kosmos::turn(v, keys[TURN_X], keys[TURN_Y]); }
        moved = true;
    }

    // The stick as in walk mode, but everything is counted in heights of the eye: who is as small as a grain crosses a grain as fast as a person crosses a room.
    let out = sqrt(keys[STICK_X] * keys[STICK_X] + keys[STICK_Y] * keys[STICK_Y]);
    let soft = min(1.0, 16 * dt);
    to_right += ((if out > 0 { keys[STICK_X] / max(out, 0.0001) } else { 0.0 }) - to_right) * soft;
    to_ahead += ((if out > 0 { keys[STICK_Y] / max(out, 0.0001) } else { 0.0 }) - to_ahead) * soft;
    rise += (keys[UP] - keys[DOWN] - rise) * min(1.0, 12 * dt);
    more = if out >= walk::RING { min(more + dt * log(2.0), 12.0) } else { 0.0 };
    quick += (min(log(walk::SLOWEST) + walk::growth(out) + more, 12.0) - quick) * soft;
    let push = sqrt(to_right * to_right + to_ahead * to_ahead);
    if push > 0.001 || abs(rise) > 0.001 {
        let far = if push > 0.001 { exp(quick) / kosmos::EYES * min(push, 1.0) * dt } else { 0.0 };
        kosmos::move(v, to_right * far, to_ahead * far, rise * 1.5 * dt, v.high, dt);
        if kosmos::with_body { kosmos::body = kosmos::view; }
        moved = true;
    } else { kosmos::hover = 0; }

    // The hand.
    if keys[TOOL] > 0 && keys[TOUCH] > 0 {
        let before = place::count();
        if kosmos::touch(v, (keys[TOOL] + 0.5) as! i32, keys[TOUCH_X], keys[TOUCH_Y], now) {
            let new = place::count() - before;
            rays::strokes_new += new; rays::strokes_fresh = min(rays::strokes_fresh + new, 8);
            calm = 0; changed = true;
            kosmos::keep_out(v, v.high - 2.5);
        }
    } else { kosmos::stroke.on = false; }
    calm += 1;
    if calm > 12 { rays::strokes_fresh = 0; }
    kosmos::measure(v);
    deepest = min(deepest, v.high); farthest = max(farthest, v.high);
}
// Going out, new land comes in from all sides. If there are more new places than the chip has time for, the zoom gets slower, not the pictures.
var pace: f64 = 1;
fn follow(s: const rays::Share&) { pace = if s.holes < 40000 { max(pace * 0.96, 0.25) } else if s.holes > 60000 { min(pace * 1.012, 1) } else { pace }; }
let AT_START = 0.25;                        // seconds that go into the stone before the first picture is shown
let AT_LAST = 0.45;                         // as long as this while more than one pixel in 200 still shows coarse stone
let AT_MOST = 3.0;                          // a slow chip gets that long for the first eighteen rounds
let DRAG = 7.7;                             // the finger turns the head so many times as far as it moves over the picture (as in Trivox). A planet it holds: once

// ── Ten minutes without a person ────────────────────────────────────────────────────────

// So the picture rate can be measured the same way on every phone, and in the tests on a computer. Each minute: a walk, a look around, down to the grains, carving and adding stone
// there, further down, out until the planet is a dot and further, back to the body, and a run to a new place.
let LAPS = 10.0; let LAP = 60.0;
fn by_itself(t: f64, tapped: bool&) {       // tapped: of this minute, already
    for i in 18 { keys[i] = 0; }
    let s = t % LAP;
    if s < 1 { tapped = false; keys[TURN_Y] = clamp(-0.1 - rays::dot(kosmos::view.ahead, kosmos::out_of(kosmos::view)), -0.02, 0.02); }      // each minute begins with the same look ahead, else the hand would reach into the sky after some of them
    if s < 5 { keys[STICK_Y] = 0.75; if s > 2 { keys[TURN_X] = 0.004; } }
    else if s < 8 { keys[TURN_X] = 0.009 * sin((s - 5) * 2.1); keys[TURN_Y] = 0.003 * cos((s - 5) * 2.1); }
    else if s < 11 { keys[HOLD] = 1; }
    else if s < 17 {                        // strokes of nearly a second, first out of the stone, then onto it
        keys[TOOL] = if s < 14 { 2.0 } else { 1.0 };
        keys[TOUCH] = if s % 1 < 0.85 { 1.0 } else { 0.0 }; keys[TOUCH_X] = 0.5 * cos(s * 2.6 + t * 0.01); keys[TOUCH_Y] = -0.3 + 0.25 * sin(s * 2.6);
    }
    else if s < 24 { keys[ZOOM] = 0.02; keys[ZOOM_X] = 0.2 * sin(t); keys[ZOOM_Y] = -0.2; }
    else if s < 27 { keys[TURN_X] = 0.006; }
    else if s < 46 { keys[HOLD] = -1; }
    else if s < 48 { keys[TURN_X] = 0.01; keys[TURN_Y] = 0.002; }
    else if s < 51 { keys[HOLD] = 1; }
    else if !tapped { keys[HOME] = 1; tapped = true; }
    else if s > 52 { keys[STICK_Y] = 0.92; keys[STICK_X] = 0.2; keys[TURN_X] = 0.002; }
}
var testing: f64 = 0;                       // since when, 0: no test
var last_test: u8[>..];                     // what the last one measured

// ── The file ────────────────────────────────────────────────────────────────────────────

var path: u8[>..];
var size: i64 = 0;                          // of the file, bytes
fn save() -> bool {
    let looks = [kosmos::as_look(kosmos::body), kosmos::as_look(kosmos::view)];
    size = place::save(path[..], looks[0], 2);
    changed = false; moved = false;
    return size > 0;
}
// The kosmos that is there, or a new one. False: there is one, but it cannot be read. It is kept under another name.
fn find() -> bool {
    var looks = [place::Look { .. }, place::Look { .. }];
    size = place::load(path[..], looks[0], 2);
    if size > 0 {
        kosmos::body = kosmos::from_look(looks[0]); kosmos::view = kosmos::from_look(looks[1]);
        kosmos::with_body = place::same(kosmos::body.at, kosmos::view.at);
        return true;
    }
    if size < 0 { place::aside(path[..]); }
    kosmos::stand();
    return size == 0;
}
// Another planet: the old kosmos stays under another name.
fn new_kosmos() {
    save(); place::aside(path[..]);
    place::clear();
    place::start(((phone::now() * 1000) as i64 % 1000003 + 1) as! u32);
    kosmos::stand();
    begin_again(); other = true;
    save();
}

// ── How it goes ─────────────────────────────────────────────────────────────────────────

struct Minute { pictures: f64 = 0, seconds: f64 = 0, good: f64 = 0, longest: f64 = 0, ms: f64 = 0, slow: f64 = 0, width: f64 = 0, fine: f64 = 0, clock: f64 = 0, warmth: f64 = -1, used: f64 = 0 }
var minutes: Minute[>..];
var one: Minute;                            // the one that is running
var last_shown: f64 = 0;
fn counted(t: f64) {                        // a picture reached the screen at this time, in seconds
    if last_shown > 0 && t > last_shown && t - last_shown < 5 {
        let ms = (t - last_shown) * 1000;
        one.pictures += 1; one.seconds += t - last_shown; one.longest = max(one.longest, ms);
        if ms < 12.5 { one.good += 1; }
    }
    last_shown = t;
    if one.seconds >= 60 { minutes.push(one); one = Minute { .. }; }
}
fn fps(m: const Minute&) -> f64 { return if m.seconds > 0 { m.pictures / m.seconds } else { 0.0 }; }
fn good(m: const Minute&) -> f64 { return 100 * m.good / max(m.pictures, 1); }
fn put(out: u8[>..]&, name: const u8[:], x: f64, decimals: i64) { out.append(name); numbers::put(out, x, decimals); }
fn line(out: u8[>..]&, m: const Minute&, i: i64) {
    let n = max(m.pictures, 1);
    out.append(str("minute ", i + 1, ": "));
    put(out, "", fps(m), 1); put(out, " a second, in time ", good(m), 1); put(out, " %, longest ", m.longest, 0); put(out, " ms, chip ", m.ms / n, 2); put(out, " (slowest ", m.slow, 1);
    put(out, ") ms, width ", m.width / n, 0); put(out, ", voxel ", m.fine / n, 2); put(out, ", clock ", 100 * m.clock / n, 0); put(out, " %, memory ", 100 * m.used / n, 0); out.append(" %");
    if m.warmth >= 0 { put(out, ", warmth ", m.warmth, 2); }
    out.append("\n");
}
var about: u8[>..];                         // the phone and its chip
fn report(version: const u8[:]) -> u8[>..] {
    var out = str("KONTINUUM ", version, ", Stage 1: the endless stone\n", about, "\n");
    for m, i in minutes { line(out, m, i); }
    if one.pictures > 0 { line(out, one, minutes.len); }
    out.append(str("the file: ", size, " bytes, ", place::count(), " pieces of strokes, start number ", place::started(), "\nnearest to the stone: "));
    kosmos::put_length(out, kosmos::in_metres(deepest)); out.append(", farthest from it: "); kosmos::put_length(out, kosmos::in_metres(farthest));
    out.append("\n");
    if last_test.len > 0 { out.append("\nTEN MINUTES WITHOUT A PERSON\n"); out.append(last_test); }
    return out;
}
let MOST_PIECES = 8192;                     // PIECES in native/place.h
// The words on the screen: how much of the world fits into the width of the picture where one looks.
fn tell_size() {
    let v = &kosmos::view;
    var far = kosmos::far_at(v, v.ahead);
    if far > kosmos::SKY { far = v.high; }
    var words: u8[>..] = [];
    kosmos::put_length(words, kosmos::in_metres(far) * rays::world.size * rays::world.width);
    words.append(" across");
    tell(0, words);
    words.clear();
    if testing > 0 { words.append("Test, minute "); words.append(str(minutes.len + 1)); words.append(": "); }
    if one.pictures > 30 { numbers::put(words, fps(one), 0); words.append(" pictures a second, "); }
    words.append(str("file ", size, " bytes"));
    if place::count() >= MOST_PIECES { words.append(", full: no more strokes fit"); }
    tell(1, words);
}

// How long stone stays that nobody looks at, in steps of 32 pictures: the fuller the memory, the shorter.
fn keep_stone() { let u = hold::used(); rays::world.forget = if u < 0.4 { 40 } else if u < 0.6 { 12 } else if u < 0.75 { 5 } else { 2 }; }

fn read_pad() { for i in 18 { keys[i] = finger(i as! i32); } }

// Is the stone of a new place good enough to be shown?
fn ready(rounds: i64, seconds: f64, missing: i64) -> bool {
    if rounds < 18 && seconds < AT_MOST { return rounds > 15 && missing <= rays::few(); }
    return seconds > AT_LAST || missing <= (if seconds > AT_START { 10 * rays::few() } else { rays::few() });
}
// The eye is somewhere else at once. For about half a second the picture before stays on the screen, while the stone here is made: so nobody sees coarse blocks.
fn arrive() -> bool {
    let from = phone::now();
    for round in 40 {
        for i in 2 {
            kosmos::look();
            if i == 0 && !phone::begin() { return false; }
            rays::first_look(2 * round + i, other);
        }
        if !phone::end() { return false; }
        let spent = phone::now() - from;
        if ready(2 * round + 2, spent, rays::count_of(rays::world.turn - 1).missing) { break; }
    }
    if !phone::begin() { return false; }
    for i in rays::LAST_LOOKS { kosmos::look(); rays::last_look(); }
    if !phone::end() { return false; }
    jumped = false; other = false;
    return true;
}

fn own_file() { path.clear(); folder(path); path.append("/kosmos.kosmos"); }
// The test has a kosmos of its own, so nothing happens to the one of the person.
fn test_begins(now: f64) {
    save(); path.clear(); folder(path); path.append("/test.kosmos");
    place::clear(); place::start(0);
    kosmos::stand(); begin_again(); other = true;
    minutes.clear(); one = Minute { .. }; last_shown = 0; last_test.clear();
    testing = now;
}
fn test_ends() {
    testing = 0;
    var pictures = 0.0; var seconds = 0.0; var in_time = 0.0;
    if one.seconds > 5 { minutes.push(one); }
    for m, i in minutes { line(last_test, m, i); pictures += m.pictures; seconds += m.seconds; in_time += m.good; }
    put(last_test, "all of it: ", pictures / max(seconds, 1), 1); put(last_test, " pictures a second, in time ", 100 * in_time / max(pictures, 1), 2); last_test.append(str(" %, ", place::count(), " pieces of strokes, file "));
    save(); last_test.append(str(size, " bytes\n"));
    minutes.clear(); one = Minute { .. }; last_shown = 0;
    own_file(); find(); begin_again(); other = true;
}

// 1: something did not work, `phone::trouble` says what. 2: the person left.
fn run(version: const u8[:]) -> i32 {
    if !phone::gpu_open() { return 1; }
    let software = phone::gpu_software();
    if !rays::open(software) || !phone::screen_open() { return 1; }
    if software { hold::goal = 250; }
    phone::wish(2);
    rays::world.sun_there = true;
    own_file();
    let whole = find();
    if size <= 0 { save(); }                 // so there is a file from the first moment on
    begin_again(); other = true;
    about.clear(); phone::about(about); phone::gpu_about(about);
    minutes.clear(); one = Minute { .. }; last_shown = 0; testing = 0;
    read_pad();                              // forget what was done before
    var h = hold::Hold { .. };
    rays::set_size(hold::least_size());
    if !arrive() { return 1; }
    phone::forget_shown();
    let start = phone::now();
    var t = 0.0; var k = 0; var told = 0.0; var saved = start; var shown: f64[>..] = []; var full = 0; var tapped = false;
    var pixels: f64[8] = [0; 8]; var rooms: f64[8] = [0; 8];
    if !whole { tell(1, "The old file could not be read. It is kept."); told = 4; }
    while !phone::stopped() {
        if jumped || full > 240 {            // full for two seconds, forgetting did not help: never seen in a test
            phone::idle();                   // before the next picture of the screen is taken: that one waits for nothing else
            other = other || full > 240;
            if !arrive() { break; }
            k = 0; full = 0; last_shown = 0;
        }
        if !phone::frame() { break; }
        if k >= 3 {                          // the picture three before this one is finished now
            let turn = rays::world.turn - 3;
            let i = (turn & 7) as i64;
            var ms: f64[7] = [0; 7]; var sum = 0.0;
            for j in 7 { ms[j] = phone::ms(j as! i32); sum += ms[j]; }
            let c = rays::count_of(turn);
            hold::learned(h, ms, c, pixels[i], rooms[i]);
            rays::open_up(c, 1.0 / 120);
            one.ms += sum; one.slow = max(one.slow, sum); one.width += rays::world.width; one.fine += h.fine; one.clock += if h.colour > 0 { h.best / h.colour } else { 1.0 }; one.used += hold::used();
        }
        full = if hold::used() > 0.95 { full + 1 } else { 0 };
        let warmth = phone::ask(phone::ASK_WARMTH);
        if warmth > 0 { one.warmth = max(one.warmth, warmth); hold::cooler(warmth); }
        let s = hold::choose(h);
        let now = phone::now();
        let dt = clamp(floor((now - start - t) * 120 + 0.5), 1, 12) / 120;
        t += dt;
        if now - start - t > 0.2 { t = now - start; }                             // it stood still for a while: do not run after the lost time
        read_pad();
        if keys[TEST] > 0 || testing > 0 && now - testing > LAPS * LAP { if testing > 0 { test_ends(); } else { test_begins(now); tapped = false; } read_pad(); }
        if testing > 0 { by_itself(now - testing, tapped); }
        if keys[NEW] > 0 { new_kosmos(); }
        follow(s);
        act(dt, now);
        keep_stone();
        kosmos::look();
        let i = (rays::world.turn & 7) as i64;
        pixels[i] = rays::world.pixels; rooms[i] = if s.room > 0 { s.room } else { 1e9 };
        rays::picture(s, false, false);
        if !walk::show() { break; }
        k += 1;
        let words_at = phone::now() - start;
        if words_at - told > 0.25 { told = words_at; tell_size(); if k % 4 == 0 { tell(2, report(version)); } }
        if changed && (keys[TOUCH] == 0 || now - saved > 2) || moved && now - saved > 5 { save(); saved = now; }
        shown.clear();
        take_shown(shown);
        for x in shown { counted(x); }
        if !phone::screen_clock() { counted(phone::now()); }
    }
    let left = phone::stopped();
    phone::idle();
    if !save() || !place::written() { left_words = "The kosmos could not be saved."; }
    tell(2, report(version));
    return if left { 2 } else { 1 };
}
var left_words: const u8[:] = "";
fn take_shown(shown: f64[>..]&) {
    loop {
        let t = phone::next_shown();
        if t == 0 { break; }
        shown.push(t * 0.000000001);
    }
}
