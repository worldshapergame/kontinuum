// Rays through a real tree of voxels: a bare ball of stone, 1900 km wide, with relief at every size, and whatever a hand has added or carved.
// The tree is not stored anywhere. Rays ask for detail that is missing, the graphics chip makes it, and that goes on until nothing is missing.
// The new way to make a picture keeps what the last one saw and sends rays only where something is new (docs/04-KEEPING-120.md). The first way, every ray from zero, stays as a yardstick.
// Where the eye is, only native/far.cpp knows exactly: here one says how it moves.
import std;
import math;
import phone;
import numbers;
namespace rays;

let UNIT = 2048.0;                          // heights of the ground are kept in these parts of a metre, as in Stage 0
let RADIUS = 950000.0;                      // metres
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
    zero: i32 = -1, zero_tell: i32 = -1, move: i32, settle: i32, fill: i32, ray: i32, ray_tell: i32 = -1, sun: i32, sun_tell: i32 = -1, scout: i32, scout_tell: i32 = -1, thick: i32, thick_tell: i32 = -1,
    bounce: i32, warm: i32, make: i32, again: i32, sweep: i32, plan: i32, shade: i32, compare: i32 = -1, peek: i32 = -1       // with -1: only for the tests
}
struct Pose { height: f64, ahead: f64, pitch: f64, yaw: f64 }                       // metres above the ground here, metres ahead, degrees
struct Eye { width: i32, height: i32 }
struct World {
    rounds: i64, unsure: bool,              // the last yardstick: how much work it was, and if it was not finished
    places: i32[2],                         // where the two pictures are in SEEN. There is a third place for the yardstick
    pose: Pose,                             // of the newest picture
    most_width: i32, most_height: i32, room: i32,      // the largest picture, and its pixels
    width: i32, height: i32, pixels: i32,   // of the picture that is worked out now
    exact: f64,                             // its height, if heights were not multiples of 8
    size: f64,                              // of a pixel, seen from the eye
    pipes: Pipes,
    up: Vec, side: Vec, ahead: Vec,         // where we stand on the ball
    ground: f64,                            // units above the smooth ball
    sun: Vec,
    turn: i32,                              // counts pictures, never goes back
    slot: i32,                              // which of the two pictures is written next
    eye: i64,                               // the camera of the newest picture of the new way
    check_at: i32,                          // whose turn it is to be looked at again
    most: i64,                              // nodes that fit into the memory
    scout_at: i32,                          // whose turn it is to look ahead
    sweep_at: i64,                          // whose turn it is to be forgotten
    least: f64,                             // logarithm (2) of the smallest distance that matters, metres
    zooms: f64,                             // so many doublings the eye went nearer or farther in a picture. Fades within half a second: until then the light still settles
    aim: phone::Aim,                        // what came of the newest camera
    told: bool,                             // the graphics chip knows what moved and changed with it
    lighting: f64[8]                        // work for the light that bounces, of the last eight pictures
}
// In rays: each one that bounces asks the sun, too, and a pixel that only asks what the ground remembers costs a fifth of a ray.
fn light_load(bounces: f64, warms: f64) -> f64 { return 128 * bounces + 0.2 * warms * world.pixels / 64; }
var world: World;
var eyes: Eye[64];                          // one for each new picture, round and round
let RING = 16;

struct Made { nodes: i64, used: i64, rounds: i64, ms: f64, seconds: f64, full: bool, missing: i64 }        // missing: detail that was still asked for at the end
struct Way { ms: f64, slow: f64, count: i64 }                                     // middle and the slowest of 20
struct Told { steps: f64, reads: f64, most: f64, sky: f64 }

let PATIENCE = "The phone gets this version ready for its graphics chip. Only the first start waits for that.";      // shown when it takes longer than a second

