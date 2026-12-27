// Stage 1: the endless stone. A bare planet, a sun, and a person: they walk, zoom without end, carve stone away and add stone. No test runs here.
// The stick, the arrows and the speeds are those of src/walk.goose (0.1.7). The screen's fingers come through native/walk.c from android/java/StoneActivity.java.
// The body stays where it is and as large as it is. Zoom moves the view and the hand (docs/02).
import std;
import math;
import phone;
import rays;
import hold;
import walk;
import deep;
import endless;
import numbers;
namespace stone;

// What the fingers do now. On a computer the tests write this.
struct Input {
    right: f64 = 0, ahead: f64 = 0,         // the stick: 1 is its ring
    up: f64 = 0, down: f64 = 0,             // the arrows are held
    turn: f64 = 0, tilt: f64 = 0,           // turned since the last picture, radians
    zoom: f64 = 0,                          // zoomed since the last picture, a logarithm: above 0 is nearer
    x: f64 = 0.5, y: f64 = 0.5,             // where the finger is, or the middle of two: 0 to 1 over the screen
    hand: i64 = 0,                          // 1: carves here, 2: adds here
    hold_zoom: f64 = 0,                     // 1: the button for nearer is held, -1: farther
    home: bool = false                      // back to the body, please
}
var input: Input;

let RADIUS = 950000.0;
var yaw: f64 = 0; var pitch: f64 = 0;       // radians, from `front`
var front: rays::Vec;                       // along the ground, for yaw 0. It goes along with the eye over the ball
var up: rays::Vec; var right: rays::Vec; var ahead: rays::Vec;                       // of the camera; up: straight away from the planet
var push_right: f64 = 0; var push_ahead: f64 = 0; var rise: f64 = 0;                 // as in walk.goose, smoothed
var quick: f64 = 0; var more: f64 = 0; var climbing: f64 = 0;
var in_body: bool = true;                   // the eye is that of the body
var stands: bool = true;                    // the body is close to the ground and follows it
var high: f64 = 1.7;                        // so high its eye is then, metres
var far: f64 = 10;                          // metres from the eye to what the person looks at (FOCUS)
var look_far: f64 = 10;                     // metres to what is in the middle of the picture, for the words
var ground: f64 = 1.7;                      // metres from the eye to the stone, exactly (the field)
var flies: bool = false; var body_yaw: f64 = 0; var body_pitch: f64 = 0; var body_far: f64 = 10; var body_ground: f64 = 1.7; var rate: f64 = 5;       // on the way back to the body
var speed: f64 = 0;                         // metres a second, for the words over the stick
var hand_far: f64 = 0; var carves: i64 = 0; var changed: bool = false;                // the hand: how far away it works; what it does; something new is not in the file yet
var strokes_begun: i64 = 0;
var bright: f64 = 0.3;
var sun_there: f64 = 0;                     // how much of the sun is seen, smoothed

fn place_new(seed: u32) {
    deep::new(seed);
    deep::start(deep::EYE);
    deep::on_ground(deep::EYE, 1.7);
    deep::copy(deep::BODY, deep::EYE);
    yaw = 0; pitch = -0.1; front = rays::Vec { 0, 0, -1 };
    in_body = true; stands = true; high = 1.7; far = 10;
    settle_in();
    aim_focus();
}
// After a new kosmos, or one that was loaded: everything that is only for the moment begins anew.
fn settle_in() {
    push_right = 0; push_ahead = 0; rise = 0; quick = log(walk::SLOWEST); more = 0; climbing = 0; flies = false; carves = 0; speed = 0; hand_far = 0;
    input = Input { .. };
    frame();
}
fn remember() {                             // what the file knows about the view. The places EYE and BODY it knows by itself
    let v = [1.0, yaw, pitch, front.x, front.y, front.z, if in_body { 1.0 } else { 0.0 }, if stands { 1.0 } else { 0.0 }, high, far, body_yaw, body_pitch, body_far, body_ground];
    for x, i in v { deep::set_view(i as! i32, x); }
}
fn recall() -> bool {
    if deep::view(0) != 1 { return false; }
    yaw = deep::view(1); pitch = deep::view(2); front = rays::Vec { deep::view(3), deep::view(4), deep::view(5) };
    in_body = deep::view(6) == 1; stands = deep::view(7) == 1; high = deep::view(8); far = deep::view(9);
    body_yaw = deep::view(10); body_pitch = deep::view(11); body_far = deep::view(12); body_ground = deep::view(13);
    settle_in();
    aim_focus();
    return true;
}

