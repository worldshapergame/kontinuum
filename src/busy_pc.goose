// A much used place without a phone: 133 strokes with 1,127 pieces, about as many as in the kosmos of the owner on 28 December 2026, and then the zoom and the brush for a second, at the prices of that phone.
// Every twelfth picture is held against the exact rule: what is black and should not be? For tests/run.py, kosmos 2000 to 2015. docs/15-ZOOM-AND-BRUSH.md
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
import kosmos_pc;
namespace busy_pc;

var dice: u32 = 1;
fn chance() -> f64 { dice = dice * 1664525 + 1013904223; return (dice >> 8 & 65535) / 65535.0; }

// The way of the eye in a zoom as it was until 0.2.3. The strokes of these tests are laid with it, so that the place stays the same from version to version and the numbers can be compared.
var as_before: bool = false;
fn go(by: f64) {
    if !as_before { kosmos::zoom(0.5, 0.55, by); return; }
    if by == 0 { return; }
    let you = &kosmos::you;
    kosmos::measure();
    let old_up, high = kosmos::from_planet(kosmos::EYE);
    let was = you.near;
    var d = kosmos::look_through(0.5, 0.55);
    let list = far::list(d);
    var t = far::trace(kosmos::EYE, list, kosmos::pixel(), 1e30, 2147483647);
    if t < 0 || far::hit() == 1 { t = was; d = you.out * -1; }
    far::move(kosmos::EYE, d * (-t * (kosmos::two(by) - 1)), you.low);
    let wanted = kosmos::two(by) * was; let units = you.low;
    kosmos::measure();
    if by > 0 {
        for go in 6 {
            let here = you.near * kosmos::two(you.low - units);
            if here >= 0.8 * wanted { break; }
            far::move(kosmos::EYE, old_up * (wanted - here), units);
            kosmos::measure();
        }
    }
    you.size = kosmos::reach();
    let ground = kosmos::on_ground();
    kosmos::follow_the_ball(old_up, ground);
    kosmos::straighten(min(ground, abs(by)));
}
// The strokes, without a picture: at five sizes, half of them on the same spot. So up to 30 of them meet at one place.
fn much_used(strokes: i64) {
    kept::start = 77; far::start_number(77);
    kosmos_pc::start_at(1.7, -0.6);
    kept::begin();
    dice = 5;
    for s in strokes {
        let by = floor(chance() * 5) * 0.8 - 2.4;                                // from 5 times nearer to 2 times farther
        go(by);
        kosmos::keep_out(); kosmos::aim();
        hand::wanted = if chance() < 0.7 { hand::CARVE } else { hand::ADD };
        let x = if s % 2 == 0 { 0.35 + 0.3 * chance() } else { 0.1 + 0.8 * chance() }; let y = if s % 2 == 0 { 0.5 + 0.15 * chance() } else { 0.3 + 0.6 * chance() };
        let turn = chance() * 6.28; let wave = 4 + 8 * chance(); let long = 0.1 + 0.25 * chance();
        for i in 31 {
            let u = i / 30.0;
            hand::did(if i == 0 { hand::DOWN } else { hand::MOVED }, clamp(x + long * (u * cos(turn) * 2 + 0.25 * sin(u * wave)), 0.02, 0.98), clamp(y + long * (u * sin(turn) * 0.9 + 0.12 * cos(u * wave)), 0.15, 0.95));
            for go in 40 { if hand::next >= hand::events.len { break; } kosmos::changes = 0; hand::step(); }
        }
        hand::let_go();
        go(-by);
    }
    kosmos_pc::start_at(1.7, -0.6);
    kosmos::anchored = false; kosmos::forget_all = true;
}

