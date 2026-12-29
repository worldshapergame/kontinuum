// The owner kept zooming into a corner of something that was placed, and dark blotches grew in the picture (0.2.6). They were stone, not sky, so no test before had seen them.
// Here a finger does the same, at the prices of the phone. Pictures on the way are kept, and afterwards the same places are drawn once more in peace, the usual way: that is how they should look.
// tests/dark.py holds the two against each other. For tests/run.py, kosmos 3120 to 3125. docs/19-THE-CORNER.md
import std;
import math;
import phone;
import rays;
import far;
import hold;
import kosmos;
import kosmos_pc;
import hand;
import kept;
import corner_pc;
namespace blotch_pc;

let STEP_NS = 30.0;                         // of one step on the phone, about
let SHOTS: i64 = 8; let SPOT: i32 = 13;
struct Kept { you: kosmos::You, width: i32, depth: f64 }

fn normal_at(x: f64, y: f64) -> f64, rays::Vec, rays::Vec {                      // how far the stone is there, which way it looks, and where it is
    let d = kosmos::look_through(x, y);
    let list = far::list(d);
    let t = far::trace(kosmos::EYE, list, kosmos::pixel(), 1e30, 2147483647);
    if t < 0 || far::hit() == 1 { return -1, d, d; }
    far::copy_spot(kosmos::SPARE, kosmos::EYE);
    far::move(kosmos::SPARE, d * t, kosmos::you.low);
    var n: f64[3] = [0; 3];
    far::field(kosmos::SPARE, n);
    return t, rays::unit(far::vec(n)), d * t;
}
// The finger looks for a crease near where it is: where two surfaces meet and look at each other.
fn find_crease(r: f64) -> f64 {
    var x: f64[17] = [0; 17]; var y: f64[17] = [0; 17]; var t: f64[17] = [0; 17]; var n: rays::Vec[17] = [rays::Vec { 0, 0, 0 }; 17]; var p: rays::Vec[17] = [rays::Vec { 0, 0, 0 }; 17];
    for i in 17 {
        let k = if i == 0 { 0.0 } else if i < 9 { r } else { 0.4 * r };
        x[i] = clamp(corner_pc::at_x + k * cos(i * 0.785), 0.05, 0.95); y[i] = clamp(corner_pc::at_y + 0.5 * k * sin(i * 0.785), 0.1, 0.9);
        let a, b, c = normal_at(x[i], y[i]); t[i] = a; n[i] = b; p[i] = c;
    }
    var best = 0.0; var one = 0; var two = 0;
    for i in 17 { for j in 17 {
        if i == j || t[i] < 0 || t[j] < 0 { continue; }
        let way = p[j] - p[i]; let l = sqrt(rays::dot(way, way));
        if l <= 0 || rays::dot(n[j] - n[i], way) >= 0 { continue; }              // they look away from each other: an edge
        let off = (x[i] - corner_pc::at_x) * (x[i] - corner_pc::at_x) + (y[i] - corner_pc::at_y) * (y[i] - corner_pc::at_y);
        let much = (1 - rays::dot(n[i], n[j])) / (1 + 20 * off) / (1 + 2 * abs(t[i] - t[j]) / min(t[i], t[j]));
        if much > best { best = much; one = i; two = j; }
    } }
    if best < 0.1 { return best; }
    var ax = x[one]; var ay = y[one]; var bx = x[two]; var by = y[two];
    for go in 12 {
        let mx = (ax + bx) / 2; let my = (ay + by) / 2;
        let a, b, c = normal_at(mx, my);
        if a < 0 { break; }
        if rays::dot(b, n[one]) > rays::dot(b, n[two]) { ax = mx; ay = my; } else { bx = mx; by = my; }
    }
    corner_pc::at_x = ax; corner_pc::at_y = ay;
    return best;
}
fn twelve() {
    kept::start = 77; far::start_number(77);
    kosmos_pc::start_at(1.7, -0.6);
    kept::begin();
    for s in 12 {
        let u = s / 11.0;
        let a = 0.35 + 0.3 * u; let b = 0.8 - 0.5 * u;
        corner_pc::stroke(if s % 4 == 3 { hand::CARVE } else { hand::ADD }, [[0.15 + 0.1 * u, a], [0.5, 0.5 + 0.1 * sin(s * 2.0)], [0.85, b]]);
    }
}
fn save_as(name: const u8[:], k: i64) { kosmos_pc::save(str(name, k, "_w", rays::world.width)); }
// kind: +1 the careful way, +2 a crease and not an edge, +4 the head turns, too
fn test(kind: i64) -> i32 {
    far::trace_steps(6000);
    twelve();
    let crease = (kind & 2) != 0; let turning = (kind & 4) != 0;
    kosmos::anchored = false; kosmos::forget_all = true;
    kosmos::keep_out(); kosmos::measure();
    rays::set_size(hold::usual_size());
    if kosmos::first_view(3) == 0 { return 1; }
    var h = hold::Hold { .. };
    let ns = 0.000001 * 569344.0 / rays::world.room;
    var cost: f64[>..] = []; var pixels: f64[>..] = []; var rooms: f64[>..] = [];
    var kept_: Kept[>..] = [];
    corner_pc::at_x = 0.5; corner_pc::at_y = 0.5;
    if crease { find_crease(0.3); } else { corner_pc::find_edge(0.3); }
    let begun = kosmos::reach();
    var t = 0.0; var last = 8.0; var i = 0; var next = 0.5; var late = 0; var worst = 0.0; var sum_ms = 0.0; var moved = 0; var off = 0.0; var wrong = 0;
    loop {
        if i >= 4 { let n = i - 4; kosmos::learned(h, cost[n * 7..n * 7 + 7], rays::world.turn - 4, pixels[n], rooms[n]); }
        let dt = if i < 20 { 1 / 120.0 } else { clamp(ceil(last / 8.4), 1, 12) / 120 };
        if i >= 20 {
            if crease { find_crease(0.06); } else { corner_pc::find_edge(0.06); }
            if turning { kosmos::turn_head(35 * PI / 180 * dt * (if (t * 1.3) % 2 < 1 { 1 } else { -1 }), 10 * PI / 180 * dt * (if (t * 1.7) % 2 < 1 { 1 } else { -1 })); }
            kosmos::zoom(corner_pc::at_x, corner_pc::at_y, kosmos::in_steps(if t % 1 < 0.8 { -6.5 * dt } else { 0 }));      // one pinch after the other
            t += dt;
        }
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
        pixels.push(n); rooms.push(if s.room > 0 { s.room } else { 1e9 });
        last = sum;
        if i >= 20 { moved += 1; sum_ms += sum; worst = max(worst, sum); if sum > 8.4 { late += 1; } }
        i += 1;
        if t >= next && kept_.len < SHOTS {
            save_as("shown", kept_.len);
            let bad, sky = kosmos_pc::against_rule(5);
            print("  ", kept_.len, ": after ", begun - kosmos::reach(), " doublings ", rays::world.width, " wide, ", bad, " % is not where the rule says, sky ", sky, " %");
            if kept_.len > 0 { off += bad / (SHOTS - 1); } if sky > 1 { wrong += 1; print("WRONG: sky in the stone"); }
            far::copy_spot(SPOT + kept_.len as! i32, kosmos::EYE);
            kept_.push(Kept { kosmos::you, rays::world.width, begun - kosmos::reach() });
            next += 0.7;
        }
        if kept_.len >= SHOTS { break; }
    }
    print("kind ", kind, ": ", moved, " pictures while zooming, ", begun - kosmos::reach(), " doublings, ", sum_ms / moved, " ms each, longest ", worst, ", late ", late);
    // 0.2.6 had 30 to 80 %, 60 to 140 ms a picture and one of 370 to 880 ms.
    if off > 15 { wrong += 1; print("WRONG: ", off, " % of the picture is not where the stone is"); }
    if sum_ms / moved > 18 || worst > 60 { wrong += 1; print("WRONG: too slow"); }
    kosmos::careful = false;
    kosmos::pipes.fill = phone::pipe("k_fill"); kosmos::pipes.ray = phone::pipe("k_ray"); kosmos::pipes.sun = phone::pipe("k_sun"); kosmos::pipes.make = phone::pipe("k_make"); kosmos::pipes.redo = phone::pipe("k_redo");
    for k, at in kept_ {
        kosmos::you = k.you; far::copy_spot(kosmos::EYE, SPOT + at as! i32);
        kosmos::anchored = false; kosmos::measure(); kosmos::forget_all = true;
        rays::set_size(k.width);
        if kosmos::first_view(3) == 0 { return 1; }
        rays::set_size(k.width);
        for more in 40 { kosmos_pc::one(rays::Share { .. }, more == 10); }
        let bad, sky = kosmos_pc::against_rule(5);
        print("  ", at, ": depth ", k.depth, " width ", k.width, " the right picture is ", bad, " % off the rule, sky ", sky, " %");
        save_as("right", at);
    }
    return wrong as! i32;
}
