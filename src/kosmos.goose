// Stage 1: the endless stone. One planet, a sun, and you: look, go, zoom from a grain of dust out to other suns, carve stone away and add some. What the hands did is kept in
// a small file (native/file.cpp). The fingers come from android/java/KosmosActivity.java; tests/run.py plays them.
import std;
import math;
import phone;
import numbers;
import rays;
import hold;
import places;
import walk;
namespace kosmos;

let EYE: i32 = 66; let UNDER: i32 = 67; let BRUSH: i32 = 68; let BEFORE: i32 = 69; let TRY: i32 = 70; let PULL: i32 = 71;     // places: the eye, what the two fingers hold, the brush, where it was
let YOU = 1.7;                              // metres: how high your eyes are above the ground when you have your own size
let METRE = 11.0;                           // logarithm of the units in a metre
let SUN = rays::Vec { 0.99623, 0.07812, 0.03800 };                                  // from the planet. The same numbers as in native/world.cpp
let START = rays::Vec { 0.3, 0.8, 0.52 };   // there the first kosmos begins: the sun stands 22 degrees high

struct Hands {                              // what the fingers did since the last picture
    right: f64 = 0, ahead: f64 = 0,         // the stick, 1 is its ring
    rise: f64 = 0,                          // 1: the arrow up is held, -1: the one down
    turn_x: f64 = 0, turn_y: f64 = 0,       // one finger looks around: radians, right and up
    pinch: bool = false, x: f64 = 0.5, y: f64 = 0.5,                                // two fingers are down; where the middle between them was when they came, parts of the picture
    grow: f64 = 1, round_x: f64 = 0, round_y: f64 = 0,                              // they opened by so much; and moved: radians around the thing they hold
    tool: i32 = 0, brush: f64 = 0.06,       // 1: carves, 2: adds stone. The radius, in widths of the picture
    down: bool = false, at_x: f64 = 0.5, at_y: f64 = 0.5, touch: i32 = 0,           // the finger that does it, and a new number for each time it comes down
    home: bool = false                      // back to your own size, please
}

var right: rays::Vec; var up: rays::Vec; var ahead: rays::Vec;                      // the way the eye looks
var size: f64 = 0;                          // how large you are now: the logarithm of the height of your eyes above the ground, in units of 2^0
var near: f64 = 1;                          // how far the nearest stone is from the eye, in its unit
var away: f64[3] = [0; 3];                  // and the way out of it
var quick: f64 = 0; var more: f64 = 0; var climbing: f64 = 0; var go_right: f64 = 0; var go_ahead: f64 = 0; var go_up: f64 = 0;       // as in walk.goose
var speed: f64 = 0;                         // m/s, for the words on the screen
var holds: bool = false; var held: bool = false;                                    // two fingers hold something; and what they began still goes on
var going_home: f64 = 0;                    // so many halvings or doublings of the size for each picture on the way home. 0: it is not on the way
var stroke: i64 = -1; var stroke_touch: i32 = -1; var stroke_size: i32 = 0; var brush_far: f64 = 0;      // the stroke that goes on now: its first piece, how large, and how far the brush was

fn vec(v: const f64[3]&) -> rays::Vec { rays::Vec { v[0], v[1], v[2] } }
fn list(v: rays::Vec) -> f64[3] { [v.x, v.y, v.z] }
fn exp2(x: f64) -> f64 { return pow(2.0, x); }
fn turned(v: rays::Vec, axis: rays::Vec, angle: f64) -> rays::Vec { v * cos(angle) + rays::cross(axis, v) * sin(angle) + axis * (rays::dot(axis, v) * (1 - cos(angle))) }
fn turn_all(axis: rays::Vec, angle: f64) { right = turned(right, axis, angle); ahead = turned(ahead, axis, angle); tidy(); }
fn tidy() { ahead = rays::unit(ahead); right = rays::unit(right - ahead * rays::dot(ahead, right)); up = rays::cross(right, ahead); }
fn unit_now() -> f64 { return places::unit(EYE); }
fn planet() -> f64[6] { var p: f64[6] = [0; 6]; places::planet(EYE, p); return p; }
fn go(v: rays::Vec) { let l = list(v); places::move(EYE, l); }
// The way that a point of the picture looks.
fn through(x: f64, y: f64) -> rays::Vec {
    let w = &rays::world;
    return rays::unit(ahead + right * ((x - 0.5) * w.width * w.size) - up * ((y - 0.5) * w.exact * w.size));
}