// Of the newest picture: what is black, or in the shade, while the exact rule says that the sun shines on stone there. And what shines while there is only shade. Per cent of the places.
struct Dark { worked: f64 = 0, specks: f64 = 0, places: f64 = 0, holes: f64 = 0, shade: f64 = 0, bright: f64 = 0, false_stone: f64 = 0 }
let LIT: u32 = 1 << 26;
fn look_at(m: Dark&, step: i32, grooves: bool) {                               // grooves: only what a hand made
    let w = &rays::world;
    var p = rays::push(w.eye, w.eye);
    p.at_now = w.places[1 - w.slot]; p.lead_x = step;
    guard phone::begin() else { return; }
    phone::run(kosmos::pipes.peek, p, (w.width / step + 8) / 8, (w.height / step + 8) / 8);
    guard phone::end() else { return; }
    let across = (w.width + step - 1) / step;
    for y in w.height / step { for x in w.width / step {
        let look = phone::word(phone::TOLD, 1024 + 2 * (y * across + x) + 1);
        let empty = (look >> 30 & 1) != 0; let lit = !empty && (look & LIT) != 0;
        if grooves && (empty || (look >> 22 & 7) < 5) { continue; }
        var sunny = 0; var shady = 0; var sky = 0;
        for k in 5 {
            let px = x * step + step / 2 + 0.5 + (if k == 1 { 1.5 } else if k == 2 { -1.5 } else { 0 }); let py = y * step + step / 2 + 0.5 + (if k == 3 { 1.5 } else if k == 4 { -1.5 } else { 0 });
            let d = rays::unit(kosmos::you.ahead + kosmos::you.right * ((px - w.width / 2.0) * w.size) - kosmos::you.up * ((py - w.height / 2.0) * w.size));
            let list = far::list(d);
            let t = far::trace(kosmos::DRAWN, list, w.size, 1e30, 2147483647);
            if far::hit() == -1 { break; }
            if t < 0 || far::hit() == 1 { sky += 1; continue; }
            far::copy_spot(kosmos::SPARE, kosmos::DRAWN);
            far::move(kosmos::SPARE, d * t, kosmos::you.low);
            var n: f64[3] = [0; 3];
            far::field(kosmos::SPARE, n);
            let out = rays::unit(far::vec(n));
            if rays::dot(out, kosmos::sunward) <= 0 { shady += 1; continue; }
            far::move(kosmos::SPARE, out * (4 * w.size * t + 3), kosmos::you.low);
            let to = far::list(kosmos::sunward);
            let s = far::trace(kosmos::SPARE, to, 0.004, 1e30, 2147483647);
            if far::hit() == -1 { break; }
            if s < 0 || far::hit() == 1 { sunny += 1; } else { shady += 1; }
            if k == 0 && !empty && lit { break; }                                // most pixels: nothing more to ask
        }
        m.places += 1;
        if sky == 5 && !empty { m.false_stone += 1; }
        if sunny + shady == 5 && empty { m.holes += 1; }
        if sunny == 5 && !empty && !lit { m.shade += 1; }
        if sunny > 0 && shady + sky == 0 && !empty && (look >> 22 & 7) >= 5 { m.worked += 1; if !lit { m.specks += 1; } }       // stone that a hand made: WORKED in shaders/kosmos/rule.glsl
        if shady == 5 && lit { m.bright += 1; }
    } }
}

