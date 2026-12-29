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
import start_pc;
import corner_pc;
import blotch_pc;
import walk_pc;
import busy_pc;
import zoom_pc;
namespace kosmos_pc;

var debug: bool = false;      // every picture says what it did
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
    var told: u32[>..] = [];  // the picture lies on the numbers of the last eight for a moment
    for i in 144 { told.push(phone::word(phone::TOLD, 512 + i)); }
    if phone::begin() { phone::copy_picture(false, phone::TOLD); phone::end(); }
    phone::save(phone::TOLD, rays::world.room as i64 * 4, str(name, ".rgba"));
    for w, i in told { phone::set_word(phone::TOLD, 512 + i, w); }
}

// The newest picture against the exact rule on the processor, for a part of the pixels: per cent that is wrong.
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
            if !fits && !empty && t >= 0 && t < deep && k == 0 {    // the exact ray ends half a pixel above the stone. Seen flat, the stone is much farther: so how high above it is the point?
                far::copy_spot(kosmos::SPARE, kosmos::DRAWN);
                far::move(kosmos::SPARE, d * deep, kosmos::you.low);
                var n: f64[3] = [0; 3];
                fits = abs(far::field(kosmos::SPARE, n)) < 0.7 * w.size * deep * l;
            }
            if fits { break; }
        }
        many += 1;
        if !fits { wrong += 1; if debug && wrong < 400 && wrong % 40 == 1 { print("    wrong at ", x * step, ",", y * step, ": log2 deep ", kosmos::log2_(deep), " look ", look); } }
        if empty { sky += 1; }
    } }
    return 100 * wrong / max(many, 1), 100 * sky / max(many, 1);
}

// Right after `against_rule` with the same step: for those pixels, does the sun shine there? Asked in four places around each one: the edge of a shadow does not count. Per cent of
// the stone where the picture says something else than the exact rule.
let TOLD_LIT: u32 = 1 << 26;                // LIT in shaders/common.glsl
fn light_against_rule(step: i32) -> f64 {
    let w = &rays::world;
    let across = (w.width + step - 1) / step;
    let half = step / 2;
    var wrong = 0.0; var many = 0.0;
    for y in w.height / step { for x in w.width / step {
        let look = phone::word(phone::TOLD, 1024 + 2 * (y * across + x) + 1);
        if (look >> 30 & 1) != 0 { continue; }
        many += 1;
        var sunny = 0; var asked = 0;
        for k in 4 {
            let px = x * step + half + 0.5 + (if k == 0 { 1.5 } else if k == 1 { -1.5 } else { 0 }); let py = y * step + half + 0.5 + (if k == 2 { 1.5 } else if k == 3 { -1.5 } else { 0 });
            let d = rays::unit(kosmos::you.ahead + kosmos::you.right * ((px - w.width / 2.0) * w.size) - kosmos::you.up * ((py - w.height / 2.0) * w.size));
            let list = far::list(d);
            let t = far::trace(kosmos::DRAWN, list, w.size, 1e30, 2147483647);
            if t < 0 || far::hit() == 1 { continue; }
            far::copy_spot(kosmos::SPARE, kosmos::DRAWN);
            far::move(kosmos::SPARE, d * t, kosmos::you.low);
            var n: f64[3] = [0; 3];
            far::field(kosmos::SPARE, n);
            let out = rays::unit(far::vec(n));
            asked += 1;
            if rays::dot(out, kosmos::sunward) <= 0 { continue; }
            far::move(kosmos::SPARE, out * (4 * w.size * t + 3), kosmos::you.low);
            let to = far::list(kosmos::sunward);
            let s = far::trace(kosmos::SPARE, to, 0.004, 1e30, 2147483647);
            if s < 0 || far::hit() == 1 { sunny += 1; }
        }
        if asked == 4 && (sunny == 4 && (look & TOLD_LIT) == 0 || sunny == 0 && (look & TOLD_LIT) != 0) { wrong += 1; }
    } }
    return 100 * wrong / max(many, 1);
}

// Right after `against_rule`, too: does the picture know which way the stone leans there, and if a hand made it? Without this, one stroke could look like another one: nothing of that is in the
// distance or in the shadows. Per cent of the stone. An edge may be off by a pixel.
fn lean_against_rule(step: i32) -> f64 {
    let w = &rays::world;
    let across = (w.width + step - 1) / step;
    let half = step / 2;
    var wrong = 0.0; var many = 0.0;
    for y in w.height / step { for x in w.width / step {
        let look = phone::word(phone::TOLD, 1024 + 2 * (y * across + x) + 1);
        if (look >> 30 & 1) != 0 || (look >> 22 & 7) == 7 { continue; }
        many += 1;
        let e1 = (look & 2047) / 2047.0 * 2 - 1; let e2 = (look >> 11 & 2047) / 2047.0 * 2 - 1;      // as `direction` in shaders/common.glsl
        let e3 = 1 - abs(e1) - abs(e2); let back = max(-e3, 0);
        let lean = rays::unit(rays::Vec { e1 + (if e1 >= 0 { -back } else { back }), e2 + (if e2 >= 0 { -back } else { back }), e3 });
        let worked = (look >> 22 & 7) >= 5;
        var fits = false;
        for k in 9 {
            let px = x * step + half + 0.5 + (k % 3 - 1); let py = y * step + half + 0.5 + (k / 3 - 1);
            let d = rays::unit(kosmos::you.ahead + kosmos::you.right * ((px - w.width / 2.0) * w.size) - kosmos::you.up * ((py - w.height / 2.0) * w.size));
            let list = far::list(d);
            if far::trace(kosmos::DRAWN, list, w.size, 1e30, 2147483647) < 0 { continue; }
            var n: f64[3] = [0; 3];
            far::hit_lean(n);
            if (far::hit() >= 2) == worked && rays::dot(rays::unit(far::vec(n)), lean) > 0.8 { fits = true; break; }
        }
        if !fits { wrong += 1; if debug && wrong < 400 && wrong % 40 == 1 { print("    leans wrong at ", x * step, ",", y * step, " worked ", worked, " lean ", lean); } }
    } }
    return 100 * wrong / max(many, 1);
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
    let nothing = rays::Match { 100, 100, 100, 100, 255, 100, 0, 100, 100, 100, 0, 0, 100, 100 };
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
                   phone::word(t, 23) / n, 0, phone::word(t, 25) / n, phone::word(t, 27) / n, phone::word(t, 28) / n, phone::word(t, 30) * 64 / n, phone::word(t, 31) * 16 / n };
}

