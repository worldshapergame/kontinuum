// Is there stone in the sky while you zoom? In and out, slow, fast, and as fast as fingers can, on bare ground, between strokes, at the edge of the planet, with a turn in the same movement, and with
// pictures that come too late. Until 0.2.3 no test had looked: the zooms of busy_pc.goose look down so steeply that there is no sky, and the phone's own check (witness.goose) counted a zoom as "quiet".
// For tests/run.py, kosmos 2100 to 2131. docs/16-SKY-WHILE-ZOOMING.md
import std;
import math;
import phone;
import rays;
import hold;
import far;
import numbers;
import kosmos;
import hand;
import kosmos_pc;
import busy_pc;
import walk;
import walk_pc;
import witness;
namespace zoom_pc;

// among: first so many doublings nearer, into the middle of the strokes, and then the head goes up until the ridges stand before the sky.
// seconds: it ends in the middle of the movement, and the last picture is held against the right one.
// size: metres to the next stone at first. zoom: doublings a second. back: in and out again, so many times a second. x, y: where the fingers are. right, up: degrees a second in the same movement.
struct Way { name: u8[..52], size: f64 = 1.7, pitch: f64 = -0.15, zoom: f64, back: f64 = 0, x: f64 = 0.5, y: f64 = 0.55, right: f64 = 0, up: f64 = 0, used: bool = false, among: f64 = 0, seconds: f64 = 0.6 }
fn ways() -> Way[30] {
    [Way { name: "in, slow", zoom: -1, .. }, Way { name: "in, fast", size: 20, zoom: -6, .. }, Way { name: "in, as fast as fingers can", size: 100, zoom: -10, .. },
     Way { name: "out, slow", zoom: 1, .. }, Way { name: "out, fast", size: 0.05, zoom: 6, .. }, Way { name: "out, as fast as fingers can", size: 0.05, zoom: 10, .. },
     Way { name: "in and out", zoom: 8, back: 3, .. }, Way { name: "strokes, in, slow", size: 6, zoom: -1, used: true, .. }, Way { name: "strokes, in, fast", size: 20, zoom: -5, used: true, .. },
     Way { name: "strokes, out, slow", size: 0.5, zoom: 1, used: true, .. }, Way { name: "strokes, out, fast", size: 0.1, zoom: 6, used: true, .. }, Way { name: "strokes, in and out", zoom: 8, back: 3, used: true, .. },
     Way { name: "strokes, in, to the sky", size: 4, zoom: -4, y: 0.2, used: true, .. }, Way { name: "strokes, in, and turning", size: 8, zoom: -4, right: 60, up: 20, used: true, .. }, Way { name: "strokes, out, and turning", size: 0.3, zoom: 4, right: 60, up: -20, used: true, .. },
     Way { name: "from space, in", size: 2e7, zoom: -5, y: 0.45, .. }, Way { name: "to space, out", size: 3e4, zoom: 5, .. }, Way { name: "the whole planet, out", size: 1.5e6, zoom: 6, y: 0.5, .. }, Way { name: "the whole planet, in and out", size: 3e6, zoom: 8, back: 3, y: 0.4, .. },
     Way { name: "300 m, out, and turning", size: 300, zoom: 4, right: 60, .. }, Way { name: "10^-6 m, out, fast", size: 1e-6, zoom: 6, .. }, Way { name: "10^-6 m, in, fast", size: 1e-6, zoom: -6, .. },
     Way { name: "among ridges, out, slow", pitch: 0.9, zoom: 1, used: true, among: -4, .. }, Way { name: "among ridges, out, fast", pitch: 0.8, zoom: 6, used: true, among: -5, .. }, Way { name: "among ridges, in, slow", pitch: 0.7, zoom: -1, used: true, among: -2, .. },
     Way { name: "among ridges, in, fast", pitch: 0.4, zoom: -6, used: true, among: -1, .. }, Way { name: "among ridges, in and out", pitch: 0.8, zoom: 8, back: 3, used: true, among: -3, .. }, Way { name: "among ridges, a hard pinch", pitch: 0.45, zoom: 16, back: 4, used: true, among: -3, .. },
     Way { name: "among ridges, out, and turning", pitch: 0.9, zoom: 5, right: 90, up: -20, used: true, among: -4, .. }, Way { name: "among ridges, in, and turning", pitch: 0.4, zoom: -5, right: 90, up: 20, used: true, among: -2, .. }]
}
// Holds the newest picture against the exact rule: every step-th pixel in both directions where stone and sky meet, a few others, and around each wrong one all that are wrong, too.
struct Found { many: f64 = 0, stone: f64 = 0, sky: f64 = 0, empty: f64 = 0 }
var map: u8[>..];                           // . sky, # stone, o stone in the sky, X sky in the stone
fn look(step: i32) -> Found {
    let w = &rays::world; var m = Found { .. };
    var p = rays::push(w.eye, w.eye);
    p.at_now = w.places[1 - w.slot]; p.lead_x = step;
    guard phone::begin() else { return m; }
    phone::run(kosmos::pipes.peek, p, (w.width / step + 8) / 8, (w.height / step + 8) / 8);
    guard phone::end() else { return m; }
    let across = (w.width + step - 1) / step; let wide = w.width / step; let high = w.height / step;
    var empty: bool[>..] = []; var asked: bool[>..] = []; var next: i32[>..] = [];
    map.clear();
    for y in high { for x in wide { let e = (phone::word(phone::TOLD, 1024 + 2 * (y * across + x) + 1) >> 30 & 1) != 0; empty.push(e); asked.push(false); map.push(if e { '.' } else { '#' }); if e { m.empty += 1; } } }
    m.many = empty.len;
    for y in high { for x in wide {
        let i = y * wide + x; let e = empty[i];
        if x > 0 && empty[i - 1] != e || x < wide - 1 && empty[i + 1] != e || y > 0 && empty[i - wide] != e || y < high - 1 && empty[i + wide] != e || (x + 3 * y) % 7 == 0 { next.push(i); asked[i] = true; }
    } }
    var at = 0;
    while at < next.len {
        let i = next[at]; at += 1;
        let x = i % wide; let y = i / wide; let e = empty[i];
        let px = x * step + step / 2 + 0.5; let py = y * step + step / 2 + 0.5;
        var wrong = kosmos_pc::sky_at(px, py) != e;
        if wrong && (kosmos_pc::sky_at(px + 1, py) == e || kosmos_pc::sky_at(px - 1, py) == e || kosmos_pc::sky_at(px, py + 1) == e || kosmos_pc::sky_at(px, py - 1) == e) { wrong = false; }      // an edge may be off by a pixel
        if !wrong { continue; }
        if e { m.sky += 1; map[i] = 'X'; } else { m.stone += 1; map[i] = 'o'; }
        for j in [if x > 0 { i - 1 } else { i }, if x < wide - 1 { i + 1 } else { i }, if y > 0 { i - wide } else { i }, if y < high - 1 { i + wide } else { i }] { if !asked[j] { asked[j] = true; next.push(j); } }
    }
    var rows: u8[>..] = [];
    for c, i in map { if i % wide == 0 { rows.push('\n'); } rows.push(c); }
    map.clear(); for c in rows { map.push(c); }
    return m;
}
// How bright each place of 8 x 8 pixels is on the screen, with everything: light of the sun, light that bounces, and how wide the eye is open. Until 0.2.3 the tests only compared what the pixels
// see and if the sun shines there. So half of a picture could be a flat grey while they said that all was well.
fn on_screen(out: f64[>..]&) {
    out.clear();
    var told: u32[>..] = [];
    for i in 128 { told.push(phone::word(phone::TOLD, 512 + i)); }               // the picture lies on these for a moment
    if phone::begin() { phone::copy_picture(false, phone::TOLD); phone::end(); }
    let w = &rays::world; let row = w.most_width as i64;
    for y in w.height / 8 { for x in w.width / 8 {
        var sum = 0.0;
        for k in 16 { sum += phone::word(phone::TOLD, (y * 8 + k / 4 * 2) * row + x * 8 + k % 4 * 2) >> 8 & 255; }
        out.push(sum / 16);
    } }
    for v, i in told { phone::set_word(phone::TOLD, 512 + i, v); }
}
let debug = false;                           // true: every look says what it found
fn test(kind: i64, clock: f64) -> i32 {
    far::trace_steps(6000);
    let list = ways(); let way = list[kind];
    if way.used { busy_pc::much_used(118); }
    if way.among != 0 {
        kosmos_pc::start_at(1.7, -0.6);
        for i in 20 { kosmos::zoom(0.5, 0.55, way.among / 20); }
        kosmos::turn_head(0, way.pitch);
    } else { kosmos_pc::start_at(way.size, way.pitch); }
    kosmos::anchored = false; kosmos::forget_all = true;
    kosmos::keep_out(); kosmos::measure();
    rays::set_size(hold::usual_size() * 7 / 12);                                 // 224 pixels wide, as in the report of the phone
    let full = rays::world.width;
    rays::set_size(full / 2);
    if kosmos::first_view(6) == 0 { print("WRONG: no first view"); return 1; }
    rays::set_size(full);
    for i in 3 { kosmos_pc::one(rays::Share { .. }, false); }
    var h = hold::Hold { .. };
    let ns = 0.000001 * 569344.0 / rays::world.room / clock;
    var cost: f64[>..] = []; var pixels: f64[>..] = []; var rooms: f64[>..] = []; var sums: f64[>..] = [];
    var all = Found { .. }; var worst_stone = 0.0; var worst_sky = 0.0; var looks = 0.0; var bad_looks = 0.0; var late = 0.0; var width = 0.0;
    let dear: f64[2] = if way.used { [busy_pc::RAY_DEAR, busy_pc::NODE_DEAR] } else { [1.0, 1.0] };
    var t = 0.0; let warm = 40; var last = 8.0; var i = 0;
    loop {
        if i >= 4 { let n = i - 3; kosmos::learned(h, cost[n * 7..n * 7 + 7], rays::world.turn - 3, pixels[n], rooms[n]); }
        let k = i - warm;
        if t >= way.seconds { break; }
        let dt = if k < 0 { 1 / 120.0 } else { clamp(ceil(last / 8.4), 1, 12) / 120 };       // a late picture, and the next one goes twice as far, as in the app
        hold::extra = hand::needs(h.node);
        if k < 0 { kosmos::turn_head(0.0003, 0); }
        else {
            let by = way.zoom * dt * (if way.back > 0 && (t * way.back * 2) % 2 >= 1 { -1 } else { 1 });
            if way.right != 0 || way.up != 0 { kosmos::turn_head(way.right * PI / 180 * dt, way.up * PI / 180 * dt); }
            kosmos::zoom(way.x, way.y, by);
            t += dt;
        }
        kosmos::keep_out();
        let s = kosmos::plan(h);
        let c = kosmos_pc::one(s, false);
        let turn = (rays::world.turn - 1) & 7; let n = rays::world.pixels as f64;
        let jobs = phone::word(phone::TOLD, 512 + turn * 16 + 14) as f64; let again = phone::word(phone::TOLD, 512 + turn * 16 + 15) as f64;
        let ms: f64[7] = [2.0 * n * ns, 3.6 * n * ns + again * 390 * dear[1] * ns, (c.rays * (137.0 + hold::RAY_NS) + hold::fill_ns(c, s)) * dear[0] * ns, 0.03 + (busy_pc::SUN_DEAR * c.suns + c.scouts + 2 * jobs) * 137.0 * ns + 0.4 * n * ns, 0.02 + min(c.wishes, s.wishes) * 390.0 * dear[1] * ns, 0.9 * n * ns, 0.68 / clock];
        var sum = 0.0;
        for x in ms { sum += x; cost.push(x); }
        pixels.push(n); rooms.push(if s.room > 0 { s.room } else { 1e9 });
        i += 1; last = sum;
        if k < 0 { continue; }
        sums.push(sum); width += rays::world.width; if sum > 8.333 { late += 1; }
        if k % 5 != 4 && k > 2 { continue; }                                     // the first three pictures of the movement, and then every fifth
        let m = look(3);
        let stone = 100 * m.stone / m.many; let sky = 100 * m.sky / m.many;
        looks += 1; if m.stone > 0 { bad_looks += 1; }
        if debug || clock > 1 { print("    ", k, " t ", t, ": stone in the sky ", stone, " %, sky in the stone ", sky, " %, sky ", 100 * m.empty / m.many, " % ms ", sum, " width ", rays::world.width, " ", c, " share ", s, " size ", kosmos::reach() - 11); if stone > 0.2 || sky > 0.2 { print(map); } }
        if stone > worst_stone || looks == 1 { worst_stone = max(stone, worst_stone); kosmos_pc::save(str("zoom", kind, "_worst")); }
        worst_sky = max(worst_sky, sky);
        all.many += m.many; all.stone += m.stone; all.sky += m.sky; all.empty += m.empty;
    }
    var ours: f64[>..] = []; var right: f64[>..] = [];
    on_screen(ours); kosmos_pc::save(str("zoom", kind, "_last"));
    let g = kosmos_pc::compared(1);
    on_screen(right); kosmos_pc::save(str("zoom", kind, "_right"));
    // The eye needs a moment to get used to the dark. So the whole picture may be a little brighter or darker, evenly: by a third at the most. Glare is more than that.
    var ratios: f64[>..] = [];
    for v, i in ours { if v > 4 && right[i] > 4 { ratios.push(right[i] / v); } }
    let even = if ratios.len > 0 { clamp(numbers::middle(ratios), 0.75, 1.33) } else { 1.0 };
    var off = 0.0; var far_off = 0.0;
    for v, i in ours { let e = abs(min(v * even, 255) - right[i]); if e > 24 { off += 1; } if e > 60 { far_off += 1; } }
    let places = max(ours.len, 1) / 100.0;
    let n = max(all.many, 1) / 100; let l = max(sums.len, 1) as f64;
    var text: u8[>..] = [];
    let v = [clock, all.stone / n, worst_stone, 100 * bad_looks / max(looks, 1), all.sky / n, worst_sky, all.empty / n, numbers::middle(sums), numbers::at_share(sums, 0.99), 100 * late / l, width / l, off / places, far_off / places, g.far_shape];
    let names: const u8[:][14] = [": clock ", " stone in the sky while zooming % ", " worst picture % ", " pictures with any % ", " | sky in the stone % ", " worst % ", " | sky in all % ", " ms ", " slowest ", " late % ", " width ", " | last picture, as the eye sees it: wrong % ", " very wrong % ", " shape % "];
    text.append(way.name);
    for x, j in v { text.append(names[j]); numbers::put(text, x, 2); }
    print(text, " | looks ", looks as i64);
    let good = all.stone / n <= 0.02 && worst_stone <= 0.1 && all.sky / n <= 0.1 && worst_sky <= 0.3; let clean = off / places <= 12 && far_off / places <= 3;
    if all.empty / n < 1 { print("WRONG: there was no sky to look at"); return 1; }
    if !good { print("WRONG: stone in the sky, or sky in the stone"); }
    if !clean { print("WRONG: the last picture does not look like the right one"); }
    return if good && clean { 0 } else { 1 };
}

