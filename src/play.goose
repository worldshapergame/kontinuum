// Stage 1 on the phone: the endless stone. One finger looks around, carves or adds. Two fingers zoom, without end, and go around the place between them. The stick and the arrows move as in
// walk mode, with the same speeds, times how large the view is. What the hands did goes into the journal at once and into the file soon after.
import std;
import math;
import phone;
import rays;
import hold;
import walk;
import kosmos;
namespace play;

extern fn take() = "k_play_take";                       // what the fingers did since the last picture
extern fn two(what: i32) -> f64 = "k_play_two";         // two fingers. 0, 1: where, as parts of the screen, 2: how far apart they were, of how far they are now, 3, 4: moved, 5: they are down, 6: just came, 7: just left
extern fn wish(what: i32) -> f64 = "k_play_wish";       // 0: home, 1: a new kosmos
extern fn touch() -> i32 = "k_play_touch";              // the next touch of the brush: 0 comes down, 1 moves, 2 leaves, -1: no more
extern fn touched(what: i32) -> f64 = "k_play_at";      // 0, 1: where, 2: size of the brush, all as parts of the screen, 3: 1 when it carves
extern fn tell(what: i32, v: f64) = "k_play_tell";      // for the words on the screen
extern fn open_mine() -> i32 = "k_play_open";
extern fn put_away() = "k_play_put_away";
extern fn keep_pipes() = "k_play_cache";
extern fn file_fine() -> bool = "k_file_fine";

let SAVE_AFTER = 3.0;                       // seconds after the last stroke the whole file is written. Until then the journal has it
let ROLL = 0.45;                            // seconds: when the two fingers let go while they still move, the zoom rolls out: each time so long, e times slower
let MOST_ROLL = 7.0;                        // e to this in a second, at most

var rolling: f64 = 0;                       // logarithm of the zoom in a second
var last_stroke: f64 = 0;                   // when, 0: everything is in the file
var said_until: f64 = 0;

fn say(text: const u8[:], seconds: f64) { phone::say("Kosmos", text); said_until = if seconds > 0 { phone::now() + seconds } else { 0.0 }; }

// What the fingers did, and what goes on by itself.
fn act(dt: f64) {
    take();
    let w = rays::world.width as f64; let h = rays::world.exact; let top = (rays::world.height - h) * 0.5;      // the picture is a little higher than what is shown of it
    if wish(0) > 0 { rolling = 0; kosmos::home(); }
    if wish(1) > 0 { renew(); }
    if two(5) > 0 || two(7) > 0 || two(2) != 1 {
        let ratio = two(2);
        kosmos::zoom(two(0) * w, top + two(1) * h, ratio, two(3) * w / h, two(4), two(6) > 0);
        let quick = log(max(ratio, 0.0001)) / dt;
        rolling = if two(6) > 0 { quick } else { rolling + (quick - rolling) * min(1, dt * 14) };
        if two(7) > 0 { rolling = if abs(rolling) < 0.5 { 0.0 } else { clamp(rolling, -MOST_ROLL, MOST_ROLL) }; kosmos::zoomed(); }
    } else if rolling != 0 {
        kosmos::zoom(two(0) * w, top + two(1) * h, exp(rolling * dt), 0, 0, false);
        rolling *= exp(-dt / ROLL);
        if abs(rolling) < 0.05 { rolling = 0; kosmos::zoomed(); }
    }
    loop {
        let what = touch();
        if what < 0 { break; }
        if what == 0 { rolling = 0; }
        if kosmos::brush(what, touched(0) * w, top + touched(1) * h, touched(2) * w, touched(3) > 0) != 0 { kosmos::add_stroke(); last_stroke = phone::now(); }
    }
    let yaw = walk::finger(4); let pitch = walk::finger(5);
    let go = walk::pace(dt);
    let push = sqrt(walk::right * walk::right + walk::ahead * walk::ahead);
    let step = if push > 0.001 { go.flat * dt / push } else { 0.0 };
    if yaw != 0 || pitch != 0 || step > 0 || abs(walk::rise) > 0.001 { if step > 0 || yaw != 0 || pitch != 0 { rolling = 0; } kosmos::move(walk::right * step, walk::ahead * step, go.lift * dt, yaw, pitch); }
    let scale = kosmos::tell(6);
    walk::tell_speed(max(go.flat, if abs(walk::rise) > 0.001 { abs(go.lift) } else { 0.0 }) * scale);
    kosmos::tick(dt);
}
fn renew() {
    phone::idle();
    kosmos::save_file(true); kosmos::close_file();
    put_away();
    open_mine();
    kosmos::start_stone();
    kosmos::forget_view();
    rolling = 0; last_stroke = 0;
    say("A new kosmos. The old one is kept until you begin another one.", 5);
}

