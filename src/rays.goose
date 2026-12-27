// Stage 0: rays through a real tree of voxels: a bare ball of stone, 1900 km wide, with relief at every size.
// The tree is not stored anywhere. Rays ask for detail that is missing, the graphics chip makes it, and that goes on until nothing is missing.
// The new way to make a picture keeps what the last one saw and sends rays only where something is new (docs/04-KEEPING-120.md). Two old ways stay as a yardstick.
import std;
import math;
import phone;
import numbers;
namespace rays;

let UNIT = 2048.0;                          // units in one metre: half a millimetre is the smallest cell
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
    zero: i32, zero_ask: i32, zero_tell: i32, last: i32, last_tell: i32, carry: i32,
    move: i32, settle: i32, fill: i32, ray: i32, ray_tell: i32, ray_all: i32, sun: i32, sun_tell: i32, sun_all: i32, scout: i32, scout_tell: i32, thick: i32, thick_tell: i32, make: i32, plan: i32, shade: i32, compare: i32, peek: i32, tops: i32, far: i32, sweep1: i32, sweep2: i32, edit: i32, remake: i32, bounce: i32, proof: i32
}
struct Pose { height: f64, ahead: f64, pitch: f64, yaw: f64 }                       // metres above the ground here, metres ahead, degrees
struct Eye { right: Vec, up: Vec, ahead: Vec, size: f64, width: i32, height: i32 }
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
    sun: Vec, sun_size: f64,                // where it is, and its radius / its distance
    turn: i32,                              // counts pictures, never goes back
    slot: i32,                              // which of the two pictures is written next
    eye: i64,                               // the camera of the newest picture of the new way
    check_at: i32,                          // whose turn it is to be looked at again
    most: i64,                              // nodes that fit into the memory
    scout_at: i32                           // whose turn it is to look ahead
}
var world: World;
var star: Vec; var star_size: f64 = 0;      // the sun, seen from the eye. That of `world` is the same for all of the moon
var eyes: Eye[64];                          // 0 to 8: the poses of a view. From 16 on: one for each new picture, round and round
let RING = 16;

struct Made { nodes: i64, used: i64, rounds: i64, ms: f64, seconds: f64, full: bool, missing: i64 }        // missing: detail that was still asked for at the end
struct Way { ms: f64, slow: f64, count: i64 }                                     // middle and the slowest of 20
struct Told { steps: f64, reads: f64, most: f64, sky: f64, wrong: f64, zero: f64 }

