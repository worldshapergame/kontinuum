// The game: one bare planet with a sun, and a hand that goes from a grain of its ground out to where it is a point of light. The fingers are read in
// android/java/PlayActivity.java. There is no picture that says "loading": the first one comes at once, and the stone gets finer while one looks.
import std;
import math;
import phone;
import rays;
import hold;
import fly;
import kosmos;
import numbers;
namespace play;

extern fn pull(out: f64[4]&) -> bool = "k_pull";                // one finger holds the ground: from where to where, 0 to 1 of the screen
extern fn pinch(out: f64[7]&) -> bool = "k_pinch";              // two fingers: the middle, times as large, turned, moved right and down, tilted
extern fn hand(what: i32) -> f64 = "k_hand";                    // 0: the buttons + and -, 1: fingers on the screen, 2: the tool, 3: the brush, 4: an order
extern fn place(out: f64[3]&) -> bool = "k_place";              // the finger that draws: x, y, 0 down 1 moves 2 up
extern fn tell(what: i32, v: f64) = "k_tell";                   // 0: how wide the view is, 1: pictures a second, 2: bytes of the file, 3: pieces of strokes, 4: 1 when everything runs, 5: 1 when the last size is reached
extern fn tell_report(text: const u8[:]) = "k_tell_report";

let CARVE = 1.0;                            // the tool. The other one adds
let SLOW = 1.1; let FAST = 3.0;             // the buttons: the size changes by e to this in a second, at first and after five seconds
let HOME = 1.7;                             // metres above the ground, at the start

// ── The fingers ─────────────────────────────────────────────────────────────────────────

var brake: f64 = hold::GENTLE;              // from src/hold.goose
var zooms: f64 = 0; var held: f64 = 0;      // of the buttons: how fast now, and seconds that one is held
var glide_x: f64 = 0; var glide_y: f64 = 0; var glide_zoom: f64 = 0;           // what the fingers did last, for each second. It goes on for a moment when they let go
var drawing: bool = false; var ended: bool = false;          // ended: there is no larger or smaller size

fn soft_to(old: f64&, new: f64, part: f64) { old += (new - old) * part; }
fn move(dt: f64) {
    var p: f64[4] = [0; 4]; var q: f64[7] = [0; 7];
    let fingers = hand(1);
    let soft = min(1.0, 12 * dt);
    var pulled_x = 0.0; var pulled_y = 0.0; var zoomed = 0.0;
    if pull(p) { fly::pull(p[0], p[1], p[2], p[3]); pulled_x = p[2] - p[0]; pulled_y = p[3] - p[1]; }
    if pinch(q) {
        if q[4] != 0 || q[5] != 0 { fly::pull(clamp(q[0] - q[4], 0, 1), clamp(q[1] - q[5], 0, 1), q[0], q[1]); }
        if q[3] != 0 || q[6] != 0 { fly::around(q[0], q[1], q[3], q[6] * 2.4); }
        if q[2] != 1 { ended = !fly::zoom(q[0], q[1], clamp(q[2], 0.2, 5)); zoomed = log(clamp(q[2], 0.2, 5)); }
    }
    if fingers > 0 {
        soft_to(glide_x, pulled_x / dt, 0.3); soft_to(glide_y, pulled_y / dt, 0.3); soft_to(glide_zoom, zoomed / dt, 0.3);
    } else {
        let stop = exp(-3.5 * dt);
        glide_x *= stop; glide_y *= stop; glide_zoom *= stop;
        if abs(glide_x) + abs(glide_y) > 0.02 { fly::pull(0.5, 0.6, 0.5 + glide_x * dt, 0.6 + glide_y * dt); } else { glide_x = 0; glide_y = 0; }
        if abs(glide_zoom) > 0.05 { ended = !fly::zoom(0.5, 0.5, exp(clamp(glide_zoom, -6, 6) * dt)); } else { glide_zoom = 0; }
    }
    let wish = hand(0);
    held = if wish != 0 { held + dt } else { 0.0 };
    soft_to(zooms, wish * (SLOW + (FAST - SLOW) * clamp((held - 1) / 5, 0, 1)), soft);
    if abs(zooms) > 0.01 { ended = !fly::zoom(0.5, 0.5, exp(zooms * brake * dt)); }
}

