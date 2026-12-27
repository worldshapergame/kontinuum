// Stage 1: one planet and its sun, from a grain of the ground out to where a galaxy would fit into the view, and further. This file knows where the eye and the hand are.
// Zoom moves the eye: twice as near is twice as large. It never changes the size of the body. The hand is as large as a fixed part of the view, so it carves a valley or a
// scratch, whatever one looks at. All of it is relative to how far away the nearest stone is, so nothing here has an end but the numbers of a place (256 bits).
import std;
import math;
import phone;
import place;
import rays;
namespace kosmos;

struct View {
    at: place::Place = place::Place { .. },
    right: rays::Vec = rays::Vec { 1, 0, 0 }, up: rays::Vec = rays::Vec { 0, 1, 0 }, ahead: rays::Vec = rays::Vec { 0, 0, 1 },
    unit: i32 = 150,                        // the bit that is one unit in the shaders. It goes with the distance of the nearest stone
    high: f64 = 0,                          // how far the nearest stone is, as a logarithm of steps (place::STEP)
    space: bool = false                     // so far away that one turns around the planet instead of looking around
}
var view: View;
var body: View;                             // where the body stands. The eye may be far away from it
var with_body: bool = true;                 // the eye is in its head
let EYES = 1.7;                             // metres: so high are the eyes of the body
let RADIUS = 950000.0;                      // metres
let SUN = 696000000.0;
let LEAST = 24.0; let MOST = 250.0;         // the nearest and farthest that the nearest stone may be, as a logarithm of steps: 10^-41 m, and 10^27 m, more than one can see of the universe

fn in_metres(log_steps: f64) -> f64 { exp2(log_steps - place::STEP) }
fn log2(x: f64) -> f64 { log(max(x, 1e-300)) / log(2.0) }
fn exp2(x: f64) -> f64 { exp(clamp(x, -1000, 1000) * log(2.0)) }
fn vec(v: rays::Vec) -> place::Vec3 { place::Vec3 { v: [v.x, v.y, v.z] } }
// The place so far (a logarithm of steps) from p in this direction.
fn beside(p: const place::Place&, way: rays::Vec, far: f64) -> place::Place {
    var q = p;
    let by = vec(way);
    place::go(q, by, far);
    return q;
}
fn gone(a: place::Place, b: place::Place, bit: f64) -> rays::Vec { var v = place::Vec3 { .. }; place::from(v, a, b, bit); return rays::three(v); }

// How near is the nearest stone? From this comes the unit of the shaders: 2^10 to 2^14 units lie between the eye and that stone. It changes in steps of 4.
fn measure(v: View&) {
    let bit = v.high;
    var near = place::high(v.at, max(v.unit, 12), v.unit);
    let sun = place::smooth(v.at, v.unit, 1);
    near = min(near, sun);
    if near <= 0 { return; }                                                    // in the stone: keep_out helps. A size worked out here would shrink without an end
    v.high = clamp(log2(max(near, 1)) + v.unit, LEAST, MOST);
    let units = v.high - v.unit;
    if units < 10.3 || units > 13.7 { v.unit = max((floor((v.high - 11) / 2) * 2) as i64 as! i32, 12); }
    if v.high == v.high { return; }
    v.high = bit;
}
fn at_sun(v: const View&) -> bool { return place::smooth(v.at, place::STEP, 1) < 0.3 * over_planet(v); }       // the sun is much nearer than the planet
fn out_of(v: const View&) -> rays::Vec { return rays::unit(gone(v.at, if at_sun(v) { sun() } else { planet() }, place::STEP)); }      // away from the middle of the planet, or of the sun
fn in_space(v: const View&) -> bool { return over_planet(v) > 0.5 * RADIUS; }
fn planet() -> place::Place { var m = place::Place { .. }; place::middle(m, 0); return m; }
fn over_planet(v: const View&) -> f64 { place::smooth(v.at, place::STEP, 0) }        // metres above the smooth ball

