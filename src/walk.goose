// Walk mode: the stone of the kosmos mode, drawn in the same way (kosmos.goose), and you walk over it. Nothing is carved here and nothing is kept in a file. docs/12-WALK-MODE.md
// Up to 0.2.1 this was the moon of the check, drawn in the way of Stage 0: a ray that only came near to a hill saw stone, and new places at the edge were copies. In a quick turn a twentieth
// of the picture was stone where the sky should be, and more than half of the pictures were late.
// The controls are those of Trivox (android/java/WalkActivity.java). No weight. How far the stick is pushed says how fast.
import std;
import math;
import phone;
import rays;
import hold;
import far;
import kosmos;
import witness;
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
let TOP = 1048000.0; let BOTTOM = 1000.0;   // metres from the middle of the planet
let CLEAR = 0.3;                            // metres: the eye never comes nearer to the stone. Where a hill is higher than the eye, it goes over it
let GROUND: u32 = 2654435761;               // the start number: the same ground each time
let SUN_STEP = 0.0035;                      // radians: when the sun is so far from where it should hang, it goes there. A fifth of a degree: nobody sees that step

var height: f64 = 0;                        // metres above the ground where the walk began, as the arrows want it
var radius: f64 = 0; var begun: f64 = 0;    // units from the middle of the planet: the eye now, and the ground where the walk began
var zenith: rays::Vec;                      // the way from there to the eye
var side: rays::Vec; var front: rays::Vec;  // two ways over the ground that turn with the walk, not with the head. The sun hangs on them
var right: f64 = 0; var ahead: f64 = 0; var rise: f64 = 0;             // where the stick and the arrows point, seen from the camera, smoothed as in Trivox
var quick: f64 = 0; var more: f64 = 0; var climbing: f64 = 0;          // logarithm of the speed; what the ring added to it; seconds that an arrow is held

// Everything around the eye turns with it over the ball, and the sun, too. So down is always down, it never gets night, and one can go round and round.
fn over_the_ball(metres: f64, go: rays::Vec) {
    let angle = (metres * rays::UNIT / radius) % (2 * PI);
    let axis = rays::cross(zenith, go);
    zenith = rays::unit(kosmos::turned(zenith, axis, angle));
    side = rays::unit(rays::cross(kosmos::turned(front, axis, angle), zenith)); front = rays::cross(zenith, side);
    let y = &kosmos::you;
    y.right = kosmos::turned(y.right, axis, angle); y.up = kosmos::turned(y.up, axis, angle); y.ahead = kosmos::turned(y.ahead, axis, angle);
    kosmos::square();
}
fn sun_along(now: bool) {
    let wish = rays::unit(zenith * 0.22 + side * 0.85 + front * 0.3);
    if now || kosmos::length(wish - kosmos::sunward) > SUN_STEP { kosmos::light_from(wish); }
}
// The eye stands as high as the arrows want it, but never in the stone: there it goes up over the hill, and behind it down again.
fn over_the_stone() {
    let want = begun + height * rays::UNIT; let clear = CLEAR * rays::UNIT;
    radius = max(radius, want);
    for go in 40 {
        far::copy_spot(kosmos::EYE, kosmos::PLANET);
        far::move(kosmos::EYE, zenith * radius, 0);
        kosmos::measure();
        let near = kosmos::you.near * kosmos::two(kosmos::you.low);
        var by = 0.0;
        if near < clear { by = max(1.02 * (clear - near), 0.02 * clear); }
        else if radius > want { by = -min(radius - want, near - clear); }
        if go == 39 || abs(by) < 0.005 * clear { break; }
        radius += by;
    }
}

// How much faster than SLOWEST, as a logarithm, with the finger `out` rings from the middle.
fn growth(out: f64) -> f64 {
    let all = log(AT_RING / SLOWEST);
    return if out < 1 { GENTLE * out + (all - GENTLE) * pow(out, LATE) } else { all + log(FARTHEST / AT_RING) * (1 - 1 / out) };
}

