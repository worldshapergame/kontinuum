// Stage 1: the endless stone to play with. You move, zoom, carve and add; the kosmos is kept by itself.
// Here is what the fingers mean and where the eye goes. The picture is made in src/stone.goose, all places live in native/deep.cpp.
// `step` gets the fingers as plain numbers, so a test on a PC (src/stone_check.goose) can play, too.
import std;
import math;
import numbers;
import phone;
import rays;
import hold;
import pace;
import deep;
import stone;
namespace kosmos;

let BODY_HIGH = 1.7;                        // metres: the eyes of the body over the ground
let ZOOM_PACE = 3.0;                        // doublings a second while a zoom button is held
let ZOOM_SOFT = 0.35;                       // seconds until it is that fast
let CLIMB_MOST = 4.0;                       // up and down, the distance to the stone changes at most by this factor of e in a second
let BRUSH = 0.035;                          // the radius of the brush, in heights of the picture
let DEEPEST = -3900.0;                      // doublings of a unit of Stage 0. Below that the digits end (LIMBS in native/deep.cpp): 10^-1177 m
let HIGHEST = 101.0;                        // 10^27 m: as large as all that can be seen of our universe
let PLANET = 30.8576;                       // the radius of the planet, as doublings
let KEEP_AFTER = 1.0;                       // seconds after the last change until it is kept
let KEEP_VIEW = 20.0;                       // and where the eye is, is kept so often

let LOOK: i32 = 0; let CARVE: i32 = 1; let ADD: i32 = 2;                        // tools

struct Hands {                              // what the fingers do
    x: f64 = 0, y: f64 = 0,                 // the stick, right and forward. 1 is its ring
    up: bool = false, down: bool = false, closer: bool = false, farther: bool = false,       // buttons that are held
    turn_x: f64 = 0, turn_y: f64 = 0,       // radians since the last picture, right and up
    pinch: f64 = 0,                         // two fingers since the last picture, in doublings. Above 0: closer
    pinch_x: f64 = 0.5, pinch_y: f64 = 0.5, // the middle between them, as shares of the picture
    pinches: bool = false,
    tool: i32 = 0,
    touch: i64 = 0,                         // the number of the touch that works with the tool. 0: none
    touch_x: f64 = 0, touch_y: f64 = 0,
    homes: i64 = 0                          // so often the way back to the body was asked for
}

// ── The eye ─────────────────────────────────────────────────────────────────────────────

var flat: rays::Vec = rays::Vec { 1, 0, 0 };                                    // where one looks, without up and down. It always lies flat on the ground
var pitch: f64 = 0;
var up: rays::Vec = rays::Vec { 0, 1, 0 };
var body_flat: rays::Vec = rays::Vec { 1, 0, 0 }; var body_pitch: f64 = 0;
var here: bool = true;                      // the eye is in the body, which walks along
var clear: f64 = 0;                         // doublings: how far the eye is from the stone
var want: f64 = 0;                          // and how far it wants to be while it goes over hills
var scale: f64 = 0;                         // doublings: how much larger than those of the body the steps are. Follows `clear`
var right: f64 = 0; var ahead: f64 = 0; var rise: f64 = 0; var quick: f64 = 0; var more: f64 = 0; var climbing: f64 = 0;       // as in walk mode: they follow the fingers softly
var zoomed: f64 = 0;                        // how fast a zoom button works now, doublings a second
var waiting: f64 = 0;                       // of a pinch: so much is still to do
var speed: f64 = 0;                         // doublings of a unit a second. For the words on the screen
var flying: bool = false; var homes: i64 = 0;
var lowest: f64 = 0; var farthest: f64 = 0;                                     // of this session

fn body_clear() -> f64 { return log2(BODY_HIGH * deep::UNIT); }
fn to_right() -> rays::Vec { return rays::unit(rays::cross(flat, up)); }
fn turn_up() {                              // the ground has another slope here: everything turns with it
    let new = deep::up(); let old = up;
    let c = 1 + rays::dot(old, new);
    if c > 0.0001 { flat = flat - (old + new) * (rays::dot(flat, new) / c); }
    let f = flat - new * rays::dot(flat, new);
    flat = if rays::dot(f, f) > 0.000001 { rays::unit(f) } else { rays::unit(rays::cross(new, if abs(new.x) < 0.7 { rays::Vec { 1, 0, 0 } } else { rays::Vec { 0, 1, 0 } })) };
    up = new;
}
fn measure() { clear = deep::eye_keep(-1000000000000.0, 1000000000000.0); }
fn keep(low: f64, high: f64) { clear = deep::eye_keep(low, high); }
// v x 2^log, where 2^log may be smaller or larger than any number.
fn go(v: rays::Vec, log: f64) { let e = floor(log); let m = exp2(log - e); deep::eye_go(v.x * m, v.y * m, v.z * m, e as i64 as! i32); }