fn wide() -> f64 { return rays::world.size * rays::world.exact; }                // of the picture from top to bottom, one unit away: 2 tan 25 degrees
fn way_to(x: f64, y: f64) -> rays::Vec {    // the direction of a place on the screen
    let w = &rays::world;
    return rays::unit(ahead + right * ((x - 0.5) * w.width * w.size) - up_of_view() * ((y - 0.5) * w.exact * w.size));
}
fn up_of_view() -> rays::Vec { rays::cross(right, ahead) }

// The camera from yaw and pitch, where the eye is.
fn frame() {
    up = straight_up();
    var f = front - up * rays::dot(front, up);
    if rays::dot(f, f) < 0.0001 { f = rays::cross(rays::Vec { 1, 0.1, 0 }, up); }
    front = rays::unit(f);
    let side = rays::cross(front, up);
    let forward = front * cos(yaw) + side * sin(yaw);
    right = side * cos(yaw) - front * sin(yaw);
    ahead = forward * cos(pitch) + up * sin(pitch);
}
fn straight_up() -> rays::Vec {
    var p = rays::Vec { 0, 0, 0 };
    deep::up(deep::EYE, p);
    return p;
}
fn from_middle() -> f64 { return deep::far(deep::EYE); }

// Over the ball: so many metres along the ground, in this direction.
fn over(metres: f64, to: rays::Vec) {
    let r = from_middle();
    let a = metres / r;
    let s = sin(a / 2);
    let by = to * (r * sin(a)) - up * (r * 2 * s * s);
    deep::go(deep::EYE, by);
}

// Looks for the stone in the middle of the picture.
fn aim_focus() {
    var n = rays::Vec { 0, 0, 0 };
    ground = deep::field(deep::EYE, n);
    let way = ahead;
    let t = deep::ray(way, max(ground, 0.0000000001), false, deep::FOCUS, n);
    if t > 0 { far = t; } else { far = max(far, ground); deep::copy(deep::FOCUS, deep::EYE); let by = ahead * far; deep::go(deep::FOCUS, by); }
}

// What the graphics chip saw at the finger, some pictures ago, and what is there now, exactly. False: no stone there.
fn find(pick: endless::Pick, eye: i64, x: f64, y: f64, last: bool, which: i32) -> f64 {
    if pick.sky || pick.sun { return -1; }
    let way = way_to(x, y);
    var n = rays::Vec { 0, 0, 0 };
    let guess = pick.deep * pow(2, endless::eyes[eye].unit - 904) / max(rays::dot(way, ahead), 0.1);      // metres
    let t = deep::ray(way, guess, last, which, n);
    if t > 0 { return t; }
    deep::copy(which, deep::EYE);
    let by = way * guess;
    deep::go(which, by);
    return guess;
}

let OUTSIDE = 1e34;                         // metres, 10^18 light years. The long numbers end at 6 * 10^35 m: beyond that the eye would come in again from the other side

