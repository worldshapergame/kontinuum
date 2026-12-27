// Stage 1 without a phone: the endless stone on a computer, without a window. For tests/run.py; its speed says nothing about a phone.
import std;
import math;
import phone;
import rays;
import hold;
import numbers;
import deep;
import endless;
import stone;
namespace pc_endless;

var bounced: u8[>..] = [];
struct Look { right: rays::Vec, up: rays::Vec, ahead: rays::Vec }
fn axis(k: i32) -> rays::Vec { deep::three(k) }
// Looks along the ground, turned by yaw and pitch (degrees). Only for tests: straight up is straight away from the middle of the planet.
fn looking(yaw: f64, pitch: f64) -> Look {
    var n = rays::Vec { 0, 0, 0 };
    deep::field(deep::EYE, n);
    var out = rays::Vec { 0, 0, 0 };
    let up = above();
    let side = rays::unit(rays::cross(rays::Vec { 0, 0, 1 }, up));
    let front = rays::cross(up, side);
    let y = yaw * PI / 180; let a = pitch * PI / 180;
    let forward = front * cos(y) + side * sin(y);
    let right = side * cos(y) - front * sin(y);
    let z = forward * cos(a) + up * sin(a);
    return Look { right, rays::cross(right, z), z };
}
fn above() -> rays::Vec {
    let x = rays::Vec { 1, 0, 0 }; let y = rays::Vec { 0, 1, 0 }; let z = rays::Vec { 0, 0, 1 };
    endless::near = deep::look(0, 0, x, y, z, 0.001);
    return axis(deep::UP);
}
fn to_sun() -> rays::Vec { above(); return axis(deep::SUN); }

fn save(name: const u8[:]) {                 // the name says how wide the picture is: it may fill only a part of its memory
    if phone::begin() { phone::copy_picture(false, phone::TOLD); phone::end(); }
    phone::save(phone::TOLD, rays::world.room as i64 * 4, str(name, "_", rays::world.width, ".rgba"));
}
// A whole picture from here, with light from all around.
fn still(v: const Look&, new_tree: bool, name: const u8[:]) -> rays::Made {
    let made = endless::build(v.right, v.up, v.ahead, 60, 1, new_tree);
    if made.missing > rays::few() { print("  NOT COMPLETE after 60 s: ", made); }
    for i in 40 {
        if i > 4 { stone::get_used_to(endless::picked(rays::world.turn - 3), 0.4); }
        if !phone::begin() { break; }
        endless::go_to(v.right, v.up, v.ahead);
        endless::picture(rays::Share { check: 2048, .. }, endless::More { fresh: i == 0, bounces: 24, .. });
        if !phone::end() { break; }
    }
    let q = max(phone::word(phone::TOLD, 15) as f64, 1);
    bounced.clear(); bounced.append(str(", bounced rays ", q, " light of each ", phone::word(phone::TOLD, 17) / q / 1000000, " reads ", phone::word(phone::TOLD, 16) / q, " missing ", rays::count_of(rays::world.turn - 1).missing));
    save(name);
    return made;
}

fn opened(software: bool) -> bool {
    var text: u8[>..] = [];
    endless::tells = true;
    if !phone::gpu_open() || !endless::open(software) { phone::trouble(text); print(text); return false; }
    phone::gpu_about(text);
    print(text);
    phone::keep_shaders();
    deep::new(1);
    deep::start(deep::EYE);
    deep::on_ground(deep::EYE, 1.7);
    return true;
}

