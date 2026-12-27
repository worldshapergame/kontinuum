// Stage 1 without a phone: is the endless stone right, at every size? For tests/run.py.
import std;
import math;
import numbers;
import phone;
import rays;
import deep;
import stone;
import hold;
import kosmos;
namespace stone_check;

let AT = rays::Vec { 0.3, 0.8, 0.52 };
struct Way { up: rays::Vec, side: rays::Vec, ahead: rays::Vec }
fn way_here() -> Way { let up = deep::up(); let side = rays::unit(rays::cross(rays::Vec { 0, 0, 1 }, up)); return Way { up, side, rays::cross(up, side) }; }

fn aim(w: const Way&, pitch: f64, yaw: f64) -> bool {
    let a = pitch * PI / 180; let y = yaw * PI / 180;
    let forward = w.ahead * cos(y) + w.side * sin(y);
    let right = w.side * cos(y) - w.ahead * sin(y);
    let z = forward * cos(a) + w.up * sin(a);
    return stone::aim(right, rays::cross(right, z), z);
}
// Looks until no stone is missing.
fn build(w: const Way&, pitch: f64, yaw: f64) -> i64 {
    var fresh = true;
    for round in 400 {
        if !aim(w, pitch, yaw) || !phone::begin() { return -1; }
        stone::picture(rays::Share { check: 6000, .. }, stone::Extra { .. }, fresh, false);
        if !phone::end() { return -1; }
        let t = stone::told(rays::world.turn - 1);
        if t.count.missing == 0 && fresh && round > 0 { return round; }
        fresh = t.count.missing == 0;
    }
    return 400;
}
struct Match { shape: f64, light: f64, seen: f64, small: f64, sky: f64, guess: f64, grey: f64 }
fn compared() -> Match {
    for i: i64 in 0..64 { phone::set_word(phone::TOLD, i, 0); }
    let w = &rays::world;
    let nothing = Match { 100, 100, 100, 100, 100, 100, 100 };
    if !phone::begin() { return nothing; }
    var p = stone::push();
    let newest = w.places[1 - w.slot];
    p.at_now = 2 * w.room;
    stone::every(stone::pipes.zero, p); phone::then();
    p.at_before = p.at_now; p.at_now = newest;
    stone::every(stone::pipes.compare, p);
    if !phone::end() { return nothing; }
    let n = w.pixels / 100.0; let t = phone::TOLD;
    return Match { phone::word(t, 18) / n, phone::word(t, 19) / n, phone::word(t, 25) / n, phone::word(t, 31) * 16 / n, phone::word(t, 22) / n, phone::word(t, 21) / n, phone::word(t, 20) / n / 100 };
}
fn save(name: const u8[:]) {
    var words: u32[256] = [0; 256];          // the numbers of the last pictures lie in the way
    for i: i64 in 0..256 { words[i] = phone::word(phone::TOLD, 512 + i); }
    if phone::begin() { phone::copy_picture(false, phone::TOLD); phone::end(); phone::save(phone::TOLD, rays::world.room as i64 * 4, str(name, ".rgba")); }
    for i: i64 in 0..256 { phone::set_word(phone::TOLD, 512 + i, words[i]); }
}

fn run(software: bool, only: i32, fine: f64) -> i32 {
    var text: u8[>..] = [];
    if !phone::gpu_open() || !stone::open(software) { phone::trouble(text); print(text); return 1; }
    phone::gpu_about(text); print(text);
    var wrong: i32 = 0;
    deep::begin_again();
    let u = rays::unit(AT) * rays::RADIUS;
    deep::eye_put(u.x, u.y, u.z);
    deep::eye_up(1.7 * deep::UNIT, 0);
    let highs: f64[6] = [1.7, 0.02, 0.0001, 200, 30000, 3000000];
    let pitches: f64[6] = [-6, -20, -40, -20, -40, -80];
    for h, i in highs {
        if only >= 0 && only != i { continue; }
        deep::eye_up(h * deep::UNIT, 0);
        deep::forget_trees(); stone::fresh_halves = 1;
        let w = way_here();
        let start = phone::now();
        let rounds = build(w, pitches[i], 0);
        for more in 80 { if aim(w, pitches[i], 0) && phone::begin() { stone::picture(rays::Share { check: 1000, .. }, stone::Extra { bounces: 65536, .. }, false, false); phone::end(); } }
        let t = stone::told(rays::world.turn - 1);
        save(str("stone", i));
        let m = compared();
        text.clear();
        text.append(str(h, " m: rounds ", rounds, " nodes ", t.used[0], " bands ", stone::bands, " first ", deep::first_band(), " clear 2^")); numbers::put(text, deep::log_clear(), 2);
        text.append(str(" free ", t.sun_free_from, " | wrong %: shape "));
        numbers::put(text, m.shape, 2); text.append(" light "); numbers::put(text, m.light, 2); text.append(" seen "); numbers::put(text, m.seen, 2); text.append(" small "); numbers::put(text, m.small, 2);
        text.append(" sky "); numbers::put(text, m.sky, 2); text.append(" guess "); numbers::put(text, m.guess, 2); text.append(" s "); numbers::put(text, phone::now() - start, 1);
        print(text);
    }
    text.clear(); phone::trouble(text);
    if text.len > 0 { print("WRONG: ", text); wrong += 1; }
    phone::gpu_close();
    return wrong;
}