// The start: on the feet at the place where Stage 0 begins, too.
fn stand() {
    let w = &rays::world;
    view = View { .. };
    view.at = rays::whole(w.up * (rays::RADIUS + rays::ground_at(0) + EYES * rays::UNIT));
    view.unit = place::UNIT0;
    view.right = w.side; view.ahead = rays::unit(w.ahead - w.up * 0.1); view.up = rays::cross(view.right, view.ahead);
    measure(view); measure(view);
    body = view;
    with_body = true;
}

// Keeps the three directions straight, and the horizon level as long as there is one.
fn level(v: View&, how_much: f64) {
    v.ahead = rays::unit(v.ahead);
    let out = out_of(v);
    var right = rays::cross(v.ahead, out);
    let sure = sqrt(rays::dot(right, right));
    if rays::dot(right, v.right) < 0 && sure < 0.5 { right = right * -1.0; }
    let flat = v.right - v.ahead * rays::dot(v.right, v.ahead);
    v.right = if sure > 0.02 { rays::unit(rays::unit(flat) * (1 - how_much) + right / sure * how_much) } else { rays::unit(flat) };
    v.up = rays::cross(v.right, v.ahead);
}

// The direction of a place on the screen: x and y from -1 to 1, right and up. The height of the picture is always 50 degrees.
fn through(v: const View&, x: f64, y: f64) -> rays::Vec {
    let t = tan(25.0 * PI / 180); let w = rays::world.width / rays::world.exact;
    return rays::unit(v.ahead + v.right * (x * t * w) + v.up * (y * t));
}
let SKY = 1e8;
// How far one sees there, as a logarithm of steps, or SKY and more.
fn far_at(v: const View&, way: rays::Vec) -> f64 {
    let w = vec(way);
    let t = place::see(v.at, v.unit, w, rays::world.size * 0.5, v.high - 3);
    let to_sun = rays::unit(gone(sun(), v.at, place::STEP + 30));
    let far = place::smooth(v.at, place::STEP, 1) + SUN;
    if t > SKY && rays::dot(to_sun, way) > 0 {
        let beside = rays::cross(to_sun, way);
        if sqrt(rays::dot(beside, beside)) < max(SUN / far, 3 * rays::world.size) { return log2(max(far - SUN, 1)) + place::STEP; }
    }
    return t;
}
fn sun() -> place::Place { var m = place::Place { .. }; place::middle(m, 1); return m; }