// Ways to move, for `replay`: what happens in one 120th of a second.
let MOVES: const u8[:][15] = ["looking around", "turning fast", "zooming in from standing", "zooming out from standing", "zooming in, deep", "walking fast", "zooming in from space", "zooming in and turning", "carving while turning", "zooming in at full speed", "zooming out at full speed", "zooming in, as fast as fingers can", "sprint, 8 m/s", "jog, 2.5 m/s", "slow, 0.9 m/s"];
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
    let size: f64[15] = [1.7, 1.7, 1.7, 1.7, 1e-60, 1.7, 1e8, 0.01, 1.7, 1.7, 1.7, 1.7, 1.7, 1.7, 1.7];
    let pitch: f64[15] = [-0.1, -0.1, -0.5, -0.2, -0.9, -0.1, 0, -0.9, -0.7, -0.5, -0.2, -0.5, -0.1, -0.1, -0.1];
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
    if kind == 8 {
        kosmos::turn_head(0.1 * dt, 0);
        let u = (t % 1) * 1.05; let down = u < 1;
        hand::wanted = if t % 2 < 1 { hand::CARVE } else { hand::ADD };
        if down { hand::did(if hand::busy { hand::MOVED } else { hand::DOWN }, 0.2 + 0.6 * u, 0.35 + 0.15 * sin(u * 7) + 0.1 * (t % 3)); } else if hand::busy { hand::did(hand::UP, 0.8, 0.5); }
        hand::step();
    }
    if kind == 9 { kosmos::zoom(0.5, 0.6, -6 * dt); }
    if kind == 10 { kosmos::zoom(0.5, 0.5, 6 * dt); }
    if kind == 11 { kosmos::zoom(0.5, 0.6, -10 * dt); }
    if kind >= 12 { let speeds: f64[3] = [8, 2.5, 0.9]; kosmos::glide(kosmos::you.ahead, kosmos::log2_(speeds[kind - 12] * dt) + 11); }
}

// How a moving picture would hold up on the phone: each part of the work costs what it costs there (docs/11, run 3), and the app decides from that how much it does. Then the last picture
// is compared with the right one.
fn replay(kind: i64, seconds: f64, clock: f64, software: bool) -> i32 {
    begin_move(kind);
    kosmos::forget_all = true;
    let first = settle_down(100);
    var h = hold::Hold { .. };
    rays::set_size(hold::usual_size());
    let more = 569344.0 / rays::world.room;  // the pictures here may be smaller
    let ns = 0.000001 * more / clock;
    var cost: f64[>..] = []; var pixels: f64[>..] = []; var counts: rays::Count[>..] = []; var rooms: f64[>..] = []; var sums: f64[>..] = [];
    var late = 0.0; var width = 0.0; var fine = 0.0; var asked = 0.0; var light = 0.0; var redone = 0.0; var least = 1.0;
    let many = (seconds * 120) as i64;
    var lates: u8[>..] = [];
    for i in many {
        if counts.len >= 4 { let n = counts.len - 3; kosmos::learned(h, cost[n * 7..n * 7 + 7], rays::world.turn - 3, pixels[n], rooms[n]); }
        hold::extra = hand::needs(h.node);
        move_on(kind, i / 120.0);
        kosmos::keep_out();
        let s = kosmos::plan(h);
        let c = one(s, i == 0);
        let turn = (rays::world.turn - 1) & 7;
        let jobs = phone::word(phone::TOLD, 512 + turn * 16 + 14) as f64; let again = phone::word(phone::TOLD, 512 + turn * 16 + 15) as f64;
        let n = rays::world.pixels as f64;
        let ms: f64[7] = [2.0 * n * ns, 3.6 * n * ns + again * 390 * ns, (c.rays * (137.0 + hold::RAY_NS) + hold::fill_ns(c, s)) * ns, 0.03 + (1.37 * c.suns + c.scouts + 2 * jobs) * 137.0 * ns + 0.4 * n * ns, 0.02 + min(c.wishes, s.wishes) * 390.0 * ns, 0.9 * n * ns, 0.68 / clock];
        var sum = 0.0;
        for x in ms { sum += x; cost.push(x); }
        counts.push(c); pixels.push(n); rooms.push(if s.room > 0 { s.room } else { 1e9 });
        if i > 3 { sums.push(sum); if sum > 8.333 { late += 1; lates.append(str(" ", i)); } width += rays::world.width; fine += h.fine; asked += c.wishes; light += jobs; redone += again; least = min(least, s.holes / 65536.0); }
        if debug && (i % 20 == 19 || sum > 8.333) { print("    ", i, ": ", c, " ms ", sum, " ", ms, " width ", rays::world.width, " ray ", h.ray, " share ", s, " size ", kosmos::reach() - 11, " low ", kosmos::you.low, " nodes ", phone::word(phone::CONTROL, 0), " fine ", h.fine, " jobs ", jobs, " redone ", again, " path ", phone::word(phone::CONTROL, 20)); }
    }
    save(str("move", kind));
    let k = max(many - 4, 1) as f64;
    let m = compared(1);
    save(str("move", kind, "_right"));
    var text: u8[>..] = [];
    let v = [seconds, clock, numbers::middle(sums), numbers::at_share(sums, 0.99), 100 * late / k, 100 * width / k / rays::world.most_width, fine / k, asked / k, light / k, redone / k, 100 * least, phone::word(phone::CONTROL, 0) * 16.0 / 1048576, m.far_shape, m.far_light, m.guess, m.later, m.seen, m.seen_light, m.seen_coarse, m.blotch, m.small];
    let t: const u8[:][21] = [" ", " s, clock ", ": ms ", " slowest ", " late % ", " | width % ", " voxel ", " nodes ", " light rays ", " again ", " holes done, least % ", " MB ", " | shape ", " light ", " unseen ", " coarse ", " | SEEN ", " light ", " coarse ", " BLOTCHES ", " SMALL "];
    text.append(str(MOVES[kind], " (", first, " pictures before)"));
    for x, j in v { text.append(t[j]); numbers::put(text, x, if j == 0 { 1 } else { 2 }); }
    if lates.len > 0 { text.append(" (late:"); text.append(lates); text.push(')'); }
    if rays::world.unsure { text.append(" (the yardstick is not complete)"); }
    print(text);
    return if m.guess > 5 || m.far_shape > 6 { 1 } else { 0 };
}

