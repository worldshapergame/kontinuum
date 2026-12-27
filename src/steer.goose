// Moves the eye at every size: looks around, goes over the ground, and zooms without end. Lengths are counted in the distance to the stone, so everything feels the same whether
// one stands before a mountain or before a grain of sand. Where the eye is, exactly, only native/far.cpp knows; here one says by how much it moves.
import std;
import math;
import phone;
import rays;
namespace steer;

// What the hands want for one picture. turn: radians, to the right and up. go: to the right, ahead and up, in distances to the stone. zoom: 1: twice as near, -1: twice as far.
// at: the place on the picture that one zooms to, seen from its middle to the right and up, in units of the depth.
struct Move { turn_x: f64 = 0, turn_y: f64 = 0, right: f64 = 0, ahead: f64 = 0, rise: f64 = 0, zoom: f64 = 0, at_x: f64 = 0, at_y: f64 = 0 }

let DEEPEST = -3700.0;                      // logarithm (2) of the nearest distance in metres: 10^-1114 m. The numbers in native/far.cpp end soon after it
let FARTHEST = 100.0;                       // and of the farthest: 10^30 m, a thousand times as wide as all that can be seen from the Earth
let STEEP = 1.5;                            // radians: one cannot look farther up or down by hand

var right: rays::Vec; var up: rays::Vec; var ahead: rays::Vec;        // of the picture
var above: rays::Vec;                       // away from the middle of the planet
var keeps: f64 = 0;                         // logarithm (2) of the distance to the stone that one keeps while going over the ground
var going: bool = false;
var spot: phone::Touch;

fn zero() -> rays::Vec { return rays::Vec { 0, 0, 0 }; }
fn length(v: rays::Vec) -> f64 { return sqrt(rays::dot(v, v)); }
fn above_of(eye: i64) -> rays::Vec { var w: f64[3] = [0, 0, 0]; phone::up_at(eye as! i32, w); return rays::Vec { w[0], w[1], w[2] }; }
fn turned(v: rays::Vec, axis: rays::Vec, angle: f64) -> rays::Vec {        // to the left around it
    return v * cos(angle) + rays::cross(axis, v) * sin(angle) + axis * (rays::dot(axis, v) * (1 - cos(angle)));
}
fn stand(at: rays::Vec) -> phone::Stand {
    let w = &rays::world;
    return phone::Stand { rays::words(at), rays::words(right), rays::words(up), rays::words(ahead), w.size, w.least, w.width, w.height };
}

// Where everything begins: so many metres above the ground, with a look at the horizon.
fn begin(height: f64, pitch: f64) {
    let w = &rays::world;
    above = w.up; right = w.side; ahead = w.ahead * cos(pitch) + w.up * sin(pitch); up = rays::cross(right, ahead);
    rays::set_eye(w.up * (rays::RADIUS + w.ground / rays::UNIT + height), right, up, ahead, false, 0);
    going = false;
}
// Back to the view that lies in the kosmos file. false: there is none.
fn return_to_view() -> bool {
    var s = stand(zero());
    if !phone::kosmos_view(s) { return false; }
    right = rays::Vec { s.right[0], s.right[1], s.right[2] }; up = rays::Vec { s.up[0], s.up[1], s.up[2] }; ahead = rays::Vec { s.ahead[0], s.ahead[1], s.ahead[2] };
    let before = rays::next_eye();
    s = stand(zero());
    if !phone::kosmos_return(rays::world.eye as! i32, s) { return false; }
    above = above_of(rays::world.eye);
    rays::see(before);
    going = false;
    return true;
}
// The ray of a place on the picture. x, y: as in Move.
fn ray_to(x: f64, y: f64) -> rays::Vec { return ahead + right * x + up * y; }
fn touch(eye: i32, ray: rays::Vec) { let w = rays::words(ray); phone::touch(eye, w, spot); }                // `spot` tells what came of it
fn step(eye: i32, from: i32, by: rays::Vec, deep: i32) { let s = stand(by); phone::go(eye, from, s, deep); }
// How far is the stone there, as a logarithm (2) of metres? If there is none: how far the nearest one is.
fn far_at(x: f64, y: f64) -> f64 {
    touch(rays::world.eye as! i32, ray_to(x, y));
    return if spot.hit != 0 && spot.far > 0 { log2(spot.far) + spot.deep } else { rays::world.aim.near };
}

