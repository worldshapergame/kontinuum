// Stage 1: the endless stone. One bare planet and its sun, and everything a hand can do to it: look, go, zoom without end, carve, add. The stone and the picture come from
// rays.goose, the movement from steer.goose, the work for each picture from hold.goose, the exact places and the file from native/far.cpp. Here it all comes together.
// The kosmos lies in one small file. It is opened at the start and written when the person leaves; every finished stroke is safe at once.
import std;
import math;
import numbers;
import phone;
import rays;
import hold;
import steer;
import walk;
namespace kosmos;

extern fn play(what: i32) -> f64 = "k_play";                    // native/play.c: what the shell left for us
let RIGHT: i32 = 0; let AHEAD: i32 = 1;     // the stick: 1 is its ring
let RISE: i32 = 2;                          // the arrows: 1 up, -1 down
let ZOOM: i32 = 3;                          // the two buttons: 1 nearer, -1 farther
let TOOL: i32 = 4;                          // 0: a finger looks around, 1: it carves, 2: it adds
let BRUSH: i32 = 5;                         // radius of the brush, as part of the distance to the stone
let AT_X: i32 = 6; let AT_Y: i32 = 7;       // where the two fingers are that zoom: -1 to 1, from the middle to the right and up
let TURN_X: i32 = 8; let TURN_Y: i32 = 9;   // turned since the last time, radians
let PINCH: i32 = 10;                        // how much the two fingers went apart since the last time, as a logarithm (2)
let TESTS: i32 = 11;                        // the test button was touched
extern fn hand_event(at: f64[2]&) -> i32 = "k_hand_event";      // 0: a finger came down with a tool, 1: it moved, 2: it left. -1: nothing more
extern fn tell(what: i32, v: f64) = "k_tell";                   // for the shell to show
let NEAR: i32 = 0;                          // logarithm (2) of the distance to the stone, metres
let RATE: i32 = 1; let IN_TIME: i32 = 2;    // pictures a second, and per cent of them that came in time
let BYTES: i32 = 3; let STROKES: i32 = 4;   // of the file
let TESTING: i32 = 5;                       // seconds that the test still takes. 0: none, -1: it is finished and its report is ready
let END: i32 = 6;                           // 1: no nearer, -1: no farther
let PUT_ASIDE: i32 = 7;                     // 1: the file was damaged. It lies beside the new one
let WIDTH: i32 = 8; let VOXEL: i32 = 9; let READY: i32 = 10; let MISSED: i32 = 11;       // of the picture; seconds until the first one; 1: a finger met no stone
extern fn tell_report(text: const u8[:]) = "k_tell_report";
extern fn kosmos_path(out: u8[>..]&) = "k_kosmos_path";

let ZOOM_SLOW = 4.0; let ZOOM_FAST = 8.0;   // doublings in a second while a button is held: at first, and after 2 seconds
let HAND = 1.7;                             // the speeds of the stick are those of walk mode for an eye that is so many metres above the ground. Everywhere else they grow and shrink with the distance
let IN_ONE = 0.0125;                        // seconds: later than this after the one before, a picture missed its 120th of a second

// ── How well does it hold? ──────────────────────────────────────────────────────────────

struct Part { seconds: f64 = 0, count: f64 = 0, good: f64 = 0, longest: f64 = 0, ms: f64 = 0, width: f64 = 0, least: f64 = 9999, fine: f64 = 0, used: f64 = 0, warm: f64 = -1, learned: f64 = 0 }
var parts: Part[>..] = [];                  // of the test: ten of them
var last_shown: f64 = 0;                    // when the picture before was seen
fn note(p: Part&, at: f64) {                // one more picture was on the screen at this time
    if last_shown > 0 && at > last_shown {
        let gap = at - last_shown;
        p.count += 1; p.seconds += gap; p.longest = max(p.longest, gap);
        if gap < IN_ONE { p.good += 1; }
    }
    last_shown = at;
}
fn num(v: f64, decimals: i64) -> u8[>..] { var s: u8[>..] = []; numbers::put(s, v, decimals); return s; }
fn size_now(p: Part&) { p.used = rays::part_used() * rays::world.most * 16 / 1048576; p.warm = phone::ask(phone::ASK_WARMTH); }