var roomy: bool = false;                    // for a test: as much memory as on the phone
fn open(software: bool) -> bool {
    let up = unit(Vec { 0.3, 0.8, 0.52 });
    let side = unit(cross(Vec { 0, 0, 1 }, up));                                    // to the right
    let ahead = cross(up, side);
    world.up = up; world.side = side; world.ahead = ahead;
    world.sun = unit(up * 0.22 + side * 0.85 + ahead * 0.3); world.sun_size = 0.00465; star = world.sun; star_size = world.sun_size;
    world.most_width = if software { 128 } else { 512 };
    world.most_height = if software { 280 } else { 1112 };
    world.room = world.most_width * world.most_height;
    world.places = [0, world.room];
    set_size(world.most_width);
    world.turn = 1;
    world.eye = RING;
    let n = world.room as i64;
    world.most = if software && !roomy { 1048576 } else { 8388608 };                       // 128 MB: so much one memory may have on every chip with Vulkan
    let fine = phone::buffer(phone::NODES, world.most * 16, false) && phone::buffer(phone::SEEN, n * 24, false) && phone::buffer(phone::CONTROL, 256, true)
        && phone::buffer(phone::WISHES, 1048576 * 16, false) && phone::buffer(phone::FAR, n * 12, false) && phone::buffer(phone::LOOK, n * 12, false)
        && phone::buffer(phone::BLOCKS, n * 4, false) && phone::buffer(phone::LARGE, 2097152 * 16, false) && phone::buffer(phone::LIST, n * 12 + n / 4, false)
        && phone::buffer(phone::TOLD, 16777216, true) && phone::buffer(phone::CAMERAS, 64 * 224, true)
        && phone::buffer(phone::DEEP, 1429504, true) && phone::buffer(phone::SHAPES, 16 * 4096 * 64, true) && phone::buffer(phone::TOPS, 64 * 96 * 4 + 256, false) && phone::buffer(phone::OWNER, world.most + 65536 * 4, false)
        && phone::buffer(phone::GLOW, (if software { 131072 } else { 524288 }) * 16, false) && phone::buffer(phone::WARM, n / 64 * 3 * 16, false) && phone::deep_open()
        && phone::pictures(world.most_width, world.most_height, if software { 240 } else { 960 }, if software { 520 } else { 2080 });
    guard fine else { return false; }
    phone::pipes_together();
    world.pipes = Pipes {
        zero: phone::pipe("trace_zero"), zero_ask: phone::pipe("trace_zero_ask"), zero_tell: phone::pipe("trace_zero_tell"),
        last: phone::pipe("trace_last"), last_tell: phone::pipe("trace_last_tell"), carry: phone::pipe("carry"),
        move: phone::pipe("move"), settle: phone::pipe("settle"), fill: phone::pipe("fill"), ray: phone::pipe("ray"), ray_tell: phone::pipe("ray_tell"), ray_all: phone::pipe("ray_all"), sun: phone::pipe("sun"), sun_tell: phone::pipe("sun_tell"), sun_all: phone::pipe("sun_all"), scout: phone::pipe("scout"), scout_tell: phone::pipe("scout_tell"), thick: phone::pipe("thick"), thick_tell: phone::pipe("thick_tell"),
        make: phone::pipe("make"), plan: phone::pipe("plan"), shade: phone::pipe("shade"), compare: phone::pipe("compare"), peek: phone::pipe("peek"), tops: phone::pipe("tops"), far: phone::pipe("far"), sweep1: phone::pipe("sweep1"), sweep2: phone::pipe("sweep2"), edit: phone::pipe("edit"), remake: phone::pipe("remake"), bounce: phone::pipe("bounce"), proof: phone::pipe("proof") };
    let p = world.pipes;
    guard min(min(p.tops, p.compare), min(min(p.ray_tell, p.sun_tell), min(min(min(p.settle, p.fill), p.shade), min(p.scout_tell, min(p.bounce, p.far))))) >= 0 else { return false; }
    guard phone::pipes_ready() else { return false; }
    guard phone::begin() else { return false; }
    phone::open_picture();
    phone::fill(phone::LARGE, 0, 0); phone::fill(phone::NODES, 0, 0); phone::fill(phone::OWNER, 0, 0); phone::fill(phone::GLOW, 0, 0); phone::fill(phone::WARM, 0, 0);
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

fn small(v: Vec, w: f64) -> f32[4] { [v.x as f32, v.y as f32, v.z as f32, w as f32] }

// Puts the eye somewhere.
fn look(index: i64, pose: Pose) {
    let a = pose.pitch * PI / 180;
    let y = pose.yaw * PI / 180;
    let forward = world.ahead * cos(y) + world.side * sin(y);
    let right = world.side * cos(y) - world.ahead * sin(y);
    let z = forward * cos(a) + world.up * sin(a);
    let at = world.up * (RADIUS + world.ground + pose.height * UNIT) + world.ahead * (pose.ahead * UNIT);
    phone::eye_units(at.x, at.y, at.z);
    put_eye(index, right, z);
}
// The camera is where the eye is now (native/deep.cpp).
fn put_eye(index: i64, right: Vec, ahead: Vec) {
    phone::eye_put(index as! i32);
    if phone::meets() && edited < 0 { edited = phone::strokes(); }                 // zoomed in: old strokes are large enough now to be seen. The tree gets them as if they were new
    eyes[index] = Eye { right, cross(right, ahead), ahead, world.size, world.width, world.height };
    aim(index, index);
}

// How a point of one picture gets to its place in the next one: worked out here once, with many digits, instead of for every pixel.
fn aim(now: i64, before: i64) {
    let a = eyes[before]; let b = eyes[now];
    let i = now as! i32; let j = before as! i32;
    var c = phone::Camera { small(b.right, phone::eye_info(i, 13)), small(b.up, 0), small(b.ahead, b.size), .. };
    let gone = Vec { phone::eye_gone(i, j, 0), phone::eye_gone(i, j, 1), phone::eye_gone(i, j, 2) };
    let k = phone::eye_gone(i, j, 3);       // everything may have become larger or smaller
    c.more = small(gone, k);
    c.info = [phone::eye_info(i, 0) as i64 as! i32, phone::eye_info(i, 1) as i64 as! i32, phone::eye_info(i, 10) as i64 as! i32, phone::eye_info(i, 11) as i64 as! i32];
    let ball = Vec { phone::eye_info(i, 4), phone::eye_info(i, 5), phone::eye_info(i, 6) };
    c.ball = small(ball, if dot(ball, ball) > 2400.0 * 2400 { 0.0 } else { phone::eye_info(i, 14) });
    c.star = small(star, star_size);
    if edited >= 0 && edited < phone::strokes() && edit_most > 0 { c.edit = [phone::changed(edited, 5) as f32, phone::changed(edited, 6) as f32, phone::changed(edited, 7) as f32, phone::changed(edited, 8) as f32]; }
    var new_light: f32[4] = [0; 4];
    if worked >= 0 { new_light = [phone::changed(worked, 5) as f32, phone::changed(worked, 6) as f32, phone::changed(worked, 7) as f32, phone::changed(worked, 8) as f32]; }
    c.up[3] = new_light[3];
    let x = b.right / b.size + b.ahead * (b.width / 2.0); let y = b.ahead * (b.height / 2.0) - b.up / b.size;
    let from_x = a.right * (a.size * k); let from_y = a.up * (-a.size * k);
    let from = a.ahead * k - from_x * (a.width / 2.0) - from_y * (a.height / 2.0);
    c.move[0] = small(Vec { dot(x, from_x), dot(x, from_y), dot(x, from) }, dot(x, gone));
    c.move[1] = small(Vec { dot(y, from_x), dot(y, from_y), dot(y, from) }, dot(y, gone));
    c.move[2] = small(Vec { dot(b.ahead, from_x), dot(b.ahead, from_y), dot(b.ahead, from) }, dot(b.ahead, gone));
    let old_x = a.right / a.size + a.ahead * (a.width / 2.0); let old_y = a.ahead * (a.height / 2.0) - a.up / a.size;
    let to_x = b.right * b.size; let to_y = b.up * -b.size;
    let to = b.ahead - to_x * (b.width / 2.0) - to_y * (b.height / 2.0);
    c.back[0] = small(Vec { dot(old_x, to_x), dot(old_x, to_y), dot(old_x, to) }, new_light[0]);
    c.back[1] = small(Vec { dot(old_y, to_x), dot(old_y, to_y), dot(old_y, to) }, new_light[1]);
    c.back[2] = small(Vec { dot(a.ahead, to_x), dot(a.ahead, to_y), dot(a.ahead, to) }, new_light[2]);
    phone::camera(i, c);
    let deep = max(dot(a.ahead, b.ahead), 0.1);
    shift_x = clamp(floor(dot(old_x, b.ahead) / deep - a.width / 2.0 + 0.5) as i64, -4096, 4096) as! i32;
    shift_y = clamp(floor(dot(old_y, b.ahead) / deep - a.height / 2.0 + 0.5) as i64, -4096, 4096) as! i32;
    turned_x = clamp(dot(old_x, b.ahead) / deep - a.width / 2.0, -4096, 4096); turned_y = clamp(dot(old_y, b.ahead) / deep - a.height / 2.0, -4096, 4096);
}
var since: i32 = 0;                         // pictures since the eye jumped to a new place
var shift_x: i32 = 0; var shift_y: i32 = 0;
var turned_x: f64 = 0; var turned_y: f64 = 0;            // the same, exactly
var drift_x: f64 = 0; var drift_y: f64 = 0;              // so many pixels a picture the view turns right and down, smoothed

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
    way.clear();
    var raw: f64[>..] = [];
    var h = 0.0;
    for i in WAY {
        let p = world.up * RADIUS + world.ahead * (i * WAY_STEP * UNIT);
        h = phone::ground(p.x, p.y, p.z, world.up.x, world.up.y, world.up.z, h, if i == 0 { 12.0e6 } else { 512.0 });
        raw.push(h);
    }
    world.ground = raw[0];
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
    return phone::Push { now: now as! i32, before: before as! i32, width: world.width, height: world.height, at_now: world.places[world.slot], at_before: world.places[1 - world.slot], turn: world.turn,
        was_width: eyes[before].width, was_height: eyes[before].height, room: world.room, wishes: 1048576, most: world.room, .. };
}
fn next() { world.slot = 1 - world.slot; world.turn += 1; }