fn open(software: bool, tests: bool) -> bool {
    let up = unit(Vec { 0.3, 0.8, 0.52 });
    let side = unit(cross(Vec { 0, 0, 1 }, up));                                    // to the right
    let ahead = cross(up, side);
    world.up = up; world.side = side; world.ahead = ahead;
    world.sun = unit(up * 0.22 + side * 0.85 + ahead * 0.3);
    world.most_width = if software { 128 } else { 512 };
    world.most_height = if software { 280 } else { 1112 };
    world.room = world.most_width * world.most_height;
    world.places = [0, world.room];
    set_size(world.most_width);
    world.turn = 1;
    world.eye = RING;
    let n = world.room as i64;
    world.most = if software { 1048576 } else { 8388608 };                       // 128 MB: so much one memory may have on every chip with Vulkan
    phone::world(1); world.told = true; world.least = -12;
    let fine = phone::buffer(phone::NODES, world.most * 16, false) && phone::buffer(phone::SEEN, n * 24, false) && phone::buffer(phone::CONTROL, 1280, true)
        && phone::buffer(phone::WISHES, 1048576 * 16, false) && phone::buffer(phone::FAR, n * 12, false) && phone::buffer(phone::LOOK, n * 12, false)
        && phone::buffer(phone::BLOCKS, n * 4, false) && phone::buffer(phone::LARGE, 2097152 * 16, false) && phone::buffer(phone::LIST, n * 8 + n / 8, false)
        && phone::buffer(phone::TOLD, 16777216, true) && phone::buffer(phone::CAMERAS, 64 * 160, true)
        && phone::buffer(phone::PLACES, phone::place_size(), true) && phone::buffer(phone::PARTS, phone::parts_size(), true)
        && phone::buffer(phone::GLOW, if software { 1048576 } else { 4194304 }, false) && phone::buffer(phone::SPARE, world.most, false)
        && phone::pictures(world.most_width, world.most_height, if software { 240 } else { 960 }, if software { 520 } else { 2080 });
    guard fine else { return false; }
    // The first start after an update waits until the phone has translated these. So the kosmos and walk mode do not ask for what only the tests need.
    phone::pipes("move settle fill ray sun scout thick bounce warm make again sweep plan shade");
    if tests { phone::pipes("trace_zero trace_zero_tell ray_tell sun_tell scout_tell thick_tell compare peek"); }
    world.pipes = Pipes {
        move: phone::pipe("move"), settle: phone::pipe("settle"), fill: phone::pipe("fill"), ray: phone::pipe("ray"), sun: phone::pipe("sun"), scout: phone::pipe("scout"), thick: phone::pipe("thick"),
        bounce: phone::pipe("bounce"), warm: phone::pipe("warm"), make: phone::pipe("make"), again: phone::pipe("again"), sweep: phone::pipe("sweep"), plan: phone::pipe("plan"), shade: phone::pipe("shade"), .. };
    let p = world.pipes;
    var least = min(min(min(p.move, p.settle), min(p.fill, p.ray)), min(min(p.sun, p.scout), min(p.thick, p.bounce)));
    least = min(least, min(min(min(p.warm, p.make), min(p.again, p.sweep)), min(p.plan, p.shade)));
    if tests {
        world.pipes.zero = phone::pipe("trace_zero"); world.pipes.zero_tell = phone::pipe("trace_zero_tell"); world.pipes.ray_tell = phone::pipe("ray_tell"); world.pipes.sun_tell = phone::pipe("sun_tell");
        world.pipes.scout_tell = phone::pipe("scout_tell"); world.pipes.thick_tell = phone::pipe("thick_tell"); world.pipes.compare = phone::pipe("compare"); world.pipes.peek = phone::pipe("peek");
        let t = world.pipes;
        least = min(least, min(min(min(t.zero, t.zero_tell), min(t.ray_tell, t.sun_tell)), min(min(t.scout_tell, t.thick_tell), min(t.compare, t.peek))));
    }
    guard least >= 0 else { return false; }
    guard phone::begin() else { return false; }
    phone::open_picture();
    phone::fill(phone::LARGE, 0, 0); phone::fill(phone::NODES, 0, 0); phone::fill(phone::GLOW, 0, 0); phone::fill(phone::CONTROL, 0, 0);
    return phone::end();
}

// The picture may be worked out smaller than it could be. Its two sides are multiples of 8, and what it shows stays the same.
fn set_size(width: i32) {
    world.width = width;
    world.exact = width as f64 * world.most_height / world.most_width;
    world.height = (ceil(world.exact / 8) * 8) as! i32;
    world.pixels = world.width * world.height;
    world.size = 2 * tan(25.0 * PI / 180) / world.exact;
}