// Zooming out must not bring the eye nearer to the stone, nor through it. No pictures, only the way of the eye: 200 times in between the strokes and ridges, and out again, with the fingers and the head anywhere.
// Until 0.2.3 the eye could go back into the stone behind it, and was 10^-7 m from it in the next picture.
fn steps() -> i32 {
    busy_pc::much_used(118);
    var bad = 0; var worst = 0.0; var inside = 0; var deep = 0.0; var grown = 0.0; var jumps = 0; var jump = 0.0; var through = 0;
    for n in 200 {
        kosmos_pc::start_at(1.7, -0.6);
        let x = 0.2 + 0.6 * busy_pc::chance(); let y = 0.3 + 0.5 * busy_pc::chance(); let far_in = -2 - 4 * busy_pc::chance();
        kosmos::turn_head(if n % 2 == 0 { 0 } else { busy_pc::chance() * 6.28 }, 0);
        for i in 20 { kosmos::zoom(x, y, far_in / 20); }
        kosmos::turn_head(0, 0.2 + 0.8 * busy_pc::chance()); kosmos::keep_out();
        let begun = kosmos::reach(); var top = begun; var fall = 0.0;
        let turn = if n % 3 == 0 { 0.0 } else { 90 * PI / 180 / 120 };
        for i in 72 {
            let before = kosmos::reach(); far::copy_spot(kosmos::SPARE, kosmos::EYE);
            kosmos::turn_head(turn, -0.25 * turn); kosmos::zoom(0.5, 0.55, 5 / 120.0); kosmos::keep_out();
            if kosmos::you.near <= 0 { inside += 1; }
            if kosmos::reach() - before > 0.7 { jumps += 1; } jump = max(jump, kosmos::reach() - before);
            let way = far::way(kosmos::EYE, kosmos::SPARE, kosmos::you.low); let gone = kosmos::length(way);
            if gone > 0 { let there = far::list(way / gone); let hit = far::trace(kosmos::SPARE, there, 0.0001, 0.99 * gone, 2147483647); if hit >= 0 { through += 1; } }
            fall = max(fall, top - kosmos::reach()); top = max(top, kosmos::reach());
        }
        if fall > 1 { bad += 1; } worst = max(worst, fall); deep = min(deep, begun - 11); grown += (kosmos::reach() - begun) / 200;
    }
    print("200 times out by 3 doublings: in ", bad, " the eye came nearer to the stone, at worst by ", worst, " doublings. Inside the stone: ", inside, ". It began at 2^", deep, " m at the least, and is ", grown, " doublings farther in the end. Jumps away from the stone: ", jumps, " in 14400 steps, the largest ", jump, " doublings. Through stone: ", through);
    if bad > 0 || inside > 0 || through > 20 { print("WRONG: zooming out brought the eye nearer to the stone, or through it"); return 1; }
    return 0;
}