// "Back to my body", from any size and from beside, above and behind the planet: does the eye arrive, how long does it take, and does it never go far astray?
fn homes() -> i32 {
    var wrong: i32 = 0;
    for beside in 3 {
        for e in [-200.0, -30.0, -6.0, 0.0, 4.0, 7.0, 12.0, 21.0, 26.0, 30.0] { for step in [1, 12] {
            stone::place_new(1);
            deep::copy(deep::HAND, deep::EYE); deep::on_ground(deep::HAND, 1e-9);         // with a stroke that is a millionth of a millimetre wide: seen from far away it was too small for the numbers
            deep::stroke_begin(false, deep::HAND, 1e-9);
            stone::yaw = 1; stone::frame(); let looked = stone::ahead;
            stone::ground = 1.7; stone::leave_body();
            let there = exp(e * log(10.0));
            for i in (if beside == 0 { 1 } else if beside == 1 { 8 } else { 300 }) { stone::over(if beside == 0 { 3.0 } else if beside == 1 { 400.0 } else { 9500.0 }, rays::Vec { 0, 0, -1 } - stone::up * rays::dot(stone::up, rays::Vec { 0, 0, -1 })); stone::frame(); }
            if there < 2000000 { deep::on_ground(deep::EYE, there); } else { deep::on_ground(deep::EYE, 1); let by = stone::up * there; deep::go(deep::EYE, by); }
            stone::frame(); stone::far = there;
            var frames = 0; var most = 0.0;
            let begun = stone::from_middle();
            while !stone::in_body && frames < 2400 {
                stone::input = stone::Input { home: frames == 0, .. };
                stone::move(step / 120.0, endless::Pick { .. }, 0, false);
                frames += 1; most = max(most, stone::from_middle() / max(begun, 950000));
            }
            let same = rays::dot(looked, stone::ahead) > 0.999999;
            let fine = stone::in_body && frames * step < 720 && most < 4 && same;
            print(if fine { "right" } else { "WRONG" }, " home from 10^", e, " m, ", if beside == 0 { "near" } else if beside == 1 { "3 km beside" } else { "behind the planet" }, ": ", frames * step / 120.0, " s in steps of ", step, "/120, at most ", most, " times as far out", if same { "" } else { ", and looks somewhere else" });
            if !fine { wrong += 1; }
        } }
    }
    return wrong;
}

// what: 0 one of the still views below, small. 1: the way home, without pictures. 100 and more: the same as large as on the phone.
fn run(what: i32, a: f64, b: f64) -> i32 {
    if !opened(what < 100) { return 1; }
    let k = what % 100;
    var wrong: i32 = 0;
    if k == 0 { wrong = view(a as i64, b); }
    if k == 1 { wrong = homes(); }
    if k >= 10 && k < 30 { wrong = journey(k as i64 - 10, a, b); }
    var text: u8[>..] = [];
    phone::trouble(text);
    if text.len > 0 { print("WRONG: ", text); wrong += 1; }
    phone::gpu_close();
    return wrong;
}

// Places to look at: how high above the stone (metres), which way, up or down (degrees). turn 1000: towards the sun. 2000: towards the middle of the planet.
struct Spot { name: u8[..24], high: f64, turn: f64, pitch: f64 }
fn spots() -> Spot[>..] {
    var out: Spot[>..] = [];
    out.append([Spot { "stand", 1.7, 0, -10 }, Spot { "finger", 0.01, 30, -40 }, Spot { "micrometre", 0.000001, 60, -35 }, Spot { "depth30", 0.000000000000000000000000000001, 90, -40 }, Spot { "hill", 300, 200, -12 },
                Spot { "mountains", 40000, 120, -25 }, Spot { "planet", 2500000, 2000, 0 }, Spot { "sun", 1.7, 1000, 0 }, Spot { "far", 500000000, 2000, 0 }]);
    return out;
}
fn go_there(s: const Spot&) -> Look {
    deep::start(deep::EYE);
    if s.high < 100000 { deep::on_ground(deep::EYE, s.high); }
    else { deep::on_ground(deep::EYE, 100); let up = above() * s.high; deep::go(deep::EYE, up); }
    if s.turn < 1000 { return looking(s.turn, s.pitch); }
    let ahead = if s.turn == 1000 { to_sun() } else { above() * -1 };
    let right = rays::unit(rays::cross(ahead, rays::Vec { 0.1, 0.2, 1 }));
    return Look { right, rays::cross(right, ahead), ahead };
}
fn view(i: i64, b: f64) -> i32 {
    var s = Spot { "deep", exp((20.0 - i) * log(10.0)), 90, -40 };               // 20 and more: so many zeros below a metre
    if i < 20 { s = spots()[i]; }
    let v = go_there(s);
    let made = still(v, true, s.name);
    print(s.name, ": ", made, " windows ", deep::number(deep::WINDOWS, 0), " waves ", deep::number(deep::WAVES, 0), " nearest ", endless::near, " steep ", deep::number(17, 0));
    print("  exposure ", endless::exposure, ", brightness ", stone::bright, bounced);
    if b > 0 { return 0; }                    // only to look at
    let m = endless::compared(v.right, v.up, v.ahead, 1);
    print("  against rays from zero, wrong %: ", m);
    print("  the yardstick against the rule itself: ", endless::complete);
    return if made.full || m.far_shape > 1 || m.far_light > 2 { 1 } else { 0 };
}