fn words(v: Vec) -> f64[3] { [v.x, v.y, v.z] }
// The next camera. `at`: metres from the middle of the planet, or, with `on`, metres * 2^deep from where the eye was.
fn set_eye(at: Vec, right: Vec, up: Vec, ahead: Vec, on: bool, deep: i32) {
    let before = next_eye();
    let now = world.eye as! i32;
    let s = phone::Stand { words(at), words(right), words(up), words(ahead), world.size, world.least, world.width, world.height };
    if on { phone::go(now, before as! i32, s, deep); } else { phone::stand(now, s); }
    see(before);
}
fn next_eye() -> i64 {                      // makes room for a new camera, and gives back the one before it
    let before = world.eye;
    world.eye = if before == 63 { RING } else { before + 1 };
    eyes[world.eye] = Eye { world.width, world.height };
    return before;
}
fn see(before: i64) {
    let near = world.aim.near;
    phone::aim(world.eye as! i32, before as! i32, world.aim);
    let went = min(abs(near - world.aim.near), 0.07);
    world.zooms = if went > world.zooms * 0.97 { went } else { world.zooms * 0.97 };
    world.told = world.aim.moved == 0 && world.aim.changed == 0;
    drift_x = follow(drift_x, world.aim.turned[0]); drift_y = follow(drift_y, world.aim.turned[1]);
}
fn follow(old: f64, new: f64) -> f64 { let v = old + (new - old) * 0.4; return if v == v { v } else { 0.0 }; }          // the very first camera has no size: not a number
var drift_x: f64 = 0; var drift_y: f64 = 0;              // so many pixels a picture the view turns right and down, smoothed

// The next camera, somewhere near the place where the tests and the walk begin.
fn go_to(pose: Pose) {
    world.pose = pose;
    let a = pose.pitch * PI / 180;
    let y = pose.yaw * PI / 180;
    let forward = world.ahead * cos(y) + world.side * sin(y);
    let right = world.side * cos(y) - world.ahead * sin(y);
    let z = forward * cos(a) + world.up * sin(a);
    set_eye(world.up * (RADIUS + world.ground / UNIT + pose.height) + world.ahead * pose.ahead, right, cross(right, z), z, false, 0);
}

// Where to look ahead: beside the edge that the eye turns to, so far that a place is seen about 16 times before it comes into the picture.
// The faster it turns, the more groups of 64 rays are needed: 48 when a 32nd of the width goes by with each picture. `most`: groups that there is time for.
struct Lead { x: i32 = 0, y: i32 = 0, groups_x: i32 = 0, groups_y: i32 = 0 }
let SEEN_AHEAD = 16.0;
fn lead(most: i32) -> Lead {
    if most <= 0 { return Lead { .. }; }
    var out = Lead { .. };
    let w = world.width as f64; let h = world.height as f64;
    let fast = max(abs(drift_x), abs(drift_y));
    var x = 0.0; var y = 0.0;
    if fast >= 0.2 {
        x = clamp(SEEN_AHEAD * drift_x, -1.5 * w, 1.5 * w); y = clamp(SEEN_AHEAD * drift_y, -1.5 * w, 1.5 * w);
        if abs(drift_x) >= 0.1 { let far = max(abs(x), 0.5 * w); x = if x < 0 { -far } else { far }; } else { x = 0; }
        if abs(drift_y) >= 0.1 { let far = max(abs(y), 0.5 * w); y = if y < 0 { -far } else { far }; } else { y = 0; }
        out.groups_x = ceil((groups_of(h) + HORIZON) * min(abs(drift_x) / (w / 32), 1.25)) as i64 as! i32; out.groups_y = ceil(groups_of(w) * min(abs(drift_y) / (w / 32), 1.25)) as i64 as! i32;
        if x == 0 { out.groups_x = 0; } if y == 0 { out.groups_y = 0; }
    } else {                                 // it stands still: all around, in turn, for the moment when it begins to turn
        let side = world.turn / 2 % 5;
        if side < 4 { x = if side % 2 == 0 { 0.5 * w } else { -0.5 * w }; out.groups_x = 4; } else { y = if world.turn % 2 == 0 { 0.5 * w } else { -0.5 * w }; out.groups_y = 4; }
    }
    if out.groups_x + out.groups_y > most {
        let part = most as f64 / (out.groups_x + out.groups_y);
        out.groups_x = (out.groups_x * part) as i64 as! i32; out.groups_y = (out.groups_y * part) as i64 as! i32;
    }
    out.x = x as i64 as! i32; out.y = y as i64 as! i32;
    return out;
}
let HORIZON = 8;                            // groups that look only at the horizon
fn groups_of(edge: f64) -> f64 { ceil(edge / 32) + ceil(edge / 64) + ceil(edge / 128) }

fn find_ground() -> bool {
    let up = words(world.up);
    var raw: f64[>..] = [];
    for i in WAY { let at = words(world.up * RADIUS + world.ahead * (WAY_STEP * i)); raw.push(phone::ground_at(at, up) * UNIT); }
    world.ground = raw[0];
    way.clear();
    for i in WAY {                          // the head of a walking person moves smoothly over the stones: the middle of two metres
        var sum = 0.0;
        var many = 0.0;
        for j in max(i - 8, 0)..min(i + 9, WAY) { sum += raw[j]; many += 1; }
        way.push(max(sum / many, raw[i] - 0.5 * UNIT));
    }
    return true;
}
let WAY = 640; let WAY_STEP = 0.125;        // 80 m ahead, a height every 12.5 cm
var way: f64[>..];
// Walking: the eye is this high above the ground wherever it is. metres.
fn on_foot(height: f64, ahead: f64, pitch: f64, yaw: f64) -> Pose {
    let x = clamp(ahead / WAY_STEP, 0, WAY - 1.001);
    let i = x as i64;
    let h = way[i] + (way[i + 1] - way[i]) * (x - i);
    return Pose { height + (h - world.ground) / UNIT, ahead, pitch, yaw };
}
extern fn float_of(w: u32) -> f64 = "k_float";