fn all(pipe: i32, p: const phone::Push&) { phone::run(pipe, p, world.width / 8, world.height / 8); }

// ── The new way ─────────────────────────────────────────────────────────────────────────

// How many rays a picture gets: of the pixels that are new, that are only nearly right, and that are looked at again in turn, each of 65536.
struct Share { holes: i32 = 65536, poor: i32 = 65536, check: i32 = 0, room: i32 = 0, wishes: i32 = 1048576, fine: f64 = 1, all: bool = false, scouts: i32 = 0, bounces: i32 = 600, half: bool = false }      // half: in new places only every second pixel gets a ray, the others are filled (fill.comp). scouts: at most so many groups of 64 rays look ahead. bounces: about so many rays for bounced light. all: for making the tree. room 0: as many as there are pixels. wishes: nodes to make. fine: the largest voxel, in pixels
let FILL_AT = 192;                          // where fill_x is in CONTROL
let PARTS = 6;                              // what `picture` measures: move, settle, rays, light, make, colour

// The next picture from the newest one, seen from here. `fresh`: there is no picture before. `tell`: counts steps.
fn go_to(pose: Pose) { world.pose = pose; flying = false; let before = next_eye(); look(world.eye, pose); follow_all(before); }
fn go_here(right: Vec, ahead: Vec) { flying = true; last_right = right; last_ahead = ahead; let before = next_eye(); put_eye(world.eye, right, ahead); follow_all(before); }           // the same, for the eye that goes anywhere (src/fly.goose)
var flying: bool = false; var last_right: Vec; var last_ahead: Vec;
fn stay() { if flying { go_here(last_right, last_ahead); } else { go_to(world.pose); } }           // once more from the same place
fn next_eye() -> i64 { let before = world.eye; world.eye = if before == 63 { RING } else { before + 1 }; return before; }
fn follow_all(before: i64) { aim(world.eye, before); drift_x = follow(drift_x, turned_x); drift_y = follow(drift_y, turned_y); }
fn follow(old: f64, new: f64) -> f64 { let v = old + (new - old) * 0.4; return if v == v { v } else { 0.0 }; }          // the very first camera has no size: not a number
fn picture(share: Share, fresh: bool, tell: bool) {
    let before = if world.eye == RING { 63 } else { world.eye - 1 };
    var p = sunlight(push(world.eye, before));
    let q = world.pipes;
    p.holes = share.holes; p.poor = share.poor; p.check = share.check; p.check_at = world.check_at; p.wishes = share.wishes; p.fine = share.fine as f32;
    p.room = if share.room > 0 { share.room } else { 2 * world.room };
    p.shift_x = shift_x; p.shift_y = shift_y;
    p.flags = (if fresh { 8 + 16 } else { 8 }) + (if share.all { 64 } else { 0 }) + (if share.half { 2048 } else { 0 });
    phone::stamp();
    phone::fill(phone::BLOCKS, 0x7fffffff, world.pixels); phone::then();
    phone::run(q.plan, p, 1, 1);
    if worked >= 0 { worked_for -= 1; if worked_for <= 0 { worked = -1; } }
    edit_in[(world.turn & 7) as i64] = edited >= 0 && edit_most > 0;
    if edited >= 0 && edit_most > 0 { phone::then(); if edited < phone::strokes() { if worked < 0 || edited < worked { worked = edited; } worked_for = 90; } remake(p); }
    find_eye(p);
    if !fresh { phone::run(q.move, p, (p.was_width + 7) / 8, (p.was_height + 7) / 8); }
    phone::then(); phone::stamp();
    all(q.settle, p);
    if phone::eye_info(world.eye as! i32, 1) - phone::eye_info(world.eye as! i32, 0) >= 2 { var f = p; f.shift_x = if fresh || share.all { 128 } else { 1 }; f.shift_y = if lights { 1 } else { 0 }; since = if fresh || share.all { 15 } else { min(since + 1, 100000) }; f.room = since; phone::run(q.far, f, 1, 1); }
    phone::then(); phone::stamp();
    // Looking ahead comes first, and so its wishes for new stone do, too: what is outside now will be on the screen for a whole width, what is on it now only for the rest of the way.
    let ahead = lead(share.scouts);
    if ahead.groups_x + ahead.groups_y > 0 {
        var s = p;
        s.lead_x = ahead.x; s.lead_y = ahead.y; s.scouts_x = ahead.groups_x; s.scout_at = world.scout_at;
        phone::run(if tell { q.scout_tell } else { q.scout }, s, ahead.groups_x + ahead.groups_y, 1);
        world.scout_at = (world.scout_at + ahead.groups_x + ahead.groups_y) & 1048575;
    }
    phone::run_counted(if tell { q.thick_tell } else { q.thick }, p, phone::CONTROL, 160); phone::then();
    phone::run_counted(if share.all { q.ray_all } else if tell { q.ray_tell } else { q.ray }, p, phone::CONTROL, 32); phone::then();
    phone::run_counted(q.fill, p, phone::CONTROL, FILL_AT); phone::then(); phone::stamp();
    phone::run_counted(if share.all { q.sun_all } else if tell { q.sun_tell } else { q.sun }, p, phone::CONTROL, 48); phone::then();
    bounce_in[(world.turn & 7) as i64] = if lights && !share.all { share.bounces } else { 0 };
    if lights && !share.all {
        var b = p;
        b.lead_x = clamp(65536.0 * share.bounces * 64 / world.pixels, 0, 262144) as! i32;
        b.flags = p.flags | (if furnace { 256 } else { 0 });
        phone::run(q.bounce, b, (world.width + 63) / 64, (world.height + 63) / 64); phone::then();
    }
    phone::stamp();
    var m = p;
    m.reach = 1; m.flags = 4;
    phone::run(q.plan, m, 1, 1); phone::then();
    phone::run_counted(q.make, m, phone::CONTROL, 16); phone::then();
    phone::run_counted(q.sweep1, p, phone::CONTROL, 104); phone::then();        // the memory forgets. Most of the time there is nothing to do
    phone::run_counted(q.sweep2, p, phone::CONTROL, 104); phone::then(); phone::stamp();
    if !share.all { var c = p; if lights { c.flags = 128 | (if furnace { 256 } else { 0 }) | (if debug { 1024 } else { 0 }); c.reach = exposure as f32; } all(q.shade, c); phone::then(); }
    phone::stamp();
    world.check_at = (world.check_at + share.check) & 65535;
    next();
}
// The game shows more than the tests: light that bounces, and the sky (shaders/light.glsl, shade.comp).
var lights: bool = false; var furnace: bool = false; var debug: bool = false;
var exposure: f64 = 1;                      // how bright the picture is made. The eye gets used to the dark: slowly, and never darker than in the sun
let DARKEST = 40.0;
fn get_used(turn: i32, dt: f64) {           // to how bright the finished picture `turn` was
    let at = 512 + (turn & 7) as i64 * 16;
    let many = phone::word(phone::TOLD, at + 13) as f64;
    if many < 40 { return; }
    let root = phone::word(phone::TOLD, at + 12) / many / 8192.0;
    let wish = clamp(0.2 / max(root * root, 0.00001), 1, DARKEST);
    exposure *= pow(wish / exposure, 1 - exp(-1.6 * dt));
}
// Since stroke `worked` the hand has changed something: for a second or so the light around it learns faster.
var worked: i32 = -1; var worked_for: i64 = 0;
struct Count { rays: i64 = 0, suns: i64 = 0, holes: i64 = 0, poor: i64 = 0, cracks: i64 = 0, checks: i64 = 0, wishes: i64 = 0, missing: i64 = 0, load: i64 = 0, lent: i64 = 0, scouts: i64 = 0, unready: i64 = 0, bounces: i64 = 0, edits: i64 = 0, bounced: f64 = 0, fills: i64 = 0 }
// pixels of one picture; wishes: nodes; missing: rays that met missing detail; load: work for rays; lent: pixels with the light of a neighbour; scouts: rays that looked ahead; unready: how many of them met missing detail; edits: nodes that were made again because of the hand; bounced: so many rays for bounced light were asked for; fills: pixels between two others that got their ground without a ray
fn add(c: Count&, d: Count) { c.rays += d.rays; c.suns += d.suns; c.holes += d.holes; c.poor += d.poor; c.cracks += d.cracks; c.checks += d.checks; c.wishes += d.wishes; c.missing += d.missing; c.load += d.load; c.lent += d.lent; c.scouts += d.scouts; c.unready += d.unready; c.bounces += d.bounces; c.edits += d.edits; c.fills += d.fills; }
let FILLS_AT = 640;                         // in TOLD, as in common.glsl
fn count_of(turn: i32) -> Count {           // of a finished picture, at most seven ago
    let at = 512 + (turn & 7) as i64 * 16;
    let w = phone::TOLD;
    return Count { phone::word(w, at), phone::word(w, at + 1), phone::word(w, at + 2), phone::word(w, at + 3), phone::word(w, at + 4), phone::word(w, at + 5), phone::word(w, at + 6), phone::word(w, at + 7), phone::word(w, at + 8), phone::word(w, at + 9), phone::word(w, at + 10), phone::word(w, at + 11), phone::word(w, at + 14), if edit_in[(turn & 7) as i64] { max(phone::word(w, at + 15) as i64, 1) } else { 0 }, bounce_in[(turn & 7) as i64], phone::word(w, FILLS_AT + (turn & 7)) };
}
fn sunlight(p: phone::Push) -> phone::Push {
    var q = p;
    q.a = world.sun.x as f32; q.b = world.sun.y as f32; q.c = world.sun.z as f32;
    return q;
}

