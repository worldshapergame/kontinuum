// Stage 0: walk mode. No test runs: the same stone, drawn the way the whole pictures of the check are drawn, and you move through it.
// The controls are those of Trivox (android/java/WalkActivity.java). No collisions and no weight. How far the stick is pushed says how fast.
import std;
import math;
import phone;
import rays;
import hold;
namespace walk;

extern fn finger(what: i32) -> f64 = "k_pad";          // 0, 1: the stick, right and forward, 1 is its ring and a finger beyond it gives more. 2: up is held, 3: down. 4, 5: turned since the last time, right and up
extern fn tell_speed(speed: f64) = "k_tell_speed";  // metres a second, for the words over the stick

let SLOWEST = 0.3;                          // m/s, with the stick just off its middle
let AT_RING = 30.0;                         // m/s, with the stick at its ring. Each step outward multiplies the speed: gently at first, a little more close to the ring
let FARTHEST = 1000.0;                      // m/s: beyond the ring the speed begins higher and higher, but never above this, however far the finger is. So one second later it is 2 km/s at most
let GENTLE = 4.2; let LATE = 10.0;          // the logarithm of the speed grows by GENTLE from the middle to the ring, and the rest comes with this power of the distance
let RING = 0.97;                            // from here on the speed also doubles every second
let CLIMB = 3.0;                            // m/s, up and down at first
let CLIMB_TWICE = 0.7;                      // seconds until that is doubled
let MOST = 690.0;                           // e to this, in m/s: the largest speed a number can hold here
let TOP = 1048000.0; let BOTTOM = 1000.0;   // metres from the middle of the moon: the stone lives in a cube, the eye must not leave it
let STONE = 950000.0;

var height: f64 = 0; var yaw: f64 = 0; var pitch: f64 = 0;             // metres above the place where the walk began, radians
var right: f64 = 0; var ahead: f64 = 0; var rise: f64 = 0;             // where the stick and the arrows point, seen from the camera, smoothed as in Trivox
var quick: f64 = 0; var more: f64 = 0; var climbing: f64 = 0;          // logarithm of the speed; what the ring added to it; seconds that an arrow is held
var step: f64 = 0;                          // metres that the last picture moved

fn place() -> rays::Pose { return rays::Pose { height, 0, pitch * 180 / PI, yaw * 180 / PI }; }

// Everything around the eye turns with it over the ball, and the sun, too. So down is always down, it never gets night, and one can go round and round.
fn over_the_ball(metres: f64, to_right: f64, to_ahead: f64) {
    let w = &rays::world;
    let far = STONE + w.ground / rays::UNIT + height;
    let angle = (metres / far) % (2 * PI);
    let go = rays::unit(w.side * to_right + w.ahead * to_ahead);
    let beside = rays::cross(w.up, go);
    let new_up = rays::unit(w.up * cos(angle) + go * sin(angle));
    let new_go = go * cos(angle) - w.up * sin(angle);
    let straight = w.ahead;
    let turned = new_go * rays::dot(straight, go) + beside * rays::dot(straight, beside);
    w.up = new_up;
    w.side = rays::unit(rays::cross(turned, new_up));
    w.ahead = rays::cross(new_up, w.side);
    w.sun = rays::unit(w.up * 0.22 + w.side * 0.85 + w.ahead * 0.3);
}

// How much faster than SLOWEST, as a logarithm, with the finger `out` rings from the middle.
fn growth(out: f64) -> f64 {
    let all = log(AT_RING / SLOWEST);
    return if out < 1 { GENTLE * out + (all - GENTLE) * pow(out, LATE) } else { all + log(FARTHEST / AT_RING) * (1 - 1 / out) };
}

// How the stick and the arrows push now, metres a second. right, ahead: where to, seen from the camera, 1 long at most. Also for src/kosmos.goose.
struct Push { right: f64, ahead: f64, flat: f64, lift: f64 }
fn pushed(dt: f64) -> Push {
    let x = finger(0); let y = finger(1);
    let out = sqrt(x * x + y * y);
    let soft = min(1.0, 16 * dt);
    right += ((if out > 0 { x / max(out, 0.0001) } else { 0.0 }) - right) * soft;
    ahead += ((if out > 0 { y / max(out, 0.0001) } else { 0.0 }) - ahead) * soft;
    let up = finger(2) - finger(3);
    rise += (up - rise) * min(1.0, 12 * dt);
    // At the ring and anywhere beyond it, the speed doubles every second. The owner: one second after a drag to any place, never more than 10 km/s.
    more = if out >= RING { min(more + dt * log(2.0), MOST) } else { 0.0 };
    climbing = if up != 0 { climbing + dt } else { 0.0 };
    let wish = min(log(SLOWEST) + growth(out) + more, MOST);
    quick += (wish - quick) * soft;
    let speed = exp(quick);
    let lift = max(min(CLIMB * exp(min(climbing / CLIMB_TWICE * log(2.0), MOST - 2)), 1e300), if out > 0 { speed } else { 0.0 }) * rise;
    let push = sqrt(right * right + ahead * ahead);
    return Push { right, ahead, if push > 0.001 { speed * min(push, 1) } else { 0.0 }, if abs(rise) > 0.001 { lift } else { 0.0 } };
}
fn stand() { right = 0; ahead = 0; rise = 0; quick = log(SLOWEST); more = 0; climbing = 0; step = 0; }