// Everything that the person did in this picture: afterwards the eye is where it should be, and the camera, too.
// pick: what the chip saw at the finger, in the picture of `eye`. dt: seconds.
fn move(dt: f64, pick: endless::Pick, eye: i64, known: bool) {
    let i = input;
    if i.home && !in_body { flies = true; body_way(); }
    if i.zoom != 0 || i.hold_zoom != 0 || i.right != 0 || i.ahead != 0 || i.up != i.down || i.hand != 0 { flies = false; }
    yaw = (yaw + i.turn) % (2 * PI);
    pitch = clamp(pitch + i.tilt, -1.5707, 1.5707);
    frame();

    // The stick and the arrows: src/walk.goose, version 0.1.7. When the view is zoomed, everything is as much faster or slower as the eye is farther from the stone.
    let scale = if in_body { 1.0 } else { max(abs(ground), 0.0) / 1.7 };
    let out = sqrt(i.right * i.right + i.ahead * i.ahead);
    let soft = min(1.0, 16 * dt);
    push_right += ((if out > 0 { i.right / max(out, 0.0001) } else { 0.0 }) - push_right) * soft;
    push_ahead += ((if out > 0 { i.ahead / max(out, 0.0001) } else { 0.0 }) - push_ahead) * soft;
    let lift = i.up - i.down;
    rise += (lift - rise) * min(1.0, 12 * dt);
    more = if out >= walk::RING { min(more + dt * log(2.0), walk::MOST) } else { 0.0 };
    climbing = if lift != 0 { climbing + dt } else { 0.0 };
    let wish = min(log(walk::SLOWEST) + walk::growth(out) + more, walk::MOST);
    quick += (wish - quick) * soft;
    let v = exp(quick);
    let climb = max(min(walk::CLIMB * exp(min(climbing / walk::CLIMB_TWICE * log(2.0), walk::MOST - 2)), 1e300), if out > 0 { v } else { 0.0 }) * rise;
    let push = sqrt(push_right * push_right + push_ahead * push_ahead);
    let flat = if push > 0.001 { v * min(push, 1) } else { 0.0 };
    if flat > 0 {
        let forward = rays::cross(up, right);
        over(min(flat * scale * dt, 1000000), rays::unit(right * push_right + forward * push_ahead));
        frame();
    }
    if abs(rise) > 0.001 {
        // Up and down. In a zoomed view the way doubles by itself, because the scale grows with it.
        let much = if in_body { climb * dt } else { max(ground, 0.0) * clamp(rise * dt * (1.2 + min(climbing, 2.0)), -0.2, 0.25) };
        let far_up = min(much, max(OUTSIDE - from_middle(), 0));
        let by = up * far_up;
        deep::go(deep::EYE, by);
        if in_body { high = max(high + far_up, 0.3); stands = high < 3; }
        if !in_body { far = max(far + far_up, ground); }
    }
    speed = max(flat, abs(climb) * (if abs(rise) > 0.001 { 1.0 } else { 0.0 })) * scale;

    // Zoom: towards the stone under the fingers, or away from it.
    let z = clamp(i.zoom + i.hold_zoom * zoom_speed(dt, i.hold_zoom), if from_middle() < OUTSIDE { -1.2 } else { 0.0 }, 1.2);
    if z != 0 {
        if in_body { leave_body(); }
        if known {
            let t = find(pick, eye, i.x, i.y, false, deep::FOCUS);
            if t > 0 { far = t; }
        }
        var from = rays::Vec { 0, 0, 0 };
        deep::between(deep::EYE, deep::FOCUS, from);
        let k = exp(-z);
        let by = from * (k - 1);
        deep::go(deep::EYE, by);
        far = sqrt(rays::dot(from, from)) * k;
        if z < 0 { tilt_out(-z); }          // from far away one looks down on things
    } else { holding = 0; }
    if flies { fly_home(dt); }
    keep_out(dt);
    frame();
}
var holding: f64 = 0;                       // seconds that a zoom button is held
fn zoom_speed(dt: f64, on: f64) -> f64 { if on == 0 { holding = 0; return 0; } holding += dt; return dt * min(1.0 + 1.5 * holding, 4.0); }

// Farther away, the view turns down, until it looks at the planet. The stone in FOCUS keeps its place on the screen.
fn tilt_out(z: f64) {
    if far < 30 { return; }
    // How steep a look should be at least: a little from a hill, straight down from far away.
    let steep = clamp(0.12 * log(far / 30), 0, 1.45);
    if -pitch < steep {
        let new = pitch + (-steep - pitch) * clamp(1.5 * z, 0, 1);
        pitch = new;
        frame();
        let middle = way_to(0.5, 0.5);
        deep::copy(deep::EYE, deep::FOCUS);
        let by = middle * -far;
        deep::go(deep::EYE, by);
        frame();
    }
}