// A new kosmos: the body stands on the bare planet.
fn begin_new() {
    let u = rays::unit(rays::Vec { 0.3, 0.8, 0.52 }) * rays::RADIUS;
    deep::eye_put(u.x, u.y, u.z);
    deep::eye_up(BODY_HIGH * deep::UNIT, 0);
    measure();
    up = deep::up(); flat = rays::unit(rays::cross(up, rays::unit(rays::cross(rays::Vec { 0, 0, 1 }, up)))); pitch = -0.17;
    here = true;
    deep::mark(deep::BODY, -1, 0, 0, 0, 0);
    body_flat = flat; body_pitch = pitch;
}
fn calm() {                                 // nothing moves
    right = 0; ahead = 0; rise = 0; quick = log(pace::SLOWEST); more = 0; climbing = 0; zoomed = 0; waiting = 0; flying = false; speed = 0;
    want = clear; scale = scale_here(); lowest = clear; farthest = clear;
    stroke_of = 0; hand_on = false;
}
fn view_out() {                             // for the file
    let n: f64[10] = [flat.x, flat.y, flat.z, pitch, body_flat.x, body_flat.y, body_flat.z, body_pitch, if here { 1.0 } else { 0.0 }, 1];
    for v, i in n { deep::view_put(i as! i32, v); }
}
fn view_in() {
    measure();
    up = deep::up();
    flat = rays::Vec { deep::view_get(0), deep::view_get(1), deep::view_get(2) }; pitch = clamp(deep::view_get(3), -1.55, 1.55);
    body_flat = rays::Vec { deep::view_get(4), deep::view_get(5), deep::view_get(6) }; body_pitch = clamp(deep::view_get(7), -1.55, 1.55); here = deep::view_get(8) > 0.5;
    turn_up();
}
// 0 while one stands as the body does. Steps grow and shrink with the way to the stone. A little up and down changes nothing: hills would do that all the time.
fn scale_here() -> f64 { let x = clear - body_clear(); return if x > 0.5 { x - 0.5 } else if x < -0.5 { x + 0.5 } else { 0.0 }; }

// The eye goes closer to what lies under a pixel, or away from it: `by` doublings.
fn zoom(by: f64, hit: const Hit&, turns: bool) {
    if (by > 0 && clear < DEEPEST) || (by < 0 && clear > HIGHEST) || by == 0 { return; }
    let f = exp2(-by); let before = clear;
    if hit.there && !hit.sky {
        put_mark(deep::PIVOT, hit, 0);
        deep::eye_toward(deep::PIVOT, 1 - f);
        if by > 0 { keep(min(before, deep::log_far(deep::PIVOT) - 6), 1000000000000.0); }
    } else { go(deep::away() * (if by > 0 { -1.0 } else { 1.0 }), clear + log2(abs(f - 1))); measure(); }       // the sky: to the nearest stone, or away from it
    if by < 0 { keep(before - by, 1000000000000.0); }
    want = clear; here = false;
    if !turns { return; }
    // From far away one looks down at the planet, and up again on the way back
    let high = clear - PLANET;
    if by < 0 && high > -5 { pitch += (-1.5 - pitch) * (1 - exp(0.5 * by)); }
    if by > 0 && high < -3 && pitch < -1.0 { pitch += (-0.9 - pitch) * (1 - exp(-0.35 * by)); }
}
// Back to the body: up first, if the eye is deep in a grain, and then in an arc.
fn fly(dt: f64) {
    let far = deep::log_far(deep::BODY); let high = body_clear();
    if far < -6 { deep::eye_toward(deep::BODY, 1); measure(); flat = body_flat; pitch = body_pitch; turn_up(); flying = false; here = true; want = high; return; }
    if clear < high - 1 && far < 40 {
        keep(clear + max(6.0, (high - clear) / 1.2) * dt, 1000000000000.0);
        if clear < -100000 { keep(0, 1000000000000.0); }
    } else {
        let pace = max(7.0, (far - 11) / 1.2) * dt;
        deep::eye_toward(deep::BODY, 1 - exp2(-pace));
        if far > 14 { keep(far - 3, 1000000000000.0); } else { measure(); }
        let soft = min(6 * dt, 1);
        pitch += (body_pitch - pitch) * soft;
    }
    flat = rays::unit(flat * (1 - min(5 * dt, 1)) + body_flat * min(5 * dt, 1) + to_right() * 0.0001);
    turn_up();
}