// Zoom: everything gets `times` as near, and what is at this place of the screen stays there. Where only the sky is, one goes up from the ground or down to it.
fn zoom(v: View&, times: f64, x: f64, y: f64) {
    var way = through(v, x, y);
    var far = far_at(v, way);
    if times < 1 && far > v.high + 1.6 && over_planet(v) < 0.2 * RADIUS {
        // Away from something at the horizon the eye would fly backwards, close to the ground. So it goes away from a place that is only three heights ahead.
        let out = out_of(v);
        let flat = v.ahead - out * rays::dot(v.ahead, out); let n = sqrt(rays::dot(flat, flat));
        let there = (if n > 0.01 { flat * (3 / n) } else { v.ahead * 0.0 }) - out;
        way = rays::unit(there); far = v.high + log2(sqrt(rays::dot(there, there)));
    } else if far > SKY {
        let t = max(rays::world.size * 0.5, 0.0005);
        let over = over_planet(v);
        way = out_of(v) * -1.0; far = max(v.high, log2(max(over, 1e-300)) + place::STEP);
        if over < 0.02 * RADIUS { far = v.high; }
        if t != t { return; }
    }
    // The new distance must stay between the two ends of the numbers, and never go into the stone.
    var part = 1 - 1 / times;                                                   // of the way to that place
    if times > 1 && v.high < LEAST + 1 { return; }
    if times < 1 && v.high > MOST - 0.7 { return; }
    let by = log2(times); let from = v.at; let step = log2(abs(part));
    if part > 0 {                                                               // past a wall that is nearer than what one looks at, or into a crack: slower, so the size never falls much faster than the fingers say. Where that is not possible, the eye stays outside
        let wish = v.high - 1.5 * by - 0.001;
        for i in 8 { v.at = beside(from, way, far + step - i); if room_at(v) >= wish { break; } }
        if room_at(v) < wish { keep_out(v, wish); if room_at(v) < wish { v.at = from; } }
    } else {
        v.at = beside(from, -way, far + step);
        if over_planet(v) < RADIUS && room_at(v) < v.high - 0.5 * by { find_room(v, v.high - 0.5 * by, v.high + step); }
        keep_out(v, v.high - by - 2);
    }
    measure(v);
}
// Out of a hole or a crack that is too narrow for the larger view: to the nearest place that has so much room, through stone if there is no other way.
fn find_room(v: View&, wish: f64, step: f64) {
    let there = v.at; let up = out_of(v);
    let ways: rays::Vec[6] = [up, v.ahead * -1.0, v.up, v.right, v.right * -1.0, v.ahead];
    for i in 60 {                               // twice as far each time
        for way in ways {
            v.at = beside(there, way, step + i);
            for k in 3 {
                let h = place::high(v.at, max(v.unit - 2, 12), wish);
                if h >= 1 { return; }
                if k < 2 { var out = place::Vec3 { .. }; place::out_of(out, v.at, max(v.unit - 2, 12)); v.at = beside(v.at, rays::three(out), log2(1.05 - h) + wish); }
            }
        }
    }
    v.at = there;
}
// How far the nearest stone is from the eye, as a logarithm; 0: the eye is in the stone.
fn room_at(v: const View&) -> f64 {
    let near = min(place::high(v.at, max(v.unit - 2, 12), v.unit), place::smooth(v.at, v.unit, 1));
    return if near > 0 { log2(near) + v.unit } else { 0.0 };
}
// Not into the stone: at least 2^least steps above it, if there is so much room. Who is in the stone always comes out: in the end straight up, away from the middle of the planet.
fn keep_out(v: View&, least: f64) {
    for i in 40 {
        let h = place::high(v.at, max(v.unit - 2, 12), least);
        if h >= 1 || i >= 4 && h > 0.02 { return; }
        var out = place::Vec3 { .. };
        place::out_of(out, v.at, max(v.unit - 2, 12));
        if i < 8 { v.at = beside(v.at, rays::three(out), log2(1.05 - h) + least); } else { v.at = beside(v.at, out_of(v), log2(1.05 - h) + least + i - 8); }
    }
}

// On the way out into space the head turns until it looks at the planet: else one would see only the black sky. by: how much larger, as a natural logarithm.
fn lean(v: View&, by: f64, most: f64) {       // most: radians at once
    let over = over_planet(v) / RADIUS;
    if by >= 0 || over < 0.1 || at_sun(v) { return; }
    let down = out_of(v) * -1.0;
    let off = rays::dot(v.ahead, down);
    if off > 0.99999 { return; }
    let part = min((1 - exp(2 * by)) * clamp((over - 0.1) / 0.5, 0, 1), most / max(sqrt(2 - 2 * off), 0.001));
    v.ahead = if off < -0.9 { rays::unit(v.ahead + v.up * -0.2) } else { rays::unit(v.ahead * (1 - part) + down * part) };
    v.right = rays::unit(v.right - v.ahead * rays::dot(v.right, v.ahead)); v.up = rays::cross(v.right, v.ahead);
}
// A finger pulls the ball that one sees: the place under it goes along. x, y: radians as seen from the eye, right and up.
fn pull(v: View&, x: f64, y: f64) {
    let r = if at_sun(v) { SUN } else { RADIUS };
    let times = min(place::smooth(v.at, place::STEP, if at_sun(v) { 1 } else { 0 }) / r, 4.0);
    around(v, x * times, y * times);
}

