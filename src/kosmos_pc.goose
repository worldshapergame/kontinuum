// Stage 1 without a phone: tests of the endless stone on a computer. For tests/run.py.
import std;
import math;
import phone;
import rays;
import hold;
import numbers;
import kosmos;
namespace kosmos_pc;

extern fn float_of(w: u32) -> f64 = "k_float";
var peek: i32 = -1;

// As many rays as there are holes, but no more new nodes in a picture than the phone has time for: about 3600 when a picture has 569344 pixels.
fn all_rays() -> rays::Share { return rays::Share { check: 1024, wishes: rays::world.room / 158, light: rays::world.room / 100, .. }; }
fn one(share: rays::Share, fresh: bool) -> bool { guard phone::begin() else { return false; } kosmos::picture(share, fresh, false); return phone::end(); }
fn newest() -> kosmos::Told { return kosmos::told_of(rays::world.turn - 1); }

// Pictures from one place until next to nothing is missing. Gives back how many.
fn settle(most: i64) -> i64 {
    for i in most {
        if !one(all_rays(), i == 0) { return -1; }
        kosmos::learn(newest(), 0.1);
        if i > 2 && newest().count.missing <= rays::world.pixels / 2000 { return i + 1; }
    }
    return most;
}
fn save(name: const u8[:]) {
    if phone::begin() { phone::copy_picture(false, phone::TOLD); phone::end(); }
    phone::save(phone::TOLD, rays::world.room as i64 * 4, name);
}
fn look() {                                 // the newest picture as numbers
    var p = kosmos::push();
    if phone::begin() { kosmos::all(peek, p); phone::end(); }
}
struct Check { shape: f64, far: f64, sky: f64, guess: f64, poor: f64, lit: f64, light: f64 }
// Every nth pixel: does the exact ray of the processor find the stone where the picture has it? Per cent.
fn against_cast(step: i64) -> Check {
    look();
    var c = Check { 0, 0, 0, 0, 0, 0, 0 };
    var n = 0.0;
    let w = rays::world.width as i64; let h = rays::world.height as i64;
    for y in h { for x in w {
        if x % step != 0 || y % step != 0 { continue; }
        let at = 1024 + (y * w + x) * 4;
        let mark = phone::word(phone::TOLD, at + 1);
        let sky = (mark & (1 << 30)) != 0;
        let inside = phone::word(phone::TOLD, at + 3);
        let t = kosmos::cast(x + ((inside & 127) + 0.5) / 128, y + ((inside >> 7) + 0.5) / 128);
        n += 1;
        if sky { c.sky += 1; }
        if (mark & (1 << 29)) != 0 { c.guess += 1; }
        if (mark & (1 << 28)) != 0 { c.poor += 1; }
        if (mark & (1 << 26)) != 0 { c.lit += 1; }
        c.light += float_of(phone::word(phone::TOLD, at + 2));
        if sky != (t < 0) { c.shape += 1; }
        else if !sky && abs(float_of(phone::word(phone::TOLD, at)) - 1 - kosmos::log2(t)) > 0.02 { c.shape += 1; if abs(float_of(phone::word(phone::TOLD, at)) - 1 - kosmos::log2(t)) > 0.1 { c.far += 1; } }
    } }
    c.shape *= 100 / n; c.far *= 100 / n; c.sky *= 100 / n; c.guess *= 100 / n; c.poor *= 100 / n; c.lit *= 100 / n; c.light /= n;
    return c;
}
fn say(name: const u8[:], c: Check) {
    var text: u8[>..] = [];
    text.append(name);
    let v = [c.shape, c.far, c.sky, c.guess, c.poor, c.lit, c.light];
    let t: const u8[:][7] = [": not as the exact ray %: ", " by far ", " | sky ", " unseen ", " coarse ", " in the sun ", " light around "];
    for x, i in v { text.append(t[i]); numbers::put(text, x, if i == 6 { 4 } else { 2 }); }
    let n = newest();
    text.append(str(" | rays ", n.count.rays, " nodes ", n.count.wishes, " missing ", n.count.missing, " used ", n.used, " bounces ", n.bounces, " | memory: turn ", kosmos::memory.turns, " phase ", kosmos::memory.phase, " voxel ", kosmos::memory.voxel, if phone::word(phone::CONTROL, 2) != 0 { " FULL" } else { "" }));
    print(text);
}