// The ways to move in the whole pictures, after t seconds. 3 to 5: straight ahead: a slow walk, a jog and a sprint in walk mode. 6: it stands still.
fn moving(way: i64, t: f64) -> Pose {
    if way == 0 { return on_foot(1.7, 0.5 + 0.5 * sin(t * 0.9), -6 + 4 * sin(t * 0.37), 20 * sin(t * 0.5)); }
    if way == 1 { let x = (t * 0.75) % 2; return on_foot(1.7, 0, -6, 120 * (if x < 1 { x } else { 2 - x })); }
    if way == 2 { return on_foot(1.7, 5 * t, -6 + 3 * sin(t * 0.8), 8 * sin(t * 0.6)); }
    let speeds: f64[4] = [0.9, 2.5, 8, 0];
    return on_foot(1.7, speeds[clamp(way - 3, 0, 3)] * t, -6, 0);
}

fn push(now: i64, before: i64) -> phone::Push {
    return phone::Push { now: now as! i32, before: before as! i32, width: world.width, height: world.height, at_now: world.places[world.slot], at_before: world.places[1 - world.slot], turn: world.turn, a: world.sun.x as f32, b: world.sun.y as f32, c: world.sun.z as f32,
        was_width: eyes[before].width, was_height: eyes[before].height, room: world.room, wishes: 1048576, most: world.room, .. };
}
fn next() { world.slot = 1 - world.slot; world.turn += 1; }

fn all(pipe: i32, p: const phone::Push&) { phone::run(pipe, p, world.width / 8, world.height / 8); }

// ── The new way ─────────────────────────────────────────────────────────────────────────

// How many rays a picture gets: of the pixels that are new, that are only nearly right, and that are looked at again in turn, each of 65536.
struct Share { holes: i32 = 65536, poor: i32 = 65536, check: i32 = 0, room: i32 = 0, wishes: i32 = 1048576, fine: f64 = 1, all: bool = false, scouts: i32 = 0, bounces: i32 = 16, warms: i32 = 2, steps: f64 = 1, half: bool = false }      // steps: 120ths of a second since the picture before. scouts: at most so many groups of 64 rays look ahead. bounces: groups of 64 rays that look for light from the stone around. warms: so many of 64 pixels ask what those found. all: for making the tree. room 0: as many as there are pixels. wishes: nodes to make. fine: the largest voxel, in pixels
let FILL_AT = 1216;                         // where fill_x is in CONTROL
let PARTS = 7;                              // what `picture` measures: changes of the stone, move, settle, rays, light, make, colour
// ms of a finished picture, `i`: the how manieth of one go. In the order of docs/04: move, settle, rays, light, make (with changes), colour, and on the screen: enlarge.
fn times(i: i64, screen: bool) -> f64[7] {
    var out: f64[7] = [0; 7];
    let from = i * (PARTS + 1);
    for j in 6 { out[j] = phone::ms((from + j + 1) as! i32); }
    out[4] += phone::ms(from as! i32);
    if screen { out[6] = phone::ms((from + 7) as! i32); }
    return out;
}

fn before_eye() -> i64 { if world.eye == RING { 63 } else { world.eye - 1 } }

// When windows moved or a hand changed something: the roots are made again, and below them everything that the change touches, level by level.
fn catch_up(p: const phone::Push&) {
    if world.told { return; }
    var m = p;
    m.reach = 1; m.flags = 2 + 256; m.lead_x = for_changes(p);
    phone::run(world.pipes.plan, m, 1, 1); phone::then();
    let levels = if world.aim.changed > 0 { 17 } else { 1 };
    for i in levels {
        phone::run_counted(world.pipes.again, m, phone::CONTROL, 144); phone::then();
        if i + 1 < levels { m.flags = 128; phone::run(world.pipes.plan, m, 1, 1); phone::then(); }
        m.flags = 0;
    }
    phone::aim_done();
    world.told = true;
}

