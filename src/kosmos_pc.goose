// Stage 1 without a phone: the endless stone on a computer, without a window. For tests/run.py; its speed says nothing about a phone.
import std;
import math;
import phone;
import rays;
import hold;
import far;
import numbers;
import kosmos;
import hand;
import kept;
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

// The newest picture against the same view where every pixel gets its own ray from zero, as in Stage 0 (rays::compared). The tree stays and is completed first.
fn compared(fine: f64) -> rays::Match {
    rays::forget();
    let nothing = rays::Match { 100, 100, 100, 100, 255, 100, 0, 100, 100, 100, 0, 0, 100 };
    let w = &rays::world;
    let slot = w.slot; let places = w.places;
    let newest = places[1 - slot];           // the newest picture stays where it is
    w.places = [places[slot], 2 * w.room];   // a third place, because making the stone takes two
    var fresh = true;
    w.unsure = true;
    for round in 60 {
        let c = one(rays::Share { fine: fine, .. }, fresh);
        w.rounds = round;
        if c.missing <= rays::few() { if fresh { w.unsure = false; break; } fresh = true; } else { fresh = false; }
    }
    if phone::stopped() || !phone::begin() { w.places = places; w.slot = slot; return nothing; }
    let p = rays::sunlight(rays::push(w.eye, w.eye));
    var c = p;
    c.fine = fine as f32; c.at_now = newest; c.at_before = w.places[1 - w.slot]; c.flags = 0;
    rays::all(kosmos::pipes.compare, c); phone::then();
    let fine_ = phone::end();
    w.places = places; w.slot = slot;
    guard fine_ else { return nothing; }
    let n = w.pixels / 100.0;
    let t = phone::TOLD;
    return rays::Match { phone::word(t, 16) / n, phone::word(t, 17) / n, phone::word(t, 18) / n, phone::word(t, 19) / n, phone::word(t, 20) / n / 100, phone::word(t, 21) / n, phone::word(t, 22) / n,
                   phone::word(t, 23) / n, 0, phone::word(t, 25) / n, phone::word(t, 27) / n, phone::word(t, 28) / n, phone::word(t, 30) * 64 / n };
}

// Ways to move, for `replay`: what happens in one 120th of a second.
let MOVES: const u8[:][8] = ["looking around", "turning fast", "zooming in from standing", "zooming out from standing", "zooming in, deep", "walking fast", "zooming in from space", "zooming in and turning"];
fn start_at(size: f64, pitch: f64) {
    kosmos::stand(rays::Vec { 0.3, 0.8, 0.52 }, clamp(size, 0.5, 1e6));
    if size > 1e6 { let up, off = kosmos::from_planet(kosmos::EYE); kosmos::you.ahead = up * -1; kosmos::you.right = rays::unit(rays::cross(kosmos::you.ahead, rays::Vec { 0, 1, 0.1 })); kosmos::square(); }
    else { kosmos::turn_head(0, pitch); }
    for go in 4000 {
        let off = kosmos::log2_(size) + 11 - kosmos::reach();
        if abs(off) < 0.05 { break; }
        kosmos::zoom(0.5, 0.5, clamp(off, -1, 1));
    }
}
fn begin_move(kind: i64) {
    let size: f64[8] = [1.7, 1.7, 1.7, 1.7, 1e-60, 1.7, 1e8, 0.01];
    let pitch: f64[8] = [-0.1, -0.1, -0.5, -0.2, -0.9, -0.1, 0, -0.9];
    start_at(size[kind], pitch[kind]);
}
fn move_on(kind: i64, t: f64) {
    let dt = 1.0 / 120;
    if kind == 0 { kosmos::turn_head(0.0029 * cos(t * 0.5), 0.0002 * cos(t * 0.37)); }
    if kind == 1 { kosmos::turn_head((if (t * 0.75) % 2 < 1 { 1.5708 } else { -1.5708 }) * dt, 0); }
    if kind == 2 || kind == 4 || kind == 6 { kosmos::zoom(0.5, 0.6, -2 * dt); }                           // four times as near in a second: a fast pinch
    if kind == 3 { kosmos::zoom(0.5, 0.5, 2 * dt); }
    if kind == 5 { kosmos::glide(kosmos::you.ahead, kosmos::log2_(5 * dt) + 11); }
    if kind == 7 { kosmos::zoom(0.4, 0.4, -1.5 * dt); kosmos::turn_head(0.5 * dt, 0); }
}