fn report(version: const u8[:], seconds: f64, ready: f64, bytes: i64) {
    var out: u8[>..] = [];
    out.append(str("KONTINUUM KOSMOS ", version, "\n")); phone::about(out); phone::gpu_about(out); out.push('\n');
    if phone::gpu_software() { out.append("THIS IS NOT A REAL GRAPHICS CHIP. The speeds below say nothing about a phone.\n"); }
    var all = Part { .. };
    for p in parts { all.count += p.count; all.seconds += p.seconds; all.good += p.good; all.longest = max(all.longest, p.longest); }
    let good = 100 * all.good / max(all.count, 1);
    let last = if parts.len > 0 { parts[parts.len - 1] } else { all };
    out.append(str("\nANSWERS\nDoes it hold 120 to the end? ", if good > 98 && last.good > 0.98 * last.count { "YES" } else if good > 90 { "ALMOST" } else { "NO" }, ", ", num(all.count / max(all.seconds, 0.001), 1), " a second, ", num(good, 2), " % in time over ", num(seconds / 60, 1),
        " minutes, the longest wait ", num(all.longest * 1000, 1), " ms\n  the last tenth: ", num(last.count / max(last.seconds, 0.001), 1), " a second, ", num(100 * last.good / max(last.count, 1), 2), " % in time\n"));
    out.append(str("How long until the first picture? ", num(ready, 2), " s\nHow large is the file? ", bytes, " bytes for ", phone::strokes(), " strokes\n"));
    out.append(str("Times ", if phone::screen_clock() { "from the screen itself" } else { "from the app: this phone does not say when a picture is seen" }, "\n\nTENTHS: pictures a second, in time %, longest ms, work ms, width, smallest, voxel, MB, warmth\n"));
    for p, i in parts {
        let n = max(p.learned, 1);
        out.append(str(i + 1, ": ", num(p.count / max(p.seconds, 0.001), 1), "  ", num(100 * p.good / max(p.count, 1), 2), "  ", num(p.longest * 1000, 1), "  ", num(p.ms / n, 2), "  ", num(p.width / n, 0), "  ", num(p.least, 0), "  ", num(p.fine / n, 2), "  ", num(p.used, 1), "  ",
            if p.warm < 0 { str("?") } else { num(p.warm, 2) }, "\n"));
    }
    var odd: u8[>..] = [];
    phone::trouble(odd);
    if odd.len > 0 { out.append("TROUBLE\n"); out.append(odd); }
    tell_report(out);
}

// ── The hand ────────────────────────────────────────────────────────────────────────────

// A place on the screen, -1 to 1, as a place on the picture in units of the depth.
fn on_picture_x(x: f64) -> f64 { return x * rays::world.width * 0.5 * rays::world.size; }
fn on_picture_y(y: f64) -> f64 { return y * rays::world.exact * 0.5 * rays::world.size; }
var hand: bool = false;                     // a stroke is being made
var hit: bool = true;                       // the last touch met the stone
fn work_of_hand(tool: i64, brush: f64) {
    let from = phone::now();
    var at: f64[2] = [0, 0];
    loop {
        let what = hand_event(at);
        if what < 0 { break; }
        let ray = rays::words(steer::ray_to(on_picture_x(at[0]), on_picture_y(at[1])));
        let eye = rays::world.eye as! i32;
        if what == 0 { if tool > 0 { hand = phone::hand_down(eye, if tool == 1 { 1 } else { 0 }, ray, brush) != 0; hit = hand; } }
        else if what == 1 { if hand { phone::hand_move(eye, ray); } }
        else if hand { phone::hand_up(); hand = false; }
        if phone::now() - from > 0.002 { break; }                                // the rest comes with the next picture
    }
}

// ── The loop ────────────────────────────────────────────────────────────────────────────

fn show() -> bool {
    var p = rays::push(rays::world.eye, rays::world.eye);
    p.reach = rays::world.exact as f32;
    return phone::show(false, p);
}