// One picture further.
fn step(h: const Hands&, dt: f64) {
    clear = if deep::log_clear() > -100000 { deep::log_clear() } else { clear };
    if h.homes != homes { homes = h.homes; if !here { flying = true; } }
    let c = cos(h.turn_x); let s = sin(h.turn_x);
    flat = rays::unit(flat * c + to_right() * s);
    pitch = clamp(pitch + h.turn_y, -1.55, 1.55);
    let out = sqrt(h.x * h.x + h.y * h.y);
    if out > 0 || h.up || h.down || h.closer || h.farther || h.pinches { flying = false; }

    // The stick: the curve of walk mode, in steps as large as the eye is far from the stone
    let soft = min(1.0, 16 * dt);
    right += ((if out > 0 { h.x / max(out, 0.0001) } else { 0.0 }) - right) * soft;
    ahead += ((if out > 0 { h.y / max(out, 0.0001) } else { 0.0 }) - ahead) * soft;
    more = if out >= pace::RING { min(more + dt * log(2.0), 60) } else { 0.0 };
    quick += (min(log(pace::SLOWEST) + pace::growth(out) + more, 80) - quick) * soft;
    scale += (scale_here() - scale) * min(1.0, 8 * dt);
    let push = min(sqrt(right * right + ahead * ahead), 1);
    speed = -1000000.0;
    if flying { fly(dt); }
    if push > 0.001 {
        speed = quick / log(2.0) + log2(push * deep::UNIT) + scale;
        let way = rays::unit(flat * ahead + to_right() * right);
        let log = min(speed, 104) + log2(dt); let e = floor(log);
        deep::eye_round(way.x, way.y, way.z, exp2(log - e), e as i64 as! i32);
        // It stays as far from the stone as it was. So it goes over hills and through holes, and never into the stone
        measure();
        turn_up();
        let to = clamp(clear + (want - clear) * soft, want - 0.4, want + 0.4);
        keep(to, to);
        if here { deep::mark(deep::BODY, -1, 0, 0, 0, 0); }
    }
    // Up and down
    let lift = (if h.up { 1.0 } else { 0.0 }) - (if h.down { 1.0 } else { 0.0 });
    rise += (lift - rise) * min(1.0, 12 * dt);
    climbing = if lift != 0 { climbing + dt } else { 0.0 };
    if abs(rise) > 0.001 && !flying && !(rise > 0 && clear > HIGHEST) && !(rise < 0 && clear < DEEPEST) {
        let part = pace::CLIMB / BODY_HIGH * exp(min(climbing / pace::CLIMB_TWICE * log(2.0), 5)) * exp2(scale + body_clear() - clear);       // of the way to the stone, in a second
        let by = rise * min(part, CLIMB_MOST);
        let before = clear;
        go(up * (if by < 0 { -1.0 } else { 1.0 }), clear + log2(max(abs(by) * dt, 0.000000001)));
        if by < 0 { keep(before + by * dt * 1.5, 1000000000000.0); } else { measure(); }
        speed = max(speed, before + log2(abs(by)));
        want = clear; here = false;
    }
    // Zoom
    let wish = (if h.closer { ZOOM_PACE } else { 0.0 }) - (if h.farther { ZOOM_PACE } else { 0.0 });
    zoomed += (wish - zoomed) * min(1.0, dt / ZOOM_SOFT * 3);
    if abs(zoomed) < 0.02 { zoomed = 0; }
    waiting += h.pinch;
    let hit = hit_of(false);
    var by = zoomed * dt;
    if waiting != 0 && hit.for_pinch { let some = if abs(waiting) < 0.002 { waiting } else { waiting * 0.5 }; by += some; waiting -= some; }
    if !h.pinches && abs(waiting) < 0.002 { waiting = 0; }
    by = clamp(by, -0.5, 0.5);
    if by != 0 && !flying { zoom(by, hit, h.turn_x == 0 && h.turn_y == 0); }
    // Stone that was added where the eye is pushes it out
    if clear < want - 2.5 && !flying { keep(want - 2.5, 1000000000000.0); }
    turn_up();
    // A tap may be over before anyone knows what lies under it. It counts all the same
    if h.tool == LOOK || flying { touch_now = 0; }
    else if h.touch != 0 {
        if h.touch != touch_now { touched = 0; finger_to = [0, 0]; finger_by = 0; }
        else {
            let x = (h.touch_x - touch_at[0]) * rays::world.width / rays::world.exact; let y = h.touch_y - touch_at[1];
            let far = sqrt(x * x + y * y);
            finger_by = finger_by * 0.8 + far * 0.2;
            if far > 0.0003 { finger_to = [finger_to[0] * 0.6 + x / far * 0.4, finger_to[1] * 0.6 + y / far * 0.4]; }
        }
        touch_now = h.touch; touch_at = [h.touch_x, h.touch_y];
    }
    else if hand_on || touched > PATIENCE { touch_now = 0; }
    touched += dt;
    stone::hand_soon = touch_now != 0 && touched < 0.12;
    hand(h);
    lowest = min(lowest, if clear > -100000 { clear } else { lowest }); farthest = max(farthest, clear);
    pinch_now = h.pinches; pinch_at = [h.pinch_x, h.pinch_y];
}
fn aim() -> bool {
    let z = flat * cos(pitch) + up * sin(pitch); let r = to_right();
    return stone::aim(r, rays::cross(r, z), z);
}

