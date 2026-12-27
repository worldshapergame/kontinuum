// The eye that goes anywhere: from a grain of the ground out to other galaxies. It is moved as one moves a map: a place on the ground stays under the finger.
// Where the eye is, native/deep.cpp knows with a thousand bits. Here are only its directions and short ways, in metres.
import std;
import math;
import phone;
import rays;
namespace fly;

let SUN = 695700000.0;                      // metres: radius of the sun
let STONE = 950000.0;                       // metres: radius of the moon
let NEAREST = 0.08;                         // the eye keeps this part of the way to what it looks at between itself and the ground
let LAST_STEP = 24;                         // the smallest sizes end here (see `k_eye_info` 2)

var side: rays::Vec; var top: rays::Vec; var ahead: rays::Vec;      // of the camera: right, up, forward
var way: f64 = 1;                           // metres to what was looked at last

fn far_from(v: rays::Vec) -> f64 { let m = max(abs(v.x), max(abs(v.y), abs(v.z))); if m == 0 { return 0; } let w = v / m; return m * sqrt(rays::dot(w, w)); }
fn from_middle() -> rays::Vec { return rays::Vec { phone::eye_from_middle(0), phone::eye_from_middle(1), phone::eye_from_middle(2) }; }
fn up_here() -> rays::Vec { let v = from_middle(); return v / max(far_from(v), 0.001); }
// The direction through a place of the screen: x, y from 0 to 1, from the upper left.
fn through(x: f64, y: f64) -> rays::Vec {
    let w = &rays::world;
    return rays::unit(ahead + side * ((x - 0.5) * w.width * w.size) - top * ((y - 0.5) * w.exact * w.size));
}
fn pixel() -> f64 { rays::world.size }
fn pick(d: rays::Vec) -> f64 { return phone::pick(d.x, d.y, d.z, pixel()); }
fn go(v: rays::Vec) { phone::eye_move(v.x, v.y, v.z); }

fn turned(v: rays::Vec, axis: rays::Vec, angle: f64) -> rays::Vec {
    let c = cos(angle); let s = sin(angle);
    return v * c + rays::cross(axis, v) * s + axis * (rays::dot(axis, v) * (1 - c));
}
fn turn_all(axis: rays::Vec, angle: f64) {
    ahead = rays::unit(turned(ahead, axis, angle));
    top = turned(top, axis, angle);
    side = rays::unit(rays::cross(ahead, top));
    top = rays::cross(side, ahead);
}

// The start: on the ground where the sun stands low, with the light from the side.
fn start(height: f64) {
    let sun = rays::world.sun;
    let across = rays::unit(rays::cross(rays::Vec { 0.0, 0.0, 1.0 }, sun));
    let high = 17.0 * PI / 180;             // low: so every stone throws a shadow
    let up = sun * sin(high) + across * cos(high);
    let p = up * rays::RADIUS;
    let h = phone::ground(p.x, p.y, p.z, up.x, up.y, up.z, 0, 12.0e6);
    let at = up * (rays::RADIUS + h + height * rays::UNIT);
    phone::eye_units(at.x, at.y, at.z);
    let to_sun = rays::unit(sun - up * rays::dot(sun, up));
    let flat = rays::unit(to_sun * 0.3 + rays::cross(up, to_sun) * 0.95);
    let down = 13.0 * PI / 180;
    ahead = flat * cos(down) - up * sin(down);
    side = rays::unit(rays::cross(ahead, up));
    top = rays::cross(side, ahead);
    way = height * 2;
}

// Never into the stone: `least` metres above it, straight up from the ball if need be.
fn keep_clear(least: f64) {
    for again in 4 {
        let h = phone::land_here();
        if h >= least { return; }
        go(up_here() * ((least - h) * 1.2));
    }
}
// Far away, the moon stays in sight: the farther, the nearer to the middle of the screen.
fn keep_in_sight() {
    let v = from_middle();
    let far = far_from(v);
    if far < 1.02 * STONE { return; }
    let down = v / -far;
    let c = clamp(rays::dot(ahead, down), -1, 1);
    let off = acos(c);
    let ball = asin(min(STONE / far, 1));
    let most = ball * clamp(1.15 - 0.6 * (far / STONE - 1), 0, 1);
    if off <= most || off < 1.0e-9 { return; }
    var axis = rays::cross(ahead, down);
    let l = far_from(axis);
    axis = if l > 1.0e-9 { axis / l } else { side };
    turn_all(axis, (off - most) * 0.25);
}

