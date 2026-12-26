// Stage 1 without a phone: the endless stone on a computer, without a window. For tests/run.py; its speed says nothing about a phone.
import std;
import math;
import phone;
import rays;
import hold;
import far;
import numbers;
import kosmos;
namespace kosmos_pc;

let debug = true;
// One picture. Gives back its numbers.
fn one(share: rays::Share, fresh: bool) -> rays::Count {
    kosmos::aim();
    if !phone::begin() { return rays::Count { .. }; }
    kosmos::picture(share, fresh);
    phone::end();
    return rays::count_of(rays::world.turn - 1);
}
// Looks until next to nothing is missing: the yardstick. How many pictures it took.
fn settle_down(most: i64) -> i64 {
    for i in most {
        let c = one(rays::Share { .. }, i == 0);
        if debug { print("    ", i, ": ", c, " nodes ", phone::word(phone::CONTROL, 0), " made ", phone::word(phone::CONTROL, 16)); }
        if i > 2 && c.missing <= rays::few() { one(rays::Share { .. }, true); return i + 2; }
    }
    return -1;
}
fn save(name: const u8[:]) {
    if phone::begin() { phone::copy_picture(false, phone::TOLD); phone::end(); }
    phone::save(phone::TOLD, rays::world.room as i64 * 4, str(name, ".rgba"));
}

// The newest picture against the exact rule on the processor, pixel by pixel for a part of the pixels: per cent where the stone is not where it should be.
fn against_rule(step: i32) -> f64, f64 {
    let w = &rays::world;
    var p = rays::push(w.eye, w.eye);
    p.at_now = w.places[1 - w.slot]; p.lead_x = step;
    guard phone::begin() else { return 100, 100; }
    phone::run(kosmos::pipes.peek, p, (w.width / step + 8) / 8, (w.height / step + 8) / 8);
    guard phone::end() else { return 100, 100; }
    let across = (w.width + step - 1) / step;
    var wrong = 0.0; var many = 0.0; var sky = 0.0;
    let half = step / 2;
    for y in w.height / step { for x in w.width / step {
        let at = 1024 + 2 * (y * across + x);
        let deep = rays::float_of(phone::word(phone::TOLD, at)); let look = phone::word(phone::TOLD, at + 1);
        let empty = (look >> 30 & 1) != 0;
        let px = x * step + half + 0.5; let py = y * step + half + 0.5;
        var fits = false;
        for k in 5 {                          // an edge may be off by one pixel
            let d = kosmos::you.ahead + kosmos::you.right * ((px + (if k == 1 { 1 } else if k == 2 { -1 } else { 0 }) - w.width / 2.0) * w.size) - kosmos::you.up * ((py + (if k == 3 { 1 } else if k == 4 { -1 } else { 0 }) - w.height / 2.0) * w.size);
            let l = kosmos::length(d);
            let list = far::list(d / l);
            let t = far::trace(kosmos::DRAWN, list, w.size, 1e30, 2147483647) / l;
            fits = if t < 0 { empty } else { !empty && abs(t - deep) < 0.03 * deep };
            if fits { break; }
        }
        many += 1;
        if !fits { wrong += 1; if debug && wrong < 400 && wrong % 40 == 1 { print("    wrong at ", x * step, ",", y * step, ": log2 deep ", kosmos::log2_(deep), " look ", look); } }
        if empty { sky += 1; }
    } }
    return 100 * wrong / max(many, 1), 100 * sky / max(many, 1);
}

fn beginning(from: i32) {
    var p = rays::push(rays::world.eye, rays::world.eye);
    p.flags = 1; p.lead_y = from;
    guard phone::begin() else { return; }
    phone::run(kosmos::pipes.peek, p, 1, 1);
    guard phone::end() else { return; }
    var text: u8[>..] = [];
    for i in 64 { if i == 0 && from == 16 || phone::word(phone::TOLD, 32 + i * 4 + 2) != 0 { text.append(str("  node ", if i == 0 { 0 } else { from - 1 + i }, ":")); rays::put_words(text, phone::TOLD, 32 + i * 4); text.push('\n'); } }
    print(text);
}

// Pictures at many sizes, from the ground to space and into the deep, each traced from nothing and compared with the exact rule.
export fn kosmos_check(software: bool, only: i32) -> i32 {
    var text: u8[>..] = [];
    if !phone::gpu_open() || !kosmos::open(software) { phone::trouble(text); print(text); return 1; }
    phone::gpu_about(text); print(text);
    var wrong: i32 = 0;
    let sizes: f64[10] = [0.5, 1.7, 100, 20000, 3000000, 1e-6, 1e-15, 1e-60, 1e10, 1e21];
    for size, i in sizes {
        if only >= 0 && only != i { continue; }
        let start = phone::now();
        kosmos::stand(rays::Vec { 0.3, 0.8, 0.52 }, if size > 1e6 { 1e6 } else if size < 0.5 { 0.5 } else { size });
        if size > 1e6 { let up, off = kosmos::from_planet(kosmos::EYE); kosmos::you.ahead = up * -1; kosmos::you.right = rays::unit(rays::cross(kosmos::you.ahead, rays::Vec { 0, 1, 0.1 })); kosmos::square(); }
        else { kosmos::turn_head(0, if size < 0.5 { -0.9 } else { -0.15 }); }
        for go in 4000 {
            let off = kosmos::log2_(size) + 11 - kosmos::reach();
            if abs(off) < 0.05 { break; }
            kosmos::zoom(0.5, 0.5, clamp(off, -1, 1));
        }
        let ready = phone::now();
        kosmos::forget_all = true;
        let rounds = settle_down(100);
        save(str("size", i));
        let bad, sky = against_rule(if software { 5 } else { 16 });
        let near = kosmos::you.near; let low = kosmos::you.low;
        print("size ", size, " m: eye 2^", low, " x ", near, " units from the stone; ", rounds, " pictures, ", phone::word(phone::CONTROL, 0), " nodes, sky ", sky, " %, wrong ", bad, " %; way there ", ready - start, " s, all ", phone::now() - start, " s");
        if bad > 50 || debug { beginning(16); if debug { beginning(80); beginning(144); beginning(208); } }
        if rounds < 0 || bad > 3 { print("  WRONG"); wrong += 1; }
    }
    text.clear();
    phone::trouble(text);
    if text.len > 0 { print("WRONG: ", text); wrong += 1; }
    phone::gpu_close();
    return wrong;
}
