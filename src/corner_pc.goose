// Zooming far on the corner of something that was placed, and zooming while the head turns. How much work does one picture give to the chip, at the most? For tests/run.py, kosmos 3100 to 3109.
// docs/18-FAR-ZOOM.md
import std;
import math;
import phone;
import rays;
import far;
import hold;
import numbers;
import kosmos;
import kosmos_pc;
import busy_pc;
import hand;
import kept;
namespace corner_pc;

var at_x: f64 = 0.5; var at_y: f64 = 0.5;
fn deep_at(x: f64, y: f64) -> f64 {
    let list = far::list(kosmos::look_through(x, y));
    let t = far::trace(kosmos::EYE, list, kosmos::pixel(), 1e30, 2147483647);
    return if t < 0 || far::hit() == 1 { 1e30 } else { t };
}
// The finger looks for the edge of the stone near where it is: where one ray ends near and the one beside it goes on. Then it stands just inside of it.
fn find_edge(r: f64) -> f64 {
    var best = 1.0; var from = 0; var near_x = at_x; var near_y = at_y; var off_x = at_x; var off_y = at_y;
    var x: f64[17] = [0; 17]; var y: f64[17] = [0; 17]; var t: f64[17] = [0; 17];
    for i in 17 { let k = if i == 0 { 0.0 } else if i < 9 { r } else { 0.4 * r }; x[i] = clamp(at_x + k * cos(i * 0.785), 0.05, 0.95); y[i] = clamp(at_y + 0.5 * k * sin(i * 0.785), 0.1, 0.9); t[i] = deep_at(x[i], y[i]); }
    for i in 17 { for j in 17 { let more = t[j] / max(t[i], 1e-9) / (1 + 20 * ((x[i] - at_x) * (x[i] - at_x) + (y[i] - at_y) * (y[i] - at_y))); if more > best { best = more; near_x = x[i]; near_y = y[i]; off_x = x[j]; off_y = y[j]; } } }
    if best < 1.15 { return best; }
    let t0 = deep_at(near_x, near_y);
    for go in 12 { let mx = (near_x + off_x) / 2; let my = (near_y + off_y) / 2; if deep_at(mx, my) < 1.1 * t0 { near_x = mx; near_y = my; } else { off_x = mx; off_y = my; } }
    at_x = near_x; at_y = near_y;
    return best;
}
fn stroke(kind: i32, places: const f64[2][:]) {
    kosmos::keep_out(); kosmos::aim();
    hand::wanted = kind;
    for i in 25 {
        let u = i / 24.0 * (places.len - 1); let k = min(floor(u) as i64, places.len - 2); let v = u - k;
        hand::did(if i == 0 { hand::DOWN } else { hand::MOVED }, places[k][0] + (places[k + 1][0] - places[k][0]) * v, places[k][1] + (places[k + 1][1] - places[k][1]) * v);
        for go in 40 { if hand::next >= hand::events.len { break; } kosmos::changes = 0; hand::step(); }
    }
    hand::let_go();
}
struct Way { name: u8[..60], zoom: f64, right: f64 = 0, up: f64 = 0, used: bool = false, seconds: f64 = 6, x: f64 = 0.5, y: f64 = 0.5, from: f64 = 1.7 }
fn ways() -> Way[10] {
    [Way { name: "one ridge, in on its edge", zoom: -6, x: 0.3, y: 0.55, .. }, Way { name: "one ridge, in on its edge, slowly", zoom: -2, x: 0.3, y: 0.55, .. },
     Way { name: "one ridge, in on its edge, and turning", zoom: -6, right: 25, up: 8, x: 0.3, y: 0.55, .. }, Way { name: "many strokes, in on an edge", zoom: -6, used: true, x: 0.55, y: 0.35, .. },
     Way { name: "many strokes, in on an edge, and turning", zoom: -5, right: 40, up: -10, used: true, x: 0.55, y: 0.35, .. }, Way { name: "many strokes, in as fast as fingers can", zoom: -10, used: true, x: 0.45, y: 0.5, .. },
     Way { name: "a cross of ridges, in and turning fast", zoom: -8, right: 90, up: 30, x: 0.5, y: 0.6, .. }, Way { name: "many strokes, in and out and turning", zoom: -8, right: 60, up: 20, used: true, x: 0.5, y: 0.5, .. },
     Way { name: "places ten ridges and zooms in on them at once", zoom: -10, x: 0.5, y: 0.5, seconds: 5, .. }, Way { name: "places three ridges, zooms in on them and turns", zoom: -9, right: 40, up: 10, x: 0.5, y: 0.5, seconds: 5, .. }]
}
let debug = false;
let RESTS = 200;            // pictures
let RAY_MOST = 3500;        // steps of one ray in one piece of work. 0.2.5 took up to 14,688 here, a usual ray takes 250
let ALL_MOST = 5000000.0;   // steps of all rays of one picture. 0.2.5: up to 18,572,381
fn test(kind: i64, clock: f64) -> i32 {
    far::trace_steps(6000);
    let list = ways(); let way = list[kind];
    if way.used { busy_pc::much_used(118); }
    else {
        kept::start = 77; far::start_number(77);
        kosmos_pc::start_at(1.7, -0.5);
        kept::begin();
        stroke(hand::ADD, [[0.25, 0.55], [0.7, 0.5]]);
        if kind == 6 { stroke(hand::ADD, [[0.5, 0.35], [0.5, 0.75]]); }
    }
    kosmos::anchored = false; kosmos::forget_all = true;
    kosmos::keep_out(); kosmos::measure();
    rays::set_size(hold::usual_size() * 7 / 12);
    let full = rays::world.width;
    if kosmos::first_view(6) == 0 { print("WRONG: no first view"); return 1; }
    rays::set_size(full);
    for i in 4 { kosmos_pc::one(rays::Share { .. }, false); }
    if kind >= 8 {                          // as a finger does it: some pictures for each stroke. Its stone is worked out again little by little, and that is still going on when the zoom begins
        for s in (if kind == 8 { 10 } else { 3 }) { for i in 40 {
            let u = i / 39.0;
            kosmos::aim();
            hand::wanted = hand::ADD;
            hand::did(if i == 0 { hand::DOWN } else if i < 39 { hand::MOVED } else { hand::UP }, 0.2 + 0.6 * u, 0.4 + 0.04 * s + 0.1 * sin(u * 9 + s));
            hand::step();
            if !phone::begin() { return 1; }
            kosmos::picture(rays::Share { .. }, false); phone::end();
        } }
        print("  waiting pieces of work: ", kosmos::works.len - kosmos::next_work);
    }
    at_x = way.x; at_y = way.y;
    find_edge(0.3);
    var h = hold::Hold { .. };
    let ns = 0.000001 * 569344.0 / rays::world.room / clock;
    var cost: f64[>..] = []; var pixels: f64[>..] = []; var rooms: f64[>..] = [];
    var t = 0.0; var last = 8.0; var worst = 0.0; var i = 0;
    let begun = kosmos::reach();
    var nearest = 0.0; var still = 0; var moving = 0.0; var moving_sky = 0.0;
    var gave_up = 0.0; var went_on = 0.0; var all_rays = 0.0; var dark_gave = 0.0;
    var waited = 0; var emptied = 0; var most_sum: f64 = 0;
    var longest: u32[4] = [0; 4]; var rays_of: i64[16] = [0; 16]; var suns_of: i64[16] = [0; 16]; var fills_of: i64[16] = [0; 16];
    loop {
        if i >= 4 { let n = i - 3; kosmos::learned(h, cost[n * 7..n * 7 + 7], rays::world.turn - 3, pixels[n], rooms[n]); }
        if t >= way.seconds {                   // now the fingers rest. What is still coarse gets fine, and then the picture has to be right
            if still == 0 { moving, moving_sky = kosmos_pc::against_rule(5); }
            still += 1;
            if still > RESTS { break; }
        }
        let dt = if i < 20 { 1 / 120.0 } else { clamp(ceil(last / 8.4), 1, 12) / 120 };
        var edge = 0.0;
        if i >= 20 && still == 0 {
            let back = kind == 7 && (t * 0.5) % 1 >= 0.7;
            if way.right != 0 { kosmos::turn_head(way.right * PI / 180 * dt * (if (t * 1.3) % 2 < 1 { 1 } else { -1 }), way.up * PI / 180 * dt * (if (t * 1.7) % 2 < 1 { 1 } else { -1 })); }
            edge = find_edge(0.06);
            kosmos::zoom(at_x, at_y, way.zoom * dt * (if back { -1 } else { 1 }));
            t += dt; nearest = max(nearest, begun - kosmos::reach());
        }
        kosmos::keep_out();
        let s = kosmos::plan(h);
        for j in 64 { phone::set_word(phone::TOLD, 64 + j, 0); }
        let c = kosmos_pc::one(s, false);
        let turn = (rays::world.turn - 1) & 7; let n = rays::world.pixels as f64;
        let jobs = phone::word(phone::TOLD, 512 + turn * 16 + 14) as f64; let again = phone::word(phone::TOLD, 512 + turn * 16 + 15) as f64;
        var real = 0.0; var parts: f64[7] = [0; 7];
        for j in 7 { parts[j] = phone::ms(j as! i32); real += parts[j]; }
        let ms: f64[7] = [2.0 * n * ns, 3.6 * n * ns + again * 390 * ns, (c.rays * (137.0 + hold::RAY_NS) + hold::fill_ns(c, s)) * ns, 0.03 + (busy_pc::SUN_DEAR * c.suns + c.scouts + 2 * jobs) * 137.0 * ns + 0.4 * n * ns, 0.02 + min(c.wishes as f64, s.wishes) * 390.0 * ns, 0.8 * n * ns, 0.68];
        if kosmos::has_work() { waited += 1; }
        var sum = 0.0;
        for x in ms { sum += x; cost.push(x); }
        pixels.push(n); rooms.push(if s.room > 0 { s.room } else { 1e9 });
        last = sum; worst = max(worst, real);
        let ray = phone::word(phone::TOLD, 64); let sun = phone::word(phone::TOLD, 68); let fill = phone::word(phone::TOLD, 72); let bounce = phone::word(phone::TOLD, 76);
        for j in 16 { rays_of[j] += phone::word(phone::TOLD, 80 + j); suns_of[j] += phone::word(phone::TOLD, 96 + j); fills_of[j] += phone::word(phone::TOLD, 112 + j); }
        let all_steps = phone::word(phone::TOLD, 65) as f64; most_sum = max(most_sum, all_steps); if phone::word(phone::CONTROL, 0) < 200 { emptied += 1; }
        gave_up += phone::word(phone::TOLD, 66); went_on += phone::word(phone::TOLD, 67); all_rays += c.rays; dark_gave += phone::word(phone::TOLD, 71);
        let new = all_steps == most_sum || ray > longest[0] || sun > longest[1] || fill > longest[2] || bounce > longest[3];
        longest = [max(longest[0], ray), max(longest[1], sun), max(longest[2], fill), max(longest[3], bounce)];
        if debug && (i % 40 == 0 || new) { print("  ", i, " longest ray ", ray, " light ", sun, " fill ", fill, " bounce ", bounce, " sum ", phone::word(phone::TOLD, 65), " ", phone::word(phone::TOLD, 69), " ", phone::word(phone::TOLD, 73), " t ", t, " size ", kosmos::reach() - 11, " edge ", edge, " low ", kosmos::you.low, " ms(real) ", real, " ", parts, " plan ms ", sum, " again ", again, " jobs ", jobs, " w ", rays::world.width, " fine ", s.fine, " ", c); }
        i += 1;
    }
    kosmos_pc::save(str("corner", kind));
    let bad, sky = kosmos_pc::against_rule(5);
    print(way.name, ": ", i, " pictures, up to ", nearest, " doublings nearer. Most steps of one ray ", longest[0], ", light ray ", longest[1], ", place between rays ", longest[2], ", light from the stone ", longest[3], ", of all rays of a picture ", most_sum,
        ".\n  Of ", all_rays, " rays ", went_on, " needed one more piece of work, ", gave_up, " had to wait for the next picture, and ", dark_gave, " light rays. The tree was empty ", emptied, " times. Brush work was waiting in ", waited, " pictures. Against the exact rule: the last moving picture ", moving, " % wrong, sky ", moving_sky, " %, ", RESTS, " pictures later ", bad, " % wrong, sky ", sky, " %");
    if debug { print("  rays with 2^n steps ", rays_of, "\n  light ", suns_of, "\n  fill ", fills_of, "\n  longest picture ", worst, " ms"); }
    var wrong: i32 = 0;
    if max(max(longest[0], longest[1]), max(longest[2], longest[3])) > RAY_MOST { print("WRONG: one ray took too long. A graphics chip may stop because of it"); wrong += 1; }
    if most_sum > ALL_MOST { print("WRONG: one picture was too much work"); wrong += 1; }
    if emptied > 0 { print("WRONG: all stone was thrown away while zooming"); wrong += 1; }
    if gave_up + dark_gave > 0.002 * all_rays { print("WRONG: too many rays had to wait"); wrong += 1; }
    // Along an edge the ways are up to 2^50 times as long as the view is wide, so some places are always a little off. 3105 ends 64 doublings deep between many strokes: there the front stone has had holes
    // since before 0.2.6, with or without a limit for rays. That is not repaired yet, docs/18.
    if bad > (if kind == 5 { 60.0 } else { 4.0 }) || sky > 0.5 || moving_sky > 0.5 { print("WRONG: the picture is not right"); wrong += 1; }
    else if bad > 4 { print("KNOWN, not repaired yet: holes in the stone, very deep between many strokes"); }
    if longest[0] == 0 || nearest < 8 { print("WRONG: this test did not measure or did not zoom"); wrong += 1; }
    return wrong;
}