struct Way { name: u8[..44], zoom: f64 = 0, right: f64 = 0, carve: bool = false, add: bool = false, near: f64 = 0, bare: bool = false, once: bool = false, low_sun: f64 = 0 }
let RAY_DEAR = 3.0; let NODE_DEAR = 2.5; let SUN_DEAR = 1.37;   // where many strokes meet, a ray and a node take so many times as long as on bare ground: measured on the software chip. In 0.2.2 it was 19 and 25. A light ray asks the rule since 0.2.3: 1.37 times the price of before (SUN_DEAR)
fn ways() -> Way[16] {
    [Way { name: "quiet", .. }, Way { name: "zooming in, 2", zoom: -2, .. }, Way { name: "zooming in, 6", zoom: -6, .. }, Way { name: "zooming out, 2", zoom: 2, near: -4, .. }, Way { name: "zooming out, 6", zoom: 6, near: -4, .. },
     Way { name: "zooming in and out", zoom: 99, .. }, Way { name: "carving", carve: true, .. }, Way { name: "adding", add: true, .. }, Way { name: "carving and turning", carve: true, right: 20, .. }, Way { name: "carving, 8 times nearer", carve: true, near: -3, .. },
     Way { name: "carving on bare ground", carve: true, bare: true, .. }, Way { name: "zooming in on bare ground, 6", zoom: -6, bare: true, .. },
     Way { name: "one groove, then rest", carve: true, bare: true, once: true, .. }, Way { name: "one more groove, then rest", carve: true, once: true, .. },
     Way { name: "zooming in, 8, low sun", zoom: -8, bare: true, low_sun: 0.12, .. }, Way { name: "zooming out, 8, low sun", zoom: 8, near: -8, bare: true, low_sun: 0.12, .. }]
}
let debug = false;                           // true: every picture says what it did
fn test(kind: i64, clock: f64) -> i32 {
    far::trace_steps(3000);
    let list = ways(); let way = list[kind];
    as_before = true;
    much_used(if way.bare { 0 } else { 118 });
    if way.low_sun != 0 {                                                        // where the sun stands so high above the ground (a sine)
        let s = kosmos::sunward; let q = rays::unit(rays::Vec { -s.y, s.x, 0 });
        kosmos::stand(rays::unit(s * way.low_sun + q), 1.7); kosmos::turn_head(0, -0.6);
        kosmos::anchored = false; kosmos::forget_all = true;
    }
    if way.near != 0 { for i in 12 { kosmos::zoom(0.5, 0.55, way.near / 12); } }
    kosmos::keep_out(); kosmos::measure();
    rays::set_size(hold::usual_size() * 7 / 12);                                 // 224 pixels wide, as in the report
    let full = rays::world.width;
    rays::set_size(full / 2);                                                    // the first picture is the most work, and in one thread it would take too long
    if kosmos::first_view(8) == 0 { print("WRONG: no first view"); return 1; }
    rays::set_size(full);
    for i in 3 { kosmos_pc::one(rays::Share { .. }, false); }
    var h = hold::Hold { .. };
    let ns = 0.000001 * 569344.0 / rays::world.room / clock;
    var cost: f64[>..] = []; var pixels: f64[>..] = []; var rooms: f64[>..] = []; var sums: f64[>..] = [];
    var all = Dark { .. }; var worst = 0.0; var late = 0.0; var width = 0.0; var fine = 0.0; var again_all = 0.0; var again_most = 0.0;
    let warm = 40; let many = warm + 120;
    for i in many {
        if i >= 4 { let n = i - 3; kosmos::learned(h, cost[n * 7..n * 7 + 7], rays::world.turn - 3, pixels[n], rooms[n]); }
        let k = i - warm; let t = k / 120.0;
        if k == 0 { kosmos_pc::save(str("busy", kind, "_first")); }
        if k >= 0 && (way.carve || way.add) && !(way.once && k > 53) {                                    // a stroke in a third of a second, a tenth of a second without
            hand::wanted = if way.add { hand::ADD } else { hand::CARVE };
            let u = (t / 0.45) % 1 * 1.3; let s = floor(t / 0.45);
            if u < 1 { hand::did(if hand::busy { hand::MOVED } else { hand::DOWN }, if way.once { 0.5 + 0.12 * sin(4 * u) } else { 0.2 + 0.6 * u }, if way.once { 0.3 + 0.45 * u } else { 0.42 + 0.1 * s + 0.06 * sin(7 * u + s) }); } else if hand::busy { hand::did(hand::UP, 0.8, 0.5); }
        }
        hold::extra = hand::needs(h.node);
        if k < 0 { kosmos::turn_head(0.0003, 0); }
        else {
            if way.zoom != 0 { kosmos::zoom(0.5, 0.55, (if way.zoom == 99 { if k / 20 % 2 == 0 { -8.0 } else { 8.0 } } else { way.zoom }) / 120); }
            if way.right != 0 { kosmos::turn_head(way.right * PI / 180 / 120, 0); }
        }
        kosmos::keep_out();
        let s = kosmos::plan(h);
        kosmos::aim();
        hand::step();
        if !phone::begin() { return 1; }
        kosmos::picture(s, false);
        if !phone::end() { return 1; }
        let c = rays::count_of(rays::world.turn - 1);
        let turn = (rays::world.turn - 1) & 7; let n = rays::world.pixels as f64;
        let jobs = phone::word(phone::TOLD, 512 + turn * 16 + 14) as f64; let again = phone::word(phone::TOLD, 512 + turn * 16 + 15) as f64;
        let dear: f64[2] = if way.bare { [1.0, 1.0] } else { [RAY_DEAR, NODE_DEAR] };
        let ms: f64[7] = [2.0 * n * ns, 3.6 * n * ns + again * 390 * dear[1] * ns, (c.rays * (137.0 + hold::RAY_NS) + hold::fill_ns(c, s)) * dear[0] * ns, 0.03 + (SUN_DEAR * c.suns + c.scouts + 2 * jobs) * 137.0 * ns + 0.4 * n * ns, 0.02 + min(c.wishes, s.wishes) * 390.0 * dear[1] * ns, 0.9 * n * ns, 0.68 / clock];
        var sum = 0.0;
        for x in ms { sum += x; cost.push(x); }
        pixels.push(n); rooms.push(if s.room > 0 { s.room } else { 1e9 });
        if debug { var here: f64[7] = [0; 7]; for j in 7 { here[j] = phone::ms(j as! i32); } print(i, ": ms ", sum, " ", ms, " width ", rays::world.width, " fine ", h.fine, " again ", again, " ", c, " here ", here, " share ", s); }
        if k < 0 { continue; }
        sums.push(sum); width += rays::world.width; fine += h.fine; again_all += again; again_most = max(again_most, again); if sum > 8.333 { late += 1; }
        if k % (if way.carve || way.add { 12 } else { 24 }) == (if way.carve || way.add { 11 } else { 23 }) {
            var m = Dark { .. }; look_at(m, if way.once { if way.bare { 3 } else { 9 } } else { 14 }, way.once);
            let bad = 100 * (m.holes + m.shade) / max(m.places, 1);
            worst = max(worst, bad);
            all.places += m.places; all.holes += m.holes; all.shade += m.shade; all.bright += m.bright; all.false_stone += m.false_stone; all.worked += m.worked; all.specks += m.specks;
            if k % 24 == 23 || bad == worst { kosmos_pc::save(str("busy", kind, "_", k, "_w", rays::world.width)); }
        }
    }
    let n = max(all.places, 1) / 100; let l = sums.len as f64;
    kosmos_pc::save(str("busy", kind, "_last"));
    let m = kosmos_pc::compared(1);
    kosmos_pc::save(str("busy", kind, "_right"));
    var text: u8[>..] = [];
    let v = [clock, all.holes / n, all.shade / n, worst, all.bright / n, all.false_stone / n, 100 * all.specks / max(all.worked, 1), m.seen, m.blotch, m.small, numbers::middle(sums), numbers::at_share(sums, 0.99), 100 * late / l, width / l, fine / l, again_all / l, again_most];
    let names: const u8[:][17] = [": clock ", " black holes % ", " shade that is none % ", " worst % ", " | too bright % ", " stone in the sky % ", " specks % ", " | last picture: wrong % ", " blotches % ", " small ones % ", " | ms ", " slowest ", " late % ", " width ", " voxel ", " | again ", " most "];
    text.append(way.name);
    for x, j in v { text.append(names[j]); numbers::put(text, x, 2); }
    if way.once { print("  ", all.worked as i64, " places on worked stone lie in the sun"); }
    print(text, "   strokes ", far::strokes(), " pieces ", far::pieces(), " view ", kosmos::reach() - 11);
    // The limits: no black, no smear, and in time. A blotch is a place of 8 x 8 pixels that is too bright or too dark, a small one is 4 x 4. While you carve, light that bounces is still on its way.
    // Out of a deep groove and 64 times farther in one second is the hardest: there some light is still a guess. And with a low sun each small wave throws a long shadow.
    let hand_there = way.carve || way.add; let hot = clock < 0.6;
    let good = all.holes / n <= 0.1 && all.shade / n <= 1.5 && (!way.once || all.worked > 100 && 100 * all.specks / all.worked <= 1) && all.false_stone / n <= 0.1 && m.blotch <= (if hand_there { 8.0 } else if way.zoom == 6 || way.low_sun > 0 { 12.0 } else { 5.0 }) && m.small <= (if hand_there { 14.0 } else if way.zoom == 6 || way.low_sun > 0 { 13.0 } else { 8.0 }) && 100 * late / l <= (if hot { 12.0 } else { 8.0 });
    if !good { print("WRONG: black, smeared, or late"); }
    return if good { 0 } else { 1 };
}
