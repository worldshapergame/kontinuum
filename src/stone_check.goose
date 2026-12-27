// Stage 1 without a phone: is the endless stone right, at every size? For tests/run.py.
import std;
import math;
import numbers;
import phone;
import rays;
import deep;
import stone;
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
    if phone::begin() { phone::copy_picture(false, phone::TOLD); phone::end(); phone::save(phone::TOLD, rays::world.room as i64 * 4, str(name, ".rgba")); }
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
        deep::forget_trees(); stone::fresh_halves = 3;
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