// Looking around. In radians, right and up.
fn turn(v: View&, x: f64, y: f64) {
    let out = if over_planet(v) < 3 * RADIUS { out_of(v) } else { v.up };
    let c = cos(x); let s = sin(x);
    // around `out`, to the right
    v.ahead = v.ahead * c + rays::cross(v.ahead, out) * s + out * (rays::dot(out, v.ahead) * (1 - c));
    v.right = v.right * c + rays::cross(v.right, out) * s + out * (rays::dot(out, v.right) * (1 - c));
    let now = asin(clamp(rays::dot(v.ahead, out), -1, 1));
    let to = clamp(now + y, -1.55, 1.55) - now;
    v.up = rays::cross(v.right, v.ahead);
    v.ahead = rays::unit(v.ahead * cos(to) + v.up * sin(to));
    v.right = rays::unit(v.right - v.ahead * rays::dot(v.right, v.ahead));
    v.up = rays::cross(v.right, v.ahead);
}
// In space: around the planet, as if one turned it with the finger. In radians as seen from its middle.
fn around(v: View&, x: f64, y: f64) {
    let angle = sqrt(x * x + y * y);
    if angle < 1e-9 { return; }
    let axis = rays::unit(v.up * -x + v.right * y);
    let far = gone(v.at, if at_sun(v) { sun() } else { planet() }, place::STEP);
    let r = sqrt(rays::dot(far, far));
    let c = cos(angle); let s = sin(angle);
    let n = far / r;
    let moved = n * (c - 1) + rays::cross(axis, n) * s + axis * (rays::dot(axis, n) * (1 - c));
    v.at = beside(v.at, moved, log2(r) + place::STEP);
    v.right = spun(v.right, axis, c, s); v.ahead = rays::unit(spun(v.ahead, axis, c, s));
    v.right = rays::unit(v.right - v.ahead * rays::dot(v.right, v.ahead));
    v.up = rays::cross(v.right, v.ahead);
    measure(v);
}
fn spun(a: rays::Vec, axis: rays::Vec, c: f64, s: f64) -> rays::Vec { return a * c + rays::cross(axis, a) * s + axis * (rays::dot(axis, a) * (1 - c)); }

// Along the ground, over the ball, and up. In sizes of 2^bit steps; right, ahead and up as one looks. The height above the ground stays as it is, but stones do not shake the head.
var hover: f64 = 0;                          // the height to keep, as a logarithm; 0: take the one that is
fn move(v: View&, to_right: f64, to_ahead: f64, to_up: f64, bit: f64, dt: f64) {
    let out = out_of(v);
    let flat = rays::cross(out, rays::unit(rays::cross(v.ahead, out)));          // level, where one looks
    let side = rays::unit(rays::cross(v.ahead, out));
    let ahead = if rays::dot(flat, v.ahead) < 0 { flat * -1.0 } else { flat };
    let go = side * to_right + ahead * to_ahead;
    let n = sqrt(rays::dot(go, go));
    if hover == 0 { hover = v.high; }
    if n > 0 {
        let r = log2(over_planet(v) + RADIUS) + place::STEP;                     // the way bends around the middle of the planet
        let angle = n * exp2(bit - r); let way = go / n;
        let s = sin(angle); let c = cos(angle);
        if angle < 1e-4 { v.at = beside(v.at, way, log2(n) + bit); v.at = beside(v.at, out * -1.0, log2(n * angle / 2) + bit); }
        else { v.at = beside(v.at, way * s + out * (c - 1), r); }
        let axis = rays::cross(out, way);
        v.right = spun(v.right, axis, c, s); v.ahead = spun(v.ahead, axis, c, s); v.up = rays::cross(v.right, v.ahead);
    }
    if to_up != 0 { v.at = beside(v.at, out * to_up, bit); measure(v); hover = v.high; }
    if n > 0 {
        measure(v);
        let off = exp2(hover - v.high) - 1;                                      // too low by so many heights
        if over_planet(v) < 0.2 * RADIUS { v.at = beside(v.at, out * (clamp(off, -0.9, 20) * min(1.0, 8 * dt)), v.high); }
    }
    keep_out(v, hover - 2.5);
    measure(v);
}