// ── Making the tree ─────────────────────────────────────────────────────────────────────

fn start_tree() {
    worked = -1;
    phone::fill(phone::NODES, 0, 0); phone::fill(phone::OWNER, 0, 0); phone::then();
    var p = push(world.eye, world.eye);
    p.flags = 1;
    phone::run(world.pipes.plan, p, 1, 1); phone::then();
    phone::all_met(); if edited >= phone::strokes() { edited = -1; }
    new_tree = true;
}
var new_tree: bool = false;
// The hand has made strokes, from number `edited` on, since the last picture: the stone around them is made again, from a node that is much larger than they are down to the finest.
var edited: i32 = -1;
var edit_most: i32 = 60000;                 // nodes that one picture may make again. 0: not in this one. src/hold.goose decides
var bounce_in: f64[8] = [0; 8];
var edit_in: bool[8] = [false; 8];          // in which of the last eight pictures that was
fn remake(p: const phone::Push&) {
    let ball = phone::changed(edited, 4);
    let band = phone::changed_put(edited);
    edited = -1;
    if band < 0 { return; }
    var q = p;
    q.flags = 2; q.reach = 1; q.shift_x = band; q.wishes = edit_most; q.a = (ball * pow(2.0, 895.0 - 16 * band)) as f32;
    phone::run(world.pipes.tops, q, 1, 1); phone::then();
    phone::run(world.pipes.edit, q, 1, 1); phone::then();
    for level: i32 in 0..EDIT_LEVELS {
        q.shift_y = level;
        phone::run_counted(world.pipes.remake, q, phone::TOPS, (64 * 96 + 4 * level) * 4); phone::then();
    }
}
let EDIT_LEVELS: i32 = 10;
// The nodes around the eye, in every band. Before the first ray of a picture.
fn find_eye(p: const phone::Push&) {
    var q = p;
    q.flags = if new_tree { 1 } else { 0 };
    new_tree = false;
    phone::run(world.pipes.tops, q, 1, 1);
}