// The units of the smallest cube fit to what is near: the nearest stone is about 2^12 of them away. So all numbers stay handy, however small or large everything is.
fn fit() {
    for i in 400 {
        near = places::above(EYE, away);
        if near < 0 || near >= 1700 && near < 10000 { break; }                     // below 0: inside of the stone. No unit is fine enough for that; keep_off() takes the eye out first
        var steps = 2;                      // the unit is always an even power of two, as the tree goes in steps of four
        if near > 1e5 || (near > 0 && near < 100) { steps = max(abs(floor((log2(max(near, 0.001)) - 12) / 2) as i64) * 2, 2); }
        let u = places::unit(EYE) as i64;
        if near < 1700 { if u <= FINEST { break; } places::set_unit(EYE, max(u - steps, FINEST) as! i32); } else { places::set_unit(EYE, (u + steps) as! i32); }
    }
}
let FINEST = -988;                          // 10^-300 m: 64 cubes, each 65,536 times as large as the one before. A larger number in common.glsl, and it goes on
let FARTHEST = 170.0;                       // logarithm of units: 10^48 m

// Never into the stone: at least this far from it, in units of the eye.
fn keep_off(least: f64) {
    for i in 12 {
        if near >= least * 0.98 { return; }
        go(vec(away) * min(least - near, max(least, 1.0) * 4));
        near = places::above(EYE, away);
    }
}
fn fly_to(view: f64) {                       // for tests: near or far over this place at once. view: about how wide the picture is, logarithm of metres
    for i in 4000 {
        let more = view + METRE + 1.5 - log2(max(near, 1.0)) - unit_now();
        if abs(more) < 0.5 { break; }
        places::copy(UNDER, EYE);
        let down = list(vec(away) * -near);
        places::move(UNDER, down);
        places::scale(EYE, UNDER, exp2(clamp(more, -0.7, 12)));                      // the finer the stone, the better one knows where it is: so down in small steps
        fit(); keep_off(300); fit();
    }
    resize();
}
fn resize() { size = log2(max(near, 1.0)) + unit_now(); }

fn stand(place: i32) {                      // here, in your own size, looking along the ground
    places::copy(EYE, place);
    let p = planet();
    up = rays::Vec { p[0], p[1], p[2] };
    right = rays::unit(rays::cross(SUN, up)); ahead = rays::unit(rays::cross(up, right));       // the sun is behind you, and
    turn_all(up, -1.9);                     // to the left
    turn_all(right, -0.14);
}

// Opens a kosmos, or begins one. 0, 1, -1: places.goose.
fn open(path: const u8[:]) -> i32 {
    var look: f64[9] = [0; 9];
    let how = places::open(path, look);
    size = log2(YOU) + METRE;
    quick = log(walk::SLOWEST); more = 0; climbing = 0; go_right = 0; go_ahead = 0; go_up = 0;
    holds = false; held = false; going_home = 0; stroke = -1; stroke_touch = -1;
    if how == 1 && look[0] * look[0] + look[1] * look[1] + look[2] * look[2] > 0.5 {
        places::copy(EYE, places::VIEW);
        right = rays::Vec { look[0], look[1], look[2] }; ahead = rays::Vec { look[3], look[4], look[5] };
        tidy();
    } else {
        let u = list(rays::unit(START));
        places::on_ball(places::HOME, u, 0);
        places::to_ground(places::HOME, u);
        let eyes = list(rays::unit(START) * (YOU * rays::UNIT));
        places::move(places::HOME, eyes);
        stand(places::HOME);
    }
    fit(); keep_off(1000); fit(); resize();
    rays::world.sun = SUN;
    return how;
}
fn keep() {                                 // everything goes to the file: a thread of its own writes it
    end_stroke();
    places::copy(places::VIEW, EYE);
    let look = [right.x, right.y, right.z, ahead.x, ahead.y, ahead.z, 0.0, 0.0, 0.0];
    places::look(look);
    places::save();
}

