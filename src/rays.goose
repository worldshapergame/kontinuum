// Stage 0: rays through a real tree of voxels: a bare ball of stone, 1900 km wide, with relief at every size.
// The tree is not stored anywhere. Rays ask for detail that is missing, the graphics chip makes it, and that goes on until nothing is missing.
// The new way to make a picture keeps what the last one saw and sends rays only where something is new (docs/04-KEEPING-120.md). Two old ways stay as a yardstick.
import std;
import math;
import phone;
import numbers;
import vec;
import deep;
namespace rays;

let UNIT = 2048.0;                          // units in one metre: half a millimetre is the smallest cell
let RADIUS = 1945600000.0;                  // 950 km
let SUN_FAR = 149597870700.0 * UNIT;        // from the planet: as far as ours is
let SUN_WIDE = 695700000.0 * UNIT;
let POSES: i32 = 8;                         // the eye moves through this many pictures, forth and back

struct View { name: u8[..32], height: f64, pitch: f64, speed: f64, turn: f64 }   // metres, degrees, metres a second, degrees a second
struct Right { steps: f64, sky: f64 }   // what tracing from zero has to count in a view: steps of a ray, per cent of sky
fn views() -> View[4] {
    [View { "an arm's length away", 0.5, -70, 0.2, 0 }, View { "standing, turning fast", 1.7, -6, 0, 90 },
     View { "on a hill, 30 m/s", 100, -8, 30, 0 }, View { "standing, walking fast", 1.7, -6, 5, 0 }]
}


struct Pipes {
    zero: i32, zero_ask: i32, zero_tell: i32, last: i32, last_tell: i32, carry: i32,
    move: i32, settle: i32, fill: i32, ray: i32, ray_tell: i32, sun: i32, sun_tell: i32, scout: i32, scout_tell: i32, thick: i32, thick_tell: i32, ray_edits: i32, ray_edits_tell: i32, make: i32, chain: i32, cut: i32, grow: i32, first: i32, glow: i32, bounce: i32, right: i32, plan: i32, shade: i32, compare: i32
}
struct Pose { height: f64, ahead: f64, pitch: f64, yaw: f64 }                       // metres above the ground here, metres ahead, degrees
struct Eye { e: i32, right: Vec, up: Vec, ahead: Vec, size: f64, width: i32, height: i32 }
struct World {
    rounds: i64, unsure: bool,              // the last yardstick: how much work it was, and if it was not finished
    places: i32[2],                         // where the two pictures are in SEEN. There is a third place for the yardstick
    pose: Pose,                             // of the newest picture
    place: i32, right: Vec, forward: Vec,   // instead of the pose, when the eye is free: a slot for places, below 0: it is not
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
    most: i64,                              // nodes that fit into the memory of one tree. There are two
    tree: i32, fresh: bool,                 // the tree that is used, and if it has to begin anew with the next picture
    growing: i64, unbroken: i64, grow_at: i32,      // for how many pictures the other tree has been growing, 0: it does not. How many of them without a break. Whose turn it is there
    base: f64, switched: i64,               // how full the tree was when it took over, of all; how often that happened
    scout_at: i32,                          // whose turn it is to look ahead
    jumped: i32,                            // the newest picture after a jump: its time says nothing about the next ones
    exposure: f64                           // how much brighter than it is the picture is shown: as an eye gets used to the dark
}
var world: World;
var eyes: Eye[64];                          // 0 to 8: the poses of a view. From 16 on: one for each new picture, round and round
let RING = 16;
let LIST_ROOM = 1048576;                    // numbers of strokes, in the lists of one tree: which of them matter in a node (make.glsl)

struct Made { nodes: i64, used: i64, rounds: i64, ms: f64, seconds: f64, full: bool, missing: i64 }        // missing: detail that was still asked for at the end
struct Way { ms: f64, slow: f64, count: i64 }                                     // middle and the slowest of 20
struct Told { steps: f64, reads: f64, most: f64, sky: f64, wrong: f64, zero: f64 }