// Looks along the way of a view until next to no detail is missing. Each round sends rays only where the last one found something missing.
// `most`: seconds after which it stops, even if something is missing.
fn build(v: const View&, stops: i64, most: f64) -> Made {
    var places: Pose[>..] = [];
    for e in stops { places.push(pose_of(v, if stops > 1 { e * POSES / (stops - 1) } else { 0 })); }
    let made = build_at(places[..], most, 1);
    for i in POSES as i64 + 1 { look(i, pose_of(v, i)); }
    return made;
}
// A new place, far from the last one. The tree grows down to it from its root, one level after the other, before the first picture: some hundred small steps, and no ray.
fn arrive() {
    let p = push(world.eye, world.eye);
    var many = 24;
    for go in 40 {
        if phone::stopped() || !phone::begin() { return; }
        if go == 0 { start_tree(); }
        for i in many {
            find_eye(p); phone::then();
            var m = p;
            m.reach = 1; m.flags = 4; m.wishes = 4096;
            phone::run(world.pipes.plan, m, 1, 1); phone::then();
            phone::run_counted(world.pipes.make, m, phone::CONTROL, 16); phone::then();
        }
        if !phone::end() { return; }
        if phone::word(phone::CONTROL, 7) == 0 { break; }                          // the last step had nothing to make
    }
}
fn build_at(places: const Pose[:], most: f64, fine: f64) -> Made {
    var made = Made { 0, 0, 0, 0, 0, false, 0 };
    // A chip that works on one thing for seconds is stopped by the phone. So the rounds of one go become fewer when they become slow.
    var many = 4;
    let start = phone::now();
    for i in max(places.len, 1) {           // no place: here
        if places.len > 0 { go_to(places[i]); } else { stay(); }
        if i == 0 { arrive(); }
        var fresh = true;                   // the first round, and the last one: only when no ray from zero misses anything, all of it is there
        for round in 200 {
            if phone::stopped() { return made; }
            if phone::now() - start > most && (!flying || round >= 8) { break; }           // the game shows something at once, but not one grey block
            if !phone::begin() { return made; }
            let from = phone::now();
            let rounds = if fresh { 1 } else { many };
            for r in rounds { if r > 0 || !fresh { stay(); } picture(Share { all: true, fine: fine, .. }, fresh, false); }
            if !phone::end() { return made; }
            if !fresh { many = clamp((0.15 * rounds / max(phone::now() - from, 0.0001)) as i64, 1, 8); }
            for r in rounds { made.ms += phone::ms((r * (PARTS + 1) + 4) as! i32); }
            made.rounds += rounds;
            made.missing = count_of(world.turn - 1).missing;
            if made.missing <= few() && fresh { break; }
            fresh = made.missing <= few();
        }
    }
    made.nodes = phone::word(phone::CONTROL, 16);
    made.used = phone::word(phone::CONTROL, 0);
    made.full = phone::word(phone::CONTROL, 2) != 0;
    made.seconds = phone::now() - start;
    return made;
}
fn few() -> i64 { world.pixels / 2000 }        // so little may be missing: at the end only some rays that graze the ground ask for one cell after the other
fn pose_of(v: const View&, i: f64) -> Pose { Pose { v.height, v.speed / 120 * i, v.pitch, v.turn / 120 * i } }