// The eye never goes into the stone. A body that stands keeps its height over the ground.
fn keep_out(dt: f64) {
    var n = rays::Vec { 0, 0, 0 };
    for go in 6 {
        ground = deep::field(deep::EYE, n);
        let least = if in_body { if stands { 0.6 * high } else { 0.5 } } else { 0.04 * far };
        if ground >= least * 0.98 { break; }
        let by = up * ((least - ground) * 1.02 / max(rays::dot(n, up), 0.4));
        deep::go(deep::EYE, by);
    }
    if in_body && stands {
        let off = (high - ground) * min(1.0, 7 * dt);
        if abs(off) > 0.0001 { let by = up * off; deep::go(deep::EYE, by); ground += off; }
    }
}

// The view goes on without the body. Where the body looks to is kept from a direction that belongs to its place, because `front` turns while the eye goes around the planet.
fn leave_body() {
    in_body = false;
    deep::copy(deep::BODY, deep::EYE);
    let north = north_at(up);
    let forward = front * cos(yaw) + rays::cross(front, up) * sin(yaw);
    body_yaw = angle_of(rays::dot(forward, north), rays::dot(forward, rays::cross(north, up)));
    body_pitch = pitch; body_far = far; body_ground = max(ground, 0.05);
}
fn north_at(up: rays::Vec) -> rays::Vec {
    let n = rays::cross(rays::Vec { 1, 0.1, 0 }, up);
    return rays::unit(if rays::dot(n, n) > 0.01 { n } else { rays::cross(rays::Vec { 0, 0, 1 }, up) });
}
fn angle_of(x: f64, y: f64) -> f64 { let a = acos(clamp(x / max(sqrt(x * x + y * y), 1e-300), -1, 1)); return if y < 0 { -a } else { a }; }

// Back to the body: up as far as the way is long, over, and down again.
fn body_way() {
    var v = rays::Vec { 0, 0, 0 };
    deep::between(deep::BODY, deep::EYE, v);
    let most = max(max(sqrt(rays::dot(v, v)), body_ground), abs(ground)); let least = min(min(body_ground, abs(ground)), most);
    rate = clamp(log(most / max(least, 1e-300)) / 0.9, 5, 400);                   // about a second, from wherever it is
}
fn fly_home(dt: f64) {
    var v = rays::Vec { 0, 0, 0 };
    deep::between(deep::BODY, deep::EYE, v);
    let near = rays::dot(v, up);
    let flat = v - up * near;
    let way = sqrt(rays::dot(flat, flat));
    let all = sqrt(rays::dot(v, v));
    let k = 1 - exp(-rate * dt);
    let turn = 1 - exp(-6 * dt);
    var other = rays::Vec { 0, 0, 0 };
    deep::up(deep::BODY, other);
    let north = north_at(other); let forward = north * cos(body_yaw) + rays::cross(north, other) * sin(body_yaw);      // where the body looks to
    let aim = angle_of(rays::dot(forward, front), rays::dot(forward, rays::cross(front, up)));
    yaw = yaw + shortest(aim - yaw) * turn; pitch = pitch + (body_pitch - pitch) * turn;
    if all < 0.003 * body_ground {
        deep::copy(deep::EYE, deep::BODY);
        in_body = true; flies = false; far = body_far; front = north; yaw = body_yaw; pitch = body_pitch;
        frame(); aim_focus();
        return;
    }
    let here = max(ground, 0.0);
    // Is the body behind the planet? Then the direction to it says so, not the distance.
    let angle = acos(clamp(rays::dot(up, other), -1, 1));
    let arc = if angle > 0.001 { angle * RADIUS } else { way };
    if here < 0.4 * arc {                    // too low to go over there
        let by = up * min((0.45 * arc - here) * k + here * (exp(rate * dt) - 1), 0.5 * arc);
        deep::go(deep::EYE, by);
        far = max(far, here);
        return;
    }
    if angle > 0.02 {
        let to = rays::unit(other - up * rays::dot(other, up));
        over(min(angle * k, 0.5) * from_middle(), to);
        frame();
        deep::between(deep::BODY, deep::EYE, v);
        let down = up * (min(rays::dot(v, up), 0) * k * 0.6);
        if here > 0.8 * arc { deep::go(deep::EYE, down); }
        far = here;
        return;
    }
    let by = v * k;
    deep::go(deep::EYE, by);
    far = max(here, body_far);
}
fn shortest(a: f64) -> f64 { let b = a % (2 * PI); return if b > PI { b - 2 * PI } else if b < -PI { b + 2 * PI } else { b }; }