// So many nodes may be made again in one picture. A stroke with a large brush touches a hundred thousand: that would take the phone the time of five pictures. A quarter of the
// picture's nodes stays for new stone: plan.comp.
fn for_changes(p: const phone::Push&) -> i32 { return clamp(p.wishes - p.wishes / 4, 256, 16384) as! i32; }

// Some nodes in turn: what nobody has looked at for a while is forgotten. The fuller the memory, the shorter the while: 13 seconds when half of it is used, 3 when it is nearly full.
fn forget_old(p: const phone::Push&) {
    let used = part_used();
    var m = p;
    let many: i32 = if used < 0.5 { 16384 } else { 65536 };
    let top = max(phone::word(phone::CONTROL, 0) as i64, 64);
    if world.sweep_at >= top { world.sweep_at = 0; }
    m.lead_x = world.sweep_at as! i32; m.lead_y = many;
    m.scouts_x = if used < 0.5 { 64 } else { clamp(48 - (used - 0.5) * 110, 11, 48) as i64 as! i32 };
    phone::run(world.pipes.sweep, m, many / 64, 1); phone::then();
    world.sweep_at += many;
}
fn part_used() -> f64 { phone::word(phone::CONTROL, 20) as f64 / world.most }

// The next picture from the newest one, seen from here. `fresh`: there is no picture before. `tell`: counts steps.
fn picture(share: Share, fresh: bool, tell: bool) {
    var p = push(world.eye, before_eye());
    let q = world.pipes;
    p.holes = share.holes; p.poor = share.poor; p.check = share.check; p.check_at = world.check_at; p.wishes = share.wishes; p.fine = share.fine as f32;
    p.room = if share.room > 0 { share.room } else { 2 * world.room };
    p.shift_x = world.aim.shift[0]; p.shift_y = world.aim.shift[1];
    p.flags = (if fresh { 8 + 16 } else { 8 }) + (if share.all { 64 } else { 0 }) + (if share.half { 512 } else { 0 }) + (if world.zooms > 0.005 { 1024 } else { 0 });
    phone::stamp();
    catch_up(p);
    phone::stamp();
    phone::fill(phone::BLOCKS, 0x7fffffff, world.pixels); phone::then();
    var b = p;
    b.lead_x = for_changes(p);
    b.reach = share.steps as f32;            // for how far the eye opens or closes: that takes as long on a slow phone
    phone::run(q.plan, b, 1, 1);
    if !fresh { phone::run(q.move, p, (p.was_width + 7) / 8, (p.was_height + 7) / 8); }
    phone::then(); phone::stamp();
    all(q.settle, p); phone::then(); phone::stamp();
    // Looking ahead comes first, and so its wishes for new stone do, too: what is outside now will be on the screen for a whole width, what is on it now only for the rest of the way.
    let ahead = lead(share.scouts);
    if ahead.groups_x + ahead.groups_y > 0 {
        var s = p;
        s.lead_x = ahead.x; s.lead_y = ahead.y; s.scouts_x = ahead.groups_x; s.scout_at = world.scout_at;
        phone::run(if tell { q.scout_tell } else { q.scout }, s, ahead.groups_x + ahead.groups_y, 1);
        world.scout_at = (world.scout_at + ahead.groups_x + ahead.groups_y) & 1048575;
    }
    phone::run_counted(if tell { q.thick_tell } else { q.thick }, p, phone::CONTROL, 96); phone::then();
    phone::run_counted(if tell { q.ray_tell } else { q.ray }, p, phone::CONTROL, 32); phone::then();
    phone::run_counted(q.fill, p, phone::CONTROL, FILL_AT); phone::then(); phone::stamp();
    phone::run_counted(if tell { q.sun_tell } else { q.sun }, p, phone::CONTROL, 48); phone::then();
    if share.bounces > 0 {
        phone::run(q.bounce, p, share.bounces, 1); phone::then();
    }
    if share.warms > 0 {
        var w = p;
        w.scouts_x = share.warms;
        phone::run(q.warm, w, (world.pixels / 64 * share.warms + 63) / 64, 1); phone::then();
    }
    world.lighting[(world.turn & 7) as i64] = light_load(share.bounces, share.warms);
    phone::stamp();
    var m = p;
    m.reach = 1; m.flags = 4 + 128;
    phone::run(q.plan, m, 1, 1); phone::then();
    phone::run_counted(q.make, m, phone::CONTROL, 16); phone::then();
    m.flags = 2048;
    phone::run_counted(q.again, m, phone::CONTROL, 144); phone::then();          // after `make`: it moves nodes, and `make` knows them by their old place
    m.flags = 0;
    forget_old(m);
    phone::stamp();
    if !share.all { all(q.shade, p); phone::then(); }
    phone::stamp();
    world.check_at = (world.check_at + share.check) & 65535;
    next();
}
struct Count { rays: i64 = 0, suns: i64 = 0, holes: i64 = 0, poor: i64 = 0, cracks: i64 = 0, checks: i64 = 0, wishes: i64 = 0, missing: i64 = 0, load: i64 = 0, lent: i64 = 0, scouts: i64 = 0, unready: i64 = 0, live: i64 = 0, fills: i64 = 0, again: i64 = 0 }
// pixels of one picture; wishes: nodes; missing: rays that met missing detail; load: work for rays; lent: pixels with the light of a neighbour; scouts: rays that looked ahead; unready: how many of them met missing detail; live: nodes in use; again: nodes that a hand has changed, made again
fn add(c: Count&, d: Count) { c.rays += d.rays; c.suns += d.suns; c.holes += d.holes; c.poor += d.poor; c.cracks += d.cracks; c.checks += d.checks; c.wishes += d.wishes; c.missing += d.missing; c.load += d.load; c.lent += d.lent; c.scouts += d.scouts; c.unready += d.unready; c.live = d.live; c.fills += d.fills; c.again += d.again; }
fn count_of(turn: i32) -> Count {           // of a finished picture, at most seven ago
    let at = 512 + (turn & 7) as i64 * 16;
    let w = phone::TOLD;
    return Count { phone::word(w, at), phone::word(w, at + 1), phone::word(w, at + 2), phone::word(w, at + 3), phone::word(w, at + 4), phone::word(w, at + 5), phone::word(w, at + 6), phone::word(w, at + 7), phone::word(w, at + 8) + world.lighting[(turn & 7) as i64] as i64, phone::word(w, at + 9), phone::word(w, at + 10), phone::word(w, at + 11), phone::word(w, at + 12), phone::word(w, at + 15), phone::word(w, 640 + (turn & 7) as i64) };
}
// ── Making the tree ─────────────────────────────────────────────────────────────────────

