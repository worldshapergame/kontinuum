// Stage 0: the three ways to trace rays, tried on a real tree of voxels: a bare ball of stone, 1900 km wide, with relief at every size.
// The tree is not stored anywhere. Rays ask for detail that is missing, the graphics chip makes it, and that goes on until nothing is missing.
import std;
import math;
import phone;
import numbers;
namespace rays;

let UNIT = 2048.0;                          // units in one metre: half a millimetre is the smallest cell
let MIDDLE = 2147483648.0;                  // of the cube
let RADIUS = 1945600000.0;                  // 950 km
let POSES: i32 = 8;                         // the eye moves through this many pictures, forth and back

struct View { name: u8[..32], height: f64, pitch: f64, speed: f64, turn: f64 }   // metres, degrees, metres a second, degrees a second
struct Right { steps: f64, sky: f64 }   // what tracing from zero has to count in a view: steps of a ray, per cent of sky
fn views() -> View[4] {
    [View { "an arm's length away", 0.5, -70, 0.2, 0 }, View { "standing, turning fast", 1.7, -6, 0, 90 },
     View { "on a hill, 30 m/s", 100, -8, 30, 0 }, View { "standing, walking fast", 1.7, -6, 5, 0 }]
}

struct Vec { x: f64, y: f64, z: f64 }
fn dot(a: Vec, b: Vec) -> f64 { a.x * b.x + a.y * b.y + a.z * b.z }
fn cross(a: Vec, b: Vec) -> Vec { Vec { a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x } }
fn unit(a: Vec) -> Vec { a / sqrt(dot(a, a)) }

struct Pipes {
    zero: i32, zero_ask: i32, zero_tell: i32, last: i32, last_ask: i32, last_tell: i32, fine: i32, fine_ask: i32, fine_tell: i32, carry_fine: i32, holes: i32, holes_tell: i32,
    carry: i32, make: i32, plan: i32, boxes: i32, shadow: i32, shadow_ask: i32, shadow_tell: i32, shade: i32, ground: i32, peek: i32
}
struct World {
    width: i32, height: i32, pixels: i32,   // of the picture that is worked out
    size: f64,                              // of a pixel, seen from the eye
    pipes: Pipes,
    up: Vec, side: Vec, ahead: Vec,         // where we stand on the ball
    ground: f64,                            // units above the smooth ball
    sun: Vec,
    turn: i32,                              // counts pictures, never goes back
    slot: i32,                              // which of the two pictures is written next
    most: i64                               // nodes that fit into the memory
}
var world: World;

struct Made { nodes: i64, used: i64, rounds: i64, ms: f64, seconds: f64, full: bool, missing: i64 }        // missing: detail that was still asked for at the end
struct Way { ms: f64, slow: f64, count: i64 }                                     // middle and the slowest of 20
struct Told { steps: f64, reads: f64, most: f64, sky: f64, wrong: f64, zero: f64 }