// How a moving picture would hold up on the phone: each part of the work costs what it costs there (docs/11, run 3), and the app decides from that how much it does. Then the last picture
// is compared with the right one.
fn replay(kind: i64, seconds: f64, clock: f64, software: bool) -> i32 {
    begin_move(kind);
    kosmos::forget_all = true;
    let first = settle_down(100);
    var h = hold::Hold { .. };
    rays::set_size(hold::least_size());
    let more = 569344.0 / rays::world.room;  // the pictures here may be smaller
    let ns = 0.000001 * more / clock;
    var cost: f64[>..] = []; var pixels: f64[>..] = []; var counts: rays::Count[>..] = []; var rooms: f64[>..] = []; var sums: f64[>..] = [];
    var late = 0.0; var width = 0.0; var fine = 0.0; var asked = 0.0; var light = 0.0; var redone = 0.0; var least = 1.0;
    let many = (seconds * 120) as i64;
    for i in many {
        if counts.len >= 4 { let n = counts.len - 3; kosmos::learned(h, cost[n * 7..n * 7 + 7], rays::world.turn - 3, pixels[n], rooms[n]); }
        let s = hold::choose(h);
        move_on(kind, i / 120.0);
        let c = one(s, i == 0);
        let turn = (rays::world.turn - 1) & 7;
        let jobs = phone::word(phone::TOLD, 512 + turn * 16 + 14) as f64; let again = phone::word(phone::TOLD, 512 + turn * 16 + 12) as f64;
        let n = rays::world.pixels as f64;
        let ms: f64[7] = [2.0 * n * ns, 3.6 * n * ns + again * 390 * ns, c.rays * 137.0 * ns, 0.03 + (c.suns + c.scouts + 2 * jobs) * 137.0 * ns + 0.4 * n * ns, 0.02 + min(c.wishes, s.wishes) * 390.0 * ns, 0.9 * n * ns, 0.68 / clock];
        var sum = 0.0;
        for x in ms { sum += x; cost.push(x); }
        counts.push(c); pixels.push(n); rooms.push(if s.room > 0 { s.room } else { 1e9 });
        if i > 3 { sums.push(sum); if sum > 8.333 { late += 1; } width += rays::world.width; fine += h.fine; asked += c.wishes; light += jobs; redone += again; least = min(least, s.holes / 65536.0); }
        if debug && i % 20 == 19 { print("    ", i, ": ", c, " ms ", sum, " size ", kosmos::reach() - 11, " low ", kosmos::you.low, " nodes ", phone::word(phone::CONTROL, 0), " fine ", h.fine, " jobs ", jobs, " redone ", again, " path ", phone::word(phone::CONTROL, 20)); }
    }
    save(str("move", kind));
    let k = max(many - 4, 1) as f64;
    let m = compared(1);
    save(str("move", kind, "_right"));
    var text: u8[>..] = [];
    let v = [seconds, clock, numbers::middle(sums), numbers::at_share(sums, 0.99), 100 * late / k, 100 * width / k / rays::world.most_width, fine / k, asked / k, light / k, redone / k, 100 * least, phone::word(phone::CONTROL, 0) * 16.0 / 1048576, m.far_shape, m.far_light, m.guess, m.later, m.seen, m.seen_light, m.seen_coarse, m.blotch];
    let t: const u8[:][20] = [" ", " s, clock ", ": ms ", " slowest ", " late % ", " | width % ", " voxel ", " nodes ", " light rays ", " again ", " holes done, least % ", " MB ", " | shape ", " light ", " unseen ", " coarse ", " | SEEN ", " light ", " coarse ", " BLOTCHES "];
    text.append(str(MOVES[kind], " (", first, " pictures before)"));
    for x, j in v { text.append(t[j]); numbers::put(text, x, if j == 0 { 1 } else { 2 }); }
    if rays::world.unsure { text.append(" (the yardstick is not complete)"); }
    print(text);
    return if m.guess > 5 || m.far_shape > 6 { 1 } else { 0 };
}

// ── The hand and the file ───────────────────────────────────────────────────────────────

// One picture in which the finger may be on the stone.
fn one_with(down: bool, x: f64, y: f64, fresh: bool) -> rays::Count {
    kosmos::aim();
    if down { hand::did(if hand::busy { hand::MOVED } else { hand::DOWN }, x, y); } else if hand::busy { hand::did(hand::UP, x, y); }
    hand::step();
    if !phone::begin() { return rays::Count { .. }; }
    kosmos::picture(rays::Share { .. }, fresh);
    phone::end();
    return rays::count_of(rays::world.turn - 1);
}
fn sum_of_picture() -> u32 {                // of the newest picture
    if phone::begin() { phone::copy_picture(false, phone::TOLD); phone::end(); }
    var c: u32 = 2166136261;
    for i in rays::world.room as i64 { c = (c ^ phone::word(phone::TOLD, i)) * 16777619; }
    return c;
}
fn rest(many: i64) { for i in many { one(rays::Share { .. }, false); } }