// ── Sky and stone ──

// Ways to swipe and to run, for `skyline`. A finger that goes over the whole screen turns the head by 190 degrees, so a quick swipe is 300 to 600 degrees a second: up to a fifth of the
// picture is new each time. Until 0.2.0 the fastest turn in the tests was 90, and what a phone showed was not seen here.
// size: metres above the ground. pitch: where it looks at first, radians. right, up: degrees a second while the finger moves. run: how often its own height in a second. zoom: doublings in a second.
struct Swipe { name: u8[..40], size: f64, pitch: f64, right: f64, up: f64, run: f64, zoom: f64 }
fn swipes() -> Swipe[17] {
    [Swipe { "turning 90 degrees a second", 1.7, -0.1, 90, 0, 0, 0 }, Swipe { "a swipe to the side, 300", 1.7, -0.1, 300, 0, 0, 0 }, Swipe { "a hard swipe to the side, 600", 1.7, -0.1, 600, 0, 0, 0 },
     Swipe { "up from the ground, 300", 1.7, -0.9, 0, 300, 0, 0 }, Swipe { "across, 300 and 150", 1.7, -0.5, 300, 150, 0, 0 }, Swipe { "the view 1 cm wide, across", 0.01, -0.4, 300, 150, 0, 0 },
     Swipe { "10^-6 m, across", 1e-6, -0.4, 300, 150, 0, 0 }, Swipe { "10^-15 m, across", 1e-15, -0.4, 300, 150, 0, 0 }, Swipe { "300 m, across", 300, -0.4, 300, 150, 0, 0 },
     Swipe { "20 km, across", 20000, -0.4, 300, 150, 0, 0 }, Swipe { "sprint, 8 m/s", 1.7, -0.1, 0, 0, 5, 0 }, Swipe { "running, 60 m/s, and turning", 1.7, -0.1, 90, 0, 36, 0 },
     Swipe { "zooming out at full speed", 1.7, -0.15, 0, 0, 0, 6 }, Swipe { "zooming in at full speed", 100, -0.15, 0, 0, 0, -6 }, Swipe { "round the planet, fast", 1.5e6, 0, 300, 100, 0, 0 },
     Swipe { "between grooves and ridges", 1.7, -0.5, 300, 150, 0, 0 }, Swipe { "standing still after a swipe", 1.7, -0.5, 300, 150, 0, 0 }]
}
// Does the exact rule say that there is sky at this place of the newest picture?
fn sky_at(x: f64, y: f64) -> bool {
    let w = &rays::world;
    let d = rays::unit(kosmos::you.ahead + kosmos::you.right * ((x - w.width / 2.0) * w.size) - kosmos::you.up * ((y - w.height / 2.0) * w.size));
    let list = far::list(d);
    return far::trace(kosmos::DRAWN, list, w.size, 1e30, 2147483647) < 0;
}
// The newest picture: how many pixels are stone and should be sky, and the other way round, in all of it and in the top eighth. An edge may be off by a pixel.
struct Mixed { many: f64 = 0, stone: f64 = 0, sky: f64 = 0, top: f64 = 0, top_stone: f64 = 0, top_sky: f64 = 0, copied: f64 = 0, poor: f64 = 0, empty: f64 = 0 }
var map: u8[>..];                           // of the last look, for a person who wants to know where: . sky, # stone, o stone in the sky, X sky in the stone
fn mixed_up(step: i32) -> Mixed {
    map.clear();
    let w = &rays::world;
    var m = Mixed { .. };
    var p = rays::push(w.eye, w.eye);
    p.at_now = w.places[1 - w.slot]; p.lead_x = step;
    guard phone::begin() else { return m; }
    phone::run(kosmos::pipes.peek, p, (w.width / step + 8) / 8, (w.height / step + 8) / 8);
    guard phone::end() else { return m; }
    let across = (w.width + step - 1) / step;
    for y in w.height / step { for x in w.width / step {
        let look = phone::word(phone::TOLD, 1024 + 2 * (y * across + x) + 1);
        let empty = (look >> 30 & 1) != 0;
        let px = x * step + step / 2 + 0.5; let py = y * step + step / 2 + 0.5;
        let top = y * step < w.height / 8;
        m.many += 1; if top { m.top += 1; }
        let right = sky_at(px, py);
        if right { m.empty += 1; }
        if x == 0 { map.push('\n'); }
        map.push(if right { if empty { '.' } else { 'o' } } else if empty { 'X' } else { '#' });
        if right == empty { continue; }
        if sky_at(px + 1, py) != right || sky_at(px - 1, py) != right || sky_at(px, py + 1) != right || sky_at(px, py - 1) != right { continue; }
        if empty { m.sky += 1; if top { m.top_sky += 1; } } else { m.stone += 1; if top { m.top_stone += 1; } }
        if (look >> 29 & 1) != 0 { m.copied += 1; } else if (look >> 28 & 1) != 0 { m.poor += 1; }
    } }
    return m;
}
fn skyline(kind: i64, clock: f64) -> i32 {
    far::trace_steps(6000);
    let list = swipes(); let way = list[kind];
    start_at(way.size, way.pitch);
    kosmos::forget_all = true;
    if kind == 15 {                         // some strokes on the skyline, and some before the feet
        kept::begin(); settle_down(100);
        for s in 6 {
            hand::wanted = if s % 2 == 0 { hand::ADD } else { hand::CARVE };
            for i in 13 { let u = i / 12.0; one_with(i < 12, 0.1 + 0.8 * u, 0.3 + 0.09 * s + 0.05 * sin(u * 6 + s), false); }
        }
        while kosmos::has_work() { rest(1); }
    }
    settle_down(100);
    var h = hold::Hold { .. };
    rays::set_size(hold::usual_size());
    let ns = 0.000001 * 569344.0 / rays::world.room / clock;
    var cost: f64[>..] = []; var pixels: f64[>..] = []; var rooms: f64[>..] = []; var sums: f64[>..] = [];
    var all = Mixed { .. }; var worst = 0.0; var worst_top = 0.0; var late = 0.0; var width = 0.0; var looked = 0.0; var second = 0.0; var longer = 0.0;
    let warm = 40; let many = 40 + (if kind == 16 { 60 } else { 108 });
    let rad = PI / 180 / 120;
    for i in many {
        if i >= 4 { let n = i - 3; kosmos::learned(h, cost[n * 7..n * 7 + 7], rays::world.turn - 3, pixels[n], rooms[n]); }
        hold::extra = hand::needs(h.node);
        let k = i - warm;                    // first the control learns the prices, looking around slowly
        let on = k >= 0 && k % 36 < 24;      // the finger: 0.2 s on the way, 0.1 s back to where it began
        if k < 0 { kosmos::turn_head(0.0029, 0); }
        else if kind == 14 { if on { let near = kosmos::two(min(kosmos::you.size - kosmos::RADIUS_LOG, 0)); kosmos::go_round(way.right * rad * near, way.up * rad * near); } }
        else if on && (kind != 16 || k < 24) { kosmos::turn_head(way.right * rad, way.up * rad * (if k < 72 { 1 } else { -1 })); }
        if k >= 0 && way.run > 0 { kosmos::glide(kosmos::you.ahead, kosmos::log2_(way.run / 120) + kosmos::you.size); }
        if k >= 0 && way.zoom != 0 { kosmos::zoom(0.5, 0.5, way.zoom / 120); }
        kosmos::keep_out();
        let s = kosmos::plan(h);
        let c = one(s, i == 0);
        let turn = (rays::world.turn - 1) & 7;
        let jobs = phone::word(phone::TOLD, 512 + turn * 16 + 14) as f64; let again = phone::word(phone::TOLD, 512 + turn * 16 + 15) as f64;
        let n = rays::world.pixels as f64;
        let ms: f64[7] = [2.0 * n * ns, 3.6 * n * ns + again * 390 * ns, (c.rays * (137.0 + hold::RAY_NS) + hold::fill_ns(c, s)) * ns, 0.03 + (1.37 * c.suns + c.scouts + 2 * jobs) * 137.0 * ns + 0.4 * n * ns, 0.02 + min(c.wishes, s.wishes) * 390.0 * ns, 0.9 * n * ns, 0.68 / clock];
        var sum = 0.0;
        for x in ms { sum += x; cost.push(x); }
        pixels.push(n); rooms.push(if s.room > 0 { s.room } else { 1e9 });
        if k < 0 { continue; }
        sums.push(sum); width += rays::world.width; if sum > 8.333 { late += 1; }
        second += 100 * c.late / n; longer += 100 * c.longer / n;
        if (debug || clock > 1) && (sum > 8.333 || k < 6) { print("    late ", k, " ms ", sum, " ", ms, " ", c, " width ", rays::world.width, " share ", s, " coming ", hold::coming, " HOLD ", h); }
        if k % 6 == 5 && (kind != 16 || k > 24) {
            let m = mixed_up(5);
            let bad = 100 * (m.stone + m.sky) / m.many; let bad_top = 100 * (m.top_stone + m.top_sky) / max(m.top, 1);
            if debug || clock > 1 { print("    picture ", k, ": stone in the sky ", 100 * m.stone / m.many, " %, sky in the stone ", 100 * m.sky / m.many, " %, top ", bad_top, " %, copied ", m.copied, " poor ", m.poor, " of ", m.stone + m.sky, " ms ", sum, " ", c, " width ", rays::world.width, " share ", s, " HOLD ", h); if bad > 0.7 { print(map); } }
            worst = max(worst, bad); worst_top = max(worst_top, bad_top); looked += 1;
            all.many += m.many; all.stone += m.stone; all.sky += m.sky; all.top += m.top; all.top_stone += m.top_stone; all.top_sky += m.top_sky; all.copied += m.copied; all.poor += m.poor; all.empty += m.empty;
            if k == 17 || k == 53 || k == 95 { save(str("sky", kind, "_", k, "_w", rays::world.width)); }
        }
    }
    let n = max(all.many, 1) / 100; let t = max(all.top, 1) / 100; let b = max(all.stone + all.sky, 1) / 100;
    var text: u8[>..] = [];
    let v = [clock, all.stone / n, all.sky / n, worst, all.top_stone / t, all.top_sky / t, worst_top, all.copied / b, all.poor / b, all.empty / n, numbers::middle(sums), numbers::at_share(sums, 0.99), 100 * late / max(sums.len, 1), width / max(sums.len, 1) * 512 / rays::world.most_width, second / max(sums.len, 1), longer / max(sums.len, 1)];
    let names: const u8[:][16] = [": clock ", " stone in the sky % ", " sky in the stone % ", " worst % ", " | top eighth: stone in the sky % ", " sky in the stone % ", " worst % ", " | of these copied % ", " coarse % ", " | sky in all % ", " ms ", " slowest ", " late % ", " width ", " | rays of the second round % ", " longer ways % "];
    text.append(way.name);
    for x, j in v { text.append(names[j]); numbers::put(text, x, 2); }
    print(text);
    return if (all.stone + all.sky) / n > 0.4 || worst > 2 { 1 } else { 0 };
}