fn pipe_of(name: const u8[:], lean: bool) -> i32 { return if lean { 0 - 1 } else { phone::pipe(name) }; }
// lean: only what a picture needs, not what the check compares it with.
fn open(software: bool, lean: bool) -> bool {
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
    deep::start(world.sun, SUN_FAR, SUN_WIDE);
    world.tree = 0; world.fresh = true; world.place = -1; world.exposure = 1;
    world.growing = 0; world.unbroken = 0; world.grow_at = 0; world.base = 0; world.switched = 0;            // the app may have shown another world before this one, with memory that is gone
    world.check_at = 0; world.scout_at = 0; world.jumped = 0; drift_x = 0; drift_y = 0;
    world.most = if software { 1048576 } else { 8388608 };                       // 128 MB: so much one memory may have on every chip with Vulkan
    let fine = phone::buffer(phone::NODES, world.most * 16, false) && phone::buffer(phone::OTHER, world.most * 16, false) && phone::buffer(phone::SEEN, n * 24, software) && phone::buffer(phone::CONTROL, 256, true)
        && phone::buffer(phone::WISHES, 1048576 * 16, false) && phone::buffer(phone::FAR, n * 12, false) && phone::buffer(phone::LOOK, n * 12, false)
        && phone::buffer(phone::BLOCKS, n * 4, false) && phone::buffer(phone::LARGE, 2097152 * 16, false) && phone::buffer(phone::LIST, n * 12 + n / 8, false)
        && phone::buffer(phone::TOLD, 16777216, true) && phone::buffer(phone::CAMERAS, 64 * 160, true)
        && phone::buffer(phone::SCENES, 64 * deep::sizes(0), true) && phone::buffer(phone::SHEETS, 4 * deep::sizes(1) * deep::sizes(2), true)
        && phone::buffer(phone::TOPS, (2 * 10368 + 128) * 4, false) && phone::buffer(phone::LISTS, 2 * 4 * LIST_ROOM, false) && phone::buffer(phone::GLOWS, (n / 64) * 32 * 3 + n / 64 * 8 + 64, false)
        && phone::pictures(world.most_width, world.most_height, if software { 240 } else { 960 }, if software { 520 } else { 2080 });
    guard fine else { return false; }
    world.pipes = Pipes {
        zero: pipe_of("trace_zero", lean), zero_ask: pipe_of("trace_zero_ask", lean), zero_tell: pipe_of("trace_zero_tell", lean),
        last: pipe_of("trace_last", lean), last_tell: pipe_of("trace_last_tell", lean), carry: pipe_of("carry", lean),
        move: phone::pipe("move"), settle: phone::pipe("settle"), fill: phone::pipe("fill"), ray: phone::pipe("ray"), ray_tell: pipe_of("ray_tell", lean), sun: phone::pipe("sun"), sun_tell: pipe_of("sun_tell", lean),
        scout: phone::pipe("scout"), scout_tell: pipe_of("scout_tell", lean), thick: phone::pipe("thick"), thick_tell: pipe_of("thick_tell", lean), ray_edits: phone::pipe("ray_edits"), ray_edits_tell: pipe_of("ray_edits_tell", lean),
        make: phone::pipe("make"), chain: phone::pipe("chain"), cut: phone::pipe("cut"), grow: phone::pipe("grow"), first: phone::pipe("first"), glow: phone::pipe("glow"), bounce: phone::pipe("bounce"), right: pipe_of("trace_right", lean),
        plan: phone::pipe("plan"), shade: phone::pipe("shade"), compare: pipe_of("compare", lean) };
    let p = world.pipes;
    guard min(min(min(p.chain, p.cut), min(p.glow, p.bounce)), min(min(p.settle, p.fill), min(p.shade, p.ray_edits))) >= 0 else { return false; }
    guard lean || min(min(min(p.compare, p.right), p.ray_edits_tell), min(min(p.ray_tell, p.sun_tell), p.scout_tell)) >= 0 else { return false; }
    guard phone::begin() else { return false; }
    phone::open_picture();
    phone::fill(phone::LARGE, 0, 0);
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

// The sun goes somewhere else. The direction is seen from the planet.
fn sun_at(to: Vec) { world.sun = unit(to); deep::sun(world.sun); }

fn small(v: Vec, w: f64) -> f32[4] { [v.x as f32, v.y as f32, v.z as f32, w as f32] }

// Puts the eye somewhere. `e`: the unit of its first window is 2^e. ANY: the one that fits.
let ANY: i32 = 9999;
fn look(index: i64, pose: Pose, e: i32) {
    let a = pose.pitch * PI / 180;
    let y = pose.yaw * PI / 180;
    let forward = world.ahead * cos(y) + world.side * sin(y);
    let right = world.side * cos(y) - world.ahead * sin(y);
    let z = forward * cos(a) + world.up * sin(a);
    let at = world.up * (RADIUS + world.ground + pose.height * UNIT) + world.ahead * (pose.ahead * UNIT);
    deep::local(index as! i32, at.x, at.y, at.z);
    stand(index, right, z, e);
}
// The place of this camera is known already.
fn stand(index: i64, right: Vec, forward: Vec, e: i32) {
    let i = index as! i32;
    let unit_e = if e == ANY { deep::look(i) } else { deep::look_fixed(i, e) };
    eyes[index] = Eye { unit_e, right, cross(right, forward), forward, world.size, world.width, world.height };
    aim(index, index);
}

// How a point of one picture gets to its place in the next one: worked out here once, with many digits, instead of for every pixel.
fn aim(now: i64, before: i64) {
    let a = eyes[before]; let b = eyes[now];
    var gone = Vec { 0, 0, 0 };
    deep::apart(before as! i32, now as! i32, b.e, gone);
    let larger = pow(2.0, (a.e - b.e) as f64);                                    // a unit was so much larger in the picture before
    var c = phone::Camera { small(gone, a.e - b.e), small(b.right, 0), small(b.up, 0), small(b.ahead, b.size), .. };
    let x = b.right / b.size + b.ahead * (b.width / 2.0); let y = b.ahead * (b.height / 2.0) - b.up / b.size;
    let from_x = a.right * (a.size * larger); let from_y = a.up * (-a.size * larger);
    let from = a.ahead * larger - from_x * (a.width / 2.0) - from_y * (a.height / 2.0);
    c.move[0] = small(Vec { dot(x, from_x), dot(x, from_y), dot(x, from) }, dot(x, gone));
    c.move[1] = small(Vec { dot(y, from_x), dot(y, from_y), dot(y, from) }, dot(y, gone));
    c.move[2] = small(Vec { dot(b.ahead, from_x), dot(b.ahead, from_y), dot(b.ahead, from) }, dot(b.ahead, gone));
    let old_x = a.right / a.size + a.ahead * (a.width / 2.0); let old_y = a.ahead * (a.height / 2.0) - a.up / a.size;
    let to_x = b.right * b.size; let to_y = b.up * -b.size;
    let to = b.ahead - to_x * (b.width / 2.0) - to_y * (b.height / 2.0);
    c.back[0] = small(Vec { dot(old_x, to_x), dot(old_x, to_y), dot(old_x, to) }, 0);
    c.back[1] = small(Vec { dot(old_y, to_x), dot(old_y, to_y), dot(old_y, to) }, 0);
    c.back[2] = small(Vec { dot(a.ahead, to_x), dot(a.ahead, to_y), dot(a.ahead, to) }, 0);
    phone::camera(now as! i32, c);
    deep::pixel(world.size);
    deep::scene(now as! i32);
    let deep = max(dot(a.ahead, b.ahead), 0.1);
    shift_x = clamp(floor(dot(old_x, b.ahead) / deep - a.width / 2.0 + 0.5) as i64, -4096, 4096) as! i32;
    shift_y = clamp(floor(dot(old_y, b.ahead) / deep - a.height / 2.0 + 0.5) as i64, -4096, 4096) as! i32;
    turned_x = clamp(dot(old_x, b.ahead) / deep - a.width / 2.0, -4096, 4096); turned_y = clamp(dot(old_y, b.ahead) / deep - a.height / 2.0, -4096, 4096);
}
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
    var raw: f64[>..] = [];
    for i in WAY { let p = world.up * RADIUS + world.ahead * (WAY_STEP * UNIT * i); raw.push(deep::ground(p.x, p.y, p.z, world.up.x, world.up.y, world.up.z)); }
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
        was_width: eyes[before].width, was_height: eyes[before].height, room: world.room, wishes: 1048576, most: world.room, tree: world.tree, .. };
}
fn next() { world.slot = 1 - world.slot; world.turn += 1; }