fn start_tree() {
    phone::fill(phone::NODES, 0, 0); phone::then();
    var p = push(world.eye, world.eye);
    p.flags = 1;
    phone::run(world.pipes.plan, p, 1, 1); phone::then();
}

// Looks along the way of a view until next to no detail is missing. Each round sends rays only where the last one found something missing.
// `most`: seconds after which it stops, even if something is missing.
fn build(v: const View&, stops: i64, most: f64) -> Made {
    var places: Pose[>..] = [];
    for e in stops { places.push(pose_of(v, if stops > 1 { e * POSES / (stops - 1) } else { 0 })); }
    return build_at(places[..], most, 1);
}
fn build_at(places: const Pose[:], most: f64, fine: f64) -> Made {
    var made = Made { 0, 0, 0, 0, 0, false, 0 };
    // A chip that works on one thing for seconds is stopped by the phone. So the rounds of one go become fewer when they become slow.
    var many = 4;
    let start = phone::now();
    var new_tree = true;
    for place in places {
        if new_tree { phone::new_tree(); }
        go_to(place);
        var fresh = true;                   // the first round, and the last one: only when no ray from zero misses anything, all of it is there
        for round in 200 {
            if phone::stopped() { return made; }
            if phone::now() - start > most { break; }
            if !phone::begin() { return made; }
            if new_tree { start_tree(); }
            new_tree = false;
            let from = phone::now();
            let rounds = if fresh { 1 } else { many };
            for r in rounds { if r > 0 || !fresh { go_to(place); } picture(Share { all: true, fine: fine, .. }, fresh, false); }
            if !phone::end() { return made; }
            if !fresh { many = clamp((0.15 * rounds / max(phone::now() - from, 0.0001)) as i64, 1, 8); }
            for r in rounds { made.ms += times(r, false)[4]; }
            made.rounds += rounds;
            made.missing = count_of(world.turn - 1).missing;
            if made.missing <= few() && fresh { break; }
            fresh = made.missing <= few();
        }
    }
    made.nodes = phone::word(phone::CONTROL, 16);
    made.used = phone::word(phone::CONTROL, 20);
    made.full = phone::word(phone::CONTROL, 2) != 0;
    made.seconds = phone::now() - start;
    return made;
}
fn few() -> i64 { world.pixels / 2000 }        // so little may be missing: at the end only some rays that graze the ground ask for one cell after the other
fn pose_of(v: const View&, i: f64) -> Pose { Pose { v.height, v.speed / 120 * i, v.pitch, v.turn / 120 * i } }

// ── The first way ───────────────────────────────────────────────────────────────────────