// ── What the fingers touch ──────────────────────────────────────────────────────────────

// The picture knows how far away everything is. touch.comp hands that over for two places of it, and the processor hears of it three pictures later.
struct Asked { turn: i32, way: rays::Vec[2], straight: f64[2] }                         // the two places as ways from the eye of that picture
var asked: Asked[8];
// Where is the stone that the fingers touch? It goes to `place`. False: there is only sky, or nobody knows yet. `since`: pictures before this one were asked for another touch.
fn under(place: i32, which: i64, since: i32, until: i64) -> bool {
    let turn = rays::world.turn - 3;
    let a = asked[(turn & 7) as i64];
    if turn < since || a.turn != turn { return false; }
    let at = 640 + (turn & 7) as i64 * 8 + which * 2;
    if phone::word(phone::TOLD, at + 1) != 1 { return false; }
    let deep = exp_word(phone::word(phone::TOLD, at)) - log2(a.straight[which]);   // logarithm of how far along the ray, in units of the eye of that picture
    return reach(place, rays::ring((rays::world.eye - 2) as! i32), a.way[which], deep, until);
}
fn exp_word(w: u32) -> f64 { return w as f64 / 256; }
fn reach(place: i32, eye: i32, d: rays::Vec, l: f64, until: i64) -> bool {
    places::copy(place, eye);
    let whole = floor(l / 2) as i64 * 2 - 12;                                     // its own unit: so the numbers stay handy also for something far away
    if whole > 0 { places::set_unit(place, (places::unit(eye) + whole) as! i32); }
    let far = exp2(l - max(whole, 0));
    let way = list(d * far); let dir = list(d);
    places::move(place, way);
    return places::to_stone(place, dir, until, far * 0.5);
}
fn from_eye(place: i32) -> rays::Vec { var v: f64[3] = [0; 3]; places::between(EYE, place, v); return vec(v); }
fn length(v: rays::Vec) -> f64 { sqrt(rays::dot(v, v)) }

// ── Moving ──────────────────────────────────────────────────────────────────────────────

fn move(h: const Hands&, dt: f64) {
    let p = planet();
    let above = rays::Vec { p[0], p[1], p[2] };
    let free = clamp((p[4] / p[3] - 0.25) / 0.5, 0, 1);                            // 0: on the ground, 1: out in space. There is no up and down
    // Looking around: right and left around the line that points up, as when you stand somewhere.
    if h.turn_x != 0 || h.turn_y != 0 {
        turn_all(rays::unit(above * (1 - free) + up * free), -h.turn_x);
        let steep = asin(clamp(rays::dot(ahead, above), -1, 1));
        turn_all(right, if free < 1 { clamp(steep + h.turn_y, -1.55, 1.55) - steep } else { h.turn_y });
    }
    if h.home && going_home == 0 { start_home(); }
    if going_home > 0 {
        if h.pinch || h.right != 0 || h.ahead != 0 || h.rise != 0 { going_home = 0; } else { fly_home(dt); return; }
    }
    pinch(h, dt);
    stick(h, dt, above, free);
    // The horizon comes to lie straight again, gently, where there is one to see.
    let p2 = planet();
    let up_now = rays::Vec { p2[0], p2[1], p2[2] };
    let level = rays::cross(ahead, up_now); let clear = length(level);
    if free < 1 && clear > 0.1 && rays::dot(up, up_now) > -0.5 {
        let wish = level / clear;
        right = rays::unit(right + (wish - right) * min(1.0, 3 * dt * (1 - free) * clear));
        tidy();
    }
    fit();
    let own = near / exp2(size - unit_now());
    keep_off(exp2(size - unit_now()) * 0.3);
    if near < 1700 || near >= 10000 { fit(); }
    // Where you were in your own size is where you come home to: not up where a zoom or the arrow has just taken you, but on the ground below, as high as your eyes are.
    if abs(size - log2(YOU) - METRE) < 2.5 && own > 0.5 && own < 2 && free == 0 {
        places::copy(places::HOME, EYE);
        let down = list(vec(away) * (YOU * exp2(METRE - unit_now()) - near));
        places::move(places::HOME, down);
    }
}