fn all(pipe: i32, p: const phone::Push&) { phone::run(pipe, p, world.width / 8, world.height / 8); }

// ── The new way ─────────────────────────────────────────────────────────────────────────

// How many rays a picture gets: of the pixels that are new, that are only nearly right, and that are looked at again in turn, each of 65536.
struct Share { holes: i32 = 65536, poor: i32 = 65536, check: i32 = 0, room: i32 = 0, wishes: i32 = 1048576, fine: f64 = 1, all: bool = false, scouts: i32 = 0, half: bool = false, grow: i32 = 1048576, glow: f64 = 0.25, young: f64 = 1 }      // half: in new places only every second pixel gets a ray, the others are filled (fill.comp). scouts: at most so many groups of 64 rays look ahead. all: for making the tree. room 0: as many as there are pixels. wishes: nodes to make. fine: the largest voxel, in pixels. grow: nodes to make for the other tree. glow: of the tiles that know their bounced light, so many ask again, and young: of those that do not
let FILL_AT = 192;                          // where fill_x is in CONTROL
let PARTS = 6;                              // what `picture` measures: move, settle, rays, light, make, colour

// The next picture from the newest one, seen from here. `fresh`: there is no picture before. `tell`: counts steps.
fn go_to(pose: Pose) {
    if world.place >= 0 { stay(); return; }
    world.pose = pose;
    let before = world.eye;
    world.eye = if before == 63 { RING } else { before + 1 };
    look(world.eye, pose, ANY);
    went(before);
}
// The same for an eye that is anywhere, not only near the ground of a view: at the place in slot `place`.
fn go_free(place: i32, right: Vec, forward: Vec) {
    world.place = place; world.right = right; world.forward = forward;
    stay();
}
fn stay() {
    let before = world.eye;
    world.eye = if before == 63 { RING } else { before + 1 };
    deep::same(world.eye as! i32, world.place);
    stand(world.eye, world.right, world.forward, ANY);
    went(before);
}
fn went(before: i64) {
    aim(world.eye, before); drift_x = follow(drift_x, turned_x); drift_y = follow(drift_y, turned_y);
}
fn follow(old: f64, new: f64) -> f64 { let v = old + (new - old) * 0.4; return if v == v { v } else { 0.0 }; }          // the very first camera has no size: not a number
fn picture(share: Share, fresh: bool, tell: bool) {
    let before = if world.eye == RING { 63 } else { world.eye - 1 };
    var p = push(world.eye, before);
    let q = world.pipes;
    p.holes = share.holes; p.poor = share.poor; p.check = share.check; p.check_at = world.check_at; p.wishes = share.wishes; p.fine = share.fine as f32;
    p.room = if share.room > 0 { share.room } else { 2 * world.room };
    p.shift_x = shift_x; p.shift_y = shift_y;
    p.flags = (if fresh { 8 + 16 } else { 8 }) + (if share.all { 64 } else { 0 }) + (if share.half { 256 } else { 0 });
    phone::stamp();
    phone::fill(phone::BLOCKS, 0x7fffffff, world.pixels); phone::then();
    phone::run(q.plan, p, 1, 1);
    phone::tree(world.tree);
    if deep::root(p.now, world.tree, if world.fresh { 1 } else if used() > 0.9 { 2 } else { 0 }) != 0 { world.fresh = true; deep::root(p.now, world.tree, 1); }
    if world.growing > 0 && !share.all && deep::root(p.now, 1 - world.tree, 0) != 0 { world.growing = 0; }
    var chain = p;
    chain.flags = if world.fresh { 1 } else { 0 };
    if !world.fresh { cut(p, world.tree); }
    if world.growing > 0 && !share.all { cut(p, 1 - world.tree); phone::tree(world.tree); }
    deep::cuts_done();
    phone::run(q.chain, chain, 1, 1); deep::rooted(world.tree);
    if (fresh || world.fresh) && !share.all { first(p); world.jumped = world.turn; }
    world.fresh = false;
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
    phone::run_counted(if tell { q.thick_tell } else { q.thick }, p, phone::CONTROL, 160); phone::then();
    phone::run_counted(if tell { q.ray_tell } else { q.ray }, p, phone::CONTROL, 32); phone::then();
    phone::run_counted(q.fill, p, phone::CONTROL, FILL_AT); phone::then();
    phone::run_counted(if tell { q.ray_edits_tell } else { q.ray_edits }, p, phone::CONTROL, 112); phone::then(); phone::stamp();
    phone::run_counted(if tell { q.sun_tell } else { q.sun }, p, phone::CONTROL, 48); phone::then();
    if !share.all {                         // the light that other stone gives back
        adapt();
        p.a = world.exposure as f32; p.b = share.glow as f32; p.c = share.young as f32;
        phone::run(q.glow, p, (world.width + 63) / 64, (world.height + 63) / 64); phone::then();
        phone::run_counted(q.bounce, p, phone::CONTROL, 144); phone::then();
    }
    phone::stamp();
    var m = p;
    m.reach = 1; m.flags = 4;
    phone::run(q.plan, m, 1, 1); phone::then();
    phone::run_counted(q.make, m, phone::CONTROL, 16); phone::then();
    grow(m, share); phone::stamp();
    if !share.all { all(q.shade, p); phone::then(); }
    phone::stamp();
    world.check_at = (world.check_at + share.check) & 65535;
    next();
}
// After a jump, before the picture: rounds of rays that ask for the stone of the new place, a level of the tree with each. Cells as large as FIRST_FINE pixels are enough: there the
// rule of the ground itself says exactly where it is (ray.comp).
let FIRST_ROUNDS = 16; let FIRST_RAYS = 0.03; let FIRST_FINE = 6.0;
fn first(p: const phone::Push&) {
    var g = p;
    let groups = ceil(world.pixels * FIRST_RAYS / 64) as i64 as! i32;
    g.fine = FIRST_FINE; g.wishes = FIRST_NODES;
    for round in FIRST_ROUNDS {
        g.flags = 2; g.scout_at = round as! i32 * groups * 64 % world.pixels;
        phone::then(); phone::run(world.pipes.first, g, groups, 1); phone::then();
        g.flags = 6;
        phone::run(world.pipes.plan, g, 1, 1); phone::then();
        phone::run_counted(world.pipes.make, g, phone::CONTROL, 16);
    }
    phone::then();
    world.unbroken = 0;
}
let FIRST_NODES: i32 = 8192;                // in each round at most: the phone makes 2,800 in a millisecond
// As an eye gets used to the light: in a second or so. Where a picture shows next to no stone, it is as in the sun.
let BRIGHT = 0.22;                          // so bright is a view of sunlit ground, in the middle of all its pixels
fn adapt() {
    let c = count_of(world.turn - 3);
    var goal = 1.0;
    if c.bright_of > 0 {
        let share = clamp(c.bright_of * 64.0 / world.pixels, 0, 1);
        goal = exp(0.85 * share * log(clamp(BRIGHT * 16384 * c.bright_of / max(c.bright as f64, 1), 0.7, 200.0)));
    }
    if !(goal > 0) { return; }
    world.exposure *= pow(goal / world.exposure, 0.025);
}
// The hand changed something: the nodes of a tree that it touches are made anew, level by level from above (cut.comp).
let CUT_AT = 20736 * 4;                     // CUT_GROUPS in common.glsl, in bytes
fn cut(p: const phone::Push&, tree: i32) {
    let levels = deep::cut_levels(p.now);
    if levels == 0 { return; }
    var c = p;
    c.tree = tree;
    phone::tree(tree);
    phone::run(world.pipes.cut, c, 1, 1); phone::then();
    for level: i32 in 1..levels + 1 { c.level = level; phone::run_counted(world.pipes.cut, c, phone::TOPS, CUT_AT + 16 * level); phone::then(); }
}
fn used() -> f64 { phone::word(phone::CONTROL, 0) as f64 / world.most }              // how full the tree is, as far as is known
// When the tree gets full, the other one grows beside it, and then takes over (grow.comp).
let GROW_AT = 0.6;                          // it begins when the tree is so full, or when it got this much fuller since it took over:
let GROW_MORE = 0.25;
let GROW_RAYS = 0.03;                       // of the pixels in each picture
fn grow_groups() -> f64 { ceil(world.pixels * GROW_RAYS / 64) }
fn grow(p: const phone::Push&, share: const Share&) {
    if share.all { world.unbroken = 0; return; }
    let full = used();
    if world.growing == 0 && full > max(GROW_AT, world.base + GROW_MORE) { world.growing = 1; }
    if world.growing == 0 { return; }
    // Is it ready? The numbers of a picture arrive when it is finished, up to three pictures later.
    let groups = grow_groups();
    let left = if world.growing > 24 && world.unbroken > 3 { count_of(world.turn - 3).grown / (groups * 64) } else { 1.0 };          // rays that still missed something
    if left < (if world.growing > 60 { 0.5 } else { 0.1 }) || full > 0.96 && world.growing > 4 {
        world.growing = 0; world.unbroken = 0; world.tree = 1 - world.tree; world.switched += 1;      // from the next picture on
        world.base = phone::word(phone::CONTROL, 24 + world.tree as i64) as f64 / world.most;
        return;
    }
    var g = p;
    g.tree = 1 - world.tree; g.flags = if world.growing == 1 { 3 } else { 2 }; g.scout_at = world.grow_at; g.wishes = share.grow;
    let q = world.pipes;
    phone::tree(g.tree);
    if world.growing == 1 { deep::root(p.now, g.tree, 1); }
    phone::run(q.chain, g, 1, 1); deep::rooted(g.tree); phone::then();
    phone::run(q.grow, g, groups as i64 as! i32, 1); phone::then();
    g.flags = 6;
    phone::run(q.plan, g, 1, 1); phone::then();
    phone::run_counted(q.make, g, phone::CONTROL, 16); phone::then();
    phone::tree(world.tree);
    world.grow_at = (world.grow_at + groups as i64 as! i32 * 64) % world.pixels;
    world.growing += 1; world.unbroken += 1;
}
struct Count { rays: i64 = 0, suns: i64 = 0, holes: i64 = 0, poor: i64 = 0, cracks: i64 = 0, checks: i64 = 0, wishes: i64 = 0, missing: i64 = 0, load: i64 = 0, lent: i64 = 0, scouts: i64 = 0, unready: i64 = 0, fills: i64 = 0, edits: i64 = 0, made_now: i64 = 0, grown: i64 = 0, grow: i64 = 0, recut: i64 = 0, stale: i64 = 0, bright: i64 = 0, bright_of: i64 = 0, glows: i64 = 0, glow_rays: i64 = 0, young: i64 = 0 }
// pixels of one picture; wishes: nodes; missing: rays that met missing detail; load: work for rays; lent: pixels with the light of a neighbour; scouts: rays that looked ahead; unready: how many of them met missing detail; glow_rays: for bounced light; young: tiles that know next to nothing about it
fn add(c: Count&, d: Count) { c.rays += d.rays; c.suns += d.suns; c.holes += d.holes; c.poor += d.poor; c.cracks += d.cracks; c.checks += d.checks; c.wishes += d.wishes; c.missing += d.missing; c.load += d.load; c.lent += d.lent; c.scouts += d.scouts; c.unready += d.unready; c.fills += d.fills; c.edits += d.edits; c.made_now += d.made_now; c.grown += d.grown; c.grow += d.grow; c.recut += d.recut; c.stale += d.stale; c.glows += d.glows; c.glow_rays += d.glow_rays; c.young += d.young; }
fn count_of(turn: i32) -> Count {           // of a finished picture, at most seven ago
    let at = 512 + (turn & 7) as i64 * 32;
    let w = phone::TOLD;
    return Count { phone::word(w, at), phone::word(w, at + 1), phone::word(w, at + 2), phone::word(w, at + 3), phone::word(w, at + 4), phone::word(w, at + 5), phone::word(w, at + 6), phone::word(w, at + 7), phone::word(w, at + 8), phone::word(w, at + 9), phone::word(w, at + 10), phone::word(w, at + 11), phone::word(w, at + 12), phone::word(w, at + 13), phone::word(w, at + 14), phone::word(w, at + 17), phone::word(w, at + 19), phone::word(w, at + 18), phone::word(w, at + 20), phone::word(w, at + 21), phone::word(w, at + 22), phone::word(w, at + 23), phone::word(w, at + 24), phone::word(w, at + 25) };
}
// ── Making the tree ─────────────────────────────────────────────────────────────────────