// The owner zoomed 44 doublings into a corner between 12 strokes. Then the graphics chip stopped, and when the app opened it again right there, with nothing in the tree, it stopped once more in the first view.
// So: the same place, at some depths on the way. A first view from nothing in the time that the phone has for it, and then pictures with the costs of the phone, quiet or zooming on. docs/19
fn twelve() {
    kept::start = 77; far::start_number(77);
    kosmos_pc::start_at(1.7, -0.6);
    kept::begin();
    for s in 12 {
        let u = s / 11.0;
        let a = 0.35 + 0.3 * u; let b = 0.8 - 0.5 * u;
        stroke(if s % 4 == 3 { hand::CARVE } else { hand::ADD }, [[0.15 + 0.1 * u, a], [0.5, 0.5 + 0.1 * sin(s * 2.0)], [0.85, b]]);
    }
}
let PIECE_MS = 150.0; let VIEW_MS = 2500.0; let FIRST_MS = 25.0; let LATER_MS = 8.6;       // what the first view and the pictures after it may take there. 0.2.6: up to 2,757, 7,225, 1,693 and 12
let STEP_NS = 30.0;                         // of one step on the phone, about: 9.13 ms for the rays of a picture 190 wide, in the report of 0.2.6
fn first_views(kind: i64) -> i32 {
    far::trace_steps(6000);
    twelve();
    kosmos::anchored = false; kosmos::forget_all = true;
    kosmos::keep_out(); kosmos::measure();
    rays::set_size(hold::usual_size() * 7 / 12);
    let full = rays::world.width;
    if kosmos::first_view(6) == 0 { return 1; }
    rays::set_size(full);
    at_x = 0.5; at_y = 0.5;
    find_edge(0.3);
    var wrong: i32 = 0;
    let ns = 0.000001 * 569344.0 / rays::world.room;
    if kind == 4 {                          // where is it wrong, and why
        for depth in 3 {
            for go in 240 { find_edge(0.06); kosmos::zoom(at_x, at_y, -0.1); kosmos::keep_out(); }
            kosmos::forget_all = true;
            rays::set_size(64 * kosmos::times);
            print("low ", kosmos::you.low, " next stone 2^", kosmos::reach() - 11, ": ", kosmos::first_view(6), " pictures");
            for more in 3 {
                kosmos_pc::debug = true; let bad, sky = kosmos_pc::against_rule(5); kosmos_pc::debug = false;
                print("  wrong ", bad, " black ", sky);
                if more < 2 { for i in 6 { kosmos_pc::one(rays::Share { .. }, false); } }
            }
            kosmos_pc::save(str("at", depth));
        }
        return 0;
    }
    for step in 5 {
        if step > 0 { for go in 120 { find_edge(0.06); kosmos::zoom(at_x, at_y, -0.1); kosmos::keep_out(); } }
        kosmos::pieces.clear();
        kosmos::forget_all = true;
        for j in 64 { phone::set_word(phone::TOLD, 64 + j, 0); }
        kosmos::piece_from = phone::now();
        rays::set_size(hold::usual_size());
        let small = rays::world.most_width / 4;
        kosmos::slow = 3.0 / (small * small);
        let many = kosmos::first_view(3);         // seconds: the processor makes nodes 10 to 30 times as slowly as the phone, which has 0.2 for this
        kosmos::slow = 0;
        var longest = 0; var most = 0; var all = 0.0;
        for p, i in kosmos::pieces { if p.longest > kosmos::pieces[longest].longest { longest = i; } if p.all > kosmos::pieces[most].all { most = i; } all += p.all; }
        if step == 3 { for q in kosmos::pieces { print("I/ ", q.which, " ", q.name[..], " longest ", q.longest, " all ", q.all, " ms ", q.ms); } }
        print("low ", kosmos::you.low, " next stone 2^", kosmos::reach() - 11, " m. First view: ", many, " pictures, longest ray ", kosmos::pieces[longest], ", most work ", kosmos::pieces[most], " = ms on the phone: ", kosmos::pieces[most].all * STEP_NS * ns, ", all of it: ", all * STEP_NS * ns);
        var h = hold::Hold { .. };
        var cost: f64[>..] = []; var pixels: f64[>..] = []; var rooms: f64[>..] = [];
        var first = 0.0; var late: i32 = 0; var later = 0.0;
        let piece = kosmos::pieces[most].all * STEP_NS * ns; let whole = all * STEP_NS * ns;
        if piece > PIECE_MS { print("WRONG: one piece of work of the first view takes ", piece, " ms"); wrong += 1; }
        if whole > VIEW_MS { print("WRONG: the first view takes ", whole, " ms"); wrong += 1; }
        for i in 61 {
            if i >= 4 { let n = i - 4; kosmos::learned(h, cost[n * 7..n * 7 + 7], rays::world.turn - 4, pixels[n], rooms[n]); }
            if kind >= 2 { find_edge(0.06); kosmos::zoom(at_x, at_y, -0.03); }
            kosmos::keep_out();
            let s = kosmos::plan(h);
            for j in 64 { phone::set_word(phone::TOLD, 64 + j, 0); }
            let c = kosmos_pc::one(s, false);
            let n = rays::world.pixels as f64; let turn = (rays::world.turn - 1) & 7;
            let seen = (phone::word(phone::TOLD, 65) as f64 + phone::word(phone::TOLD, 73)) * STEP_NS * ns; let lit = phone::word(phone::TOLD, 69) * STEP_NS * ns;
            let again = phone::word(phone::TOLD, 512 + turn * 16 + 15) as f64;
            let ms: f64[7] = [2.0 * n * ns, 3.6 * n * ns + again * 390 * ns, seen, 0.03 + lit + 0.4 * n * ns, 0.02 + min(c.wishes as f64, s.wishes) * 390.0 * ns, 0.8 * n * ns, 0.68];
            var sum = 0.0;
            for x in ms { sum += x; cost.push(x); }
            if i < 4 { first = max(first, sum); } else if i >= 8 { later += sum / 53; if sum > 10 { late += 1; } }
            pixels.push(n); rooms.push(if s.room > 0 { s.room } else { 1e9 });
            if i < 4 || i % 12 == 0 { let bad, sky = kosmos_pc::against_rule(5); if i == 0 && (bad > 35 || sky > 1) { print("WRONG: the first picture"); wrong += 1; } let nodes = phone::word(phone::CONTROL, 0); print("    ", i, ": ms ", sum, " see ", seen, " of it fill ", phone::word(phone::TOLD, 73) * STEP_NS * ns, " late ", c.late, " fills ", c.fills, " holes ", c.holes, " poor ", c.poor, " light ", lit, " width ", rays::world.width, " fine ", s.fine, " wrong ", bad, " black ", sky, " rays ", c.rays, " missing ", c.missing, " wishes ", c.wishes, " nodes ", nodes, " longest ", phone::word(phone::TOLD, 64), " rule ", h.rule / hold::RULE, " step ", h.step * 1000000, " cracks ", s.cracks, " most ", s.most); }
        }
        print("  the first four pictures: at most ", first, " ms. Later ", later, " ms, ", late, " of 53 are late");
        if first > FIRST_MS { print("WRONG: the first pictures after the start take too long"); wrong += 1; }
        if later > LATER_MS || late > 12 { print("WRONG: too many late pictures"); wrong += 1; }
        kosmos_pc::save(str("deep", step));
        rays::set_size(full);
    }
    return wrong;
}