// Two fingers hold a place of the stone. Opening them brings it nearer, and it stays under them; moving them goes around it. There is no smallest and no largest.
let FASTEST_IN = 0.056; let FASTEST_OUT = 0.043;                                    // so many doublings in a 120th of a second at most, about 100 times and 35 times a second: more new stone than that no picture could show in time. What the fingers did beyond that follows right after
var was_down: bool = false; var pending: f64 = 0;                                   // two fingers were down in the last picture; and doublings that are still to come
fn pinch(h: const Hands&, dt: f64) {
    if h.pinch && !was_down { held = true; holds = false; pending = 0; hold_since = rays::world.turn; }
    was_down = h.pinch;
    pending += log2(clamp(h.grow, 0.25, 4));
    if !h.pinch && (!held || abs(pending) < 0.002) { holds = false; held = false; pending = 0; return; }
    if !holds { holds = under(UNDER, 0, hold_since, -1); }
    let grow = clamp(pending, -FASTEST_OUT * dt * 120, FASTEST_IN * dt * 120);
    pending -= grow;
    if !holds {                              // nothing but sky there: then it is the nearest stone. And out in space the eye turns to the planet: it never leaves the picture
        places::copy(UNDER, EYE);
        let p = planet();
        let to = rays::Vec { p[0], p[1], p[2] } * -1.0;
        let way = if rays::world.tiny { list(to * p[3]) } else { list(vec(away) * -near) };
        places::move(UNDER, way);
        let axis = rays::cross(ahead, to); let off = length(axis);
        let much = min(8 * abs(grow), 1.0) * clamp(2 * p[4] / p[3], 0, 1);         // on the ground not at all
        if off > 1e-6 { turn_all(axis / off, atan2(off, rays::dot(ahead, to)) * much); }
        else if rays::dot(ahead, to) < 0 { turn_all(up, 0.1 * much); }
    }
    if grow != 0 && !(grow < 0 && log2(max(planet()[3], 1.0)) + unit_now() > FARTHEST) && !(grow > 0 && unit_now() <= FINEST && near < 2000) { zoom(exp2(-grow)); }
    if (h.round_x != 0 || h.round_y != 0) && holds {
        let p = planet();
        let above = rays::Vec { p[0], p[1], p[2] };
        let free = clamp((p[4] / p[3] - 0.25) / 0.5, 0, 1);
        round(rays::unit(above * (1 - free) + up * free), -h.round_x);
        let steep = asin(clamp(rays::dot(ahead, above), -1, 1));
        round(right, if free < 1 { clamp(steep - h.round_y, -1.5, 1.2) - steep } else { -h.round_y });
    }
    fit();
    let far = length(from_eye(UNDER));
    keep_off(max(min(far * 0.07, near * 1.05), 300.0));                             // over the hills on the way there, but it rises gently
    if holds {                               // the finer the stone gets, the better one sees where it is: what the fingers hold stays on it
        let d = list(rays::unit(from_eye(UNDER)));
        let coarser = max(floor((log2(max(far, 1.0)) - 12) / 2) as i64 * 2, 0);
        places::set_unit(UNDER, (places::unit(EYE) + coarser) as! i32);
        places::copy(TRY, UNDER);
        if places::to_stone(TRY, d, -1, far * 0.1 * exp2(unit_now() - places::unit(TRY))) { places::copy(UNDER, TRY); }
    }
    resize();
}
// Nearer to what the fingers hold, or away from it. When that is a mountain at the horizon, or the far wall of a valley that seems endless to an ant, the eye goes towards it as
// if it were at most FAR_PULL times as far as the ground: so it stays under the fingers, and still nobody leaps from the size of an ant to that of a mountain in one picture.
let FAR_PULL = 256.0;
fn pull() -> rays::Vec {
    let v = from_eye(UNDER); let far = length(v); let most = FAR_PULL * max(near, 300.0);
    return if holds && far > most { v * (most / far) } else { v };
}
fn zoom(part: f64) {
    places::copy(PULL, EYE);
    let there = list(pull());
    places::move(PULL, there);
    places::scale(EYE, PULL, part);
}
fn round(axis: rays::Vec, angle: f64) {      // the eye goes around what the fingers hold, and goes on looking at it
    if angle == 0 { return; }
    let v = pull();
    go(v - turned(v, axis, angle));
    turn_all(axis, angle);
}