fn open(software: bool) -> bool {
    let up = unit(Vec { 0.3, 0.8, 0.52 });
    let side = unit(cross(Vec { 0, 0, 1 }, up));                                    // to the right
    let ahead = cross(up, side);
    world.up = up; world.side = side; world.ahead = ahead;
    world.sun = unit(up * 0.22 + side * 0.85 + ahead * 0.3);
    world.width = if software { 128 } else { 512 };
    world.height = if software { 280 } else { 1112 };
    world.pixels = world.width * world.height;
    world.size = 2 * tan(25.0 * PI / 180) / world.height;
    world.turn = 1;
    let n = world.pixels as i64;
    world.most = if software { 1048576 } else { 6291456 };
    let fine = phone::buffer(phone::NODES, world.most * 16, false) && phone::buffer(phone::CONTROL, 64, true) && phone::buffer(phone::WISHES, 1048576 * 16, false)
        && phone::buffer(phone::FAR, n * 8, software) && phone::buffer(phone::LOOK, n * 8, software) && phone::buffer(phone::BLOCKS, n, false)
        && phone::buffer(phone::LIT, n / 2, false) && phone::buffer(phone::BOXES, 2097152 * 16, false) && phone::buffer(phone::MARKS, world.most * 4, false)
        && phone::buffer(phone::TOLD, 16777216, true) && phone::buffer(phone::CAMERAS, 8192, true)
        && phone::pictures(world.width, world.height, if software { 240 } else { 960 }, if software { 520 } else { 2080 });
    guard fine else { return false; }
    world.pipes = Pipes {
        zero: phone::pipe("trace_zero"), zero_ask: phone::pipe("trace_zero_ask"), zero_tell: phone::pipe("trace_zero_tell"),
        last: phone::pipe("trace_last"), last_ask: phone::pipe("trace_last_ask"), last_tell: phone::pipe("trace_last_tell"),
        fine: phone::pipe("trace_fine"), fine_ask: phone::pipe("trace_fine_ask"), fine_tell: phone::pipe("trace_fine_tell"), carry_fine: phone::pipe("carry_fine"),
        holes: phone::pipe("trace_holes"), holes_tell: phone::pipe("trace_holes_tell"),
        carry: phone::pipe("carry"), make: phone::pipe("make"), plan: phone::pipe("plan"), boxes: phone::pipe("boxes"),
        shadow: phone::pipe("shadow"), shadow_ask: phone::pipe("shadow_ask"), shadow_tell: phone::pipe("shadow_tell"), shade: phone::pipe("shade"), ground: phone::pipe("ground"), peek: phone::pipe("peek") };
    guard world.pipes.ground >= 0 && world.pipes.shade >= 0 else { return false; }
    guard phone::begin() else { return false; }
    phone::open_picture();
    phone::fill(phone::MARKS, 0); phone::fill(phone::BOXES, 0); phone::fill(phone::NODES, 0);
    return phone::end();
}

fn small(v: Vec, w: f64) -> f32[4] { [v.x as f32, v.y as f32, v.z as f32, w as f32] }
fn place(p: Vec) -> u32[4] { [(p.x + MIDDLE) as i64 as! u32, (p.y + MIDDLE) as i64 as! u32, (p.z + MIDDLE) as i64 as! u32, 0] }

// Puts the eye somewhere: height above the ground here, metres ahead, and turned. Angles in degrees.
fn look(index: i64, height: f64, ahead: f64, pitch: f64, yaw: f64) {
    let a = pitch * PI / 180;
    let y = yaw * PI / 180;
    let forward = world.ahead * cos(y) + world.side * sin(y);
    let right = world.side * cos(y) - world.ahead * sin(y);
    let z = forward * cos(a) + world.up * sin(a);
    let at = world.up * (RADIUS + world.ground + height * UNIT) + world.ahead * (ahead * UNIT);
    let c = phone::Camera { place(at), small(right, 0), small(cross(right, z), 0), small(z, world.size) };
    phone::camera((index % 128) as i32, c);
    eye_height = sqrt(dot(at, at)) - RADIUS;
}
var eye_height: f64 = 0;                    // of the eye that was set last, units above the smooth ball

fn find_ground() -> bool {
    let c = phone::Camera { place(world.up * RADIUS), small(world.side, 0), small(world.up, 0), small(world.ahead, world.size) };
    phone::camera(0, c);
    guard phone::begin() else { return false; }
    let p = push(0, 0);
    phone::run(world.pipes.ground, p, 1, 1);
    guard phone::end() else { return false; }
    world.ground = float_of(phone::word(phone::TOLD, 16));
    return true;
}
extern fn float_of(w: u32) -> f64 = "k_float";

fn push(now: i64, before: i64) -> phone::Push {
    let at = world.slot * world.pixels;
    return phone::Push { now: (now % 128) as i32, before: (before % 128) as i32, width: world.width, height: world.height, at_now: at, at_before: world.pixels - at, turn: world.turn, .. };
}
fn next() { world.slot = 1 - world.slot; world.turn += 1; }

fn all(pipe: i32, p: const phone::Push&) { phone::run(pipe, p, world.width / 8, world.height / 8); }

// ── Making the tree ─────────────────────────────────────────────────────────────────────

// A chip that works on one thing for seconds is stopped by the phone. So the rounds of one go become fewer when they become slow.
var rounds_in_one_go: i64 = 6;

