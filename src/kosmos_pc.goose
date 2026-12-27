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

var speed: f64 = 1;                         // of the pretend chip, for the replays
fn check(software: bool, only: i32, size: f64) -> i32 {
    var text: u8[>..] = [];
    let fine = floor(size);                 // what stands behind the point is the speed of the chip: 2.65 is size 2 with 65 %
    if size - fine > 0.01 { speed = size - fine; }
    // fine: how large. 1: 128 pixels wide, 2: 256, 3: 384, as much as the phone draws at least, with the memory of the phone.
    let w = &rays::world;
    w.most_width = 128 * max(fine, 1) as! i32; w.most_height = 280 * max(fine, 1) as! i32;
    if !phone::gpu_open() || !kosmos::open_as(true, [1048576, 4194304, 8388608][clamp(fine as i64 - 1, 0, 2)], 16777216) || !kosmos::open_tests() { phone::trouble(text); print(text); return 1; }
    peek = phone::pipe("k_peek");
    var wrong: i32 = 0;
    kosmos::fresh_kosmos();
    if only == 9 { wrong += ready(); }
    if only == 7 { wrong += quick_strokes(); }
    if only >= 2000 { loud = true; wrong += replay((only % 1000) / 100, (only % 100) / 10.0); }
    else if only >= 200 { wrong += replay(only / 100 - 2, (only % 100) / 10.0); }
    if only == 60 { wrong += ten_minutes(10, 1); }
    if only == 61 { wrong += ten_minutes(10, 0.25); }
    if only == 0 { wrong += look_around(); }
    if only >= 10 && only < 20 { wrong += from_height(only - 10); }
    if only >= 20 && only < 60 { wrong += from_depth(only - 20); }
    if only >= 100 && only < 200 { wrong += portrait(only - 100); }
    if only == 3 { wrong += carving(); }
    if only == 1 { wrong += zooming(0.62, 40, 11, 0); }
    if only == 4 { for i in 230 { kosmos::zoom(rays::world.width * 0.5, rays::world.height * 0.6, 0.8, 0, 0, i == 0); kosmos::tick(1.0 / 120); } wrong += zooming(0.62, 40, 5, 0); }
    if only == 2 { wrong += zooming(1.5, 40, 8, 0); }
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
fn zooming(ratio: f64, most: i64, stops: i64, start: f64) -> i32 {
    if start > 0 { kosmos::pose(start, 0, -89.0, 0); }
    if !kosmos::start_stone() { return 1; }
    settle(30);
    var worst = 0.0;
    var last = 0.0;
    for stop in stops {
        for i in 20 {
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
        if c.far > 10 { column(); }
        worst = max(worst, c.far);
        if far == last { break; }
        last = far;
    }
    print("worst: ", worst);
    return if worst > 10 { 1 } else { 0 };                  // very flat views along a slope: 6 % there also when everything is made anew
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

// Ten minutes of play, picture by picture, with the prices of the phone: looking around, walking, zooming in for ten seconds, carving there, zooming out to space, turning there, the way home,
// walking. The same every minute, always on the same kosmos. After four minutes the pretend phone is hot and has 80 % of its speed, after seven minutes 65 %. Does it stay in time, does the
// memory last, does the picture stay right, how large does the file get?
// `part`: how much of each movement, for a quicker look. By far wrong is measured in the middle of the movements; at the end of the zoom out to space it is a third for a moment.
fn ten_minutes(minutes: i64, part: f64) -> i32 {
    hold::for_light = kosmos::FOR_LIGHT;
    if !kosmos::start_stone() { return 1; }
    rays::set_size(hold::least_size());
    let ways: i64[9] = [0, 2, 4, 0, 6, 5, 1, 9, 3];
    let seconds: f64[9] = [6, 8, 10, 4, 3, 14, 5, 5, 5];
    var h = hold::Hold { .. };
    var cost: f64[56] = [0; 56]; var pixels: f64[8] = [0; 8]; var rooms: f64[8] = [0; 8];
    var k = 0; var wrong: i32 = 0;
    let begun = phone::now();
    for minute in minutes {
        var sums: f64[>..] = []; var late = 0; var missed = 0; var behind = 0.0; var fine = 0.0; var width = 0.0; var far = 0.0; var worst = 0.0; var most_used = 0.0; var deep = 1e300; var high = 0.0;
        let clock = if minute < 4 { 1.0 } else if minute < 7 { 0.8 } else { 0.65 };
        for s in 9 {
            if ways[s] == 9 { kosmos::home(); }
            let many = (seconds[s] * 120 * part) as i64;
            var part_late = 0; var part_most = 0.0; var edits = 0; let part_missed = missed;
            for i in many {
                if k >= 4 { let n = (k - 3) & 7; hold::learned(h, cost[n * 7..n * 7 + 7], kosmos::for_hold(kosmos::told_of(rays::world.turn - 3)), pixels[n], rooms[n]); }
                let share = hold::choose(h);
                if ways[s] == 9 { kosmos::tick(1.0 / 120); } else { act(ways[s], if ways[s] == 6 { i * 180 / max(many - 40, 1) } else { i }); }
                if !one(share, k == 0) { return 1; }
                let t = newest(); let n = rays::world.pixels as f64;
                kosmos::learn(t, 1.0 / 120);
                let ms = kosmos::on_phone(t, share.wishes, n);
                var sum = 0.0;
                for x, j in ms { cost[(k & 7) * 7 + j] = x / clock; sum += x / clock; }
                edits = max(edits, t.changed);
                pixels[k & 7] = n; rooms[k & 7] = if share.room > 0 { share.room } else { 1e9 };
                if sum > 11 && k > 4 { print("   slow: way ", ways[s], " picture ", i, " ", sum, " parts ", ms, " rays ", t.count.rays, " load ", t.count.load, " searched ", t.searched, " wishes ", t.count.wishes, " may ", share.wishes, " copied ", t.copied, " edits ", t.changed, " phase ", kosmos::memory.phase, " middle ", kosmos::tell(5)); }
                if k > 4 { sums.push(sum); if sum > 8.333 { late += 1; part_late += 1; } part_most = max(part_most, sum); behind = max(behind + sum - 8.333, 0); if behind > 8.333 { missed += 1; behind = 0; } }
                fine += h.fine; width += rays::world.width; most_used = max(most_used, hold::used()); deep = min(deep, kosmos::tell(5)); high = max(high, kosmos::tell(10));
                k += 1;
            }
            let c = against_cast(16); far += c.far; if c.far > worst { worst = c.far; }
            print("  way ", ways[s], ": late ", 100.0 * part_late / many, " % slowest ", part_most, " missed ", missed - part_missed, " made anew ", edits, " far ", c.far, " memory ", 100 * hold::used(), " phase ", kosmos::memory.phase, " voxel ", h.fine, " width ", rays::world.width, " now at ", kosmos::tell(5));
        }
        let n = max(sums.len, 1) as f64;
        var text: u8[>..] = [];
        text.append(str("minute ", minute + 1, " of play:"));
        let v = [clock, n, numbers::middle(sums), numbers::at_share(sums, 0.99), numbers::at_share(sums, 1), 100 * late / n, missed, width / n, fine / n, far / 9, worst, 100 * most_used];
        let t: const u8[:][12] = [" speed of the chip ", " pictures ", " ms ", " 99 of 100 below ", " slowest ", " late % ", " missed ", " width ", " voxel ", " | by far from the exact ray while moving % ", " worst ", " | memory % "];
        for x, j in v { text.append(t[j]); numbers::put(text, x, 2); }
        text.append(str(" halves changed ", kosmos::memory.turns, " | from ", deep, " m to ", high, " m, strokes ", kosmos::strokes(), " file ", kosmos::file_bytes(), " bytes | here ", (phone::now() - begun) as i64, " s"));
        print(text);
        if 100 * late / n > 8 || missed > n / 1000 || far / 9 > 10 || worst > 45 { wrong = 1; }
    }
    return wrong;
}

// How long is it from nothing to a good picture? The game never shows a loading screen.
fn ready() -> i32 {
    if !kosmos::start_stone() { return 1; }
    kosmos::move(0, 0, 1.5, 0, -0.35);
    var wrong: i32 = 1;
    for i in 60 {
        if !one(all_rays(), i == 0) { return 1; }
        kosmos::learn(newest(), 0.1);
        if i % 10 == 9 { let c = against_cast(8); say(str("after ", i + 1, " pictures"), c); if i == 39 && c.far < 1.5 && c.lit > 90 { wrong = 0; } }
    }
    save("ready.rgba");
    return wrong;
}

// Quick strokes, a few pictures long, as a finger really makes them: the line grows far from one picture to the next. Then from above, when all stone is made: is there a slot in them?
fn quick_strokes() -> i32 {
    if !kosmos::start_stone() { return 1; }
    kosmos::move(0, 0, 0.5, 0, -0.35);
    let w = rays::world.width as f64; let h = rays::world.height as f64;
    settle(40);
    var wrong: i32 = 0;
    for n in 3 {
        let pictures = [11, 4, 6][n];
        for i in pictures + 2 { let u = min(i as f64 / pictures, 1); kosmos::brush(if i == 0 { 0 } else if i > pictures { 2 } else { 1 }, (0.25 + 0.45 * u) * w, ([0.62, 0.8, 0.5][n] + 0.05 * u) * h, 0.13 * w, n == 1); kosmos::tick(0.01); if !one(all_rays(), false) { return 1; } }
        settle_on(20);
    }
    save("quick0.rgba");
    kosmos::move(0, 1.0, 2.0, 0, -0.55);
    for i in 12 { settle_on(20); if newest().count.missing < 30 { break; } }
    let c = against_cast(4);
    say("quick strokes from above", c);
    save("quick1.rgba");
    if c.far > 0.25 || c.shape > 1 { wrong += 1; }
    return wrong;
}

// The game as on the phone: `hold` decides how much each picture may do, and the prices of the phone say how long that would take. Is the picture good while it moves, and is it in time?
// Tenths of a second. 200: looking around, 300: turning fast, 400: walking 5 m/s, 500: 0.9 m/s, 600: coming closer with two fingers, 5.6 times in half a second, then a quarter of a second to set them down anew, 700: going away as fast, 800: a stroke of the brush, 900: standing still.
let NAMES: const u8[:][8] = ["looking around", "turning fast", "walking fast", "walking slowly", "zoom in", "zoom out", "carving", "standing still"];
fn act(way: i64, i: i64) {                  // what the fingers do before picture i
    let t = i / 120.0; let dt = 1.0 / 120;
    let w = rays::world.width as f64; let h = rays::world.height as f64;
    let deg = PI / 180;
    if way == 0 { kosmos::move(cos(t * 0.9) * 0.45 * dt, 0, 0, 10 * cos(t * 0.5) * dt * deg, 1.48 * cos(t * 0.37) * dt * deg); }
    if way == 1 { kosmos::move(0, 0, 0, 90 * dt * deg * (if (t * 0.75) % 2 < 1 { 1.0 } else { -1.0 }), 0); }
    if way == 2 { kosmos::move(0, 5 * dt, 0, 4.8 * cos(t * 0.6) * dt * deg, 2.4 * cos(t * 0.8) * dt * deg); }
    if way == 3 { kosmos::move(0, 0.9 * dt, 0, 0, 0); }
    if (way == 4 || way == 5) && i % 90 < 60 { kosmos::zoom(w * 0.5, h * 0.6, pow(1000.0, (if way == 4 { -0.5 } else { 0.5 }) * dt), 0, 0, i == 0); }
    if way == 6 {
        let u = min(t / 1.5, 1);
        if i <= 180 { kosmos::brush(if i == 0 { 0 } else { 1 }, (0.25 + 0.5 * u + 0.08 * sin(u * 9)) * w, (0.8 - 0.3 * u) * h, w / 9, true); }
        if i == 180 { kosmos::brush(2, 0, 0, 0, true); }
    }
    kosmos::tick(dt);
}
fn picture_now(to: f64[>..]&) {             // how bright each pixel is, 0 to 255
    if phone::begin() { phone::copy_picture(false, phone::TOLD); phone::end(); }
    let all = rays::world.width as i64; let row = rays::world.most_width as i64;
    to.clear();
    for y in rays::world.height as i64 { for x in all { let c = phone::word(phone::TOLD, y * row + x); to.push(0.3 * (c & 255) + 0.59 * (c >> 8 & 255) + 0.11 * (c >> 16 & 255)); } }
}
struct Seen { visible: f64, blotches: f64, small: f64, middle: f64 }
// Per cent: pixels that nobody would find in the right picture, there or beside there; patches of 8 x 8 and 4 x 4 pixels that are too bright or too dark; and how far off the mean is.
fn differ(a: const f64[:], b: const f64[:]) -> Seen {
    let w = rays::world.width as i64; let h = rays::world.height as i64;
    var s = Seen { 0, 0, 0, 0 };
    for y in h { for x in w {
        let v = a[y * w + x];
        var off = 999.0;
        for dy in 3 { for dx in 3 { off = min(off, abs(b[clamp(y + dy - 1, 0, h - 1) * w + clamp(x + dx - 1, 0, w - 1)] - v)); } }
        if off > 12 { s.visible += 1; }
        s.middle += v - b[y * w + x];
    } }
    for size in 2 {
        let n = 8 >> size;
        for ty in h / n { for tx in w / n {
            var sum = 0.0;
            for y in n { for x in n { let i = (ty * n + y) * w + tx * n + x; sum += a[i] - b[i]; } }
            if size == 0 && abs(sum) > 8 * n * n { s.blotches += n * n; }
            if size == 1 && abs(sum) > 16 * n * n { s.small += n * n; }
        } }
    }
    let all = 100.0 / (w * h);
    return Seen { s.visible * all, s.blotches * all, s.small * all, s.middle * all / 100 };
}
var loud: bool = false;
fn replay(way: i64, seconds: f64) -> i32 {
    hold::for_light = kosmos::FOR_LIGHT;
    if !kosmos::start_stone() { return 1; }
    if way == 4 || way == 6 { kosmos::move(0, 0, 1.5, 0, -0.35); }
    if way == 5 { for i in 240 { kosmos::zoom(rays::world.width * 0.5, rays::world.height * 0.6, pow(1000.0, -0.5 / 120), 0, 0, i == 0); kosmos::tick(1.0 / 120); } kosmos::start_stone(); }
    rays::set_size(hold::least_size());
    if way != 7 { for i in 60 { if !one(rays::Share { check: 1024, wishes: rays::world.room / 20, light: rays::world.room / 40, .. }, i == 0) { return 1; } kosmos::learn(newest(), 0.1); } }
    var h = hold::Hold { .. };
    var cost: f64[>..] = []; var pixels: f64[>..] = []; var told: kosmos::Told[>..] = []; var rooms: f64[>..] = []; var sums: f64[>..] = [];
    var kinds: f64[10] = [0; 10]; var parts: f64[7] = [0; 7]; var here: f64[9] = [0; 9];
    var late = 0.0; var behind = 0.0; var missed = 0.0; var fine = 0.0; var width = 0.0; var rays_ = 0.0; var bounces = 0.0; var nodes = 0.0; var asked = 0.0; var least = 1.0;
    let many = (seconds * 120) as i64 + 1;
    let warm = if speed < 1 && way != 7 { 360 } else { 0 };          // a hot chip has been hot for a while: three seconds of looking around first, until `hold` has found its size
    for j in warm + many {
        let i = j - warm;
        if told.len >= 4 { let n = told.len - 3; hold::learned(h, cost[n * 7..n * 7 + 7], kosmos::for_hold(told[n]), pixels[n], rooms[n]); }
        let s = hold::choose(h);
        if i < 0 { act(0, j); } else { act(way, i); }
        if !one(s, i == 0 && way == 7) { return 1; }
        let t = newest(); let n = rays::world.pixels as f64;
        kosmos::learn(t, 1.0 / 120);
        let ms = kosmos::on_phone(t, s.wishes, n);
        var sum = 0.0;
        for x, j in ms { sum += x / speed; cost.push(x / speed); if i > 3 { parts[j] += x / speed; } }
        if loud && i > 3 && sum > 8.0 { print("   late ", i, ": ", sum, " parts ", ms, " holes ", t.count.holes, " poor ", t.count.poor, " rays ", t.count.rays, " load ", t.count.load, " suns ", t.count.suns, " searched ", t.searched, " bounces ", t.bounces, " wishes ", t.count.wishes, " may ", s.wishes, " room ", s.room, " light ", s.light, " ray ms ", h.ray, " edits ", t.changed); }
        told.push(t); pixels.push(n); rooms.push(if s.room > 0 { s.room } else { 1e9 });
        { let c = t.count; let all = [c.holes, c.poor, c.cracks, c.fills, c.checks, c.suns, c.scouts, c.lent, c.missing, t.searched]; if i >= 0 { for x, j in all { kinds[j] += 100 * x / n; } } }
        if i >= 0 { for j in 9 { here[j] += phone::ms(j as! i32); } }
        if i > 3 { sums.push(sum); if sum > 8.333 { late += 1; } behind = max(behind + sum - 8.333, 0); if behind > 8.333 { missed += 1; behind = 0; } fine += h.fine; width += rays::world.width; rays_ += t.count.rays / n; bounces += t.bounces; nodes += min(t.count.wishes as f64, s.wishes); asked += t.count.wishes; least = min(least, s.holes / 65536.0); }
    }
    let k = max(many - 4, 1) as f64;
    var a: f64[>..] = []; var b: f64[>..] = [];
    picture_now(a);
    save(str("replay", way, "_", rays::world.width, "_new.rgba"));
    let used = hold::used(); let eye = kosmos::bright;
    // The hand stops. How long until the picture is clean again? Its size stays, or it could not be compared.
    let stops: i64[4] = [6, 12, 30, 60];
    var after: f64[>..] = [];
    for j in 60 {
        { let n = told.len - 3; hold::learned(h, cost[n * 7..n * 7 + 7], kosmos::for_hold(told[n]), pixels[n], rooms[n]); }
        h.calm = 0; h.since = 0;
        let s = hold::choose(h);
        if !one(s, false) { return 1; }
        let t = newest(); let n = rays::world.pixels as f64;
        kosmos::learn(t, 1.0 / 120); kosmos::bright = eye;
        for x in kosmos::on_phone(t, s.wishes, n) { cost.push(x / speed); }
        told.push(t); pixels.push(n); rooms.push(if s.room > 0 { s.room } else { 1e9 });
        for stop in stops { if j + 1 == stop { var c: f64[>..] = []; picture_now(c); for x in c { after.push(x); } } }
    }
    for i in 40 { if !one(rays::Share { light: rays::world.room / 16, .. }, true) { return 1; } kosmos::bright = eye; }
    picture_now(b);
    save(str("replay", way, "_", rays::world.width, "_right.rgba"));
    let d = differ(a[..], b[..]);
    var clean: f64[4] = [0; 4];
    for j in 4 { clean[j] = differ(after[j * b.len..(j + 1) * b.len], b[..]).visible; }
    var text: u8[>..] = [];
    text.append(NAMES[way]);
    let v = [seconds, numbers::middle(sums), numbers::at_share(sums, 0.99), 100 * late / k, 100 * missed / k, width / k, fine / k, 100 * rays_ / k, bounces / k, nodes / k, asked / k, 100 * used, 100 * least, d.visible, d.blotches, d.small, d.middle];
    let t: const u8[:][17] = [" ", " s: ms ", " slowest ", " late % ", " missed % ", " | width ", " voxel ", " rays % ", " bounces ", " nodes ", " of ", " memory % ", " holes done, least % ", " | VISIBLY WRONG % ", " BLOTCHES ", " SMALL ", " brighter by "];
    for x, j in v { text.append(t[j]); numbers::put(text, x, 2); }
    text.append(str(" | turns ", kosmos::memory.turns, "\n    ms on the phone:"));
    for x in parts { text.append(" "); numbers::put(text, x / k, 2); }
    let names: const u8[:][10] = [" | % of the pixels: holes ", " coarse ", " cracks ", " filled ", " checks ", " light rays ", " ahead ", " borrowed ", " missing ", " searched "];
    for x, j in kinds { text.append(names[j]); numbers::put(text, x / many, 2); }
    text.append("\n    visibly wrong % so many pictures after the hand stopped:");
    for x, j in clean { text.append(str(" ", stops[j], ": ")); numbers::put(text, x, 2); }
    text.append(", here:");
    for x in here { text.append(" "); numbers::put(text, x / many, 2); }
    print(text);
    return if missed > 0 || late / k > 0.08 { 1 } else { 0 };       // one picture is always ready before it is shown: a late one is only missed when the time that was saved up is gone, too
}