// The hand: carves or adds where the finger is. Before the picture is made, after the eye has moved.
let BRUSH = 0.057;                          // its radius, as a part of the width of the screen
fn work(pick: endless::Pick, eye: i64, known: bool) {
    let i = input;
    if i.hand == 0 || (carves != 0 && carves != i.hand) {
        if carves != 0 { carves = 0; changed = true; }
        if i.hand == 0 { return; }
    }
    if !known && carves == 0 { return; }     // the chip has not said yet what is there
    let guess = if carves != 0 { hand_far } else { 0.0 };
    var n = rays::Vec { 0, 0, 0 };
    var t = -1.0;
    let way = way_to(i.x, i.y);
    if carves != 0 { t = deep::ray(way, guess, true, deep::HAND, n); }
    if t < 0 && known { t = find(pick, eye, i.x, i.y, carves != 0, deep::HAND); }
    if t <= 0 { return; }
    let radius = t * BRUSH * rays::world.width * rays::world.size;
    if carves != 0 && radius < 2 * deep::stroke_radius() && radius > 0.5 * deep::stroke_radius() {
        let did = deep::stroke_go(deep::HAND);
        if did == 1 { hand_far = t; changed = true; }
        if did != 2 { hand_far = t; return; }
    }
    deep::stroke_begin(i.hand == 1, deep::HAND, radius);
    strokes_begun += 1;
    carves = i.hand; hand_far = t; changed = true;
}

// How bright the picture is shown: as an eye that gets used to it, in a second or two.
fn get_used_to(pick: endless::Pick, dt: f64) {
    // To the dark in seconds, to the light at once, as a real eye. Where next to no stone is in sight it waits for daylight, so that coming home from space does not blind.
    let seen = clamp(pick.stone * 50, 0, 1);
    let to = max(if pick.bright > 0 { pick.bright } else { 0.3 }, 0.00001); let was = max(bright, 0.00001);
    let aim = log(to) * seen + log(0.3) * (1 - seen);
    bright = exp(log(was) + (aim - log(was)) * min(1.0, (if aim > log(was) { 8.0 } else { 1.6 }) * dt));
    endless::exposure = clamp(0.24 * pow(bright, -0.85), 0.6, 300);              // not all the way: a night still looks darker than a day
    sun_there += (min(pick.sun_seen / 20.0, 1.0) - sun_there) * min(1.0, 12 * dt);
}

// The words for the last step: where the sun is on the screen, and its glare. src/endless.goose drew the picture before.
fn last_push() -> phone::Push {
    let w = &rays::world;
    var p = endless::push(w.eye, w.eye);
    p.reach = w.exact as f32;
    let sun = deep::three(deep::SUN);
    let z = rays::dot(sun, ahead);
    p.a = 0; p.b = 0; p.c = 0; p.fine = 0;
    let sun_far = deep::number(deep::SUN_FAR, 0);
    let pixels = 651000000.0 / sun_far / w.size;                                  // its radius on the screen
    if z > 0.02 {
        p.a = (w.width / 2.0 + rays::dot(sun, right) / z / w.size) as f32;
        p.b = (w.height / 2.0 - rays::dot(sun, up_of_view()) / z / w.size) as f32;
        let faint = clamp(1 - log(max(1 / max(pixels, 1e-30), 1)) / 30, 0.12, 1);     // a star, when it is far away. In truth it gets fainter faster
        let behind = hidden();
        p.c = ((if pixels > 1 { sun_there } else if behind { 0.0 } else { faint }) * 0.55 * min(1.0, 0.25 + 0.75 * faint)) as f32;
        p.fine = (if pixels < 1.2 && !behind { faint } else { 0.0 }) as f32;
    }
    return p;
}
fn hidden() -> bool {                       // is the planet before the sun?
    let r = from_middle();
    let sun = deep::three(deep::SUN);
    let along = -rays::dot(up, sun);
    return along > 0 && r * sqrt(max(1 - along * along, 0)) < RADIUS;
}