// Traces with one of the eyes and makes what is missing, up to six rounds in one go. The new nodes of the last round are given back.
// `zero`: every ray from zero. Otherwise each round goes on where the one before stopped, which is much less work.
fn ask_and_make(eye: i64, reach: f64, fresh: bool, zero: bool, made: Made&) -> i64 {
    guard phone::begin() else { return -1; }
    var p = push(eye, eye);
    p.reach = reach as f32;
    p.a = eye_height as f32;                // make.comp
    if fresh {
        phone::fill(phone::NODES, 0); phone::then();
        p.flags = 5;
        phone::run(world.pipes.plan, p, 1, 1); phone::then();
        phone::run_counted(world.pipes.make, p, phone::CONTROL, 16); phone::then();
    }
    let rounds = if zero && !fresh { 1 } else { rounds_in_one_go };
    let from = phone::now();
    phone::stamp();
    for i in rounds {
        p = push(eye, eye);
        p.reach = reach as f32; p.a = eye_height as f32; p.flags = 4;
        if zero { all(world.pipes.zero_ask, p); } else { carry(p, false); all(world.pipes.last_ask, p); }
        phone::then();
        var light = sunlight(p);
        light.turn = (made.rounds + i) as i32;             // another pixel of each 2 x 4 each time
        phone::run(world.pipes.shadow_ask, light, world.width / 16, (world.height + 31) / 32); phone::then();
        phone::run(world.pipes.plan, p, 1, 1); phone::then();
        phone::stamp();
        phone::run_counted(world.pipes.make, p, phone::CONTROL, 16); phone::then();
        phone::stamp();
        next();
    }
    let before = if fresh { 0 } else { phone::word(phone::CONTROL, 12) as i64 };
    guard phone::end() else { return -1; }
    let now = phone::word(phone::CONTROL, 12) as i64;
    rounds_in_one_go = clamp((0.15 * rounds / max(phone::now() - from, 0.0001)) as i64, 1, 6);
    for i in rounds { made.ms += phone::ms((i * 2 + 1) as i32); }
    made.nodes += now - before;
    made.used = phone::word(phone::CONTROL, 0);
    made.full = phone::word(phone::CONTROL, 2) != 0;
    made.rounds += rounds;
    return phone::word(phone::CONTROL, 7);
}

// `most`: seconds after which it stops, even if something is missing.
fn build(v: const View&, eyes: i64, most: f64) -> Made {
    var made = Made { 0, 0, 0, 0, 0, false, 0 };
    rounds_in_one_go = 6;
    let start = phone::now();
    let step = v.speed / 120;
    let reach = v.speed * UNIT / 120 * POSES + 2;
    for e in eyes {
        let i = if eyes > 1 { e * POSES / (eyes - 1) } else { 0 };
        look(i, v.height, step * i, v.pitch, v.turn / 120 * i);
        var zero = true;                    // the first go, and the last one: only when no ray from zero misses anything, all of it is there
        for round in 200 {
            if phone::stopped() { return made; }
            if phone::now() - start > most { break; }
            let left = ask_and_make(i, reach, e == 0 && round == 0, zero, made);
            made.missing = left;
            if left <= 0 && zero { break; }
            zero = left <= 0;
        }
    }
    for i in POSES as i64 + 1 { look(i, v.height, step * i, v.pitch, v.turn / 120 * i); }
    made.seconds = phone::now() - start;
    return made;
}

// ── The three ways ──────────────────────────────────────────────────────────────────────

let ZERO = 1; let LAST = 2; let FINE = 3; let HOLES = 4;           // FINE is LAST with smaller blocks
let WAYS = 4;
let NAMES: const u8[:][4] = ["from zero", "last picture, 4 x 4", "last picture, 2 x 2", "boxes"];

fn forth_and_back(k: i64) -> i64 { let n = POSES as i64; let i = k % (2 * n); return if i <= n { i } else { 2 * n - i }; }