// Does the check on the phone itself see a zoom? As in the app: three pictures are on their way at once, a late picture makes the next step larger, and witness.goose looks, not this test.
// In slowly, in fast with a turn, out fast with a turn, out slowly, among the ridges. The engine of 0.2.2 has stone in the sky there, so this must say WRONG with it. docs/16-SKY-WHILE-ZOOMING.md
fn watched(clock: f64) -> i32 {
    if !phone::screen_open() { var why: u8[>..] = []; phone::trouble(why); print("WRONG: ", why); return 1; }
    busy_pc::much_used(118);
    kosmos_pc::start_at(1.7, -0.6);
    for i in 20 { kosmos::zoom(0.5, 0.55, -0.1); }
    kosmos::turn_head(0, 0.4);
    kosmos::anchored = false; kosmos::forget_all = true;
    kosmos::keep_out(); kosmos::measure();
    rays::set_size(hold::usual_size() * 7 / 12);
    let full = rays::world.width;
    rays::set_size(full / 2);
    if kosmos::first_view(6) == 0 { print("WRONG: no first view"); return 1; }
    rays::set_size(full);
    var h = hold::Hold { .. };
    let ns = 0.000001 * 569344.0 / rays::world.room / clock;
    var cost: f64[>..] = []; var pixels: f64[>..] = []; var rooms: f64[>..] = []; var shares: rays::Share[>..] = [];
    let speeds: f64[5] = [0, -1.5, -5, 5, 1.5]; let turns: f64[5] = [0, 0, 1, -1, 0]; let lengths: f64[5] = [0.25, 0.4, 0.5, 0.5, 0.4];
    var part: i64 = 0; var t = 0.0; var last = 8.0; var after = 0; var i = 0;
    var longest: f64[4] = [0, 0, 0, 0];      // of the processor, in seconds: takes a picture over, makes the list, sets its anchor, asks
    var asks: f64[>..] = [];
    while after < 9 {
        if !phone::frame() { print("WRONG: no picture"); return 1; }
        let zoom = if part < 5 { speeds[part] } else { 0.0 };
        let what = if witness::asked && witness::wait <= 1 { 0 } else if !witness::listed { 1 } else if !witness::placed { 2 } else { 3 };
        let begun = phone::now();
        witness::think(zoom != 0);
        longest[what] = max(longest[what], phone::now() - begun); if what == 3 && zoom != 0 && witness::first < witness::shots.len { asks.push(phone::now() - begun); }
        if i >= 3 {
            let c = rays::count_of(rays::world.turn - 3); let s = shares[i - 3]; let n = pixels[i - 3];
            var ms = walk_pc::prices(c, s, n, rays::world.turn - 3, ns, clock); ms[2] *= busy_pc::RAY_DEAR; ms[4] *= busy_pc::NODE_DEAR;
            last = 0; for x in ms { cost.push(x); last += x; }
            if i >= 4 { kosmos::learned(h, cost[(i - 3) * 7..(i - 3) * 7 + 7], rays::world.turn - 3, n, rooms[i - 3]); }
        }
        let dt = clamp(ceil(last / 8.4), 1, 12) / 120;
        hold::extra = hand::needs(h.node);
        if zoom != 0 { if turns[part] != 0 { kosmos::turn_head(turns[part] * 90 * PI / 180 * dt, turns[part] * 20 * PI / 180 * dt); } kosmos::zoom(0.5, 0.55, zoom * dt); }
        kosmos::keep_out();
        let s = kosmos::plan(h);
        kosmos::aim(); kosmos::picture(s, false); witness::look(false, hold::coming, zoom);
        if !walk::show() { print("WRONG: not shown"); return 1; }
        shares.push(s); pixels.push(rays::world.pixels); rooms.push(if s.room > 0 { s.room } else { 1e9 });
        t += dt; i += 1;
        if part < 5 { if t >= lengths[part] { part += 1; t = 0; } } else { after += 1; }
    }
    phone::idle();
    var more = 0;
    while witness::first < witness::shots.len && more < 100000 {                  // the hands are still: it works through the rest
        let what = if !witness::listed { 1 } else if !witness::placed { 2 } else { 3 };
        let begun = phone::now(); witness::think(false); longest[what] = max(longest[what], phone::now() - begun); more += 1;
    }
    var text: u8[>..] = [];
    witness::tell(text); print(text, i, " pictures, and ", more, " more for the rest. The longest that the processor had to do in one of them, ms: takes a picture over ", longest[0] * 1000, ", makes the list ", longest[1] * 1000, ", sets its anchor ", longest[2] * 1000, ", asks ", longest[3] * 1000, " (in 95 of 100 pictures while it zooms no more than ", if asks.len > 0 { numbers::at_share(asks, 0.95) * 1000 } else { 0 }, ")");
    var places = 0.0; var stone = 0.0; var sky = 0.0;
    for i in 4..8 { let s = witness::seen[i]; if s.pictures < 2 { print("WRONG: it did not look at each kind of zoom"); return 1; } places += s.places; stone += s.stone; sky += s.sky; }
    var where = 0.0; var off = 0.0; for s in witness::seen { where += s.asked; off += s.off; }
    if where < 100 || off > 0.02 * where { print("WRONG: is the stone where it should be? ", off, " of ", where, " places are not"); return 1; }
    if 100 * stone / places > 0.02 || 100 * sky / places > 0.2 { print("WRONG: it says that the picture is not right"); return 1; }
    return 0;
}