// One picture: what the person does, the eye, the stone, the picture. `share`: from src/hold.goose. The caller begins and ends it.
var eye_at: i64[8];                         // the camera of the last eight pictures
var drawn: i64 = 0;                         // pictures since the beginning
var new_stone: bool = false;                // another kosmos: the next picture begins with an empty tree
fn draw(dt: f64, share: rays::Share, bounces: i32) {
    let w = &rays::world;
    let turn = w.turn - 3;                   // that one is finished now
    let known = drawn >= 4;
    let pick = if known { endless::picked(turn) } else { endless::Pick { .. } };
    let eye = eye_at[(turn & 7) as i64];
    if known { get_used_to(pick, dt); }
    move(dt, pick, eye, known);
    work(pick, eye, known);
    let middle = input.hand == 0 && input.zoom == 0;
    if known && middle { look_far = if pick.sky || pick.sun { far } else { pick.deep * pow(2, endless::eyes[eye].unit - 904) }; }
    let x = if middle { 0.5 } else { input.x }; let y = if middle { 0.5 } else { input.y };
    deep::pick(clamp(x * w.width, 0, w.width - 1) as i64 as! i32, clamp(w.height / 2.0 + (y - 0.5) * w.exact, 0, w.height - 1) as i64 as! i32);
    endless::go_to(right, up_of_view(), ahead);
    if new_stone { endless::start_tree(); new_stone = false; }
    eye_at[(w.turn & 7) as i64] = w.eye;
    // The stone remembers for three seconds what nobody sees. When its memory gets full, it forgets sooner.
    let full = hold::used();
    let mind: i32 = if full < 0.45 { 360 } else if full < 0.6 { 180 } else if full < 0.75 { 60 } else { 20 };
    endless::picture(share, endless::More { fresh: drawn == 0, bounces: bounces, mind: mind, .. });
    drawn += 1;
}

// ── On the phone ────────────────────────────────────────────────────────────────────────

extern fn hand(what: i32) -> f64 = "k_hand";                        // 0, 1: the stick. 2, 3: the arrows. 4, 5: turned right and up since the last time. 6: zoomed. 7, 8: the finger. 9: what the hand does
                                                                    // 10: a zoom button is held. 12: back to the body, once. 13: a new kosmos, once
extern fn tell(what: i32, v: f64) = "k_tell_number";                // see `tell_all`
extern fn tell_report(text: const u8[:]) = "k_tell_report";
fn read_hands() -> Input {
    return Input { right: hand(0), ahead: hand(1), up: hand(2), down: hand(3), turn: hand(4), tilt: hand(5), zoom: hand(6), x: hand(7), y: hand(8), hand: hand(9) as i64, hold_zoom: hand(10), home: hand(12) > 0 };
}

// What the words over the picture need. 0: m/s. 1: metres from side to side at what one looks at. 2: 1 in the body. 3: bytes of the file. 4: strokes. 5: pictures a second. 6: per cent in time.
// 7 to 9: where the planet is on the screen, 0 to 1, and how many pixels it is large. 10: metres to it. 11: the seed. 12: 1: the file could not be written. 13: so far the eye is over the stone
fn tell_all(m: const Minute&) {
    let w = &rays::world;
    tell(0, speed); tell(1, look_far * w.width * w.size); tell(2, if in_body { 1.0 } else { 0.0 });
    tell(3, deep::about(deep::BYTES)); tell(4, deep::about(deep::STROKES)); tell(5, m.fps()); tell(6, m.in_time());
    let to = up * -1; let z = rays::dot(to, ahead); let r = from_middle();
    tell(7, if z > 0.05 { 0.5 + rays::dot(to, right) / z / w.size / w.width } else { -1.0 }); tell(8, if z > 0.05 { 0.5 - rays::dot(to, up_of_view()) / z / w.size / w.exact } else { -1.0 });
    tell(9, 2 * RADIUS / r / w.size); tell(10, r - RADIUS); tell(11, deep::about(deep::SEED)); tell(12, deep::about(deep::FAILED)); tell(13, ground);
}