// ── What is under the fingers ───────────────────────────────────────────────────────────
// Only the graphics chip knows what a pixel shows. It tells it three pictures later.

struct Asked { zoom: i32[2], hand: i32[2], finger: f64[2], pinch: bool, touch: i64, view: stone::View }
var asked: Asked[8];
var pinch_now: bool = false; var pinch_at: f64[2] = [0.5, 0.5]; var touch_now: i64 = 0; var touch_at: f64[2] = [0, 0]; var touched: f64 = 0;      // touched: for so many seconds
struct Hit { there: bool = false, sky: bool = true, for_pinch: bool = false, touch: i64 = 0, way: rays::Vec = rays::Vec { 0, 0, 1 }, far: f64 = 0, out: rays::Vec = rays::Vec { 0, 1, 0 }, pixel: f64 = 0, rough: bool = false }      // rough: finer stone will come soon. way: unit vector to it, far: doublings of a unit. out: straight out of the stone there. pixel: how large one is, 1 unit deep
let PATIENCE = 0.6;                         // seconds that a finger waits for finer stone
let LATER: i32 = 3;                         // so many pictures later

fn pixel_of(at: f64[2]) -> i32[2] { return [clamp(at[0] * rays::world.width, 0, rays::world.width - 1) as! i32, clamp(at[1] * rays::world.exact, 0, rays::world.height - 1) as! i32]; }
fn ask(extra: stone::Extra&) {              // for the picture that comes next, after `aim`
    let z = pixel_of(if pinch_now { pinch_at } else { [0.5, 0.5] }); let f: f64[2] = [touch_at[0] * rays::world.width, touch_at[1] * rays::world.exact];       // exact: seen flat, half a pixel is a long way on the ground
    // A stroke must follow the stone that was there before it. Under the finger lies the stroke itself. So it asks for the stone just before the ball, unless the finger is that fast
    let before = if hand_on { max(1.5 * hand_wide - LATER * finger_by, 0.0) } else { 0.0 };
    let t = pixel_of([touch_at[0] + finger_to[0] * before * rays::world.exact / rays::world.width, touch_at[1] + finger_to[1] * before]);
    asked[(rays::world.turn & 7) as i64] = Asked { zoom: z, hand: t, finger: f, pinch: pinch_now, touch: touch_now, view: stone::view };
    extra.zoom_at = z[0] + z[1] * 65536; extra.hand_at = if touch_now != 0 { t[0] + t[1] * 65536 } else { -1 };
}
var pictures: i64 = 0;                      // since the start
fn hit_of(hand: bool) -> Hit {
    if pictures < LATER { return Hit { .. }; }
    let turn = rays::world.turn - LATER;
    let a = asked[(turn & 7) as i64]; let t = stone::told(turn);
    let w = if hand { t.hand } else { t.zoom }; let p = if hand { a.hand } else { a.zoom };
    if (w[1] & 0x20000000) != 0 { return Hit { for_pinch: a.pinch || !pinch_now, touch: a.touch, .. }; }                  // nobody was there yet
    let v = a.view;
    let x = (p[0] + ((w[0] & 63) + 0.5) / 64 - v.width / 2.0) * v.size; let y = (p[1] + ((w[0] >> 6 & 63) + 0.5) / 64 - v.height / 2.0) * v.size;
    let d = v.ahead + v.right * x - v.up * y;
    let len = sqrt(rays::dot(d, d));
    let sky = (w[1] & 0x40000000) != 0;
    // The direction, folded into a square (`direction` in shaders/stone/bands.glsl)
    let ex = (w[1] & 2047) as f64 / 2047 * 2 - 1; let ey = (w[1] >> 11 & 2047) as f64 / 2047 * 2 - 1;
    let nz = 1 - abs(ex) - abs(ey); let q = max(-nz, 0.0);
    let n = rays::unit(rays::Vec { ex + (if ex >= 0 { -q } else { q }), ey + (if ey >= 0 { -q } else { q }), nz });
    return Hit { there: true, sky: sky, for_pinch: a.pinch || !pinch_now, touch: a.touch, way: d / len, far: ((w[0] >> 12) + 0.5) / 2048 + log2(len) + 8 * v.first - 3, out: n, pixel: v.size, rough: (w[1] & 0x10000000) != 0 };
}
fn way_of(a: const Asked&) -> rays::Vec {                                       // to the finger itself
    let v = a.view;
    return rays::unit(v.ahead + v.right * ((a.finger[0] - v.width / 2.0) * v.size) - v.up * ((a.finger[1] - v.height / 2.0) * v.size));
}
fn put_mark(what: i32, h: const Hit&, off: f64) {                               // off: so far out of the stone, as a share of the way to it
    let e = floor(h.far); let m = exp2(h.far - e);
    let v = h.way * m + h.out * (off * m);
    deep::mark(what, LATER - 1, v.x, v.y, v.z, e as i64 as! i32);
}