// ── The hand and the file ──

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
fn rest(many: i64) { for i in many { one(rays::Share { .. }, false); } }
fn look_again(many: i64) { for i in many { one(rays::Share { check: 1310, .. }, false); } }      // 2 of 100 old pixels in each picture, as the app does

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
        hand::wanted = if s % 3 == 2 { hand::ADD } else { hand::CARVE };
        for i in 41 {
            let u = i / 40.0;
            let x = 0.15 + 0.7 * u; let y = 0.3 + 0.08 * s + 0.03 * sin(u * 9 + s);
            one_with(i < 40, x, y, false);
            redone = max(redone, phone::word(phone::TOLD, 512 + ((rays::world.turn - 1) & 7) as i64 * 16 + 15));
        }
        if s == 2 { save(str("hand", name, "_1")); }
    }
    kosmos::keep_out();
    while kosmos::has_work() { rest(1); }
    rest(24);
    save(str("hand", name, "_2"));
    let bad, sky = against_rule(5);
    let leans = lean_against_rule(5);
    let m = compared(1);
    let long = kept::whole_file(far::strokes());
    var points = 0;
    for i: i32 in 0..far::strokes() { points += far::stroke(i, 3); }
    print("size ", size, " m: ", far::strokes(), " strokes, ", points, " points, file ", plain, " -> ", long, " bytes; wrong ", bad, " % against the rule, ", m.far_shape, " % shape and ", m.far_light, " % light against a new picture; leans wrong ", leans, " %; at most ", redone, " nodes again in one picture");
    if bad > 3 || leans > 5 || m.far_shape > 1 { wrong += 1; print("  WRONG: the stone is not what the strokes say"); }
    // The file: load it, and the picture has to be the same as without that, both made from nothing.
    let file = copy(kept::file);
    kosmos::forget_all = true; kosmos::anchored = false;
    kosmos::measure();
    settle_down(100);
    save(str("hand", name, "_3"));
    let near = kosmos::you.near;
    far::forget_strokes();
    kosmos::zoom(0.5, 0.5, 3);
    if !kept::from_file(file[..]) { print("  WRONG: the file cannot be read"); return 1; }
    kosmos::forget_all = true; kosmos::anchored = false;
    kosmos::measure();
    settle_down(100);
    save(str("hand", name, "_4"));
    let bad1, sky1 = against_rule(5);
    let again = kept::whole_file(far::strokes());
    var same = again == file.len;
    if same { for i in again { if kept::file[i] != file[i] { same = false; } } }
    print("  loaded: ", near, " units from the stone, before ", kosmos::you.near, "; wrong ", bad1, " %, written again ", if same { "the same" } else { "NOT the same" }, " bytes: ", again);
    if !same || bad1 > 3 || abs(near - kosmos::you.near) > 0.02 * near { wrong += 1; print("  WRONG: the file does not hold what was there"); }
    // A damaged file must not be taken for a good one.
    var broken = copy(file);
    broken[broken.len / 2] = broken[broken.len / 2] ^ 16;
    if kept::from_file(broken[..]) { wrong += 1; print("  WRONG: a damaged file was read"); }
    // Eight times closer, into the strokes, and out again.
    if !kept::from_file(file[..]) { return 1; }
    kosmos::forget_all = true; kosmos::anchored = false;
    kosmos::measure();
    for i in 60 { kosmos::zoom(0.5, 0.42, -0.05); one(rays::Share { .. }, false); }
    rest(40);
    save(str("hand", name, "_6"));
    let bad3, sky3 = against_rule(5);
    let leans3 = lean_against_rule(5);
    print("  eight times closer: wrong ", bad3, " %, leans wrong ", leans3, " %");
    if bad3 > 5 || leans3 > 5 { wrong += 1; print("  WRONG"); }
    for i in 60 { kosmos::zoom(0.5, 0.42, 0.05); one(rays::Share { .. }, false); }
    // Undo everything.
    kept::follow(far::strokes());
    let strokes = far::strokes();
    hand::taking = strokes;
    var pictures = 0;
    while (hand::taking > 0 || kosmos::has_work()) && pictures < 2000 { one_with(false, 0, 0, false); pictures += 1; if debug { print("    back ", phone::now(), " ", rays::count_of(rays::world.turn - 1), " ", kosmos::next_work, " of ", kosmos::works.len, " parts ", kosmos::works[min(kosmos::next_work, kosmos::works.len - 1)], " again ", phone::word(phone::TOLD, 512 + ((rays::world.turn - 1) & 7) as i64 * 16 + 15), " near ", kosmos::you.near); } }
    rest(24);
    save(str("hand", name, "_5"));
    let bad2, sky2 = against_rule(5);
    let empty = kept::whole_file(far::strokes());
    let m2 = compared(1);
    print("  against a new picture: shape ", m2.far_shape, " % light ", m2.far_light, " %");
    print("  taken back in ", pictures, " pictures; wrong ", bad2, " %, file ", empty, " bytes, strokes left ", far::strokes(), ", nodes ", phone::word(phone::CONTROL, 0));
    if bad2 > 3 || empty > plain + 8 { wrong += 1; print("  WRONG"); }
    // The app leaves the screen while the finger draws. All of it has to be in the file. "Add" was tapped on the way: the stroke stays a groove.
    hand::wanted = hand::CARVE;
    one_with(true, 0.3, 0.6, false); one_with(true, 0.35, 0.6, false);
    hand::wanted = hand::ADD;
    for i in 8 { hand::did(hand::MOVED, 0.4 + 0.05 * i, 0.6 + 0.01 * i); }
    hand::let_go();
    kept::whole_file(hand::whole());
    let left = copy(kept::file);
    let made = far::strokes(); let way = if made > 0 { far::stroke(made - 1, 3) } else { 0 };
    let ok = kept::from_file(left[..]);
    if !ok || hand::busy || made < 1 || far::strokes() != made || far::stroke(0, 0) != hand::CARVE || made == 1 && way < 3 { wrong += 1; print("  WRONG: leaving in the middle of a stroke: ", made, " strokes, ", way, " points, in the file ", far::strokes()); }
    return wrong;
}