// How it runs, minute by minute: for the owner's rule, 99 of 100 pictures in time after ten minutes.
struct Minute { pictures: i64 = 0, good: i64 = 0, seconds: f64 = 0, longest: f64 = 0, ms: f64 = 0, slow: i64 = 0, width: f64 = 0, fine: f64 = 0, many: i64 = 0, stone: f64 = 0, warm: f64 = -1 }
fn fps(m: const Minute&) -> f64 { return if m.seconds > 0 { m.pictures / m.seconds } else { 0 }; }
fn in_time(m: const Minute&) -> f64 { return if m.pictures > 0 { 100.0 * m.good / m.pictures } else { 0 }; }
var minutes: Minute[>..] = [];
var clock_last: f64 = 0;
fn count_shown(m: Minute&, sent: f64) {     // when pictures truly reached the screen; if the phone does not tell, when they were sent
    if !phone::screen_clock() { count_one(m, sent); return; }
    loop {
        let t = phone::next_shown();
        if t == 0 { break; }
        count_one(m, t * 0.000000001);
    }
}
fn count_one(m: Minute&, t: f64) {
    let wait = t - clock_last;
    if clock_last > 0 && wait > 0 && wait < 2 { m.pictures += 1; m.seconds += wait; if wait < 0.0125 { m.good += 1; } m.longest = max(m.longest, 1000 * wait); }
    if t > clock_last { clock_last = t; }
}
fn put(out: u8[>..]&, before: const u8[:], v: f64, decimals: i64) { out.append(before); numbers::put(out, v, decimals); }
var deepest: f64 = 1; var farthest: f64 = 1; var started: f64 = 0; var opened_in: f64 = 0; var how_loaded: i32 = 0;
fn write_report(version: const u8[:]) {
    var r: u8[>..] = [];
    r.append(str("KONTINUUM ", version, ", the endless stone\n"));
    phone::about(r);
    phone::gpu_about(r);
    put(r, "\nready after ", opened_in, 2); r.append(" s\n\n");
    let many = minutes.len;
    if many > 10 {
        var p = 0; var g = 0; var s = 0.0;
        for m, i in minutes { if i >= 10 { p += m.pictures; g += m.good; s += m.seconds; } }
        put(r, "AFTER TEN MINUTES: ", p / max(s, 0.001), 1); put(r, " pictures a second, ", 100.0 * g / max(p, 1), 2); r.append(" % in time. Wanted: 99 %\n");
    } else { r.append("The ten minutes are not over yet.\n"); }
    for m, i in minutes {
        let n = max(m.many, 1) as f64;
        r.append(str("minute ", i + 1, ": ")); numbers::put(r, m.fps(), 1); put(r, " a second, ", m.in_time(), 2); put(r, " % in time, longest wait ", m.longest, 0); put(r, " ms; work ", m.ms / n, 2); put(r, " ms, over 8.33: ", 100.0 * m.slow / n, 2);
        put(r, " %; width ", m.width / n, 0); put(r, ", voxels ", m.fine / n, 2); put(r, ", stone ", m.stone, 0); put(r, " MB, warmth ", m.warm, 2); r.push('\n');
    }
    r.append("\nthe file: "); numbers::put_large(r, deep::about(deep::BYTES) as i64); put(r, " bytes, ", deep::about(deep::STROKES), 0); put(r, " strokes with ", deep::about(deep::POINTS), 0); put(r, " points, seed ", deep::about(deep::SEED), 0);
    r.append(str("\nit was ", if how_loaded == 1 { "there and whole" } else if how_loaded == 2 { "damaged, so the one before it was taken" } else if how_loaded == 0 { "new" } else { "not readable and was put aside" }));
    r.append(str("\nthe nearest look: ", deepest, " m wide, the farthest: ", farthest, " m\n"));
    tell_report(r);
}