// Puts one picture on the list of work. `tell`: afterwards it is compared with the same picture traced from zero.
fn picture(way: i64, now: i64, before: i64, tell: bool) {
    let p = push(now, before);
    let q = world.pipes;
    if way == ZERO { all(if tell { q.zero_tell } else { q.zero }, p); phone::then(); }
    else if way == LAST {
        carry(p, false);
        if tell { compare_with(p); }
        all(if tell { q.last_tell } else { q.last }, p); phone::then();
    } else if way == FINE {
        carry(p, true);
        if tell { compare_with(p); }
        all(if tell { q.fine_tell } else { q.fine }, p); phone::then();
    } else {
        var b = p;
        b.flags = 2;
        phone::run(q.plan, b, 1, 1); phone::then();
        all(q.boxes, b);
        carry(p, false);                    // for the holes, the sky, and what is new
        phone::draw_boxes(p);
        if tell { compare_with(p); }
        all(if tell { q.holes_tell } else { q.holes }, p); phone::then();
    }
    next();
}
fn carry(p: const phone::Push&, fine: bool) {
    phone::fill(phone::BLOCKS, 0xffffffff); phone::then();
    let part: i32 = if fine { 16 } else { 32 };
    phone::run(if fine { world.pipes.carry_fine } else { world.pipes.carry }, p, world.width / part, (world.height + part - 1) / part); phone::then();
}
fn compare_with(p: const phone::Push&) {    // the last picture is not needed any more: the right answer takes its place
    var right = p;
    right.at_now = p.at_before; right.at_before = p.at_now;
    all(world.pipes.zero, right); phone::then();
}

// Many pictures one after the other, each from the one before, as fast as the chip can.
fn try(way: i64, seconds: f64) -> Way {
    var k = 0;
    if phone::begin() { picture(ZERO, 0, 0, false); phone::end(); }
    var times: f64[>..] = [];
    let start = phone::now();
    var many = 1;
    while phone::now() - start < seconds || times.len < 3 {
        if phone::stopped() || !phone::begin() { break; }
        let from = phone::now();
        phone::stamp();
        for i in many { picture(way, forth_and_back(k + 1), forth_and_back(k), false); phone::stamp(); k += 1; }
        if !phone::end() { break; }
        let whole = (phone::now() - from) * 1000 / many;
        if times.len > 0 || many > 1 || whole > 20 {                               // the very first one only tells how many fit into a go
            if phone::gpu_clock() { for i: i32 in 0..(many as i32) { times.push(phone::ms(i)); } } else { times.push(whole); }
        }
        many = clamp((30 / max(whole, 0.1)) as i64, 1, 40);
    }
    return Way { numbers::middle(times), numbers::at_share(times, 0.95), times.len };
}

// How many steps, and is it the same picture?
fn tell(way: i64) -> Told {
    for i: i64 in 0..12 { phone::set_word(phone::TOLD, i, 0); }
    if phone::begin() { picture(ZERO, 0, 0, false); phone::end(); }
    for k in 5 { if phone::begin() { picture(way, k + 1, k, k == 4); phone::end(); } }
    let n = world.pixels as f64;
    return Told { phone::word(phone::TOLD, 0) / n, phone::word(phone::TOLD, 1) / n, phone::word(phone::TOLD, 4), 100 - 100 * phone::word(phone::TOLD, 2) / n,
                  100 * phone::word(phone::TOLD, 3) / n, 100 * phone::word(phone::TOLD, 5) / n };
}

// ── Is it the right picture? ────────────────────────────────────────────────────────────

// In 0.1.0 the stone was not made on the real phone, and the report praised the speed of an empty picture. So every view is now compared with
// what the same view counts on another graphics chip (lavapipe, tests/run.py), in the small size and in the size of the phone.
fn right(view: i64, software: bool) -> Right {
    let small: Right[4] = [Right { 12.0, 0 }, Right { 90.9, 31.2 }, Right { 75.8, 36.5 }, Right { 89.3, 31.4 }];
    let large: Right[4] = [Right { 15.4, 0 }, Right { 105.5, 31.5 }, Right { 88.4, 36.9 }, Right { 102.4, 31.6 }];
    return if software { small[view] } else { large[view] };
}
fn is_right(zero: Told, r: Right) -> bool { abs(zero.steps - r.steps) <= 0.1 * r.steps && abs(zero.sky - r.sky) <= 3 }