// For the file.
fn as_look(v: const View&) -> place::Look { return place::Look { at: v.at, right: [v.right.x, v.right.y, v.right.z], ahead: [v.ahead.x, v.ahead.y, v.ahead.z], unit: v.unit, .. }; }
fn from_look(l: const place::Look&) -> View {
    var v = View { at: l.at, unit: clamp(l.unit, 12, 254), .. };
    let ahead = rays::Vec { l.ahead[0], l.ahead[1], l.ahead[2] }; let right = rays::Vec { l.right[0], l.right[1], l.right[2] };
    if rays::dot(ahead, ahead) > 0.5 && rays::dot(right, right) > 0.5 {
        v.ahead = rays::unit(ahead);
        v.right = rays::unit(right - v.ahead * rays::dot(right, v.ahead));
        v.up = rays::cross(v.right, v.ahead);
    }
    for i in 4 { measure(v); }
    return v;
}

// The camera of the next picture.
fn look() { rays::go_with(view.at, view.unit, view.right, view.up, view.ahead); }

// ── The hand ────────────────────────────────────────────────────────────────────────────

let HAND = 0.075;                            // its size: so much of the width of the screen
struct Stroke { on: bool = false, at: place::Place = place::Place { .. }, radius: f64 = 0, time: f64 = 0 }
var stroke: Stroke;
// The finger is at this place of the screen. kind: 1: adds stone, 2: carves it away. True: the stone changed.
fn touch(v: const View&, kind: i32, x: f64, y: f64, now: f64) -> bool {
    let way = through(v, x, y);
    let far = far_at(v, way);
    if far > SKY || over_planet(v) > 30 * RADIUS { stroke.on = false; return false; }
    let at = beside(v.at, way, far);
    let up_there = place::smooth(at, place::STEP, 0);
    if up_there > 0.5 * RADIUS { return false; }                                  // that is the sun
    let radius = far + log2(HAND * rays::world.size * rays::world.width);
    var from = at;
    if stroke.on {
        let way_there = gone(at, stroke.at, radius);
        let moved = sqrt(rays::dot(way_there, way_there));
        if moved < 0.5 || moved < 1.2 && now - stroke.time < 0.05 { return false; }      // a finger that holds still goes on slowly, into the stone or out of it
        if kind == 1 && far < v.high - 1 { return false; }                        // stone does not grow into the eye
        if moved < 6 && abs(radius - stroke.radius) < 1 { from = stroke.at; }       // else it jumped to another hill
    }
    let id = place::add(kind, radius, from, at);
    stroke = Stroke { on: true, at: at, radius: radius, time: now };
    return id >= 0;
}

// Words for a length: "across" the view at the place in its middle, or of the height.
fn put_length(out: u8[>..]&, metres: f64) {
    let names: const u8[:][8] = [" light-years", " million km", " km", " m", " mm", " µm", " nm", " atoms wide"];
    let sizes: f64[8] = [9.4607e15, 1e9, 1000, 1, 0.001, 1e-6, 1e-9, 1e-10];
    for name, i in names {
        let n = metres / sizes[i];
        if n >= (if i == 0 { 0.1 } else { 1.0 }) || i == 7 && n > 0.01 {
            if n >= 1e6 && i == 0 { let p = floor(log2(n) / log2(10)); put_number(out, n / exp(p * log(10.0))); out.append(str(" x 10^", p as i64)); }
            else { put_number(out, n); }
            out.append(name);
            return;
        }
    }
    let p = floor(log2(metres) / log2(10));
    put_number(out, metres / exp(p * log(10.0)));
    out.append(str(" x 10^", p as i64, " m"));
}
fn put_number(out: u8[>..]&, n: f64) {
    if n >= 1000 { out.append(str((n + 0.5) as i64)); return; }
    format_flt(out, n, if n >= 100 { 0 } else if n >= 10 { 1 } else { 2 });
}