// The finger that draws. While it does, it feels the stone as it was before: or it would dig itself deeper and deeper into one place.
fn draw() -> bool {
    var p: f64[3] = [0; 3];
    var changed = false;
    while place(p) {
        let d = fly::through(p[0], p[1]);
        let kind = p[2];
        if kind == 0 { phone::strokes_until(phone::strokes()); drawing = true; kosmos::hand_up(); }
        let far = if drawing { fly::pick(d) } else { -1.0 };
        if far > 0 {
            let at = d * far;
            let gone = at - kosmos::hand.place;
            // Over an edge, to something far behind: there it begins anew, as thick as it looks there
            if kosmos::hand.down && rays::dot(gone, gone) > 100 * kosmos::hand.wide * kosmos::hand.wide { kosmos::hand_up(); }
            if !kosmos::hand.down { kosmos::hand_down(hand(2) != CARVE, kosmos::thick(hand(3) * far * rays::world.width * rays::world.size), at); }
            else { kosmos::hand_moves(at, kind == 2); }
            changed = true;
        } else { kosmos::hand_up(); }
        if kind == 2 { kosmos::hand_up(); drawing = false; phone::strokes_until(-1); }
    }
    return changed;
}

// ── How well it runs ────────────────────────────────────────────────────────────────────

struct Minute { fps: f64, in_time: f64, width: f64, fine: f64, clock: f64, warm: f64, full: f64, ms: f64 }
var minutes: Minute[>..];
var began: u8[>..];                         // the first lines of the report
struct Sum { shown: f64 = 0, late: f64 = 0, pictures: f64 = 0, width: f64 = 0, fine: f64 = 0, clock: f64 = 0, ms: f64 = 0, from: f64 = 0 }
var sum: Sum;
var last_shown: f64 = 0;
let IN_TIME = 0.0125;

fn put(out: u8[>..]&, what: const u8[:], v: f64, decimals: i64) { out.append(what); numbers::put(out, v, decimals); }
fn add_minute(now: f64) {
    let n = max(sum.pictures, 1); let long = max(now - sum.from, 0.001);
    minutes.push(Minute { sum.shown / long, 100 - 100 * sum.late / max(sum.shown, 1), sum.width / n, sum.fine / n, 100 * sum.clock / n, phone::ask(phone::ASK_WARMTH), 100.0 * phone::word(phone::CONTROL, 0) / rays::world.most, sum.ms / n });
    sum = Sum { from: now, .. };
}
fn write_report() {
    var out: u8[>..] = [];
    out.append(began[..]);
    out.append("minute: pictures a second, in time, ms of work, width, voxel in pixels, clock of the chip, warmth, memory\n");
    for m, i in minutes {
        put(out, "", i + 1, 0); put(out, ": ", m.fps, 1); put(out, ", ", m.in_time, 1); put(out, " %, ", m.ms, 2); put(out, " ms, ", m.width, 0); put(out, ", ", m.fine, 2); put(out, ", ", m.clock, 0); put(out, " %, ", m.warm, 2); put(out, ", ", m.full, 0); out.append(" %\n");
    }
    put(out, "view ", fly::width_of_view(), 6); out.append(str(" m wide, ", phone::strokes(), " pieces of strokes, file ", kosmos::file.len, " bytes\n"));
    phone::hurried(out); out.push('\n');
    phone::trouble(out);
    tell_report(out[..]);
}

// ── The game ────────────────────────────────────────────────────────────────────────────

fn show() -> bool {
    var p = rays::push(rays::world.eye, rays::world.eye);
    p.reach = rays::world.exact as f32;
    return phone::show(false, p);
}
fn home() { fly::start(HOME); }