// Opens the file, or begins a new kosmos. A damaged one is put aside and never thrown away.
fn open_file() {
    var path: u8[>..] = [];
    kosmos_path(path);
    if !phone::kosmos_open(path) {
        var why: u8[>..] = [];
        phone::trouble(why);
        phone::kosmos_aside(path);
        phone::kosmos_open(path);
        tell(PUT_ASIDE, 1);
    }
}

// 1: something did not work, `phone::trouble` says what. 2: the person left.
fn run(version: const u8[:]) -> i32 {
    let begun = phone::now();
    if !phone::gpu_open() { return 1; }
    let software = phone::gpu_software();
    phone::say("", rays::PATIENCE);
    if !rays::open(software, false) || !rays::find_ground() || !phone::screen_open() { return 1; }
    hold::goal = if software { 250 } else { 7 };
    hold::warmth = -1;
    phone::wish(2);
    open_file();
    rays::world.least = steer::DEEPEST - 60;
    rays::set_size(hold::least_size());                                          // it grows by itself where the chip is fast enough
    if !steer::return_to_view() { steer::begin(HAND, -0.12); }
    if !steer::first_look(hold::least_size(), 0.3, 200) { return 1; }
    phone::say("", "");                                                          // not before: some chips translate a shader only when it is used

    var h = hold::Hold { .. };
    var pixels: f64[8] = [0; 8]; var rooms: f64[8] = [0; 8];                    // of the last eight pictures
    var right = 0.0; var ahead = 0.0; var rise = 0.0; var quick = log(walk::SLOWEST); var more = 0.0; var climbing = 0.0;        // as in walk.goose
    var zoom = 0.0; var held = 0.0; var pinched = 0.0;                           // doublings a second now; seconds that a button is held; what the fingers asked for and is not done yet
    var second = Part { .. };                // the pictures of this second, for the shell
    var tests = 0.0; var test_from = -1.0; let test_long = if software { 60.0 } else { 600.0 };
    var bytes = phone::kosmos_size();
    let ready = phone::now() - begun;
    tell(READY, ready);
    phone::idle(); phone::forget_shown();
    last_shown = 0; hand = false; hit = true;
    let start = phone::now();
    var t = 0.0;                             // in whole 120ths of a second, so that the movement is even
    var next_look = 0.0;
    var k = 0;
    while !phone::stopped() {
        if !phone::frame() { if phone::stopped() { break; } return 1; }
        let testing = test_from >= 0;
        if testing && t - test_from >= test_long * parts.len / 10 && parts.len < 10 { parts.push(Part { .. }); }
        if k >= 3 {                          // the picture three before this one is finished now
            let turn = rays::world.turn - 3;
            let i = (turn & 7) as i64;
            let ms = rays::times(0, true);
            hold::learned(h, ms, rays::count_of(turn), pixels[i], rooms[i]);
            if testing {
                let p = &parts[parts.len - 1];
                for x in ms { p.ms += x; }
                p.learned += 1; p.width += rays::world.width; p.least = min(p.least, rays::world.width); p.fine += h.fine;
            }
        }
        var s = hold::choose(h);
        let dt = clamp(floor((phone::now() - start - t) * 120 + 0.5), 1, 12) / 120;
        t += dt;
        if phone::now() - start - t > 0.2 { t = phone::now() - start; }          // it stood still for a while: do not run after the lost time

        // What the fingers want
        var jumps = false;                   // to a place where the last picture shows nothing of what comes
        let soft = min(1.0, 16 * dt);
        var m = steer::Move { turn_x: play(TURN_X), turn_y: play(TURN_Y), .. };
        let x = play(RIGHT); let y = play(AHEAD); let up = play(RISE); let button = play(ZOOM);
        pinched = clamp(pinched + play(PINCH), -6, 6);
        let taps = play(TESTS);
        if taps > 0 {
            if testing { test_from = -1; tell(TESTING, 0); jumps = steer::return_to_view(); }
            else { phone::hand_up(); hand = false; bytes = phone::kosmos_save(rays::world.eye as! i32); test_from = t; parts.clear(); parts.push(Part { .. }); }
        }
        if test_from >= 0 {
            m = steer::flight(t - test_from, dt);
            if t - test_from >= test_long {
                report(version, test_long, ready, bytes);
                test_from = -1; tell(TESTING, -1);
                jumps = steer::return_to_view();
                m = steer::Move { .. };
            }
        } else {
            let out = sqrt(x * x + y * y);
            right += ((if out > 0 { x / max(out, 0.0001) } else { 0.0 }) - right) * soft;
            ahead += ((if out > 0 { y / max(out, 0.0001) } else { 0.0 }) - ahead) * soft;
            rise += (up - rise) * min(1.0, 12 * dt);
            more = if out >= walk::RING { min(more + dt * log(2.0), 3) } else { 0.0 };
            climbing = if up != 0 { climbing + dt } else { 0.0 };
            quick += (min(log(walk::SLOWEST) + walk::growth(out) + more, log(walk::FARTHEST)) - quick) * soft;
            let push = sqrt(right * right + ahead * ahead);
            if push > 0.001 { let go = min(exp(quick) / HAND * dt, 2); m.right = right * go; m.ahead = ahead * go; }
            if abs(rise) > 0.001 { m.rise = clamp(rise * walk::CLIMB / HAND * exp(min(climbing, 1.5)) * dt, -0.4, 1); }
            held = if button != 0 { held + dt } else { 0.0 };
            zoom += (button * (ZOOM_SLOW + (ZOOM_FAST - ZOOM_SLOW) * min(held / 2, 1)) - zoom) * min(1.0, 10 * dt);
            let part = pinched * min(1.0, 24 * dt);
            pinched -= part;
            m.zoom = zoom * dt + part;
            if abs(m.zoom) < 0.00001 { m.zoom = 0; }
            if abs(part) > 0.00001 { m.at_x = on_picture_x(clamp(play(AT_X), -1, 1)); m.at_y = on_picture_y(clamp(play(AT_Y), -1, 1)); }
            work_of_hand(play(TOOL) as i64, clamp(play(BRUSH), 0.01, 0.5));
        }
        steer::go(m);

        let i = (rays::world.turn & 7) as i64;
        pixels[i] = rays::world.pixels; rooms[i] = if s.room > 0 { s.room } else { 1e9 };
        s.steps = dt * 120;
        rays::picture(s, jumps, false);
        if !show() { if phone::stopped() { break; } return 1; }
        k += 1;

        // When was which picture seen?
        if phone::screen_clock() {
            loop {
                let at = phone::next_shown();
                if at == 0 { break; }
                let when = at * 0.000000001; let was = last_shown;
                note(second, when);
                if testing { last_shown = was; note(parts[parts.len - 1], when); }
            }
        } else { let when = phone::now(); let was = last_shown; note(second, when); if testing { last_shown = was; note(parts[parts.len - 1], when); } }
        if t >= next_look {                  // once a second, or with each picture of a slow chip
            next_look = t + (if second.count < 3 { 0.0 } else { 1.0 });
            hold::warmth = phone::ask(phone::ASK_WARMTH);
            if testing { size_now(parts[parts.len - 1]); tell(TESTING, max(ceil(test_long - (t - test_from)), 1)); }
            if second.count >= 3 { tell(RATE, second.count / max(second.seconds, 0.001)); tell(IN_TIME, 100 * second.good / second.count); second = Part { .. }; }
            bytes = phone::kosmos_size();
            tell(BYTES, bytes); tell(STROKES, phone::strokes()); tell(WIDTH, rays::world.width); tell(VOXEL, h.fine);
        }
        tell(NEAR, rays::world.aim.near); tell(MISSED, if hit { 0.0 } else { 1.0 });
        tell(END, if rays::world.aim.near < steer::DEEPEST { 1.0 } else if rays::world.aim.near > steer::FARTHEST { -1.0 } else { 0.0 });
    }
    // The person leaves: everything is written before the window goes away. The view of a test is not theirs
    phone::idle();
    if test_from >= 0 { steer::return_to_view(); }
    phone::hand_up();
    phone::kosmos_save(rays::world.eye as! i32);
    return 2;
}