fn move(dt: f64) {
    yaw = (yaw + finger(4)) % (2 * PI);
    pitch = clamp(pitch + finger(5), -1.55, 1.55);
    let m = pushed(dt);
    let flat = m.flat; let lift = m.lift;
    // The stick is turned with the camera of this very picture, as in Trivox: forward is where one looks, and turning bends the way at once.
    let c = cos(yaw); let s = sin(yaw);
    if flat > 0 { over_the_ball(flat * dt, right * c + ahead * s, ahead * c - right * s); }
    let ground = STONE + rays::world.ground / rays::UNIT;
    if lift != 0 { height = clamp(height + lift * dt, BOTTOM - ground, TOP - ground); }
    step = (flat + abs(lift)) * dt;
    tell_speed(max(flat, abs(lift)));
}

fn used() -> f64 { return rays::live(); }
// The stone must leave room for walking, or it would have to be made anew again and again. If this view needs too much, its voxels get larger.
fn make_stone(here: const rays::Pose[:], most: f64, fine: f64) {
    var f = fine;
    for go in 4 {
        rays::build_at(here, most, f);
        if used() < 0.6 { break; }
        f *= 1.6;
    }
    made_at = phone::now();
}
var made_at: f64 = 0;

// The memory for the stone is nearly full: it is made anew from here, while the newest picture stays. That one picture takes longer.
fn fresh_stone(fine: f64) {
    phone::idle();
    let places = rays::world.places; let slot = rays::world.slot;
    rays::world.places = [places[slot], 2 * rays::world.room];
    let here = [rays::world.pose];
    make_stone(here[..], if step > 1 { 0.05 } else { 0.25 }, fine);
    rays::world.places = places; rays::world.slot = slot;
}

fn show() -> bool {
    var p = rays::push(rays::world.eye, rays::world.eye);
    p.reach = rays::world.exact as f32;
    return phone::show(false, p);
}

// 1: something did not work, `phone::trouble` says what. 2: the person left.
fn run() -> i32 {
    phone::say("Walk", "Making the stone …");
    if !phone::gpu_open() { return 1; }
    let software = phone::gpu_software();
    if !rays::open(software) || !rays::find_ground() || !phone::screen_open() { return 1; }
    if software { hold::goal = 250; }
    phone::wish(2);
    height = 1.7; yaw = 0; pitch = -0.1;
    stand();
    finger(4); finger(5);                          // forget what was turned before
    var h = hold::Hold { .. };
    rays::set_size(hold::least_size());      // it grows by itself where the chip is fast enough
    let here = [place()];
    make_stone(here[..], 4, 1);
    if phone::begin() { rays::picture(rays::Share { .. }, true, false); phone::end(); }
    phone::say("Walk", "");
    let start = phone::now();
    var t = 0.0;                             // in whole 120ths of a second, so that the movement is even
    var k = 0;
    var pixels: f64[8] = [0; 8]; var rooms: f64[8] = [0; 8];                    // of the last eight pictures
    while !phone::stopped() {
        if used() > 0.8 && phone::now() - made_at > 1 { fresh_stone(h.fine); k = 0; }
        if !phone::frame() { return if phone::stopped() { 2 } else { 1 }; }
        if k >= 3 {                          // the picture three before this one is finished now
            let turn = rays::world.turn - 3;
            let i = (turn & 7) as i64;
            var ms: f64[7] = [0; 7];
            for j in 7 { ms[j] = phone::ms(j as! i32); }
            hold::learned(h, ms, rays::count_of(turn), pixels[i], rooms[i]);
        }
        let s = hold::choose(h);
        let dt = clamp(floor((phone::now() - start - t) * 120 + 0.5), 1, 12) / 120;
        t += dt;
        if phone::now() - start - t > 0.2 { t = phone::now() - start; }          // it stood still for a while: do not run after the lost time
        move(dt);
        rays::go_to(place());
        let i = (rays::world.turn & 7) as i64;
        pixels[i] = rays::world.pixels; rooms[i] = if s.room > 0 { s.room } else { 1e9 };
        rays::picture(s, false, false);
        if !show() { return if phone::stopped() { 2 } else { 1 }; }
        k += 1;
    }
    return 2;
}