// The stick and the arrows are those of walk mode, with the same speeds. But they count in your size: when you are as small as an ant, you are as slow as an ant.
fn stick(h: const Hands&, dt: f64, above: rays::Vec, free: f64) {
    let out = sqrt(h.right * h.right + h.ahead * h.ahead);
    let soft = min(1.0, 16 * dt);
    go_right += ((if out > 0 { h.right / max(out, 0.0001) } else { 0.0 }) - go_right) * soft;
    go_ahead += ((if out > 0 { h.ahead / max(out, 0.0001) } else { 0.0 }) - go_ahead) * soft;
    go_up += (h.rise - go_up) * min(1.0, 12 * dt);
    more = if out >= walk::RING { min(more + dt * log(2.0), walk::MOST) } else { 0.0 };
    climbing = if h.rise != 0 { climbing + dt } else { 0.0 };
    quick += (min(log(walk::SLOWEST) + walk::growth(out) + more, walk::MOST) - quick) * soft;
    let push = sqrt(go_right * go_right + go_ahead * go_ahead);
    let own = exp2(size - unit_now()) / YOU;                                       // one metre of yours, in units of the eye
    let far = planet()[3];
    speed = 0;
    if push > 0.001 && out + push > 0.01 {
        let v = min(exp(min(quick, 200.0)) * min(push, 1), 0.5 * far / own);         // at most half around the planet in a second
        let flat = rays::unit(ahead - above * rays::dot(ahead, above) + up * 0.0001);
        let forward = rays::unit(flat * (1 - free) + ahead * free); let beside = rays::unit(right - above * (rays::dot(right, above) * (1 - free)));
        let way = rays::unit(beside * go_right + forward * go_ahead) * (v * own * dt);
        let wide = exp2(size - unit_now()) * 6;                                    // over smaller stones the eyes go smoothly
        let was = places::over(EYE, wide);
        go(way);
        if free < 1 { go(above * ((was - places::over(EYE, wide)) * (1 - free))); }
        let p = planet();
        let now = rays::Vec { p[0], p[1], p[2] };
        let axis = rays::cross(above, now); let bend = length(axis);                 // the ground is round: down stays down
        if bend > 1e-12 && free < 1 { turn_all(axis / bend, asin(min(bend, 1.0)) * (1 - free)); }
        speed = v * exp2(size - METRE) / YOU;
    } else { quick = log(walk::SLOWEST); }
    if abs(go_up) > 0.001 {
        let v = min(walk::CLIMB * exp(min(climbing / walk::CLIMB_TWICE * log(2.0), 40.0)), 3 * near / own) * go_up;
        go((if free < 1 { above } else { up }) * (v * own * dt));
        near = places::above(EYE, away);
        if near < 300 { keep_off(300); }
        resize();
        speed = max(speed, abs(v) * exp2(size - METRE) / YOU);
    }
}