// How many pictures truly reached the screen, and how many of them in time: in the last second, and since the start.
struct Beat { last: f64 = 0, all: i64 = 0, good: i64 = 0, from: f64 = 0, second: f64 = 0, count: i64 = 0, fps: f64 = 0, screen: bool = false }
fn counted(b: Beat&, t: f64) {
    if b.last > 0 && t > b.last {
        b.all += 1; b.count += 1;
        if t - b.last < 0.0125 { b.good += 1; }                                   // the same measure as in the check
        if t - b.second >= 1 { b.fps = b.count / (t - b.second); b.second = t; b.count = 0; }
    } else if b.last == 0 { b.second = t; }
    b.last = t;
}
fn count(b: Beat&) {
    loop {
        let t = phone::next_shown();
        if t == 0 { break; }
        if !b.screen { b = Beat { screen: true, from: b.from, .. }; }
        counted(b, t * 0.000000001);
    }
    if !b.screen { counted(b, phone::now()); }                                    // this phone does not say when a picture was shown
}

fn words(b: const Beat&, h: const hold::Hold&) {
    tell(0, kosmos::tell(6));
    tell(1, kosmos::tell(5)); tell(2, kosmos::tell(10)); tell(3, kosmos::tell(4));
    tell(4, kosmos::strokes()); tell(5, kosmos::file_bytes());
    tell(6, b.fps); tell(7, if b.all > 0 { 100.0 * b.good / b.all } else { 0.0 }); tell(8, phone::now() - b.from);
    tell(9, h.fine); tell(10, rays::world.width); tell(11, if file_fine() { 1.0 } else { 0.0 });
    tell(12, kosmos::tell(23) * rays::world.width);                              // how wide the picture is at a distance of 1
}

// 1: something did not work, `phone::trouble` says what. 2: the person left.
fn run() -> i32 {
    say("", 0);
    let start = phone::now();
    if !phone::gpu_open() { return 1; }
    let software = phone::gpu_software();
    keep_pipes();
    if !kosmos::open(software) || !phone::screen_open() { return 1; }
    phone::gpu_keep();
    phone::wish(2);
    let goal = if software { 250.0 } else { 7.0 };
    hold::goal = goal; hold::for_light = kosmos::FOR_LIGHT;
    rolling = 0; last_stroke = 0;
    let how = open_mine();
    if how == 2 { say("The file of your kosmos is damaged. It is kept, and a new one begins.", 12); }
    walk::begin(); take();
    rays::set_size(hold::least_size());                 // it grows by itself where the chip is fast enough
    let end = if kosmos::start_stone() { play(goal, start) } else { 1 };
    phone::idle();
    kosmos::save_file(true); kosmos::close_file();
    hold::goal = goal; hold::for_light = 0;
    return end;
}
fn play(goal: f64, opened: f64) -> i32 {
    var h = hold::Hold { .. };
    var pixels: f64[8] = [0; 8]; var rooms: f64[8] = [0; 8];                      // of the last eight pictures
    let start = phone::now();
    var beat = Beat { from: start, .. };
    var t = 0.0;                             // in whole 120ths of a second, so that the movement is even
    var k = 0;
    var warm = 0.0;
    phone::forget_shown();
    while !phone::stopped() {
        if !phone::frame() { return if phone::stopped() { 2 } else { 1 }; }
        let now = phone::now();
        if k >= 3 {                          // the picture three before this one is finished now
            let turn = rays::world.turn - 3;
            let i = (turn & 7) as i64;
            let told = kosmos::told_of(turn);
            hold::learned(h, kosmos::times(), kosmos::for_hold(told), pixels[i], rooms[i]);
            kosmos::learn(told, 1.0 / 120);
        }
        // The phone gets warm: a little less work, long before Android makes the chip slower. 1.0 is where it would.
        let heat = phone::ask(phone::ASK_WARMTH);
        warm += (clamp((heat - 0.8) / 0.2, 0, 1) - warm) * 0.002;
        hold::goal = goal * (1 - 0.14 * warm);
        let s = hold::choose(h);
        let dt = clamp(floor((now - start - t) * 120 + 0.5), 1, 12) / 120;
        t += dt;
        if now - start - t > 0.2 { t = now - start; }                             // it stood still for a while: do not run after the lost time
        act(dt);
        let i = (rays::world.turn & 7) as i64;
        pixels[i] = rays::world.pixels; rooms[i] = if s.room > 0 { s.room } else { 1e9 };
        kosmos::picture(s, k == 0, false);
        if !show() { return if phone::stopped() { 2 } else { 1 }; }
        if k == 0 { tell(13, phone::now() - opened); }
        k += 1;
        count(beat);
        if k % 12 == 0 { words(beat, h); }
        if said_until > 0 && now > said_until { say("", 0); }
        if last_stroke > 0 && now - last_stroke > SAVE_AFTER { kosmos::save_file(false); last_stroke = 0; }
        if k % 600 == 0 && !file_fine() { say("The file could not be written. Is the memory of the phone full?", 6); kosmos::save_file(false); }
    }
    return 2;
}
fn show() -> bool {
    var p = kosmos::push();
    p.reach = rays::world.exact as f32;
    return phone::show(false, p);
}