// A person does something for some seconds, and src/hold.goose decides as on the phone. How long each part of a picture would take there is worked out from what the phone
// measured with Stage 0 (docs/11, run 3): the kinds of work are the same. For rays and nodes the numbers are scaled by how much more they do here (docs/13).
// clock: 1.0 is the best speed of the chip. 0.6: hot. 4: a slow phone, that shows only every fourth picture.
let RAY = 137.0; let NODE = 390.0;          // nanoseconds, of Stage 0
var ray_more: f64 = 1.15; var node_more: f64 = 1.3;
let GROUND = 30.0;                          // to ask the rule for the ground itself: for a ray, and for a pixel that is filled. Not measured but counted, as in src/hold.goose: 16 to 28 ns, and some more to be careful
fn doing(way: i64, t: f64, dt: f64) -> stone::Input {
    var i = stone::Input { .. };
    if way == 0 || way == 15 { i.turn = 20 * PI / 180 * 0.5 * cos(t * 0.5) * dt; i.tilt = 0.03 * cos(t * 0.37) * dt; }                          // looks around
    if way == 1 { i.turn = PI / 2 * dt * (if t % 2.6 < 1.3 { 1.0 } else { -1.0 }); }                                         // turns fast: 90 degrees a second
    if way == 2 { i.ahead = 0.7; }                                                                                          // walks, 5 m/s
    if way == 3 { i.zoom = 2.3 * dt; i.x = 0.5; i.y = 0.62; }                                                                 // zooms in: ten times nearer each second
    if way == 4 { i.zoom = -2.3 * dt; }                                                                                     // zooms out
    if way == 5 { let a = t * 2; i.hand = if t % 2 < 1.6 { if t % 4 < 2 { 1 } else { 2 } } else { 0 }; i.x = 0.5 + 0.25 * cos(a); i.y = 0.6 + 0.12 * sin(a * 1.3); }      // carves and adds
    if way == 6 { i.ahead = 0.98; }                                                                                         // flies: twice as fast each second
    if way == 7 || way == 16 { i.zoom = if t < 0.28 { -144 * dt } else { 0.0 }; i.home = t >= 0.3 && t < 0.3 + dt; }                           // far out into space, and back to the body
    if way >= 10 && way < 13 { let sticks: f64[3] = [0.2616, 0.5045, 0.7745]; i.ahead = sticks[way - 10]; }                               // straight ahead at 0.9, 2.5 and 8 m/s, as in the check of Stage 0
    return i;
}
// Far out in space for so long that all stone is forgotten, and then home. Up to 27 December 2026 the planet did not come back.
fn away(t: f64, dt: f64) -> stone::Input {
    if t < 0.5 { return doing(7, min(t, 0.29), dt); }
    if t < 7 { return doing(1, t, dt); }
    if t < 8 { return doing(3, t, dt); }
    return stone::Input { home: t < 8 + dt, .. };
}
// Ten minutes of play, for the time and the memory after that: again and again the same forty seconds, each time from another place and with new strokes.
fn playing(t: f64, dt: f64) -> stone::Input {
    let rate = floor(1 / dt + 0.5); let s = floor((t % 40) * rate + 0.5) / rate;            // whole pictures, or the one with the press could get lost
    if s < 10 { return doing(2, s, dt); }                                       // walks
    if s < 12.6 { return doing(1, s - 10, dt); }                                // turns fast, there and back
    if s < 17.6 { return doing(3, s, dt); }                                     // a hundred thousand times nearer
    if s < 24 { return doing(5, s - 17.6, dt); }                                // carves and adds
    if s < 27 { return doing(0, s, dt); }                                       // looks around
    if s < 33 { return doing(4, s, dt); }                                       // a million times farther
    if s < 35 { return if t % 80 < 40 { doing(7, floor((s - 33) * rate + 0.5) / rate, dt) } else { stone::Input { home: s < 33 + dt, .. } }; }      // each second time first out into space. Then home, to the body
    return doing(12, s, dt);                                                    // sprints
}
// Many strokes in one place, some carved and some added, all before the eye. 62 have 1,900 points. 400 have 12,400 and lie side by side on the ground, the oldest ones next to the eye.
fn many_strokes(strokes: i64) {
    let flat = rays::unit(stone::ahead - stone::up * rays::dot(stone::ahead, stone::up));
    let thick = if strokes == 62 { 1.0 } else { 3.0 };
    for i in strokes {
        deep::copy(deep::HAND, deep::EYE);
        let by = if strokes == 62 { flat * (2.0 + 0.1 * i) + stone::right * (((i * 7) % 13 - 6) * 0.25) - stone::up * 1.7 } else { flat * (2.0 + 0.12 * (i / 3)) + stone::right * ((i % 3 - 1) * 1.9 - 0.9) - stone::up * 1.7 };
        deep::go(deep::HAND, by);
        if strokes != 62 { deep::on_ground(deep::HAND, 0.02); }
        deep::stroke_begin(i % 2 == 0, deep::HAND, (0.05 + 0.01 * (i % 7)) * thick);
        for j in 30 { let step = (stone::right * 0.06 + flat * (0.04 * sin(j * 0.5))) * thick; deep::go(deep::HAND, step); deep::stroke_go(deep::HAND); }
    }
    var n = rays::Vec { 0, 0, 0 };
    let start = phone::now();
    for i in 50 { stone::ground = deep::field(deep::EYE, n); }
    print("the processor needs ", floor((phone::now() - start) * 20000) / 1000, " ms to say how far the stone is, with ", deep::about(deep::POINTS), " points of strokes");
}
fn journey(way: i64, seconds: f64, clock: f64) -> i32 {
    let with_strokes: f64[3] = if way >= 15 { [2.4, 1.2, 2.1] } else { [1, 1, 1] };       // so many times longer take rays, light and nodes with 62 strokes in view, measured with lavapipe
    let names: const u8[:][17] = ["look around", "turn fast", "walk", "zoom in", "zoom out", "carve", "fly", "out and home", "just opened", "stand", "slow, 0.9 m/s", "jog, 2.5 m/s", "sprint, 8 m/s", "ten minutes of play", "away for long", "62 strokes in view", "400 strokes, out and home"];
    let w = &rays::world;
    let speed = if clock > 0 && clock <= 1 { clock } else { 1.0 };
    let rate = 120.0 / max(clock, 1);
    if way == 2 || way == 6 || way == 13 { stone::quick = log(5.0); }
    if way >= 10 && way < 13 { let speeds: f64[3] = [0.9, 2.5, 8]; stone::quick = log(speeds[way - 10]); }
    stone::place_new(1);
    if way == 15 { many_strokes(62); }
    if way == 16 { many_strokes(400); }
    endless::go_to(stone::right, stone::up_of_view(), stone::ahead);
    if way == 8 { endless::most_rounds = endless::LEAST_ROUNDS; }     // what every phone gets done before its first picture
    let made = endless::build(stone::right, stone::up_of_view(), stone::ahead, 10000, if way == 8 { 2.0 } else { 1.0 }, true);
    rays::set_size(hold::least_size());
    var h = hold::Hold { strict: true, .. };
    var cost: f64[>..] = []; var pixels: f64[>..] = []; var counts: rays::Count[>..] = []; var rooms: f64[>..] = []; var sums: f64[>..] = [];
    let many = (seconds * rate) as i64;
    let ns = 0.000001;
    var all = rays::Count { .. }; var late = 0.0; var width = 0.0; var fine = 0.0; var most_used = 0.0; var steps = 0.0; var parts: f64[7] = [0; 7];
    var most_now = 0.0;
    rays::forget();
    let start = phone::now();
    for i in many {
        if counts.len >= 4 { let n = counts.len - 3; hold::learned(h, cost[n * 7..n * 7 + 7], counts[n], pixels[n], rooms[n]); }
        let s = hold::choose(h);
        stone::input = if way == 13 { playing(i / rate, 1.0 / rate) } else if way == 14 { away(i / rate, 1.0 / rate) } else { doing(way, i / rate, 1.0 / rate) };
        if !phone::begin() { return 1; }
        stone::draw(1.0 / rate, s, 6);
        if !phone::end() { return 1; }
        let c = rays::count_of(w.turn - 1);
        let n = w.pixels as f64;
        let bounces = 6 * 64 * 1.5;
        let made_now = min(c.wishes as f64, s.wishes);
        let one: f64[7] = [2.0 * n * ns + 0.05, 3.6 * n * ns, (c.rays * (RAY * ray_more + GROUND) + c.fills * GROUND) * ns * with_strokes[0], 0.03 + (c.suns + c.scouts + bounces) * RAY * ray_more * ns * with_strokes[1], 0.02 + made_now * NODE * node_more * ns * with_strokes[2], (0.8 + 0.4) * n * ns + 0.1, 0.68];
        var sum = 0.0;
        for x, j in one { sum += x / speed; cost.push(x / speed); parts[j] += x / speed; }
        counts.push(c); pixels.push(n); rooms.push(if s.room > 0 { s.room } else { 1e9 });
        if i > 10 { sums.push(sum); all.add(c); width += w.width; fine += h.fine; steps += endless::steps; if sum > 8.333 { late += 1; } }
        most_used = max(most_used, hold::used());
        most_now = max(most_now, hold::used());
        if way == 13 && i % 7200 == 7199 {                                      // each minute for itself
            let from = max(sums.len - 7200, 0); var slow = 0;
            for x in sums[from..sums.len] { if x > 8.333 { slow += 1; } }
            print("MINUTE ", (i + 1) / 7200, ": ", floor(100 * numbers::middle(sums[from..sums.len])) / 100, " ms, slowest of 100 ", floor(100 * numbers::at_share(sums[from..sums.len], 0.99)) / 100, ", late ", slow, " of ", sums.len - from,
                ", memory at most ", floor(1000 * most_now) / 10, " %, strokes ", deep::about(deep::STROKES), ", points ", deep::about(deep::POINTS), ", file ", deep::save(true), " bytes");
            most_now = 0;
        }
        if i % 120 == 119 {
            print("  ", (i + 1) / 120, " s: stone ", floor(phone::word(phone::CONTROL, 0) * 16 / 1048576.0), " MB, voxels ", floor(100 * h.fine) / 100, ", width ", w.width, ", ", numbers::middle(sums), " ms, nodes ", c.wishes, ", from the stone ", stone::ground, " m, windows ", deep::number(deep::WINDOWS, 0), ", missing ", c.missing);
        }
    }
    let k = max(sums.len, 1) as f64;
    let r = phone::word(phone::TOLD, 2) as f64; let q = max(phone::word(phone::TOLD, 6) as f64, 1);
    var text: u8[>..] = [];
    let v = [seconds, numbers::middle(sums), numbers::at_share(sums, 0.99), 100 * (1 - late / k), width / k, fine / k, all.wishes / k, 100 * most_used, 100.0 * all.rays / k / w.pixels, 100.0 * all.suns / k / w.pixels, all.scouts / k, steps / k, 100.0 * all.fills / k / w.pixels,
             phone::word(phone::TOLD, 1) / r, phone::word(phone::TOLD, 0) / r, phone::word(phone::TOLD, 5) / q, phone::word(phone::TOLD, 4) / q];
    let t: const u8[:][17] = [" ", " s: ms ", " slowest of 100 ", " in time % ", " | width ", " voxel ", " nodes ", " memory % ", " | rays % ", " light % ", " ahead ", " mend steps ", " filled % ", " | for each ray: reads ", " steps ", ", light: reads ", " steps "];
    text.append(names[way]);
    for x, j in v { text.append(t[j]); numbers::put(text, x, 2); }
    print(text);
    save(str("way", way));
    text.clear(); text.append("  ms of each part:"); for x in parts { text.push(' '); numbers::put(text, x / many, 2); }
    text.append(str("; here: ", floor(1000 * (phone::now() - start) / many), " ms a picture, file ", deep::save(true), " bytes, strokes ", deep::about(deep::STROKES), ", points ", deep::about(deep::POINTS), ", exposure ")); numbers::put(text, endless::exposure, 2);
    print(text);
    let m = endless::compared(stone::right, stone::up_of_view(), stone::ahead, 1);
    let forgets = seconds < 10 || most_used < 0.85;                 // what lies behind has to be forgotten again
    if !forgets { print("  THE MEMORY GETS FULL"); }
    if phone::begin() { endless::go_to(stone::right, stone::up_of_view(), stone::ahead); endless::picture(rays::Share { .. }, endless::More { fresh: true, from_zero: true, .. }); phone::end(); }
    save(str("way", way, "right"));
    print("  the yardstick against the rule itself: ", endless::complete);
    text.clear();
    let mv = [m.far_shape, m.far_light, m.guess, m.later, m.seen, m.seen_light, m.seen_coarse, m.blotch, m.small, m.sky];
    let mt: const u8[:][10] = ["  its last picture, wrong %: shape ", " light ", " unseen ", " coarse ", " | SEEN ", " light ", " coarse ", " BLOTCHES ", " SMALL ", " | sky "];
    for x, j in mv { text.append(mt[j]); numbers::put(text, x, 2); }
    print(text);
    return if m.seen > (if way >= 6 { 9.0 } else if w.most_width > 200 || (clock > 0 && clock < 1) { 7.3 } else { 3.0 }) ||      // as large as on the phone: not worse than Stage 0. A slow chip, flying low and ever faster, and the moment after landing from space are the hard ones. In Stage 0 the hardest moment had 7.3 (docs/11)
         late / k > 0.02 || endless::complete.wrong + endless::complete.through > 15 || !forgets || phone::word(phone::CONTROL, 2) != 0 { print("  WRONG"); 1 } else { 0 };
}