// ── The hand ────────────────────────────────────────────────────────────────────────────
// A finger pulls a ball over the stone and takes stone away, or leaves some. The ball is as large on the screen at every zoom: a grain or a mountain, with the same finger.

var stroke_of: i64 = 0;                     // the touch that makes the stroke now
var hand_on: bool = false;                  // it has begun
var hand_wide: f64 = 0.035;                 // the radius of its ball, in heights of the picture
var finger_to: f64[2] = [0, 0]; var finger_by: f64 = 0;                         // where the finger goes, and how far in one picture, in heights of it
var hand_far: f64 = 0; var hand_size: i32 = 0; var hand_out: rays::Vec = rays::Vec { 0, 1, 0 };
var time_now: f64 = 0;                       // when this picture began
var changed: f64 = -1; var changed_first: f64 = -1;                             // when the last and the first change came that are not kept yet
fn hand(h: const Hands&) {
    if touch_now == 0 { hand_on = false; stroke_of = 0; return; }
    if touch_now != stroke_of { stroke_of = touch_now; hand_on = false; }
    var t = hit_of(true);
    if t.touch != touch_now || !t.there { return; }
    if !hand_on && t.rough && touched < PATIENCE { return; }      // the true stone lies deeper than the coarse one that is there now: the stroke would hang in the air
    let side = if h.tool == CARVE { 0.25 } else { -0.25 };                      // so far out of the stone lies the middle of the ball, in its own size
    if !hand_on {
        if t.sky || t.far > 90 { return; }
        let r = t.far + log2(BRUSH * t.pixel * rays::world.exact);
        hand_size = floor(r * 4 + 0.5) as i64 as! i32; hand_far = t.far; hand_out = t.out;
        put_mark(deep::HAND, t, side * exp2(r - t.far));
        deep::stroke(if h.tool == CARVE { deep::CARVE } else { deep::ADD }, hand_size);
        hand_on = true; hand_wide = BRUSH;
        put_mark(deep::GROUND, t, 0);
    } else {
        let r = exp2(hand_size / 4.0 - hand_far);                               // in units of the way to the start
        var base = deep::to_mark(deep::GROUND) * exp2(clamp(deep::log_far(deep::GROUND) - hand_far, -20, 6));
        put_mark(deep::AHEAD, t, 0);
        if !t.sky && deep::stroke_off(deep::AHEAD) > 1.2 {                      // else it is the stroke itself: the ball stays on the plane where the stone was
            let seen = t.way * exp2(clamp(t.far - hand_far, -20, 6));
            let far = sqrt(rays::dot(seen, seen) / rays::dot(base, base));
            if far > 0.3 && far < 3 { put_mark(deep::GROUND, t, 0); base = seen; hand_out = rays::unit(hand_out * 0.85 + t.out * 0.15); }
        }
        let way = way_of(asked[((rays::world.turn - LATER) & 7) as i64]);
        let slope = rays::dot(way, hand_out);
        if slope > -0.05 { return; }
        let far = rays::dot(base, hand_out) / slope;
        if far < 0.05 || far > 8 { return; }
        t.way = way; t.far = hand_far + log2(far); t.out = hand_out;
        hand_wide = clamp(r / far / t.pixel / rays::world.exact, 0.01, 0.2);
        put_mark(deep::HAND, t, side * r / far);
        if !deep::stroke_on() { return; }
    }
    changed = time_now; if changed_first < 0 { changed_first = changed; }
}