// Carves, adds, saves, loads and takes back, at one size.
fn works(size: f64, name: i64) -> i32 {
    kept::start = 77; far::start_number(77);
    start_at(size, -0.7);
    kosmos::forget_all = true;
    settle_down(100);
    save(str("hand", name, "_0"));
    kept::begin();
    let plain = kept::whole_file(0);
    var wrong: i32 = 0;
    let ways = 6;
    var redone = 0;
    for s in ways {                         // four grooves, two ridges
        hand::kind = if s % 3 == 2 { hand::ADD } else { hand::CARVE };
        for i in 41 {
            let u = i / 40.0;
            let x = 0.15 + 0.7 * u; let y = 0.3 + 0.08 * s + 0.03 * sin(u * 9 + s);
            one_with(i < 40, x, y, false);
            redone = max(redone, phone::word(phone::TOLD, 512 + ((rays::world.turn - 1) & 7) as i64 * 16 + 12));
        }
        if s == 2 { save(str("hand", name, "_1")); }
    }
    kosmos::keep_out();
    rest(24);
    save(str("hand", name, "_2"));
    let bad, sky = against_rule(5);
    let m = compared(1);
    let long = kept::whole_file(far::strokes());
    var points = 0;
    for i: i32 in 0..far::strokes() { points += far::stroke(i, 3); }
    print("size ", size, " m: ", far::strokes(), " strokes, ", points, " points, file ", plain, " -> ", long, " bytes; wrong ", bad, " % against the rule, ", m.far_shape, " % shape and ", m.far_light, " % light against a new picture; at most ", redone, " nodes again in one picture");
    if bad > 3 || m.far_shape > 1 { wrong += 1; print("  WRONG: the stone is not what the strokes say"); }
    // The file: load it, and the picture has to be the same as without that, both made from nothing.
    let file = copy(kept::file);
    kosmos::forget_all = true; kosmos::anchored = false;
    kosmos::measure();
    settle_down(100);
    let before = sum_of_picture();
    save(str("hand", name, "_3"));
    let near = kosmos::you.near;
    
    far::forget_strokes();
    kosmos::zoom(0.5, 0.5, 3);
    if !kept::from_file(file[..]) { print("  WRONG: the file cannot be read"); return 1; }
    kosmos::forget_all = true; kosmos::anchored = false;
    kosmos::measure();
    settle_down(100);
    save(str("hand", name, "_4"));
    let after = sum_of_picture();
    let again = kept::whole_file(far::strokes());
    var same = again == file.len;
    if same { for i in again { if kept::file[i] != file[i] { same = false; } } }
    print("  loaded: near ", near, " and ", kosmos::you.near, ", pictures ", if before == after { "the same" } else { "NOT the same" }, ", written again ", if same { "the same" } else { "NOT the same" }, " bytes: ", again);
    if !same || abs(near - kosmos::you.near) > 0.02 * near { wrong += 1; print("  WRONG: the file does not hold what was there"); }
    // A damaged file must not be taken for a good one.
    var broken = copy(file);
    broken[broken.len / 2] = broken[broken.len / 2] ^ 16;
    if kept::from_file(broken[..]) { wrong += 1; print("  WRONG: a damaged file was read"); }
    // Undo everything.
    kept::follow(far::strokes());
    let strokes = far::strokes();
    hand::taking = strokes;
    var pictures = 0;
    while hand::taking > 0 && pictures < 2000 { one_with(false, 0, 0, false); pictures += 1; }
    rest(24);
    save(str("hand", name, "_5"));
    let bad2, sky2 = against_rule(5);
    let empty = kept::whole_file(far::strokes());
    let m2 = compared(1);
    print("  against a new picture: shape ", m2.far_shape, " % light ", m2.far_light, " %");
    print("  taken back in ", pictures, " pictures; wrong ", bad2, " %, file ", empty, " bytes, strokes left ", far::strokes());
    if bad2 > 3 || empty > plain + 8 { wrong += 1; print("  WRONG"); }
    return wrong;
}

// Pictures at many sizes, from the ground to space and into the deep, each traced from nothing and compared with the exact rule.
export fn kosmos_check(software: bool, only: i32) -> i32 {
    var text: u8[>..] = [];
    if !phone::gpu_open() || !kosmos::open(software) { phone::trouble(text); print(text); return 1; }
    phone::gpu_about(text); print(text);
    var wrong: i32 = 0;
    if only >= 100 { return replay(only / 100 - 1, (only % 100) / 10.0, if software { 0.8 } else { 1.0 }, software); }
    if only >= 50 { let at: f64[8] = [1.7, 1e-6, 1e-15, 1e-60, 300, 3e6, 2e4, 1e-300]; wrong = works(at[only - 50], only - 50); text.clear(); phone::trouble(text); if text.len > 0 { print("WRONG: ", text); wrong += 1; } return wrong; }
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