// ── The two old ways ────────────────────────────────────────────────────────────────────

let ZERO = 1; let LAST = 2;

fn forth_and_back(k: i64) -> i64 { let n = POSES as i64; let i = k % (2 * n); return if i <= n { i } else { 2 * n - i }; }

// Puts one picture on the list of work. `tell`: afterwards it is compared with the same picture traced from zero.
fn old_picture(way: i64, now: i64, before: i64, tell: bool) {
    let p = push(now, before);
    let q = world.pipes;
    find_eye(p); phone::then();
    if way == ZERO { all(if tell { q.zero_tell } else { q.zero }, p); phone::then(); }
    else {
        phone::fill(phone::BLOCKS, 0xffffffff, 0); phone::then();
        phone::run(q.carry, p, world.width / 32, (world.height + 31) / 32); phone::then();
        if tell {                           // the last picture is not needed any more: the right answer takes its place
            var right = p;
            right.at_now = p.at_before; right.at_before = p.at_now;
            all(q.zero, right); phone::then();
        }
        all(if tell { q.last_tell } else { q.last }, p); phone::then();
    }
    next();
}

// Many pictures one after the other, each from the one before, as fast as the chip can.
fn try(way: i64, seconds: f64) -> Way {
    var k = 0;
    if phone::begin() { old_picture(ZERO, 0, 0, false); phone::end(); }
    var times: f64[>..] = [];
    let start = phone::now();
    var many = 1;
    while phone::now() - start < seconds || times.len < 3 {
        if phone::stopped() || !phone::begin() { break; }
        let from = phone::now();
        phone::stamp();
        for i in many { old_picture(way, forth_and_back(k + 1), forth_and_back(k), false); phone::stamp(); k += 1; }
        if !phone::end() { break; }
        let whole = (phone::now() - from) * 1000 / many;
        if times.len > 0 || many > 1 || whole > 20 {                               // the very first one only tells how many fit into a go
            if phone::gpu_clock() { for i: i32 in 0..(many as! i32) { times.push(phone::ms(i)); } } else { times.push(whole); }
        }
        many = clamp((30 / max(whole, 0.1)) as i64, 1, 40);
    }
    return Way { numbers::middle(times), numbers::at_share(times, 0.95), times.len };
}