// Back to your own size: first out until you are as large as a person, then to where you stood.
fn start_home() {
    let d = length(from_eye(places::HOME));
    let halves = abs(size - log2(YOU) - METRE) + max(log2(max(d, 1.0)) + unit_now() - METRE, 0.0);
    going_home = max(halves / 260, 0.06);                                          // two seconds, however far it is
    places::copy(UNDER, EYE);
    let down = list(vec(away) * -near);
    places::move(UNDER, down);
}
fn fly_home(dt: f64) {
    let pictures = dt * 120;                                                        // it takes as long when the phone shows fewer pictures
    let own = log2(YOU) + METRE;
    let to = from_eye(places::HOME); let d = length(to);
    let far = log2(max(d, 0.001)) + unit_now();
    if size < own - 1 && far > size + 3 {                                         // as small as dust: straight out of the stone first
        places::scale(EYE, UNDER, exp2(going_home * pictures));
    } else if far > METRE - 9 {
        places::scale(EYE, places::HOME, exp2(-max(going_home, 0.06) * pictures));
        let p = planet();
        let above = rays::Vec { p[0], p[1], p[2] };
        let flat = rays::unit(rays::cross(above, rays::unit(right - above * rays::dot(right, above))));
        let wish = rays::unit(flat - above * 0.14);
        let blend = min(clamp(going_home * 0.4, 0.03, 0.2) * pictures, 0.7);
        right = rays::unit(right + (rays::cross(wish, above) - right) * blend); ahead = rays::unit(ahead + (wish - ahead) * blend);
        tidy();
    } else { places::copy(EYE, places::HOME); going_home = 0; }
    fit();
    keep_off(300);
    resize();
    if going_home == 0 { size = own; }
}

// ── Strokes ─────────────────────────────────────────────────────────────────────────────

// The finger carves, or adds stone. The brush goes along the stone as it was before this stroke: so it does not dig itself in deeper and deeper when it moves slowly.
fn draw(h: const Hands&) {
    if h.tool == 0 || !h.down || h.pinch { end_stroke(); return; }
    if h.touch != stroke_touch { end_stroke(); stroke_touch = h.touch; stroke = places::pieces(); stroke_size = NONE; brush_far = 0; fresh_touch = rays::world.turn; }
    if !places::room() { return; }
    let d = through(h.at_x, h.at_y);
    var found = false;
    if brush_far > 0 { found = reach(BRUSH, EYE, d, brush_far, stroke); }
    if !found { found = under(BRUSH, 1, fresh_touch, stroke); }
    if !found { return; }
    let far = length(from_eye(BRUSH));
    brush_far = log2(max(far, 1.0));
    let first = stroke_size == NONE;
    if first {
        let radius = h.brush * rays::world.width * rays::world.size * far * rays::dot(d, ahead);
        stroke_size = floor(4 * (log2(max(radius, 1.0)) + unit_now()) + 0.5) as i64 as! i32;
        if stroke_size > LARGEST { stroke_size = LARGEST; }
    }
    let radius = places::radius(stroke_size, places::unit(EYE));
    let before = places::pieces();
    var starts = first;
    if !first {
        let step = length(from_eye(BRUSH) - from_eye(BEFORE));
        if step < 0.4 * radius { return; }
        starts = step > 8 * radius;         // over an edge, to something far behind it: not a tunnel
    }
    places::add(if starts { BRUSH } else { BEFORE }, BRUSH, stroke_size, h.tool == 2, starts);
    places::copy(BEFORE, BRUSH);
    let from = min(before, places::pieces() - 1);
    places::fresh(from);
    rays::world.struck = true;
}
let NONE: i32 = -100000;
let LARGEST: i32 = 116;                     // 2^29 units: 260 km
var fresh_touch: i32 = 0; var hold_since: i32 = 0;                                  // the picture in which the finger, or the two fingers, came
fn end_stroke() {
    if stroke >= 0 && places::pieces() > stroke { stroke = -1; stroke_touch = -1; places::save(); }
    stroke = -1; stroke_touch = -1;
}

// ── A picture ───────────────────────────────────────────────────────────────────────────

// A new tree, with the way down to the eye, however small it is.
fn plant() {
    places::copy(rays::world.eye as! i32, EYE);
    rays::see(rays::world.eye, right, up, ahead);
    if !phone::begin() { return; }
    rays::start_tree();
    rays::dig(max(22 - places::unit(EYE) / 2, 1), 24);
    phone::end();
}