// A new kosmos as the app opens it (play::run), on a chip that is far too slow: the first pictures.
// Pictures on a chip that is about 40 times too slow, as the virtual phone has one: the app gives each of them as little work as it can. name: some of them are saved.
fn slowly(many: i64, name: const u8[:]) {
    var h = hold::Hold { .. };
    hold::goal = 250;
    var cost: f64[>..] = []; var pixels: f64[>..] = []; var rooms: f64[>..] = [];
    for i in many {
        if i >= 4 { let n = i - 3; kosmos::learned(h, cost[n * 7..n * 7 + 7], rays::world.turn - 3, pixels[n], rooms[n]); }
        hold::extra = hand::needs(h.node);
        let s = kosmos::plan(h);
        let c = one(s, false);
        let n = rays::world.pixels as f64; let slow = 0.00005;
        let ms: f64[7] = [2.0 * n * slow, 3.6 * n * slow, (c.rays * (137.0 + hold::RAY_NS) + hold::fill_ns(c, s)) * slow, (1.37 * c.suns + c.scouts) * 137.0 * slow, c.wishes * 390.0 * slow, 0.9 * n * slow, 20];
        for x in ms { cost.push(x); }
        pixels.push(n); rooms.push(if s.room > 0 { s.room } else { 1e9 });
        if debug { print("    ", i, ": ", c, " nodes ", phone::word(phone::CONTROL, 0), " path ", phone::word(phone::CONTROL, 20), " fine ", h.fine); }
        if name.len > 0 && (i == 0 || i == 2 || i == 5 || i == 10 || i == 20 || i == 39) { save(str(name, "_", 10 + i)); }
    }
    hold::extra = 0;
}
fn opens(number: i64) -> i32 {
    let start = (number * 2654435761) as u32;
    kept::start = start; far::start_number(start);
    kosmos::stand(rays::Vec { 0.3, 0.8, 0.52 }, 1.7);
    kosmos::turn_head(0, -0.22);
    kosmos::anchored = false; kosmos::forget_all = true;
    kosmos::keep_out();
    rays::set_size(hold::usual_size());
    let first = kosmos::first_view(100);
    print("first view: ", first, " pictures, ", rays::count_of(rays::world.turn - 1), " nodes ", phone::word(phone::CONTROL, 0));
    save(str("open", number, "_00"));
    slowly(40, str("open", number));
    let m = compared(1);
    print("start ", number, ": first view after ", first, " pictures. Some pictures later on a slow chip: ", m.far_shape, " % shape and ", m.far_light, " % light against the right one; blotches ", m.blotch, " %");
    return if m.far_shape > 20 || m.blotch > 16 { 1 } else { 0 };
}