fn forth_and_back(k: i64) -> i64 { let n = POSES as i64; let i = k % (2 * n); return if i <= n { i } else { 2 * n - i }; }

// Puts one picture on the list of work where every ray starts at the eye. The way of 0.1.0. (0.1.1 started them where the last picture saw something. It was hardly faster, and
// since 0.2.0 it is gone.) `tell`: counts steps.
fn old_picture(tell: bool) {
    let p = push(world.eye, world.eye);
    let q = world.pipes;
    catch_up(p);
    var b = p;
    b.flags = 8;
    phone::run(q.plan, b, 1, 1); phone::then();
    all(if tell { q.zero_tell } else { q.zero }, p); phone::then();
    next();
}

// Many pictures one after the other, as fast as the chip can.
fn try(v: const View&, seconds: f64) -> Way {
    var k = 0;
    var times: f64[>..] = [];
    let start = phone::now();
    var many = 1;
    while phone::now() - start < seconds || times.len < 3 {
        if phone::stopped() || !phone::begin() { break; }
        let from = phone::now();
        phone::stamp();
        for i in many { go_to(pose_of(v, forth_and_back(k + 1))); old_picture(false); phone::stamp(); k += 1; }
        if !phone::end() { break; }
        let whole = (phone::now() - from) * 1000 / many;
        if times.len > 0 || many > 1 || whole > 20 {                               // the very first one only tells how many fit into a go
            if phone::gpu_clock() { for i: i32 in 0..(many as! i32) { times.push(phone::ms(i)); } } else { times.push(whole); }
        }
        many = clamp((30 / max(whole, 0.1)) as i64, 1, 40);
    }
    return Way { numbers::middle(times), numbers::at_share(times, 0.95), times.len };
}

// The new way, all parts, at the full size and without anything that saves time: `ms` is the middle of each part, in the order of `times`, then the whole
// picture, then the slowest of 20. rays, suns: per cent of the pixels.
struct New { ms: f64[8], rays: f64, suns: f64, count: i64 }
fn try_new(v: const View&, seconds: f64) -> New {
    var out = New { [0; 8], 0, 0, 0 };
    var parts: f64[>..] = [];                // PARTS for each picture
    var sums: f64[>..] = [];
    let start = phone::now();
    var k = 0;
    go_to(pose_of(v, 0));
    if phone::begin() { picture(Share { .. }, true, false); phone::end(); }
    while (phone::now() - start < seconds || k < 24) && !phone::stopped() {
        if !phone::begin() { break; }
        for i in 7 { k += 1; go_to(pose_of(v, forth_and_back(k))); picture(Share { check: 1024, .. }, false, false); }
        if !phone::end() { break; }
        if k < 8 { continue; }              // the first ones still get used to it
        for i in 7 {
            var sum = 0.0;
            let ms = times(i, false);
            for j in 6 { parts.push(ms[j]); sum += ms[j]; }
            sums.push(sum);
            let c = count_of(world.turn - 1 - i as! i32);
            out.rays += c.rays; out.suns += c.suns;
        }
    }
    for j in 6 { out.ms[j] = numbers::middle(numbers::every(parts, 6, j)); }
    out.ms[6] = numbers::middle(sums); out.ms[7] = numbers::at_share(sums, 0.95);
    out.count = sums.len;
    let n = max(sums.len, 1) * world.pixels / 100.0;
    out.rays /= n; out.suns /= n;
    return out;
}

// How many steps?
fn tell(v: const View&) -> Told {
    forget();
    go_to(pose_of(v, 0));
    if phone::begin() { old_picture(true); phone::end(); }
    let n = world.pixels as f64;
    return Told { phone::word(phone::TOLD, 0) / n, phone::word(phone::TOLD, 1) / n, phone::word(phone::TOLD, 4), 100 - 100 * phone::word(phone::TOLD, 2) / n };
}
fn forget() { for i: i64 in 0..64 { phone::set_word(phone::TOLD, i, 0); } }

// ── Is it the right picture? ────────────────────────────────────────────────────────────

// In 0.1.0 the stone was not made on the real phone, and the report praised the speed of an empty picture. So every view is now compared with
// what the same view counts on another graphics chip (lavapipe, tests/run.py), in the small size and in the size of the phone.
fn right(view: i64, software: bool) -> Right {
    let small: Right[4] = [Right { 13.0, 0 }, Right { 76.3, 31.4 }, Right { 60.4, 36.6 }, Right { 76.3, 31.4 }];
    let large: Right[4] = [Right { 16.1, 0 }, Right { 89.8, 31.7 }, Right { 72.5, 36.9 }, Right { 89.8, 31.7 }];
    return if software { small[view] } else { large[view] };
}
fn is_right(zero: Told, r: Right) -> bool { abs(zero.steps - r.steps) <= 0.1 * r.steps && abs(zero.sky - r.sky) <= 3 }