// The eye of the next picture is where all this led. Then rays.goose makes it.
fn next_picture(h: const Hands&, s: rays::Share, fresh: bool, tell: bool) {
    let before = rays::world.eye;
    rays::world.eye = rays::ring((before + 1) as! i32);
    places::copy(rays::world.eye as! i32, EYE);
    rays::see(rays::world.eye, right, up, ahead);
    rays::aim(rays::world.eye, before);
    rays::follow_both();
    rays::world.kosmos = true;
    rays::world.tiny = planet()[3] * rays::world.size * 1.5 > rays::RADIUS * exp2(-unit_now());       // the planet is a dot: no ray is needed
    let w = rays::world.width as f64; let e = rays::world.exact;
    let far = [h.x * w, h.y * e, h.at_x * w, h.at_y * e];
    rays::world.touch = far; rays::world.touches = h.pinch || h.down;
    let one = through(h.x, h.y); let two = through(h.at_x, h.at_y);
    asked[(rays::world.turn & 7) as i64] = Asked { turn: if rays::world.touches { rays::world.turn } else { 0 }, way: [one, two], straight: [max(rays::dot(one, ahead), 0.05), max(rays::dot(two, ahead), 0.05)] };
    rays::picture(s, fresh, tell);
    if places::pieces() > 0 { places::fresh(places::pieces()); }
}
// How wide the picture is where the stone is that one looks at, as a logarithm of metres.
fn view() -> f64 {
    let far = if holds { length(from_eye(UNDER)) } else { near * 3 };
    return log2(max(far, 1.0) * rays::world.width * rays::world.size) + unit_now() - METRE;
}

// ── On the phone ────────────────────────────────────────────────────────────────────────

extern fn fingers(out: f64[18]&) = "k_hands";       // the fields of Hands, and forgets what is not held (native/hands.c)
extern fn tell(what: i32, v: f64) = "k_kosmos_tell";
extern fn where(out: u8[>..]&) = "k_kosmos_where";  // the file
extern fn report(text: const u8[:]) = "k_kosmos_report";
fn hands_now() -> Hands {
    var f: f64[18] = [0; 18];
    fingers(f);
    return Hands { f[0], f[1], f[2], f[3], f[4], f[5] > 0.5, f[6], f[7], f[8], f[9], f[10], f[11] as i64 as! i32, f[12], f[13] > 0.5, f[14], f[15], f[16] as i64 as! i32, f[17] > 0.5 };
}

// How many pictures the screen truly showed, minute by minute, and how warm the phone was: ten minutes of this say if Stage 1 is good (docs/08-STAGES.md).
struct Minute { from: f64 = 0, shown: i64 = 0, good: i64 = 0, last: f64 = 0, width: f64 = 0, fine: f64 = 0, pictures: i64 = 0 }
fn count_shown(m: Minute&, at: f64) {
    if m.last > 0 && at > m.last { m.shown += 1; if at - m.last < 0.0125 { m.good += 1; } }
    m.last = at;
}
// A warm phone gets slower. So before it must, every picture does a little less, and it stays as fast as it is: from 0.8 on (1: the phone begins to slow down) down to three quarters of the work.
fn cooler(dt: f64) {
    let warmth = phone::ask(phone::ASK_WARMTH);
    let wish = if warmth > 0 { 7.0 - 1.8 * clamp((warmth - 0.8) / 0.2, 0, 1) } else { 7.0 };
    hold::goal += clamp(wish - hold::goal, -0.05 * dt, 0.02 * dt);
}