// ── The session, on the phone ───────────────────────────────────────────────────────────

extern fn finger(what: i32) -> f64 = "k_hand";                                  // native/kosmos.c: in the order of Hands
extern fn wake_hands() = "k_hands_begin";
extern fn tell(what: i32, v: f64) = "k_tell";                                   // for the words and marks on the screen, in the order of `tell_all`
extern fn tell_report(text: const u8[:]) = "k_tell_report";
extern fn name_wanted(out: u8[>..]&) = "k_kosmos_name";
fn hands() -> Hands {
    let n: f64[16] = [finger(0), finger(1), finger(2), finger(3), finger(4), finger(5), finger(6), finger(7), finger(8), finger(9), finger(10), finger(11), finger(12), finger(13), finger(14), finger(15)];
    return Hands { x: n[0], y: n[1], up: n[2] > 0, down: n[3] > 0, closer: n[4] > 0, farther: n[5] > 0, turn_x: n[6], turn_y: n[7], pinch: n[8], pinch_x: n[9], pinch_y: n[10], pinches: n[11] > 0,
        tool: floor(finger(16) + 0.5) as i64 as! i32, touch: n[12] as! i64, touch_x: n[13], touch_y: n[14], homes: n[15] as! i64 };
}

struct Second { pictures: i64 = 0, late: i64 = 0, start: f64 = -1 }
struct Session {
    start: f64 = 0, pictures: i64 = 0, late: i64 = 0, worst: f64 = 1000,        // worst: the second with the fewest pictures
    minutes: f64[60] = [0; 60], in_time: f64[60] = [0; 60], full: i64 = 0, minute: i64 = 0, minute_late: i64 = 0, minute_start: f64 = 0,       // full: so many minutes
    second: i64 = 0, second_start: f64 = 0, second_late: i64 = 0, last: f64 = 0, rate: f64 = 0,
    ms: f64 = 0, width: f64 = 0, fine: f64 = 0, warm_start: f64 = -1, warm_most: f64 = -1, clock: f64 = 0,
    slowest_cpu: f64 = 0
}
let IN_TIME = 0.0125;                       // seconds: later than this after the one before, a picture missed its 120th of a second
fn count(s: Session&, now: f64) {
    s.pictures += 1;
    let late = s.last > 0 && now - s.last > IN_TIME;
    s.last = now;
    if late { s.late += 1; s.second_late += 1; s.minute_late += 1; }
    s.second += 1; s.minute += 1;
    if now - s.second_start >= 1 { s.rate = s.second / (now - s.second_start); if now - s.start > 4 { s.worst = min(s.worst, s.rate); } s.second = 0; s.second_late = 0; s.second_start = now; }
    if now - s.minute_start >= 60 { let i = min(s.full, 59); s.minutes[i] = s.minute / (now - s.minute_start); s.in_time[i] = 100 - 100.0 * s.minute_late / max(s.minute, 1); s.full = i + 1; s.minute = 0; s.minute_late = 0; s.minute_start = now; }
}
fn number(v: f64, decimals: i64) -> u8[>..] { var t: u8[>..] = []; numbers::put(t, v, decimals); return t; }
fn metres(log: f64, out: u8[>..]&) {        // a length as doublings of a unit, in words
    let ten = (log - 11) * log10(2.0);
    if ten < -9 || ten >= 15 { let e = floor(ten); out.append(number(pow(10.0, ten - e), 1)); out.append(str(" x 10^", e as i64, " m")); }
    else if ten < -6 { out.append(number(pow(10.0, ten + 9), 0)); out.append(" nm"); }
    else if ten < -3 { out.append(number(pow(10.0, ten + 6), 0)); out.append(" um"); }
    else if ten < 0 { out.append(number(pow(10.0, ten + 3), 1)); out.append(" mm"); }
    else if ten < 3 { out.append(number(pow(10.0, ten), 1)); out.append(" m"); }
    else { out.append(number(pow(10.0, ten - 3), 0)); out.append(" km"); }
}
var version: const u8[:] = "";
fn report(s: const Session&, h: const hold::Hold&) -> u8[>..] {
    var t: u8[>..] = [];
    t.append("KONTINUUM, THE ENDLESS STONE\nversion "); t.append(version); t.append("\n");
    phone::about(t); phone::gpu_about(t);
    let time = max(s.last - s.start, 0.001);
    let in_time = 100 - 100.0 * s.late / max(s.pictures, 1); let holds = in_time >= 99 && s.pictures / time > 115;       // docs/04: "When is it 120?"
    t.append("\nDoes it hold 120? "); t.append(if !holds { "NO" } else if time < 600 { "YES so far, but only ten minutes count" } else { "YES" });
    t.append("\nplayed: "); t.append(number(time / 60, 1)); t.append(" minutes, "); t.append(str(s.pictures, " pictures\n"));
    t.append("pictures a second: "); t.append(number(s.pictures / time, 1)); t.append(", in time "); t.append(number(in_time, 2)); t.append(" %, the slowest second "); t.append(number(if s.worst < 1000 { s.worst } else { s.rate }, 1));
    t.append("\nminute by minute:"); for i in s.full { t.append(" "); t.append(number(s.minutes[i], 1)); t.append(" ("); t.append(number(s.in_time[i], 1)); t.append(" %)"); }
    t.append("\npicture: "); t.append(number(s.width / max(s.pictures, 1), 0)); t.append(str(" pixels wide of ", rays::world.most_width, ", now ", rays::world.width, "; largest voxel ")); t.append(number(s.fine / max(s.pictures, 1), 2)); t.append(" pixels");
    t.append("\ngraphics chip: "); t.append(number(s.ms / max(s.pictures, 1), 2)); t.append(" ms for a picture; processor at most "); t.append(number(s.slowest_cpu * 1000, 2)); t.append(" ms");
    t.append("\nms: levels, move, settle, rays, light, bounced, make, colour, enlarge:"); for i in 9 { t.append(" "); t.append(number(phone::ms(i as! i32), 2)); }
    t.append("\nwarmth, 1.0 is too hot: at the start "); t.append(number(s.warm_start, 2)); t.append(", at most "); t.append(number(s.warm_most, 2));
    t.append("\nmemory: "); t.append(number(100 * max(hold::full, 0), 0)); t.append(str(" % of one of the two used, they changed places ", stone::flips, " times"));
    t.append("\nclosest to the stone: "); metres(lowest, t); t.append(", farthest: "); metres(farthest, t); t.append(", now: "); metres(clear, t);
    t.append(str("\nstrokes: ", deep::strokes() - 1, " with ", deep::points() - 1, " points; the file: ", deep::kosmos_bytes(), " bytes")); if deep::kosmos_failed() { t.append(", BUT THE LAST TIME IT COULD NOT BE KEPT"); }
    var wrong: u8[>..] = []; phone::trouble(wrong); if wrong.len > 0 { t.append("\nWRONG: "); t.append(wrong); }
    t.append("\n");
    return t;
}
// A mark on the screen for a thing: where it is in the picture (shares, beyond 0 ... 1 it is outside), below 0 deep: behind. And how large it looks, in shares of the height.
fn tell_mark(at: i32, what: i32, radius: f64) {
    let v = stone::view; let d = deep::to_mark(what); let far = deep::log_far(what);
    let z = rays::dot(d, v.ahead); let q = max(abs(z), 0.000001) * v.size;
    tell(at, 0.5 + rays::dot(d, v.right) / q / v.width); tell(at + 1, 0.5 - rays::dot(d, v.up) / q / rays::world.exact); tell(at + 2, z); tell(at + 3, far); tell(at + 4, exp2(clamp(radius - far, -900, 1)) / v.size / rays::world.exact);
}
fn tell_all(s: const Session&) {
    let n: f64[12] = [speed, clear, s.rate, s.last - s.start, deep::kosmos_bytes(), deep::strokes() - 1.0, if here { 1.0 } else { 0.0 }, rays::world.width, if clear < DEEPEST { 1.0 } else if clear > HIGHEST { 2.0 } else { 0.0 }, 100 - 100.0 * s.late / max(s.pictures, 1), phone::ask(phone::ASK_WARMTH), if deep::kosmos_failed() { 1.0 } else { 0.0 }];
    for v, i in n { tell(i as! i32, v); }
    tell_mark(12, deep::PLANET, PLANET); tell_mark(17, deep::SUN, 40.5); tell_mark(22, deep::BODY, 10);
}