// ── Playing ─────────────────────────────────────────────────────────────────────────────
// A made-up hand plays for some seconds, and the clock is that of the owner's phone (stone::on_phone): is there time for it, and is the picture clean?

// Is the newest picture right? The stone that it lacks is made first.
fn judged() -> Match {
    let w = &rays::world;
    var p = stone::push();
    p.at_now = 2 * w.room; p.wishes = 1048576; p.lead_x = -1; p.lead_y = -1;
    for round in 60 {
        if !phone::begin() { break; }
        stone::every(stone::pipes.zero_ask, p); phone::then();
        p.flags = 4; stone::run(stone::pipes.plan, p, 1, 1); phone::then();
        stone::run_counted(stone::pipes.make, p, phone::CONTROL, stone::AT_MAKE); phone::then();
        if !phone::end() { break; }
        if stone::told(w.turn).count.wishes == 0 { break; }
    }
    return compared();
}
let SCENES: i32 = 15;
fn scene(kind: i32) -> const u8[:] {
    let names: const u8[:][15] = ["standing still", "looking around", "jogging", "sprinting", "zooming in", "zooming out", "in and out again", "carving", "adding", "carving a grain, 2^-90", "flying home", "everything in turn", "looking at the sun", "walking through a hole", "a stroke, and then nothing"];
    return names[kind];
}
// What the hand does after t seconds.
fn played(kind: i32, t: f64) -> kosmos::Hands {
    var h = kosmos::Hands { .. };
    let wave = sin(PI * t / 1.25);
    if kind == 1 { h.turn_x = 1.6 / 120; }
    if kind == 2 { h.y = 0.62; h.turn_x = 0.004 * wave; }
    if kind == 3 { h.y = if t % 6 < 3 { 1.0 } else { 0.85 }; h.turn_x = 0.004 * wave; }
    if kind == 4 { h.closer = true; }
    if kind == 5 { h.farther = true; }
    if kind == 6 { if t % 8 < 4 { h.closer = true; } else { h.farther = true; } }
    if kind == 7 || kind == 8 || kind == 9 || kind == 13 {
        h.tool = if kind == 8 { kosmos::ADD } else { kosmos::CARVE };
        if t < 0.3 { h.turn_y = -0.012; }
        else if t % 1.5 < 1.1 { h.touch = 1 + (t / 1.5) as i64; h.touch_x = 0.5 + 0.3 * sin(t * 2.3); h.touch_y = 0.55 + 0.25 * cos(t * 1.7); }
        if kind == 13 && t > 4 { h.touch = 0; h.y = 0.5; }
    }
    if kind == 14 { h.tool = kosmos::CARVE; if t > 0.1 && t < 0.6 { h.touch = 1; h.touch_x = 0.35 + 0.5 * (t - 0.1); h.touch_y = 0.6 - 0.1 * (t - 0.1); } }
    if kind == 10 { h.homes = if t > 0.2 { 1 } else { 0 }; }
    if kind == 11 {
        let u = t % 60;
        if u < 4 { h.y = 0.7; } else if u < 7 { h.turn_x = 0.012; } else if u < 15 { h.closer = true; } else if u < 19 { h.tool = kosmos::CARVE; h.touch = 1 + (t / 1.5) as i64; h.touch_x = 0.5 + 0.2 * sin(t * 3); h.touch_y = 0.5 + 0.2 * cos(t * 2); }
        else if u < 40 { h.farther = true; } else if u < 44 { h.turn_x = 0.01; } else if u < 50 { h.homes = 1 + (t / 60) as i64; } else if u < 58 { h.y = 1.0; }
        if u >= 44 || t > 60 { h.homes = (t / 60 + (if u >= 44 { 1.0 } else { 0.0 })) as i64; }
    }
    return h;
}
var tells: bool = false;
fn lost(when: const u8[:], i: i64) {
    let b = if stone::half == 0 { phone::NODES } else { stone::NODES_2 };
    let used = stone::told(rays::world.turn - 1).used[stone::half];
    var n = 0; var first = 0;
    for k in used { let z = phone::word(b, k * 4 + 2); if z == 1 || z == 3 { n += 1; if first == 0 { first = k; } } }
    print("   ", when, " ", i, " waiting ", n, " first ", first, " of ", used, " asked now ", phone::word(phone::CONTROL, 3), " ", stone::told(rays::world.turn - 1).count.wishes);
}
fn play(software: bool, kind: i32, seconds: f64, clock: f64) -> i32 {
    let began = phone::now(); tells = clock == 2;
    var text: u8[>..] = [];
    stone::scarce = true;
    if !phone::gpu_open() || !stone::open(software) { phone::trouble(text); print(text); return 1; }
    deep::begin_again();
    kosmos::begin_new();
    if kind == 9 || kind == 10 { for k in 4000 { if deep::log_clear() < -90 { break; } let c = deep::log_clear(); deep::eye_keep(c - 0.7, c - 0.6); } kosmos::here = false; kosmos::pitch = -0.6; kosmos::measure(); }
    if kind == 12 { let s = deep::to_mark(deep::SUN); let u = deep::up(); let z = rays::dot(s, u); kosmos::flat = rays::unit(s - u * z); kosmos::pitch = asin(z) - 0.1; }
    kosmos::calm(); kosmos::turn_up(); kosmos::pictures = 0;
    hold::as_before(); rays::set_size(hold::least_size());
    let w = way_here();
    var h = hold::Hold { .. };
    var cost: f64[>..] = []; var pixels: f64[>..] = []; var rooms: f64[>..] = []; var sums: f64[>..] = [];
    var speed = if clock > 0 && clock != 2 { clock } else { 1.0 };
    var late = 0.0; var width = 0.0; var fine = 0.0; var asked = 0.0; var missing = 0.0; var cpu = 0.0; var cpu_all = 0.0; var worst_at = 0; var worst = 0.0;
    var parts: f64[9] = [0; 9];
    var clean = Match { 0, 0, 0, 0, 0, 0, 0 }; var dirty = 0.0; var judges = 0.0;
    let many = (seconds * 120) as i64;
    let every = max(many / 3, 1);
    // First the stone here is made, as the game does it while it opens
    for k in (if clock == 5 { 1 } else if software { 200 } else { 70 }) { if !kosmos::aim() || !phone::begin() { return 1; } stone::picture(rays::Share { check: 3000, .. }, stone::Extra { bounces: 20000, .. }, k == 0, false); phone::end(); if tells && (k < 12 || k % 20 == 0) { lost("making", k); } if k > 20 && stone::told(rays::world.turn - 1).count.wishes == 0 { break; } }
    for i in many {
        let turn = rays::world.turn - 3;
        if i >= 3 { let seen = stone::told(turn); stone::tend(seen); let n = (i - 3) * 9; let s7 = stone::seven(cost[n..n + 9]); hold::learned(h, s7[..], stone::count_of(seen), pixels[i - 3], rooms[i - 3]); }
        let begun = phone::now();
        let hands = played(kind, i / 120.0);
        kosmos::step(hands, 1.0 / 120);
        var extra = stone::Extra { .. };
        let share = stone::share(h, extra);
        if !kosmos::aim() || !phone::begin() { print("  it stopped after ", i, " pictures"); break; }
        kosmos::ask(extra);
        let took = phone::now() - begun; cpu = max(cpu, if i > 5 { took } else { 0.0 }); cpu_all += took;
        stone::picture(share, extra, false, false);
        if !phone::end() { print("  it stopped after ", i, " pictures"); break; }
        kosmos::pictures += 1; if tells && i < 6 { lost("picture", i); }
        let t = stone::told(rays::world.turn - 1);
        let n = rays::world.pixels as f64;
        let one = stone::on_phone(t, share.wishes, n);
        var sum = 0.0;
        for x, j in one { sum += x / speed; cost.push(x / speed); parts[j] += x / speed; }
        pixels.push(n); rooms.push(if share.room > 0 { share.room } else { 1000000000.0 });
        if clock == 0 { let busy = sum / 8.333; if busy < 0.75 { speed = max(speed * 0.98, 0.35); } else if busy > 0.9 { speed = min(speed * 1.08, 1); } }
        if i > 3 { sums.push(sum); if sum > 8.333 { late += 1; } if sum > worst { worst = sum; worst_at = i as! i32; } }
        width += rays::world.width; fine += h.fine; asked += t.count.wishes; missing += 100.0 * t.count.missing / max(t.count.rays, 1);
        if tells && i % 20 == 0 { var l: u8[>..] = []; l.append(str(i, ": fine ")); numbers::put(l, h.fine, 2); l.append(str(" wishes ", t.count.wishes, " of ", share.wishes, " asked ", h.asked as i64, " node ")); numbers::put(l, h.node * 1000, 2); l.append(str(" missing ", t.count.missing, " rays ", t.count.rays, " holes ", t.count.holes, " poor ", t.count.poor, " suns ", t.count.suns, " scouts ", t.count.scouts, " finer ", extra.finer, " room ", share.room, " ray us ", h.ray * 1000, " full ")); numbers::put(l, hold::full, 2); l.append(" ms "); numbers::put(l, sum, 2); l.append(" took "); numbers::put(l, phone::now() - began, 1); print(l); }
        if i % every == every - 1 {
            if tells { lost("before judging", i); }
            let m = judged(); judges += 1;
            if tells { lost("judged", i); }
            clean.shape += m.shape; clean.light += m.light; clean.seen += m.seen; clean.small += m.small; clean.guess += m.guess; dirty = max(dirty, m.seen); clean.sky = m.sky;
            if i / every < 5 { save(str("play", kind, "_", i / every)); }
        }
    }
    let k = max(sums.len, 1) as f64; let j = max(judges, 1);
    text.append(str(scene(kind), ", ")); numbers::put(text, seconds, 0); text.append(" s: ms "); numbers::put(text, numbers::middle(sums), 2); text.append(", slowest of 100 "); numbers::put(text, numbers::at_share(sums, 0.99), 2); text.append(", late % "); numbers::put(text, 100 * late / k, 2);
    text.append(str(" (worst ")); numbers::put(text, worst, 1); text.append(str(" at ", worst_at, ") | width ")); numbers::put(text, 400 * width / k / rays::world.most_width, 0); text.append(" voxel "); numbers::put(text, fine / k, 2); text.append(" nodes "); numbers::put(text, asked / k, 0);
    text.append(" missing % "); numbers::put(text, missing / k, 1); text.append(str(" | memories changed ", stone::flips, ", full % ")); numbers::put(text, 100 * hold::full, 0);
    text.append(" | cpu ms "); numbers::put(text, 1000 * cpu_all / k, 3); text.append(" at most "); numbers::put(text, 1000 * cpu, 2);
    text.append("\n   wrong %: shape "); numbers::put(text, clean.shape / j, 2); text.append(" light "); numbers::put(text, clean.light / j, 2); text.append(" SEEN "); numbers::put(text, clean.seen / j, 2); text.append(" at most "); numbers::put(text, dirty, 2); text.append(" small blotches "); numbers::put(text, clean.small / j, 2); text.append(" not there "); numbers::put(text, clean.guess / j, 2); text.append(" sky "); numbers::put(text, clean.sky, 1);
    text.append("\n   parts ms:"); for x in parts { text.append(" "); numbers::put(text, x / k, 2); }
    text.append(str("\n   clear 2^")); numbers::put(text, deep::log_clear(), 2); text.append(" lowest 2^"); numbers::put(text, kosmos::lowest, 1); text.append(" farthest 2^"); numbers::put(text, kosmos::farthest, 1); text.append(str(", first band ", deep::first_band(), ", strokes ", deep::strokes() - 1, " points ", deep::points() - 1, ", here ", if kosmos::here { 1 } else { 0 }, ", pitch ")); numbers::put(text, kosmos::pitch, 2);
    if tells {
        var states: i64[8] = [0; 8];
        let b = if stone::half == 0 { phone::NODES } else { stone::NODES_2 };
        let used = stone::told(rays::world.turn - 1).used[stone::half];
        for i in used { let z = phone::word(b, i * 4 + 2) as i64; states[if z < 7 { z } else { 7 }] += 1; }
        // which windows do the lost ones belong to, and how deep?
        for r in 128 {
            if phone::word(b, r * 4 + 2) < 128 { continue; }
            var level: i64[>..] = [r]; var line: u8[>..] = [];
            for depth in 13 {
                var next: i64[>..] = []; var lost = 0; var made = 0;
                for n in level {
                    let z = phone::word(b, n * 4 + 2) as i64;
                    if z == 1 || z == 3 { lost += 1; }
                    if z >= 2 { made += 1; }
                    if z >= 128 { let x = phone::word(b, n * 4); let y = phone::word(b, n * 4 + 1); var c = 0; for k in 32 { if (x >> k & 1) != 0 { c += 1; } if (y >> k & 1) != 0 { c += 1; } } for k in c { next.push(z + k); } }
                }
                line.append(str(" | ", level.len, ": ", made, " lost ", lost));
                level = copy(next);
                if level.len == 0 { break; }
            }
            print("   window ", r, line);
        }
        text.append(str("\n   states ", states[0], " ", states[1], " ", states[2], " ", states[3], " ", states[4], " ", states[5], " ", states[6], " ", states[7]));
    }
    phone::trouble(text);
    print(text);
    phone::gpu_close();
    return 0;
}