fn check(software: bool, only: i32, fine: f64) -> i32 {
    var text: u8[>..] = [];
    // fine: how large. 1: 128 pixels wide, 2: 256, 3: 384, as much as the phone draws at least, with the memory of the phone.
    let w = &rays::world;
    w.most_width = 128 * max(fine, 1) as! i32; w.most_height = 280 * max(fine, 1) as! i32;
    if !phone::gpu_open() || !kosmos::open_as(true, [1048576, 4194304, 8388608][clamp(fine as i64 - 1, 0, 2)], 16777216) || !kosmos::open_tests() { phone::trouble(text); print(text); return 1; }
    peek = phone::pipe("k_peek");
    var wrong: i32 = 0;
    kosmos::fresh_kosmos();
    if only == 9 {
        if !kosmos::start_stone() { return 1; }
        kosmos::move(0, 0, 1.5, 0, -0.35);
        for i in 300 { one(all_rays(), i == 0); kosmos::learn(newest(), 0.1); if i % 20 == 19 { say(str(i + 1), against_cast(8)); if i < 200 { save(str("n", 100 + i, ".rgba")); } } }
    }
    if only == 0 { wrong += look_around(); }
    if only >= 10 && only < 20 { wrong += from_height(only - 10); }
    if only >= 20 && only < 60 { wrong += from_depth(only - 20); }
    if only >= 100 && only < 200 { wrong += portrait(only - 100); }
    if only == 3 { wrong += carving(); }
    if only == 1 { wrong += zooming(0.8, 90, 14); }
    if only == 2 { wrong += zooming(1.25, 60, 5); }
    phone::trouble(text);
    if text.len > 0 { print("WRONG: ", text); wrong += 1; }
    phone::gpu_close();
    return wrong;
}

fn look_around() -> i32 {
    let start = phone::now();
    if !kosmos::start_stone() { return 1; }
    print("the top of the tree: ", (phone::now() - start) * 1000, " ms, ", phone::word(phone::CONTROL, 0), " nodes, finest path ", phone::word(phone::CONTROL, 64 + 256 + 9), " in window ", kosmos::tell(8));
    let n = settle(60);
    print(n, " pictures until nothing is missing");
    say("at the start", against_cast(4));
    save("start.rgba");
    return 0;
}

fn column() {                               // some pixels of the middle column: the picture and the exact ray, metres
    look();
    let w = rays::world.width as i64; let x = w / 2;
    let metre = kosmos::exp2(kosmos::tell(7) - 160);
    for i in 12 {
        let y = rays::world.height as i64 * (i + 4) / 16;
        let at = 1024 + (y * w + x) * 4;
        let mark = phone::word(phone::TOLD, at + 1);
        let e = float_of(phone::word(phone::TOLD, at));
        let inside = phone::word(phone::TOLD, at + 3);
        let t = kosmos::cast(x + ((inside & 127) + 0.5) / 128, y + ((inside >> 7) + 0.5) / 128);
        print("    row ", y, ": ", if e < 0 { -1.0 } else { kosmos::exp2(e - 1) * metre }, " exact ", if t < 0 { -1.0 } else { t * metre }, if (mark & (1 << 28)) != 0 { " coarse" } else { "" });
    }
}
// Closer and closer to one place, or farther and farther from it, as two fingers do it. Now and then: is the picture right?
fn zooming(ratio: f64, most: i64, stops: i64) -> i32 {
    if !kosmos::start_stone() { return 1; }
    settle(30);
    var worst = 0.0;
    var last = 0.0;
    for stop in stops {
        for i in 12 {
            kosmos::zoom(rays::world.width * 0.5, rays::world.height * 0.6, ratio, 0, 0, stop == 0 && i == 0);
            kosmos::tick(1.0 / 120);
            if !one(all_rays(), false) { return 1; }
        }
        let g = newest().count;
        let n = settle(most);
        let c = against_cast(8);
        let far = kosmos::tell(5);
        say(str(stop, ": ", n, " pictures, middle ", far, " m, window ", kosmos::tell(8)), c);
        save(str("stop", stop, ".rgba"));
        if c.far > 8 { column(); }
        worst = max(worst, c.far);
        if far == last { break; }
        last = far;
    }
    print("worst: ", worst);
    return if worst > 5 { 1 } else { 0 };
}

// From zero at a certain height over the smooth ball: 0: 200 m, then ten times as high each.
fn from_height(which: i64) -> i32 {
    let up = 200.0 * pow(10.0, which as f64);
    kosmos::pose(up, 0, if which < 3 { -10.0 } else if which < 5 { -35.0 } else { -89.0 }, 0);
    if !kosmos::start_stone() { return 1; }
    let n = settle(40);
    let c = against_cast(8);
    say(str(up, " m: ", n, " pictures"), c);
    save(str("height", which, ".rgba"));
    if c.far > 5 || c.shape > 20 {
        for g in 8..13 {
            print("  window ", g, " path down to ", phone::word(phone::CONTROL, 320 + g));
            var text: u8[>..] = [];
            for i in 64 { let t = phone::word(phone::CONTROL, 336 + 64 * g + i); if t != 0 { text.append(str(" ", i, ":", t)); } }
            print("   ", text);
        }
        column(); return 1;
    }
    return 0;
}