// Why did 0.1.0 show only gray? Two things were changed at once. Here both are brought back, one by one: how many nodes exist after six rounds?
// Nobody has to see the picture for it: a tree that works has at least 7, the broken one had 2.
fn nodes_after(ask: i32, make: i32) -> i64 {
    look(0, 1.7, 0, -6, 0);
    guard ask >= 0 && make >= 0 && phone::begin() else { return -1; }
    var p = push(0, 0);
    p.reach = 2; p.a = eye_height as f32; p.flags = 5;
    phone::fill(phone::NODES, 0); phone::then();
    phone::run(world.pipes.plan, p, 1, 1); phone::then();
    phone::run_counted(make, p, phone::CONTROL, 16); phone::then();
    p.flags = 4;
    for i in 6 {
        all(ask, p); phone::then();
        phone::run(world.pipes.plan, p, 1, 1); phone::then();
        phone::run_counted(make, p, phone::CONTROL, 16); phone::then();
    }
    guard phone::end() else { return -1; }
    return phone::word(phone::CONTROL, 12);
}
struct Why { now: i64, both: i64, top: i64, names: i64 }
fn why() -> Why {
    let make = world.pipes.make;
    let top = phone::pipe("make_top");
    return Why { nodes_after(world.pipes.zero_ask, make), nodes_after(phone::pipe("ask_old"), top), nodes_after(phone::pipe("ask_top"), top), nodes_after(phone::pipe("ask_names"), make) };
}

// The beginning of the tree as numbers, for the report when it is wrong: its counters, node 0, the first nodes below it, and the first wish.
fn put_words(out: u8[>..]&, buffer: i32, from: i64) {
    for i in 4 { out.push(' '); hex(out, phone::word(buffer, from + i)); }
}
fn hex(out: u8[>..]&, w: u32) {
    let digits = "0123456789abcdef";
    for i in 8 { out.push(digits[((w >> ((7 - i) * 4) as! u32) & 15) as i64]); }
}
fn beginning(out: u8[>..]&) {
    out.append("  counters"); for i in 4 { put_words(out, phone::CONTROL, i * 4); } out.push('\n');
    guard phone::begin() else { return; }
    let p = push(0, 0);
    phone::run(world.pipes.peek, p, 1, 1);
    guard phone::end() else { return; }
    var lines = 0;
    for i in 65 {
        if i > 0 && phone::word(phone::TOLD, 34 + i * 4) == 0 { continue; }
        if lines == 6 { break; }
        lines += 1;
        out.append(str("  node ", if i == 0 { 0 } else { 15 + i }, ":")); put_words(out, phone::TOLD, 32 + i * 4); out.push('\n');
    }
    out.append("  wish 0:"); put_words(out, phone::TOLD, 292); out.push('\n');
}

// ── The rest of a picture ───────────────────────────────────────────────────────────────

struct Rest { light: f64, shade: f64, last: f64 }                                   // ms
fn sunlight(p: phone::Push) -> phone::Push {
    var q = p;
    q.a = world.sun.x as f32; q.b = world.sun.y as f32; q.c = world.sun.z as f32;
    return q;
}
fn rest(seconds: f64) -> Rest {
    var a: f64[>..] = []; var b: f64[>..] = []; var c: f64[>..] = [];
    let start = phone::now();
    while (phone::now() - start < seconds || a.len < 3) && !phone::stopped() {
        if !phone::begin() { break; }
        picture(ZERO, 0, 0, false);
        world.slot = 1 - world.slot;                                                // look at the picture that was just made
        phone::stamp();
        for i in 4 {
            let p = sunlight(push(0, 0));
            phone::run(world.pipes.shadow, p, world.width / 16, (world.height + 31) / 32); phone::then(); phone::stamp();
            all(world.pipes.shade, p); phone::then(); phone::stamp();
            phone::draw_last(p); phone::stamp();
            world.turn += 1;
        }
        world.slot = 1 - world.slot;
        if !phone::end() { break; }
        for i: i32 in 0..4 { a.push(phone::ms(i * 3)); b.push(phone::ms(i * 3 + 1)); c.push(phone::ms(i * 3 + 2)); }
    }
    return Rest { numbers::middle(a), numbers::middle(b), numbers::middle(c) };
}