// Makes everything `times` as large, around what is seen at this place of the screen. Below 1: smaller. False: this is the last size there is.
fn zoom(x: f64, y: f64, times: f64) -> bool {
    if times == 1 { return true; }
    let d = through(x, y);
    var t = pick(d);
    var to = d;
    if t < 0 {                              // nothing there: towards the moon, or away from it
        let v = from_middle();
        let far = far_from(v);
        to = v / -far;
        t = max(phone::land_here(), far - STONE);
        if t < 0 { return false; }
    }
    if times > 1 && phone::eye_info(-1, 2) < LAST_STEP { return false; }
    let gone = t * (1 - 1 / times);
    let edge = far_from(from_middle()) - gone;
    if times < 1 && edge > 1.0e37 { return false; }                              // the cosmos has an edge, far behind all that people know of
    go(to * gone);
    way = t / times;
    keep_clear(way * NEAREST);
    if times < 1 { keep_in_sight(); }
    return true;
}

// The place under the finger at (x, y) goes to (x2, y2).
fn pull(x: f64, y: f64, x2: f64, y2: f64) {
    let a = through(x, y); let b = through(x2, y2);
    let t = pick(a);
    if t < 0 {                              // the sky is held: only the eye turns
        turn_all(rays::unit(up_here() + top * 0.0001), (x2 - x) * rays::world.width * rays::world.size);
        tilt_here((y2 - y) * rays::world.exact * rays::world.size);
        return;
    }
    way = t;
    let v = from_middle();
    let far = far_from(v);
    if t > 0.02 * STONE || far > 1.05 * STONE {
        // The whole ball turns under the finger.
        let p = v + a * t;
        let r = far_from(p);
        let middle = -rays::dot(v, b);
        let beside = v + b * middle;
        let half = r * r - rays::dot(beside, beside);
        let q = if half > 0 { v + b * (middle - sqrt(half)) } else { rays::unit(beside) * r };
        var axis = rays::cross(q / r, p / r);
        let s = far_from(axis);
        if s < 1.0e-12 { return; }
        axis = axis / s;
        let angle = asin(min(s, 1));
        let to = turned(v, axis, angle);
        go(to - v);
        turn_all(axis, angle);
    } else {                                // near the ground it is flat
        let up = up_here();
        // On a plane that lies as the ground does. Seen flat from the side it would run away under the finger: then it is tilted towards the eye.
        let low = abs(rays::dot(a, up));
        let n = rays::unit(up - a * max(0.35 - low, 0));
        let k = rays::dot(b, n);
        if abs(k) < 0.05 { return; }
        let to = b * (t * rays::dot(a, n) / k);
        var step = a * t - to;
        let l = far_from(step);
        if l > t { step = step * (t / l); }
        go(step - up * rays::dot(step, up));
        // the eye stays level while it goes round the ball
        let angle = min(l, t) / STONE;
        if angle > 1.0e-12 && l > 0 { turn_all(rays::unit(rays::cross(up, step) + top * 1.0e-9), angle); }
    }
    keep_clear(way * NEAREST);
}
fn tilt_here(angle: f64) {                  // up and down, not over the head
    let up = up_here();
    let now = asin(clamp(rays::dot(ahead, up), -1, 1));
    let then_ = clamp(now + angle, -1.5, 1.4);
    turn_all(side, then_ - now);
}
// Around the place at (x, y): `turn` to the right, `tilt` towards the horizon. Radians.
fn around(x: f64, y: f64, turn: f64, tilt: f64) {
    let d = through(x, y);
    var t = pick(d);
    if t < 0 { t = way; }
    let up = up_here();
    let v = from_middle();
    let from = d * -t;                      // from the place to the eye
    var to = turned(from, up, turn);
    let axis = turned(side, up, turn);
    turn_all(up, turn);
    if tilt != 0 {
        let high = asin(clamp(rays::dot(ahead, up), -1, 1));                      // -90 degrees: straight down
        let most = if far_from(v) > 1.05 * STONE { -0.3 } else { 0.35 };
        let angle = clamp(tilt, min(-1.55 - high, 0), max(most - high, 0));
        to = turned(to, axis, angle);
        turn_all(axis, angle);
    }
    go(to - from);
    keep_clear(way * NEAREST);
}

// The next camera is here.
fn look() {
    let v = to_sun(); let far = far_from(v);
    rays::star = v / far; rays::star_size = SUN / far;
    rays::go_here(side, ahead);
}
// The one sun of the kosmos, seen from the moon. The tests of Stage 0 have another one, which goes along with the walker.
fn real_sun() { let v = to_sun() + from_middle(); rays::world.sun = v / far_from(v); }
fn to_sun() -> rays::Vec { return rays::Vec { phone::eye_to_sun(0), phone::eye_to_sun(1), phone::eye_to_sun(2) }; }
fn turn_to(d: rays::Vec) {                  // looks in this direction
    let axis = rays::cross(ahead, d); let l = far_from(axis);
    if l > 1.0e-9 { turn_all(axis / l, acos(clamp(rays::dot(ahead, d), -1, 1))); }
}
// So wide is what the screen shows, where one looks: metres.
fn width_of_view() -> f64 { way * rays::world.width * rays::world.size }