// From zero, after coming closer without a picture on the way: each `which` is 15 times closer.
fn from_depth(which: i64) -> i32 {
    for i in 12 * which { kosmos::zoom(rays::world.width * 0.5, rays::world.height * 0.6, 0.8, 0, 0, i == 0); kosmos::tick(1.0 / 120); }
    if !kosmos::start_stone() { return 1; }
    let n = settle(150);
    let c = against_cast(8);
    say(str(which, ": middle ", kosmos::tell(5), " m, window ", kosmos::tell(8), ", ", n, " pictures"), c);
    save(str("depth", which, ".rgba"));
    if c.far > 5 { column(); return 1; }
    return 0;
}

// One calm picture to look at: 0 to 9 from the ground: the start, looking left, right, down, into a shadow. 10 and more: 15 times closer each. 50 and more: heights.
fn portrait(which: i64) -> i32 {
    if which < 10 { kosmos::move(0, 0, 0, which * 0.7, if which % 2 == 1 { -0.35 } else { 0.0 }); }
    if which >= 10 && which < 50 { for i in 12 * (which - 10) { kosmos::zoom(rays::world.width * 0.5, rays::world.height * 0.6, 0.8, 0, 0, i == 0); kosmos::tick(1.0 / 120); } }
    if which >= 50 { kosmos::pose(200.0 * pow(10.0, (which - 50) as f64 / 2), 0, if which < 56 { -12.0 } else { -89.0 }, 0); }
    if !kosmos::start_stone() { return 1; }
    let start = phone::now();
    var n = 0;
    while phone::now() - start < 45 && n < 160 { if !one(rays::Share { check: 1024, light: rays::world.room / 48, .. }, n == 0) { return 1; } kosmos::learn(newest(), 0.2); n += 1; }
    let c = against_cast(37);
    say(str(which, ": ", n, " pictures, bright ", kosmos::bright), c);
    save(str("portrait", which, ".rgba"));
    return 0;
}

// The brush: one stroke over the ground in 30 pictures. Is every picture on the way right, and the last one? size: of the brush, in pixels.
fn stroke(name: const u8[:], x: f64, y: f64, to_x: f64, to_y: f64, size: f64, carve: bool) -> i32 {
    let w = rays::world.width as f64; let h = rays::world.height as f64;
    var worst = 0.0; var changed = 0; var guess = 0.0; var most_ms = 0.0;
    for i in 31 {
        let t = i / 30.0;
        let bend = sin(t * 6) * 0.08;
        kosmos::brush(if i == 0 { 0 } else { 1 }, (x + (to_x - x) * t + bend) * w, (y + (to_y - y) * t) * h, size, carve);
        if i == 30 { kosmos::brush(2, 0, 0, 0, carve); }
        kosmos::tick(1.0 / 120);
        if !one(all_rays(), false) { return 1; }
        changed = max(changed, newest().changed);
        if i % 10 == 9 { let c = against_cast(8); worst = max(worst, c.far); guess = max(guess, c.guess); if i == 19 { say(str("  ", name, ", on the way"), c); save(str("way_", name, ".rgba")); } }
    }
    say(str(name, ": strokes ", kosmos::strokes(), " lines ", kosmos::lines(), " file ", kosmos::file_bytes(), " bytes; at most ", changed, " nodes made anew in a picture; worst on the way ", worst, " unseen ", guess, "; at once"), against_cast(8));
    settle_on(60);
    let c = against_cast(4);
    say(str(name, ", after 60 pictures"), c);
    save(str("done_", name, ".rgba"));
    return if c.far > 3 || worst > 6 { 1 } else { 0 };
}
fn settle_on(many: i64) { for i in many { if !one(all_rays(), false) { return; } kosmos::learn(newest(), 0.1); } }
fn carving() -> i32 {
    var wrong: i32 = 0;
    if !kosmos::start_stone() { return 1; }
    kosmos::move(0, 0, 1.5, 0, -0.35);
    settle(200);
    say("before", against_cast(4));
    save("before.rgba");
    let size = rays::world.width as f64 / 9;
    wrong += stroke("carved", 0.25, 0.55, 0.75, 0.75, size, true);
    wrong += stroke("added", 0.3, 0.8, 0.65, 0.45, size * 0.7, false);
    wrong += stroke("carved_again", 0.55, 0.45, 0.45, 0.65, size * 0.5, true);
    // The same from zero: the picture must not depend on how the stone was changed.
    let before = against_cast(4);
    if !kosmos::start_stone() { return 1; }
    settle(120);
    let c = against_cast(4);
    say("the same, everything made anew", c);
    save("anew.rgba");
    return wrong;
}