// The new way, all parts, at the full size and without anything that saves time: `ms` is the middle of each part, in the order of `picture`, then the whole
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
            for j in PARTS { let ms = phone::ms((i * (PARTS + 1) + j) as! i32); parts.push(ms); sum += ms; }
            sums.push(sum);
            let c = count_of(world.turn - 1 - i as! i32);
            out.rays += c.rays; out.suns += c.suns;
        }
    }
    for j in PARTS { out.ms[j] = numbers::middle(numbers::every(parts, PARTS, j)); }
    out.ms[6] = numbers::middle(sums); out.ms[7] = numbers::at_share(sums, 0.95);
    out.count = sums.len;
    let n = max(sums.len, 1) * world.pixels / 100.0;
    out.rays /= n; out.suns /= n;
    return out;
}

// How many steps, and is it the same picture?
fn tell(way: i64) -> Told {
    forget();
    if phone::begin() { old_picture(ZERO, 0, 0, false); phone::end(); }
    for k in 5 { if phone::begin() { old_picture(way, k + 1, k, k == 4); phone::end(); } }
    let n = world.pixels as f64;
    return Told { phone::word(phone::TOLD, 0) / n, phone::word(phone::TOLD, 1) / n, phone::word(phone::TOLD, 4), 100 - 100 * phone::word(phone::TOLD, 2) / n,
                  100 * phone::word(phone::TOLD, 3) / n, 100 * phone::word(phone::TOLD, 5) / n };
}
fn forget() { for i: i64 in 0..64 { phone::set_word(phone::TOLD, i, 0); } }