// So many minutes of play with the costs of the phone: it looks, turns, walks, zooms, carves, adds and takes back. After two minutes the
// chip gets slower, down to 60 % of its best. Is every picture in time, does the memory hold, is the stone still right at the end? Pictures are small (at most 256 x 560), and each
// pixel costs 16 times as much for that.
fn long_run(minutes: i64) -> i32 {
    kept::start = 7; far::start_number(7);
    start_at(1.7, -0.3);
    kosmos::forget_all = true;
    kept::begin();
    var h = hold::Hold { .. };
    rays::set_size(hold::usual_size());
    if kosmos::first_view(100) == 0 { return 1; }
    let ns_ = 0.000001 * 569344.0 / rays::world.room;
    var cost: f64[>..] = []; var sums: f64[>..] = [];
    var pixels: f64[8] = [0; 8]; var rooms: f64[8] = [0; 8];
    var late = 0; var all_late = 0; var width = 0.0; var fine = 0.0; var most_used = 0.0; var wrong: i32 = 0; var worst = 0.0; var second_worst: i64 = 0;
    let dt = 1.0 / 120;
    // Where a round looks around and carves, as 2^n half millimetres.
    let far_out: f64[8] = [11, 18, 8, 27, 11, 1, 12, 33]; let deep_in: f64[8] = [5, 11, -14, 11, -40, -6, 3, 9];
    for i in minutes * 7200 {
        let t = (i % 2400) / 120.0; let round = i / 2400;                        // one round takes 20 seconds
        let minute = i / 7200.0;
        let clock = 1 - 0.4 * clamp((minute - 2) / 2, 0, 1);
        let ns = ns_ / clock;
        if i >= 4 { let turn = rays::world.turn - 3; let k = (turn & 7) as i64; kosmos::learned(h, cost[(i - 3) % 8 * 7..(i - 3) % 8 * 7 + 7], turn, pixels[k], rooms[k]); }
        if i % 7200 == 7000 { hand::taking = 1; }
        var down = false; var x = 0.0; var y = 0.0;                              // the finger comes before the plan for the picture, as in the app
        if t >= 9 && t < 11 { hand::wanted = hand::CARVE; down = t < 10.9; x = 0.2 + 0.3 * (t - 9); y = 0.5 + 0.1 * sin(3 * t); }
        if t >= 13 && t < 15 { hand::wanted = hand::ADD; down = t < 14.9; x = 0.8 - 0.3 * (t - 13); y = 0.6 + 0.08 * cos(4 * t); }
        if down { hand::did(if hand::busy { hand::MOVED } else { hand::DOWN }, x, y); } else if hand::busy { hand::did(hand::UP, x, y); }
        hold::extra = hand::needs(h.node);
        if t < 3 { move_on(0, t); }
        else if t < 5 { move_on(1, t); }
        else if t < 9 { kosmos::zoom(0.45, 0.6, clamp((deep_in[round % 8] - kosmos::you.size) / max(9 - t, 0.1), -10, 10) * dt); }
        else if t >= 11 && t < 13 { kosmos::glide(kosmos::you.ahead, kosmos::log2_(2 * dt) + kosmos::you.size); }
        else if t >= 15 { kosmos::zoom(0.5, 0.5, clamp((far_out[(round + 1) % 8] - kosmos::you.size) / max(20 - t, 0.1), -10, 10) * dt); }
        kosmos::keep_out();
        let s = kosmos::plan(h);
        kosmos::aim();
        hand::step();
        if !phone::begin() { return 1; }
        let k = (rays::world.turn & 7) as i64;
        let n = rays::world.pixels as f64;
        pixels[k] = n; rooms[k] = if s.room > 0 { s.room } else { 1e9 };
        kosmos::picture(s, false);
        if !phone::end() { return 1; }
        let c = rays::count_of(rays::world.turn - 1);
        let turn = (rays::world.turn - 1) & 7;
        let jobs = phone::word(phone::TOLD, 512 + turn * 16 + 14) as f64; let again = phone::word(phone::TOLD, 512 + turn * 16 + 15) as f64;
        let ms: f64[7] = [2.0 * n * ns, 3.6 * n * ns + again * 0.4 * 390 * ns, (c.rays * (137.0 + hold::RAY_NS) + hold::fill_ns(c, s)) * ns, 0.03 + (1.37 * c.suns + c.scouts + 2 * jobs) * 137.0 * ns + 0.4 * n * ns, 0.02 + min(c.wishes, s.wishes) * 390.0 * ns, 0.9 * n * ns, 0.68 / clock];      // the brush: 7 times as many nodes on the phone, and not 16 times
        var sum = 0.0;
        for v, j in ms { sum += v; if cost.len < 56 { cost.push(v); } else { cost[i % 8 * 7 + j] = v; } }
        sums.push(sum); if sum > 8.333 { late += 1; }
        if sum > worst { worst = sum; second_worst = i; }
        if debug && sum > 8.333 { print("    late ", i, " round ", round, " second ", t, ": ms ", ms, " width ", rays::world.width, " ", c, " again ", again, " jobs ", jobs, " size ", kosmos::you.size - 11, " low ", kosmos::you.low, " path ", phone::word(phone::CONTROL, 20)); }
        width += rays::world.width; fine += h.fine; most_used = max(most_used, hold::used());
        if i % 7200 == 7199 {
            print("minute ", i / 7200 + 1, ": clock ", clock, ", late ", late, " of 7200, middle ", numbers::middle(sums), " ms, slowest 1 % ", numbers::at_share(sums, 0.99), ", slowest ", worst, " (second ", (second_worst % 2400) / 120.0, " of round ", second_worst / 2400, "), width ", 100 * width / 7200 / rays::world.most_width, " %, voxel ", fine / 7200, ", memory at most ", 100 * most_used, " %, strokes ", far::strokes(), ", file ", kept::whole_file(hand::whole()), " bytes");
            all_late += late; late = 0; width = 0; fine = 0; most_used = 0; worst = 0; sums.clear();
        }
    }
    look_again(120);
    save("long");
    let bad, sky = against_rule(5);
    let m = compared(1);
    save("long_right");
    let c = one(rays::Share { .. }, false);
    print("after ", minutes, " minutes: late ", 100.0 * all_late / (minutes * 7200), " %; wrong ", bad, " % against the rule, sky ", sky, " %, ", m.far_shape, " % shape and ", m.far_light, " % light against a new picture");
    if bad > 3 || all_late > minutes * 72 { wrong += 1; print("  WRONG"); }              // at least 99 of 100 in time
    return wrong;
}