// The newest picture of the new way against the same view where every pixel gets its own ray from zero. All in per cent of the pixels.
// shape, light: wrong here. far_shape, far_light: wrong here and in the eight pixels around, so not only an edge that is off by one. grey: how much brighter or
// darker in the middle, of 255. guess: no ray was here yet. sky. later: known to be only nearly right. other: the yardstick itself against trace.comp.
// seen: a person would see that it is wrong: more than 12 of 255 brighter or darker than the right picture here and beside here. Of that: seen_light: light or shadow is
// wrong. seen_coarse: the stone is not fine yet. blotch: patches of 8 x 8 pixels that are more than 8 of 255 too bright or too dark, per cent of all patches. even: the same
// in the light of Stage 0, where shadows were gray: only this one can be compared with the numbers before 0.2.0. small, small_even: both with patches of 4 x 4 pixels: the soft
// spots that the owner saw while walking in 0.1.6 were too small for the large ones.
struct Match { shape: f64, light: f64, far_shape: f64, far_light: f64, grey: f64, guess: f64, sky: f64, later: f64, other: f64, seen: f64, seen_light: f64, seen_coarse: f64, blotch: f64, even: f64, small: f64, small_even: f64 }
// `anew`: the stone for the yardstick is made anew, in `most` seconds at the longest. So there is always room for it, however full the memory was, and no mistake in the old stone can hide.
fn compared(fine: f64, anew: bool, most: f64) -> Match {
    forget();
    let nothing = Match { 100, 100, 100, 100, 255, 100, 0, 100, 100, 100, 0, 0, 100, 100, 100, 100 };
    let places = world.places; let slot = world.slot;
    let newest = places[1 - slot];          // the newest picture stays where it is
    world.unsure = false;
    if anew {
        world.places = [places[slot], 2 * world.room];                          // a third place, because making the stone takes two
        let here = [world.pose];
        let made = build_at(here[..], most, fine);
        world.unsure = made.full || made.missing > few();
        world.rounds = made.rounds;
    } else {
        for round in 80 {                   // until the tree is complete for this view: each round makes one level
            if !phone::begin() { return nothing; }
            picture(Share { fine: fine, all: true, .. }, true, false);
            world.slot = slot;
            if !phone::end() { return nothing; }
            if count_of(world.turn - 1).missing <= few() / 4 { break; }
        }
        world.slot = 1 - slot;
    }
    if phone::stopped() { world.places = places; return nothing; }
    if !phone::begin() { return nothing; }
    var p = push(world.eye, world.eye); p.fine = fine as f32;
    p.at_now = world.places[1 - world.slot]; p.at_before = newest;               // at_now: the yardstick
    p.flags = 128;
    all(world.pipes.zero, p); phone::then();
    p.flags = 32;
    all(world.pipes.compare, p); phone::then();
    var c = p;
    c.at_now = newest; c.at_before = p.at_now; c.flags = 0;
    all(world.pipes.compare, c); phone::then();
    if !phone::end() { return nothing; }
    world.places = places; world.slot = slot;
    let n = world.pixels / 100.0;
    let w = phone::TOLD;
    return Match { phone::word(w, 16) / n, phone::word(w, 17) / n, phone::word(w, 18) / n, phone::word(w, 19) / n, phone::word(w, 20) / n / 100, phone::word(w, 21) / n, phone::word(w, 22) / n,
                   phone::word(w, 23) / n, phone::word(w, 24) / n, phone::word(w, 25) / n, phone::word(w, 27) / n, phone::word(w, 28) / n, phone::word(w, 30) * 64 / n, phone::word(w, 31) * 64 / n, phone::word(w, 32) * 16 / n, phone::word(w, 33) * 16 / n };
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
    out.append("  counters"); for i in 6 { put_words(out, phone::CONTROL, i * 4); } out.push('\n');
    guard phone::begin() else { return; }
    let p = push(0, 0);
    phone::run(world.pipes.peek, p, 1, 1);
    guard phone::end() else { return; }
    var lines = 0;
    for i in 65 {
        if i > 0 && phone::word(phone::TOLD, 34 + i * 4) == 0 { continue; }
        if lines == 6 { break; }
        lines += 1;
        out.append(str("  node ", if i == 0 { 0 } else { 63 + i }, ":")); put_words(out, phone::TOLD, 32 + i * 4); out.push('\n');
    }
    out.append("  wish 0:"); put_words(out, phone::TOLD, 292); out.push('\n');
}