// Looks along the way of a view until next to no detail is missing. Each round sends rays only where the last one found something missing.
// `most`: seconds after which it stops, even if something is missing.
fn build(v: const View&, stops: i64, most: f64) -> Made {
    var places: Pose[>..] = [];
    for e in stops { places.push(pose_of(v, if stops > 1 { e * POSES / (stops - 1) } else { 0 })); }
    let made = build_at(places[..], most, 1);
    for i in POSES as i64 + 1 { look(i, pose_of(v, i), if i == 0 { ANY } else { eyes[0].e }); }
    return made;
}
fn build_at(places: const Pose[:], most: f64, fine: f64) -> Made {
    var made = Made { 0, 0, 0, 0, 0, false, 0 };
    // A chip that works on one thing for seconds is stopped by the phone. So the rounds of one go become fewer when they become slow.
    var many = 4;
    let start = phone::now();
    world.fresh = true; world.growing = 0; world.base = 0;
    for place in places {
        go_to(place);
        var fresh = true;                   // the first round, and the last one: only when no ray from zero misses anything, all of it is there
        for round in 200 {
            if phone::stopped() { return made; }
            if phone::now() - start > most { break; }
            if !phone::begin() { return made; }
            let from = phone::now();
            let rounds = if fresh { 1 } else { many };
            for r in rounds { if r > 0 || !fresh { go_to(place); } picture(Share { all: true, fine: fine, .. }, fresh, false); }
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
    phone::tree(world.tree);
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
    let small: Right[4] = [Right { 15.4, 0 }, Right { 90.9, 33.7 }, Right { 75.0, 33.5 }, Right { 88.9, 33.4 }];
    let large: Right[4] = [Right { 17.1, 0 }, Right { 104.3, 33.9 }, Right { 87.1, 34.0 }, Right { 102.0, 33.6 }];
    return if software { small[view] } else { large[view] };
}
fn is_right(zero: Told, r: Right) -> bool { abs(zero.steps - r.steps) <= 0.1 * r.steps && abs(zero.sky - r.sky) <= 3 }

// The newest picture of the new way against the same view where every pixel gets its own ray from zero. All in per cent of the pixels.
// shape, light: wrong here. far_shape, far_light: wrong here and in the eight pixels around, so not only an edge that is off by one. grey: how much brighter or
// darker in the middle, of 255. guess: no ray was here yet. sky. later: known to be only nearly right. other: the yardstick itself against trace.comp.
// seen: a person would see that it is wrong: more than 12 of 255 brighter or darker than the right picture here and beside here. Of that: seen_light: light or shadow is
// wrong. seen_coarse: the stone is not fine yet. blotch: patches of 8 x 8 pixels that are more than 8 of 255 too bright or too dark, per cent of all patches.
// small: the same with patches of 4 x 4 pixels. Up to 0.1.6 only the large ones counted, and the check did not see the soft spots that the owner saw while walking.
struct Match { shape: f64, light: f64, far_shape: f64, far_light: f64, grey: f64, guess: f64, sky: f64, later: f64, other: f64, seen: f64, seen_light: f64, seen_coarse: f64, blotch: f64, small: f64 }
// `anew`: the stone for the yardstick is made anew, in `most` seconds at the longest. So there is always room for it, however full the memory was, and no mistake in the old stone can hide.
fn compared(fine: f64, anew: bool, most: f64) -> Match {
    forget();
    let nothing = Match { 100, 100, 100, 100, 255, 100, 0, 100, 100, 100, 0, 0, 100, 100 };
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
        for round in 20 {                   // until the tree is complete for this view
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
    phone::tree(world.tree);
    var p = push(world.eye, world.eye); p.fine = fine as f32;
    p.at_now = world.places[1 - world.slot]; p.at_before = newest;               // at_now: the yardstick
    p.flags = 128;
    all(world.pipes.right, p); phone::then();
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
                   phone::word(w, 23) / n, phone::word(w, 24) / n, phone::word(w, 25) / n, phone::word(w, 27) / n, phone::word(w, 28) / n, phone::word(w, 30) * 64 / n, phone::word(w, 31) * 16 / n };
}

// The counters of the tree as numbers, for the report when it is wrong.
fn beginning(out: u8[>..]&) { out.append("  counters"); for i in 40 { out.push(' '); hex(out, phone::word(phone::CONTROL, i)); } out.push('\n'); }
fn hex(out: u8[>..]&, w: u32) {
    let digits = "0123456789abcdef";
    for i in 8 { out.push(digits[((w >> ((7 - i) * 4) as! u32) & 15) as i64]); }
}