// 1: something did not work, `phone::trouble` says what. 2: the person left.
fn run(version: const u8[:]) -> i32 {
    if !phone::gpu_open() { return 1; }
    let software = phone::gpu_software();
    if !rays::open(software) || !phone::screen_open() { return 1; }
    hold::goal = if software { 250 } else { 7 };
    phone::wish(2);
    var file: u8[>..] = []; where(file);
    tell(5, open(file));
    let first = hands_now();                        // forget what the fingers did before
    was_down = false; pending = 0;
    var h = hold::Hold { .. };
    rays::set_size(hold::least_size());             // it grows by itself where the chip is fast enough
    plant();
    let start = phone::now();
    var t = 0.0; var k = 0;
    var pixels: f64[8] = [0; 8]; var rooms: f64[8] = [0; 8];
    var words: u8[>..] = "KONTINUUM KOSMOS REPORT, version "; words.append(version); words.append("\n");
    phone::about(words); phone::gpu_about(words);
    words.append("\nEach minute: pictures a second, in time %, ms of the chip (middle, slowest of 100), width, voxel, warmth, battery %, view 2^ m, memory %, strokes, file\n");
    var minute = Minute { from: start, .. }; var times: f64[>..] = []; var minutes = 0; var second = start; var recent = Minute { from: start, .. };
    while !phone::stopped() {
        if !phone::frame() { keep(); places::saved(); return if phone::stopped() { 2 } else { 1 }; }
        if k >= 3 {                                 // the picture three before this one is finished now
            let turn = rays::world.turn - 3;
            let i = (turn & 7) as i64;
            var ms: f64[7] = [0; 7]; var sum = 0.0;
            for j in 7 { ms[j] = phone::ms(j as! i32); sum += ms[j]; }
            hold::learned(h, ms, rays::count_of(turn), pixels[i], rooms[i]);
            times.push(sum);
        }
        let s = hold::choose(h);
        let now = phone::now();
        let dt = clamp(floor((now - start - t) * 120 + 0.5), 1, 12) / 120;
        t += dt;
        if now - start - t > 0.2 { t = now - start; }      // it stood still for a while: do not run after the lost time
        let hands = hands_now();
        move(hands, dt);
        draw(hands);
        let i = (rays::world.turn & 7) as i64;
        pixels[i] = rays::world.pixels; rooms[i] = if s.room > 0 { s.room } else { 1e9 };
        next_picture(hands, s, k == 0, false);
        if !walk::show() { keep(); places::saved(); return if phone::stopped() { 2 } else { 1 }; }
        k += 1;
        minute.width += rays::world.width; minute.fine += h.fine; minute.pictures += 1;
        if phone::screen_clock() {
            loop { let at = phone::next_shown(); if at == 0 { break; } count_shown(minute, at * 0.000000001); count_shown(recent, at * 0.000000001); }
        } else { count_shown(minute, now); count_shown(recent, now); }
        if k % 12 == 0 { tell(0, view()); tell(1, speed); tell(2, places::size()); tell(4, places::pieces()); tell(7, if places::room() { 0.0 } else { 1.0 }); tell(9, rays::in_use() as f64 / rays::world.most); }
        if !software && k % 12 == 0 { cooler(0.1); }
        if now - second > 1 { tell(3, recent.shown / (now - second)); tell(8, 100.0 * recent.good / max(recent.shown, 1)); second = now; let last = recent.last; recent = Minute { from: now, last: last, .. }; }
        if now - minute.from >= 60 {
            minutes += 1;
            tell(6, minutes);
            let n = max(minute.pictures, 1) as f64;
            words.append(str(minutes));
            let v = [minute.shown / (now - minute.from), 100.0 * minute.good / max(minute.shown, 1), numbers::middle(times), numbers::at_share(times, 0.99), minute.width / n, minute.fine / n, phone::ask(phone::ASK_WARMTH), phone::ask(phone::ASK_BATTERY),
                     view(), 100.0 * rays::in_use() / rays::world.most, places::pieces(), places::size()];
            for x, j in v { words.append(if j == 0 { ": " } else { ", " }); numbers::put(words, x, if j == 0 || j == 8 { 1 } else if j == 4 || j == 7 || j > 8 { 0 } else { 2 }); }
            words.append("\n");
            report(words);
            let last = minute.last;
            minute = Minute { from: now, last: last, .. }; times.clear();
        }
        if k == 30 || k == 120 || (software && k % 120 == 0) {
            var more: u8[>..] = copy(words);
            more.append(str("picture ", k, " after ", now - start, " s: ms for move, settle, rays, light, stone, colour, screen"));
            for j in 7 { more.append(" "); numbers::put(more, phone::ms(j as! i32), 2); }
            more.append(str("; stone asked ", h.asked, ", allowed ", hold::limit(h), ", rays that missed ", h.missing, "\n"));
            report(more);
        }
    }
    keep(); places::saved();
    return 2;
}