// As on the phone: strokes, leave, open again, one more stroke. The light in the grooves must be right before and after.
fn light_in_grooves() -> i32 {
    kept::start = 7; far::start_number(7);
    kosmos::stand(rays::Vec { 0.3, 0.8, 0.52 }, 1.7); kosmos::turn_head(0, -0.22);
    kosmos::forget_all = true;
    kept::begin();
    var wrong: i32 = 0;
    kosmos::first_view(100); rest(40);
    let xs: f64[12] = [0.15, 0.45, 0.7, 0.2, 0.5, 0.7, 0.25, 0.5, 0.75, 0.35, 0.475, 0.6]; let ys: f64[12] = [0.55, 0.62, 0.52, 0.75, 0.68, 0.72, 0.6, 0.575, 0.55, 0.8, 0.8, 0.8];
    for s in 5 {
        if s < 4 {
            hand::wanted = if s == 1 || s == 2 { hand::ADD } else { hand::CARVE };
            for i in 15 {
                let u = i / 14.0 * 2; let k = 3 * s + min(floor(u) as i64, 1); let v = u - floor(min(u, 1.999));
                one_with(i < 14, xs[k] + (xs[k + 1] - xs[k]) * min(v, 1), ys[k] + (ys[k + 1] - ys[k]) * min(v, 1), false);
            }
        } else {                            // open the file, as the app does
            let long = kept::whole_file(hand::whole());
            let file = copy(kept::file);
            if !kept::from_file(file[..]) { print("  WRONG: the file cannot be read"); return 1; }
            kosmos::anchored = false; kosmos::forget_all = true;
            kosmos::keep_out();
            rays::set_size(hold::usual_size());
            kosmos::first_view(-1);             // no time for more than the very first pictures: the worst case, and the same on each computer
            for i in 4 {
                slowly(if i == 0 { 6 } else { 30 }, "");
                let bad, sky = against_rule(2);
                let dark = light_against_rule(2);
                print("  after ", 6 + 30 * i, " pictures on a slow chip: shape ", bad, " % wrong, light ", dark, " % wrong");
                if dark > 4 { wrong += 1; print("  WRONG"); }
                save(str("groove", s, "_", i));
            }
        }
        if s < 4 { rest(60); } else { look_again(120); }
        save(str("groove", s));
        let bad, sky = against_rule(3);
        let dark = light_against_rule(3);
        let leans = lean_against_rule(3);
        let m = compared(1);
        save(str("groove", s, "_right"));
        print(if s < 4 { "stroke " } else { "opened again " }, s, ": against the rule: shape ", bad, " % wrong, leans ", leans, " % wrong, light ", dark, " % wrong; against a new picture: ", m.far_shape, " % and ", m.far_light, " %");
        if leans > 5 { wrong += 1; print("  WRONG"); }
        if bad > 5 || dark > 2 { wrong += 1; print("  WRONG"); }
    }
    // Closer, with the fingers on a groove: the same questions, right after the zoom and a little later.
    for s in 4 {
        for i in 60 { kosmos::zoom(0.5, 0.62, -2.3 / 60); one(rays::Share { check: 1310, .. }, false); }       // the app always looks at old pixels again, too
        for later in 2 {
            if later > 0 { look_again(60); }
            save(str("closer", s, "_", later));
            let bad, sky = against_rule(3);
            let leans = lean_against_rule(3);
            let dark = light_against_rule(3);
            print("  closer ", s, if later > 0 { ", after half a second" } else { "" }, ": view 2^", kosmos::reach() - 11, " m, shape ", bad, " % wrong, leans ", leans, " % wrong, light ", dark, " % wrong");
            if bad > 5 || leans > 5 || dark > 4 { wrong += 1; print("  WRONG"); }
        }
    }
    return wrong;
}