// 1: something did not work, `phone::trouble` says what. 2: the person left.
fn run(version: const u8[:]) -> i32 {
    let begun = phone::now();
    phone::say("Stone", "");
    if !phone::gpu_open() { return 1; }
    let software = phone::gpu_software();
    if !endless::open(software) || !phone::screen_open() { return 1; }
    phone::keep_shaders();
    if software { hold::goal = 250; }
    phone::wish(2);
    how_loaded = deep::load();
    if how_loaded < 0 { deep::aside(); }
    if how_loaded <= 0 || !recall() { place_new(1); }
    var h = hold::Hold { strict: true, .. };
    rays::set_size(hold::least_size());     // it grows by itself where the chip is fast enough
    drawn = 0;
    begin_stone();
    minutes.clear(); clock_last = 0; phone::forget_shown();
    var m = Minute { .. };
    var minute_from = phone::now(); var told_at = 0.0; var saved_at = phone::now(); var warm_at = 0.0;
    var start = phone::now(); var t = 0.0; var k = 0;
    opened_in = start - begun;
    var pixels: f64[8] = [0; 8]; var rooms: f64[8] = [0; 8];
    while !phone::stopped() {
        if !phone::frame() { return left(if phone::stopped() { 2 } else { 1 }); }
        if k >= 3 {
            let turn = rays::world.turn - 3;
            let i = (turn & 7) as i64;
            var ms: f64[7] = [0; 7]; var sum = 0.0;
            for j in 7 { ms[j] = phone::ms(j as! i32); sum += ms[j]; }
            hold::learned(h, ms, rays::count_of(turn), pixels[i], rooms[i]);
            m.many += 1; m.ms += sum; if sum > 8.333 { m.slow += 1; }
            m.width += rays::world.width; m.fine += h.fine;
        }
        let s = hold::choose(h);
        let dt = clamp(floor((phone::now() - start - t) * 120 + 0.5), 1, 12) / 120;
        t += dt;
        if phone::now() - start - t > 0.2 { t = phone::now() - start; }
        input = read_hands();
        if hand(13) > 0 {
            deep::save(true); deep::aside();                                      // the old one stays on the disk
            place_new(((phone::now() * 1000) as i64 % 4000000000) as! u32);
            drawn = 0; new_stone = true; k = 0; saved_at = 0;         // it is saved at once
        }
        draw(dt, s, if software { 1 } else { 6 });
        let i = ((rays::world.turn - 1) & 7) as i64;
        pixels[i] = rays::world.pixels; rooms[i] = if s.room > 0 { s.room } else { 1e9 };
        let push = last_push();
        if !phone::show(false, push) { return left(if phone::stopped() { 2 } else { 1 }); }
        k += 1;
        let now = phone::now();
        count_shown(m, now);
        deepest = min(deepest, look_far * rays::world.width * rays::world.size); farthest = max(farthest, look_far * rays::world.width * rays::world.size);
        if now - warm_at > 5 {              // a warm phone: do less before it slows down by itself (docs/04)
            warm_at = now;
            m.warm = phone::ask(phone::ASK_WARMTH);
            if !software { hold::goal = 7.0 - 1.4 * clamp((m.warm - 0.85) / 0.15, 0, 1); }
        }
        if now - told_at > 0.1 { told_at = now; m.stone = phone::word(phone::CONTROL, 0) * 16 / 1048576.0; tell_all(m); }
        if (changed && carves == 0) || now - saved_at > 30 { changed = false; saved_at = now; remember(); deep::save(false); }
        if now - minute_from >= 60 { minutes.push(m); minute_from = now; m = Minute { .. }; }
        if k % 240 == 0 { write_report(version); }
    }
    return left(2);
}
fn left(how: i32) -> i32 { remember(); deep::save(true); return how; }
fn slow_chip() -> f64 { return if rays::world.most_width < 512 { 4.0 } else { 0.25 }; }      // a chip made of software gets more time
// The first picture: a quarter of a second for the stone, but at least four rounds, coarse if that is not enough. The rest comes while one already looks.
fn begin_stone() {
    endless::go_to(right, up_of_view(), ahead);
    endless::build(right, up_of_view(), ahead, slow_chip(), 2, true);
}