fn move(dt: f64) {
    kosmos::turn_head(finger(4), finger(5));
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
    let flat = if push > 0.001 { speed * min(push, 1) } else { 0.0 };
    // The stick is turned with the camera of this very picture, as in Trivox: forward is where one looks, and turning bends the way at once.
    if flat > 0 { over_the_ball(flat * dt, rays::unit(kosmos::you.right * right + rays::cross(zenith, kosmos::you.right) * ahead)); }
    if abs(rise) > 0.001 {
        height = max(height, (radius - begun) / rays::UNIT);                     // the eye is on top of a hill: from there
        height = clamp(height + lift * dt, BOTTOM - begun / rays::UNIT, TOP - begun / rays::UNIT);
    }
    over_the_stone();
    kosmos::straighten(1);
    sun_along(false);
    tell_speed(max(flat, abs(lift)));
}

// Puts the eye above the ground, and the sun beside it.
fn begin() {
    far::start_number(GROUND);
    kosmos::stand(rays::Vec { 0.3, 0.8, 0.52 }, 1.7);
    let v = far::way(kosmos::EYE, kosmos::PLANET, 0);
    radius = kosmos::length(v); zenith = v / radius;
    height = 1.7; begun = radius - height * rays::UNIT;
    side = kosmos::you.right; front = kosmos::you.ahead;
    sun_along(true);
    kosmos::measure();
    kosmos::turn_head(0, -0.1);
    right = 0; ahead = 0; rise = 0; quick = log(SLOWEST); more = 0; climbing = 0;
    finger(4); finger(5);                          // forget what was turned before
}

fn show() -> bool {
    var p = rays::push(rays::world.eye, rays::world.eye);
    p.reach = rays::world.exact as f32;
    return phone::show(false, p);
}

// 1: something did not work, `phone::trouble` says what. 2: the person left.
fn run(version: const u8[:]) -> i32 {
    kosmos::careful = phone::start_begin(version) > 0;
    var how = walked();
    for i in 2 { if how == 1 && phone::gpu_lost() && !phone::stopped() { phone::gpu_close(); how = walked(); } }        // the graphics chip was started anew: once more from the beginning
    phone::start_left();
    hold::smallest = 12; hold::extra = 0; hold::coming = 0;    // as the check wants it
    return how;
}
fn walked() -> i32 {
    phone::say("Walk", "One moment …");
    if !phone::gpu_open() { return 1; }
    let software = phone::gpu_software();
    if !kosmos::open(software) || !phone::screen_open() { return 1; }
    if software { hold::goal = 250; }
    phone::note("keeping", "the shaders");
    phone::gpu_remember();
    phone::wish(2);
    begin(); witness::forget();
    var h = hold::Hold { .. };
    rays::set_size(hold::usual_size());
    if kosmos::first_view(if software { 1.5 } else { 0.2 }) == 0 { return 1; }
    phone::say("Walk", "");
    let start = phone::now();
    var t = 0.0;                             // in whole 120ths of a second, so that the movement is even
    var k = 0;
    var pixels: f64[8] = [0; 8]; var rooms: f64[8] = [0; 8];                    // of the last eight pictures
    while !phone::stopped() {
        if k < 8 { phone::note("picture", "of walk mode"); }
        if !phone::frame() { return if phone::stopped() { 2 } else { 1 }; }
        if k == 8 { phone::start_well(); phone::note("the walk runs", ""); }
        if k >= 3 {                          // the picture three before this one is finished now
            let turn = rays::world.turn - 3;
            let i = (turn & 7) as i64;
            var ms: f64[7] = [0; 7];
            for j in 7 { ms[j] = phone::ms(j as! i32); }
            kosmos::learned(h, ms[..], turn, pixels[i], rooms[i]);
        }
        witness::think(true);
        let dt = clamp(floor((phone::now() - start - t) * 120 + 0.5), 1, 12) / 120;
        t += dt;
        if phone::now() - start - t > 0.2 { t = phone::now() - start; }          // it stood still for a while: do not run after the lost time
        move(dt);
        let s = kosmos::plan(h);
        kosmos::aim();
        let i = (rays::world.turn & 7) as i64;
        pixels[i] = rays::world.pixels; rooms[i] = if s.room > 0 { s.room } else { 1e9 };
        kosmos::picture(s, false);
        witness::look(true, hold::coming, 0);
        if !show() { return if phone::stopped() { 2 } else { 1 }; }
        k += 1;
    }
    return 2;
}