fn look(m: Move) {
    let level = clamp((0.985 - abs(rays::dot(ahead, above))) / 0.06, 0, 1);      // 0: one looks straight up or down, there is no horizon to keep level
    if m.turn_x != 0 {
        let axis = rays::unit(above * level + up * (1 - level));
        right = turned(right, axis, -m.turn_x); ahead = turned(ahead, axis, -m.turn_x);
    }
    if m.turn_y != 0 {
        let now = asin(clamp(rays::dot(ahead, above), -1, 1));
        let by = if m.turn_y > 0 { clamp(STEEP - now, 0, m.turn_y) } else { clamp(-STEEP - now, m.turn_y, 0) };
        ahead = turned(ahead, right, by);
    }
    // The horizon gets level again by itself
    let side = rays::cross(ahead, above);
    if level > 0 && length(side) > 0.05 { right = rays::unit(right + (rays::unit(side) - right) * (0.15 * level)); }
    ahead = rays::unit(ahead);
    right = rays::unit(right - ahead * rays::dot(right, ahead));
    up = rays::cross(right, ahead);
}

// The next camera. How the eye moves is added up in units of 2^deep metres.
fn go(m: Move) {
    look(m);
    let old = rays::world.eye as! i32;
    let near = rays::world.aim.near;
    let middle = phone::from_middle(old);
    var deep: i32 = floor(near) as i64 as! i32;
    var by = zero();
    var least = near - 12;                                                       // logarithm (2) of the distance to the stone that must stay, metres
    var zoom = clamp(m.zoom, -1, 1);
    if near < DEEPEST && zoom > 0 || near > FARTHEST && zoom < 0 { zoom = 0; }
    if zoom != 0 {
        let ray = ray_to(m.at_x, m.at_y);
        var way = rays::unit(ray);
        touch(old, ray);
        if spot.hit != 0 { let w = rays::words(ray); phone::remember(old, w, spot.far, spot.deep); }
        else {                                                                   // nothing but sky there: to the place where one was last, and away from it
            phone::home(old, spot);
            way = rays::Vec { spot.x, spot.y, spot.z };
            let off = acos(clamp(rays::dot(ahead, way), -1, 1));
            let beside = rays::cross(ahead, way);
            if spot.hit != 0 && zoom > 0 && off > 0.0001 && length(beside) > 0.0001 {      // and one turns to it on the way, so that it is not lost
                let axis = rays::unit(beside); let turn = min(off, zoom);
                ahead = turned(ahead, axis, turn); right = turned(right, axis, turn); up = turned(up, axis, turn);
            }
        }
        if spot.hit != 0 && spot.far > 0 {
            deep = spot.deep;
            let scale = exp2(-zoom);
            var back = way * -1;                                                 // from there to the eye
            let far = log2(spot.far) + deep;
            if zoom < 0 && far > 8 {
                // From high up one wants to see the land and not its edge: the eye rises while it moves away, up to 70 degrees at a height of 1000 km
                let there = rays::unit(above + way * exp2(min(far - middle, 200)));                  // away from the middle of the planet, at that place
                let now = asin(clamp(rays::dot(back, there), -1, 1));
                let turn = clamp(70 * PI / 180 * clamp((far - 10) / 10, 0, 1) - now, 0, -0.35 * zoom);
                let beside = there - back * rays::dot(there, back);
                if turn > 0 && length(beside) > 0.001 {
                    let axis = rays::cross(back, rays::unit(beside));
                    back = turned(back, axis, turn); ahead = turned(ahead, axis, turn); right = turned(right, axis, turn); up = turned(up, axis, turn);
                }
            }
            by = (way + back * scale) * spot.far;
            least = far - zoom - 3;
        }
    }
    let far_go = sqrt(m.right * m.right + m.ahead * m.ahead);
    if far_go > 0 || m.rise != 0 {
        if !going { going = true; keeps = near; }
        let unit_of = exp2(near - deep);
        let front = rays::unit(ahead - up * rays::dot(ahead, above) - above * (rays::dot(ahead, above) * (1 - rays::dot(up, above))));
        let side = rays::cross(front, above);
        if far_go > 0 {
            // Over the ball and not straight on. With a turn of 0 both are the same
            let whole = far_go * unit_of; let around = exp2(min(middle - deep, 1000)); let angle = whole / around;
            let to = (side * m.right + front * m.ahead) * (1 / far_go);
            by = by + (if angle > 0.00000001 { to * (sin(angle % (2 * PI)) * around) - above * (2 * around * sin(angle * 0.5) * sin(angle * 0.5)) } else { to * whole });
        }
        by = by + above * (m.rise * unit_of);
        keeps = max(keeps + log2(max(1 + m.rise, 0.5)), DEEPEST);
        least = max(least, keeps - 2);
    } else { going = false; }

    let before = rays::next_eye();
    let now = rays::world.eye as! i32;
    // Up is another way from the new place, unless the step is so small that nobody could tell
    if middle - deep < 60 { let from = above * exp2(middle - deep) + by; if length(from) > 0 { above = rays::unit(from); } }
    step(now, old, by, deep);
    if length(by) > 0 {
        // Never into the stone. And who goes over the ground follows it, up and down
        for i in 6 {
            let gap = phone::near(now); let inside = phone::inside(now) != 0;
            let d = floor(gap) as i64 as! i32;
            var lift = 0.0;                                                      // in units of 2^d metres
            if inside { lift = (exp2(gap - d) + exp2(min(least - d, 60))) * 1.1; }
            else if gap < least { lift = (exp2(min(least - d, 60)) - exp2(gap - d)) * 1.1; }
            else if i == 0 && far_go > 0 { lift = (exp2(clamp(keeps - d, -60, 60)) - exp2(gap - d)) * 0.06; }
            if lift == 0 { break; }
            // Up, but where the ground is steep or hangs over, away from it
            var w: f64[3] = [0, 0, 0]; phone::free_way(now, w);
            let away = rays::Vec { w[0], w[1], w[2] };
            step(now, now, (if rays::dot(away, above) > 0.8 { above } else { away }) * lift, d);
            if !inside && gap >= least { break; }
        }
    }
    rays::see(before);
}