// 1: something did not work, `phone::trouble` says what. 2: the person left.
fn run(version: const u8[:]) -> i32 {
    let opened = phone::now();
    phone::say("Play", "");
    if !phone::gpu_open() { return 1; }
    let software = phone::gpu_software();
    if !rays::open(software) || !phone::screen_open() { return 1; }
    hold::goal = if software { 250 } else { 7.0 };
    phone::wish(2); phone::hurry(true);
    began.clear(); minutes.clear();
    began.append(str("KONTINUUM ", version, ", stage 1, play\n")); phone::about(began); phone::gpu_about(began); began.push('\n');
    rays::lights = true; rays::exposure = 1;
    fly::real_sun();
    kosmos::start_new();
    if !kosmos::load() { home(); }
    rays::edited = -1;
    zooms = 0; held = 0; glide_x = 0; glide_y = 0; glide_zoom = 0; drawing = false; ended = false;
    kosmos::hand_up();
    var h = hold::Hold { .. };
    rays::set_size(hold::least_size());       // it grows by itself where the chip is fast enough
    var fresh = true;                        // a new place: nothing is known there yet
    var start = phone::now();
    var t = 0.0; var k = 0; var saved_at = 0.0; var told_at = 0.0; var fps_from = start; var fps = 0.0;
    var changed = false;
    var pixels: f64[8] = [0; 8]; var rooms: f64[8] = [0; 8];
    sum = Sum { from: start, .. };
    last_shown = 0;
    phone::forget_shown();
    while !phone::stopped() {
        let order = hand(4);
        if order != 0 {
            if order == 2 { kosmos::start_new(); }
            home();
            glide_x = 0; glide_y = 0; glide_zoom = 0; drawing = false; kosmos::hand_up(); phone::strokes_until(-1);
            fresh = true; changed = true;
        }
        if fresh {                          // the stone of a new place: what gets ready in a moment. The rest comes while one looks
            fly::look();
            let nowhere: rays::Pose[>..] = [];
            rays::build_at(nowhere[..], if software { 1.0 } else { 0.25 }, 1);
            k = 0;
        }
        if !phone::frame() { return if phone::stopped() { left() } else { 1 }; }
        if k >= 3 {                          // the picture three before this one is finished now
            let turn = rays::world.turn - 3;
            let i = (turn & 7) as i64;
            var ms: f64[7] = [0; 7];
            var all = 0.0;
            for j in 7 { ms[j] = phone::ms(j as! i32); all += ms[j]; }
            rays::get_used(turn, 1.0 / 120);
            hold::learned(h, ms, rays::count_of(turn), pixels[i], rooms[i]);
            if abs(zooms) <= 0.01 { h.brake = min(h.brake, hold::GENTLE); }           // nobody zooms: the next time it starts gently again
            brake = h.brake;
            sum.pictures += 1; sum.width += rays::world.width; sum.fine += h.fine; sum.ms += all; sum.clock += if h.colour > 0 { h.best / h.colour } else { 0.0 };
        }
        let dt = clamp(floor((phone::now() - start - t) * 120 + 0.5), 1, 12) / 120;      // in whole 120ths of a second, so that the movement is even
        t += dt;
        if phone::now() - start - t > 0.2 { t = phone::now() - start; }
        if !fresh { move(dt); if draw() { changed = true; fly::keep_clear(fly::way * fly::NEAREST); } }      // new stone pushes the eye out of the way
        let s = hold::choose(h);
        fly::look();
        let i = (rays::world.turn & 7) as i64;
        pixels[i] = rays::world.pixels; rooms[i] = if s.room > 0 { s.room } else { 1e9 };
        rays::picture(s, fresh, false);
        fresh = false;
        if !show() { return if phone::stopped() { left() } else { 1 }; }
        k += 1;
        // Only words from here on
        let now = phone::now();
        if k == 1 && minutes.len == 0 && sum.shown == 0 { put(began, "first picture after ", now - opened, 2); began.append(" s\n"); }
        loop {
            let at = phone::next_shown() * 0.000000001;
            if at == 0 { break; }
            if at <= last_shown { continue; }
            if last_shown > 0 { sum.shown += 1; if at - last_shown > IN_TIME { sum.late += 1; } }
            last_shown = at;
        }
        if !phone::screen_clock() { sum.shown += 1; if now - last_shown > IN_TIME { sum.late += 1; } last_shown = now; }
        fps += 1;
        if now - fps_from > 0.5 { tell(1, fps / (now - fps_from)); fps = 0; fps_from = now; }
        if now - told_at > 0.05 { told_at = now; tell(0, fly::width_of_view()); tell(2, kosmos::file.len); tell(3, phone::strokes()); tell(4, 1); tell(5, if ended { 1 } else { 0 }); }
        if now - sum.from > 60 { add_minute(now); write_report(); if minutes.len > 600 { minutes.clear(); } }
        // Saved after each stroke, and the place of the eye every few seconds
        if (changed && !drawing && now - saved_at > 0.3) || now - saved_at > 5 { kosmos::save(); saved_at = now; changed = false; if minutes.len < 2 { write_report(); } }
    }
    return left();
}
fn left() -> i32 {
    kosmos::save(); kosmos::file_done();
    add_minute(phone::now()); write_report();
    return 2;
}