// Pictures at many sizes, from the ground to space and into the deep, each traced from nothing and compared with the exact rule.
export fn kosmos_check(software: bool, only: i32, clock: f64) -> i32 {
    var text: u8[>..] = [];
    if only >= 3000 && only < 3100 { return start_pc::test(only - 3000); }
    if only >= 2000 { kosmos::times = if only < 3000 { 4 } else { 2 }; }
    kosmos::telling = only >= 3100; kosmos::careful = only == 3111 || only == 3113 || only >= 3120 && (only & 1) != 0;
    if only >= 20 && only < 50 || only >= 70 && only < 100 { kosmos::times = 2; }   // in very small pictures one group of rays makes some late
    if only >= 43 && only < 50 || only == 2130 { walk_pc::window(); }
    if !phone::gpu_open() || !kosmos::open(software) { phone::trouble(text); print(text); return 1; }
    phone::gpu_about(text); print(text);
    var wrong: i32 = 0;
    if only >= 80 && only < 100 { wrong = skyline(only - 80, if clock == 0 { 1.0 } else { clock }); text.clear(); phone::trouble(text); if text.len > 0 { print("WRONG: ", text); wrong += 1; } return wrong; }
    if only >= 20 && only < 50 { return walk_pc::test(only - 20, if clock == 0 { 1.0 } else { clock }); }
    if only >= 3120 { return blotch_pc::test(only - 3120); }
    if only >= 3110 { return corner_pc::first_views(only - 3110); }
    if only >= 3100 { return corner_pc::test(only - 3100, if clock == 0 { 1.0 } else { clock }); }
    if only == 2131 { return zoom_pc::steps(); }
    if only == 2130 { return zoom_pc::watched(if clock == 0 { 1.0 } else { clock }); }
    if only >= 2100 { return zoom_pc::test(only - 2100, if clock == 0 { 1.0 } else { clock }); }
    if only >= 2000 { return busy_pc::test(only - 2000, if clock == 0 { 1.0 } else { clock }); }
    if only >= 100 { return replay(only / 100 - 1, (only % 100) / 10.0, clock, software); }
    if only >= 70 { return long_run(if only == 70 { 10 } else { only - 70 }); }
    if only >= 60 { return opens(only); }
    if only == 59 { return light_in_grooves(); }
    if only >= 50 { let at: f64[8] = [1.7, 1e-6, 1e-15, 1e-60, 300, 3e6, 2e4, 1e-300]; wrong = works(at[only - 50], only - 50); text.clear(); phone::trouble(text); if text.len > 0 { print("WRONG: ", text); wrong += 1; } return wrong; }
    let sizes: f64[12] = [0.5, 1.7, 100, 20000, 3000000, 1e-6, 1e-15, 1e-60, 1e10, 1e21, 1e70, 1e86];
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
        let rounds = settle_down(200);
        save(str("size", i));
        let step: i32 = if software { 5 } else { 16 };
        let bad, sky = against_rule(step);
        let dark = light_against_rule(step);
        let leans = lean_against_rule(step);
        let near = kosmos::you.near; let low = kosmos::you.low;
        print("size ", size, " m: eye 2^", low, " x ", near, " units from the stone; ", rounds, " pictures, ", phone::word(phone::CONTROL, 0), " nodes, sky ", sky, " %, wrong ", bad, " %, light wrong ", dark, " %, leans wrong ", leans, " %; way there ", ready - start, " s, all ", phone::now() - start, " s");
        if bad > 50 || debug { beginning(16); if debug { beginning(80); beginning(144); beginning(208); } }
        if rounds < 0 || bad > 3 || dark > 3 || leans > 5 { print("  WRONG"); wrong += 1; }
    }
    text.clear();
    phone::trouble(text);
    if text.len > 0 { print("WRONG: ", text); wrong += 1; }
    phone::gpu_close();
    return wrong;
}