// For tests, a hand that flies by itself. One minute, again and again: over the ground, down through 48 doublings, over the ground there, up again, out into space, and back.
fn flight(t: f64, dt: f64) -> Move {
    let x = t % 60;
    let turn = 0.5 * sin(t * 0.7) * dt;
    if x < 10 { return Move { turn_x: turn, ahead: 0.8 * dt, .. }; }
    if x < 22 { return Move { turn_x: 0.2 * turn, zoom: 4 * dt, at_y: -0.2, .. }; }
    if x < 32 { return Move { turn_x: turn, ahead: 1.2 * dt, right: 0.3 * dt, .. }; }
    if x < 44 { return Move { turn_x: 0.2 * turn, zoom: -4 * dt, at_y: -0.2, .. }; }
    if x < 51 { return Move { zoom: -3 * dt, .. }; }
    if x < 58 { return Move { zoom: 3 * dt, .. }; }
    return Move { turn_x: 2 * turn, .. };
}

// The first look at a place, when a kosmos is opened: the stone is made from the coarse to the fine, one step in each round. While it is coarse, a quarter of the width is enough to ask for it.
// Nobody sees these rounds. They end after so many seconds (on a slow chip a few more, or after so many rounds: for the tests), and what is still missing then comes while one looks, as everywhere.
fn first_look(width: i32, seconds: f64, rounds: i64) -> bool {
    let from = phone::now();
    rays::set_size(max((width / 32) * 8, 32));
    for i in 24 + rounds {
        if i > 0 { go(Move { .. }); }
        if !phone::begin() { return false; }
        if i == 0 { rays::start_tree(); }
        rays::picture(rays::Share { all: true, .. }, i == 0, false);
        if !phone::end() { return false; }
        let done = rays::count_of(rays::world.turn - 1).missing <= rays::few();
        let long = phone::now() - from;
        if rays::world.width == width { if done || i >= 23 + rounds || long > seconds { break; } }
        else if done || i == 23 || long > (if i < 15 { 5.0 } else { 0.4 }) * seconds { rays::set_size(width); }      // the small rounds count most: without them all is dark at first, and they cost little
    }
    rays::set_size(width);
    go(Move { .. });
    if !phone::begin() { return false; }
    rays::picture(rays::Share { .. }, true, false);
    return phone::end();
}