fn show() -> bool { let p = phone::Push { width: rays::world.width, height: rays::world.height, reach: rays::world.exact as f32, .. }; return phone::show(false, p); }
fn keep_now(name: const u8[:], wait: bool) { view_out(); deep::kosmos_keep(name, wait); changed = -1; changed_first = -1; }

// 1: something did not work, `phone::trouble` says what. 2: the person left.
// as_phone: for a computer that is slower than the phone. Every picture lasts 1/120 s and costs what it would cost there. So the game does the same as on the phone, only slower
fn run(about: const u8[:], as_phone: bool) -> i32 {
    version = about;
    var name: u8[>..] = []; name_wanted(name);
    if !phone::gpu_open() { return 1; }
    let software = phone::gpu_software();
    if !stone::open(software) || !phone::screen_open() { return 1; }
    hold::goal = if software && !as_phone { 250.0 } else { 7.0 };
    phone::wish(2);
    let found = deep::kosmos_open(name[..]);
    if found == 2 { phone::say("", "A newer version of Kontinuum made this kosmos. Please update."); return 1; }
    if found == 4 { phone::say("", "The file could not be opened. It is still there. Please try again."); return 1; }
    if found == 0 { view_in(); } else { begin_new(); }
    phone::say("", if found == 1 { "This kosmos was broken. It lies beside the new one, as .broken" } else { "" });
    wake_hands(); homes = 0;
    calm();
    var h = hold::Hold { .. };
    hold::as_before(); rays::set_size(hold::least_size());
    pictures = 0; stone::flips = 0;
    let start = phone::now();
    var s = Session { start: start, second_start: start, minute_start: start, .. };
    var t = 0.0;                             // in whole 120ths of a second, so that the movement is even
    var pixels: f64[8] = [0; 8]; var rooms: f64[8] = [0; 8]; var wishes: f64[8] = [0; 8];
    var kept = start; var words_at = 0.0; var report_at = start + 5; var wrong = 0;
    while !phone::stopped() {
        if !phone::frame() { if phone::stopped() { break; } wrong = 1; break; }
        let begun = if as_phone { start + pictures / 120.0 } else { phone::now() };
        let woke = phone::now();
        count(s, begun);
        if pictures >= LATER {
            let turn = rays::world.turn - LATER; let i = (turn & 7) as i64;
            var ms: f64[9] = [0; 9]; var all = 0.0;
            for j in 9 { ms[j] = phone::ms(j as! i32); all += ms[j]; }
            let seen = stone::told(turn);
            if as_phone { ms = stone::on_phone(seen, wishes[i], pixels[i]); all = 0; for x in ms { all += x; } if all > 8.333 { s.late += 1; s.minute_late += 1; } }
            stone::tend(seen);
            let seven = stone::seven(ms[..]);
            hold::learned(h, seven[..], stone::count_of(seen), pixels[i], rooms[i]);
            s.ms += all;
        }
        let dt = clamp(floor((begun - start - t) * 120 + 0.5), 1, 12) / 120;
        t += dt;
        if begun - start - t > 0.2 { t = begun - start; }                        // it stood still for a while: do not run after the lost time
        time_now = begun;
        let now = hands();
        step(now, dt);
        var extra = stone::Extra { .. };
        let share = stone::share(h, extra);
        if !aim() { phone::end(); wrong = 1; break; }
        ask(extra);
        let i = (rays::world.turn & 7) as i64;
        pixels[i] = rays::world.pixels; wishes[i] = share.wishes; rooms[i] = if share.room > 0 { share.room } else { 1000000000.0 };
        stone::picture(share, extra, pictures == 0, false);
        if pictures > 10 { s.slowest_cpu = max(s.slowest_cpu, phone::now() - woke); }
        if !show() { if phone::stopped() { break; } wrong = 1; break; }
        pictures += 1; s.width += rays::world.width; s.fine += h.fine;
        if as_phone || begun - words_at > 0.03 { words_at = begun; tell_all(s); }
        if begun > report_at {
            report_at = begun + 2;
            let w = phone::ask(phone::ASK_WARMTH); if s.warm_start < 0 { s.warm_start = w; } s.warm_most = max(s.warm_most, w);
            let text = report(s, h); tell_report(text[..]); phone::keep(text[..]);
        }
        if (changed > 0 && (begun - changed > KEEP_AFTER || begun - changed_first > 3)) || (begun - kept > KEEP_VIEW) { kept = begun; keep_now(name[..], false); }
    }
    phone::idle();
    if wrong == 0 || pictures > 0 { keep_now(name[..], true); let text = report(s, h); tell_report(text[..]); }
    return if wrong == 0 { 2 } else { 1 };
}