// ── Is it the right picture? ────────────────────────────────────────────────────────────

// In 0.1.0 the stone was not made on the real phone, and the report praised the speed of an empty picture. So every view is now compared with
// what the same view counts on another graphics chip (lavapipe, tests/run.py), in the small size and in the size of the phone.
fn right(view: i64, software: bool) -> Right {
    let small: Right[4] = [Right { 14.8, 0 }, Right { 83.1, 31.2 }, Right { 63.6, 36.5 }, Right { 81.7, 31.4 }];
    let large: Right[4] = [Right { 17.8, 0 }, Right { 98.0, 31.5 }, Right { 76.9, 36.9 }, Right { 96.1, 31.7 }];
    return if software { small[view] } else { large[view] };
}
fn is_right(zero: Told, r: Right) -> bool { abs(zero.steps - r.steps) <= 0.1 * r.steps && abs(zero.sky - r.sky) <= 3 }

// The newest picture of the new way against the same view where every pixel gets its own ray from zero. All in per cent of the pixels.
// shape, light: wrong here. far_shape, far_light: wrong here and in the eight pixels around, so not only an edge that is off by one. grey: how much brighter or
// darker in the middle, of 255. guess: no ray was here yet. sky. later: known to be only nearly right. other: the yardstick itself against trace.comp.
// seen: a person would see that it is wrong: more than 12 of 255 brighter or darker than the right picture here and beside here. Of that: seen_light: light or shadow is
// wrong. seen_coarse: the stone is not fine yet. blotch: patches of 8 x 8 pixels that are more than 8 of 255 too bright or too dark, per cent of all patches.
// small: the same with patches of 4 x 4 pixels. Up to 0.1.6 only the large ones counted, and the check did not see the soft spots that the owner saw while walking.
struct Match { shape: f64, light: f64, far_shape: f64, far_light: f64, grey: f64, guess: f64, sky: f64, later: f64, other: f64, seen: f64, seen_light: f64, seen_coarse: f64, blotch: f64, small: f64, below: f64, above: f64 }
// `anew`: the stone for the yardstick is made anew, in `most` seconds at the longest. So there is always room for it, however full the memory was, and no mistake in the old stone can hide.
fn compared(fine: f64, anew: bool, most: f64) -> Match {
    forget();
    let nothing = Match { 100, 100, 100, 100, 255, 100, 0, 100, 100, 100, 0, 0, 100, 100, 100, 100 };
    let places = world.places; let slot = world.slot;
    let newest = places[1 - slot];          // the newest picture stays where it is
    world.unsure = false;
    if anew {
        world.places = [places[slot], 2 * world.room];                          // a third place, because making the stone takes two
        let nowhere: Pose[>..] = [];
        let made = build_at(nowhere[..], most, fine);
        world.unsure = made.full || made.missing > few();
        world.rounds = made.rounds;
    } else {
        for round in 80 {                   // until the tree is complete for this view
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
    var p = sunlight(push(world.eye, world.eye)); p.fine = fine as f32;
    p.at_now = world.places[1 - world.slot]; p.at_before = newest;               // at_now: the yardstick
    find_eye(p); phone::then();             // the memory may have moved some nodes since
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
                   phone::word(w, 23) / n, phone::word(w, 24) / n, phone::word(w, 25) / n, phone::word(w, 27) / n, phone::word(w, 28) / n, phone::word(w, 30) * 64 / n, phone::word(w, 31) * 16 / n, phone::word(w, 34) / n, phone::word(w, 35) / n };
}

// How deep is the newest picture at 16 x 32 places? For tests: x and y in pixels, and how far away the stone is there in units, straight ahead. 0: no stone.
fn depth_at(i: i64) -> Vec {
    let w = phone::word(phone::TOLD, 32 + i);
    return Vec { floor((i % 16) * world.width / 16.0) + floor(world.width / 32.0) + 0.5, floor((i / 16) * world.height / 32.0) + floor(world.height / 64.0) + 0.5, if w == 0 { 0.0 } else { pow(2.0, w / 16777216.0) } };
}
fn read_depth() -> bool {
    if !phone::begin() { return false; }
    var p = push(world.eye, world.eye); p.at_now = world.places[1 - world.slot]; p.flags = 1024;
    phone::run(world.pipes.peek, p, 1, 1);
    return phone::end();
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
    out.append("  counters"); for i in 5 { put_words(out, phone::CONTROL, i * 4); } out.push('\n');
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
