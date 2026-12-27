// Stage 1: the endless stone. Says which shader of shaders/stone/ works on what, and in which order. native/deep.cpp knows where the eye is, with all digits; here are only
// directions and sizes on the screen. What both stages share, like the size of the picture and looking ahead, stays in src/rays.goose.
import std;
import math;
import phone;
import rays;
import deep;
namespace stone;

let BOUNCE_PART = 6; let PARTS = 8;         // what `picture` measures: new stone for windows and strokes, move, settle, rays, light, make, bounced light, colour
let LEVELS = 12;                            // a band has so many sizes of nodes

struct Push {                               // the same words as `Push` in shaders/stone/bands.glsl
    now: i32 = 0, before: i32 = 0, width: i32 = 0, height: i32 = 0, at_now: i32 = 0, at_before: i32 = 0, turn: i32 = 0, flags: i32 = 0,
    tree: i32 = 0, drift: i32 = 0, reach: f32 = 1, bounces: i32 = 0,
    was_width: i32 = 0, was_height: i32 = 0, shift_x: i32 = 0, shift_y: i32 = 0,
    holes: i32 = 65536, poor: i32 = 65536, check: i32 = 0, check_at: i32 = 0, room: i32 = 0, wishes: i32 = 0, most: i32 = 0, fine: f32 = 1, lead_x: i32 = 0, lead_y: i32 = 0, scouts_x: i32 = 0, scout_at: i32 = 0
}
struct Camera { sun: f32[4], right: f32[4], up: f32[4], ahead: f32[4], move: f32[4][3], back: f32[4][3] }
extern fn run(pipe: i32, push: const Push&, x: i32, y: i32) = "k_run_stone";
extern fn run_counted(pipe: i32, push: const Push&, buffer: i32, offset: i64) = "k_run_stone_counted";
extern fn camera(index: i32, c: const Camera&) = "k_camera_stone";
extern fn float_of(w: u32) -> f64 = "k_float";

struct Pipes { plan: i32, make: i32, move: i32, settle: i32, scout: i32, renew: i32, thick: i32, ray: i32, ray_tell: i32, thick_tell: i32, sun_tell: i32, fill: i32, far: i32, sun: i32, bounce: i32, smooth: i32, shade: i32, zero: i32, compare: i32 }
var pipes: Pipes = Pipes { -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1 };

struct View { right: rays::Vec, up: rays::Vec, ahead: rays::Vec, size: f64, width: i32, height: i32, first: i32 }
var view: View = View { rays::Vec { 1, 0, 0 }, rays::Vec { 0, 1, 0 }, rays::Vec { 0, 0, 1 }, 1, 8, 8, 0 };       // of the newest picture. first: its first band
var bands: i32 = 0;                         // how many bands it has
var half: i32 = 0;                          // which half of the memory it comes from
var renewing: bool = false;                 // the other half is being made
var renewed: i64 = 0; var renew_calm: i64 = 0;
var fresh_halves: i32 = 3;                  // 1: this half begins anew in the next picture, 2: the other one
var tree: i32 = 0; var drift: i32 = 0;
var renew_at: i32 = 0;

fn half_nodes() -> i64 { rays::world.most / 2 }

fn open(software: bool) -> bool {
    let w = &rays::world;
    w.most_width = if software { 128 } else { 512 };
    w.most_height = if software { 280 } else { 1112 };
    w.room = w.most_width * w.most_height;
    w.places = [0, w.room];
    rays::set_size(w.most_width);
    w.turn = 1; w.eye = 0; w.slot = 0;
    let n = w.room as i64;
    w.most = if software { 2097152 } else { 8388608 };                           // 128 MB: so much one memory may have on every chip with Vulkan
    let fine = phone::buffer(phone::NODES, w.most * 16, false) && phone::buffer(phone::SEEN, n * 24, false) && phone::buffer(phone::CONTROL, 512, true)
        && phone::buffer(phone::WISHES, 1048576 * 16, false) && phone::buffer(phone::FAR, n * 2, false) && phone::buffer(phone::LOOK, w.most * 4, false)
        && phone::buffer(phone::BLOCKS, n * 4, false) && phone::buffer(deep::BANDS, 4 * 128 * 512, true) && phone::buffer(deep::PIECES, 266240 * 48, true) && phone::buffer(phone::LIST, n * 8 + n / 8, false)
        && phone::buffer(phone::TOLD, 4194304, true) && phone::buffer(phone::CAMERAS, 64 * 160, true)
        && phone::pictures(w.most_width, w.most_height, if software { 240 } else { 960 }, if software { 520 } else { 2080 });
    guard fine else { return false; }
    pipes = Pipes { phone::pipe("stone_plan"), phone::pipe("stone_make"), phone::pipe("stone_move"), phone::pipe("stone_settle"), phone::pipe("stone_scout"), phone::pipe("stone_renew"), phone::pipe("stone_thick"),
        phone::pipe("stone_ray"), phone::pipe("stone_ray_tell"), phone::pipe("stone_thick_tell"), phone::pipe("stone_sun_tell"), phone::pipe("stone_fill"), phone::pipe("stone_far"), phone::pipe("stone_sun"),
        phone::pipe("stone_bounce"), phone::pipe("stone_smooth"), phone::pipe("stone_shade"), phone::pipe("stone_zero"), phone::pipe("stone_compare") };
    let p = pipes;
    guard min(min(min(p.plan, p.make), min(p.move, p.settle)), min(min(min(p.scout, p.renew), min(p.thick, p.ray)), min(min(p.fill, p.far), min(min(p.sun, min(p.bounce, p.smooth)), min(p.shade, min(p.zero, p.compare)))))) >= 0 else { return false; }
    half = 0; renewing = false; fresh_halves = 3; tree = 0;
    guard phone::begin() else { return false; }
    phone::open_picture();
    phone::fill(phone::NODES, 0, 0); phone::fill(phone::SEEN, 0, 0); phone::fill(phone::FAR, 0, 0); phone::fill(phone::LOOK, 0, 0);
    return phone::end();
}

fn small(v: rays::Vec, w: f64) -> f32[4] { [v.x as f32, v.y as f32, v.z as f32, w as f32] }

// The camera of the next picture: directions. Where the eye is, deep.cpp knows already. What can be worked out once for all pixels is worked out here.
fn aim(right: rays::Vec, up: rays::Vec, ahead: rays::Vec) -> bool {
    let w = &rays::world;
    w.eye = (w.eye + 1) & 63;
    bands = deep::aim(w.eye as! i32);
    guard bands > 0 else { return false; }
    let a = view; let b = View { right, up, ahead, w.size, w.width, w.height, deep::first_band() };
    let gone = deep::moved() * -1.0;
    drift = clamp(8 * (a.first - b.first), -2000, 2000);
    let sun = deep::to_mark(deep::SUN);
    var c = Camera { sun: small(sun, exp(min((40.5 - deep::log_far(deep::SUN)) * log(2.0), 0.4))), right: small(b.right, 0), up: small(b.up, 0), ahead: small(b.ahead, b.size), .. };
    let x = b.right / b.size + b.ahead * (b.width / 2.0); let y = b.ahead * (b.height / 2.0) - b.up / b.size;
    let from_x = a.right * a.size; let from_y = a.up * -a.size;
    let from = a.ahead - from_x * (a.width / 2.0) - from_y * (a.height / 2.0);
    c.move[0] = small(rays::Vec { rays::dot(x, from_x), rays::dot(x, from_y), rays::dot(x, from) }, rays::dot(x, gone));
    c.move[1] = small(rays::Vec { rays::dot(y, from_x), rays::dot(y, from_y), rays::dot(y, from) }, rays::dot(y, gone));
    c.move[2] = small(rays::Vec { rays::dot(b.ahead, from_x), rays::dot(b.ahead, from_y), rays::dot(b.ahead, from) }, rays::dot(b.ahead, gone));
    let old_x = a.right / a.size + a.ahead * (a.width / 2.0); let old_y = a.ahead * (a.height / 2.0) - a.up / a.size;
    let to_x = b.right * b.size; let to_y = b.up * -b.size;
    let to = b.ahead - to_x * (b.width / 2.0) - to_y * (b.height / 2.0);
    c.back[0] = small(rays::Vec { rays::dot(old_x, to_x), rays::dot(old_x, to_y), rays::dot(old_x, to) }, 0);
    c.back[1] = small(rays::Vec { rays::dot(old_y, to_x), rays::dot(old_y, to_y), rays::dot(old_y, to) }, 0);
    c.back[2] = small(rays::Vec { rays::dot(a.ahead, to_x), rays::dot(a.ahead, to_y), rays::dot(a.ahead, to) }, 0);
    camera(w.eye as! i32, c);
    let deep_in = max(rays::dot(a.ahead, b.ahead), 0.1);
    let turned_x = clamp(rays::dot(old_x, b.ahead) / deep_in - a.width / 2.0, -4096, 4096); let turned_y = clamp(rays::dot(old_y, b.ahead) / deep_in - a.height / 2.0, -4096, 4096);
    rays::shift_x = floor(turned_x + 0.5) as i64 as! i32; rays::shift_y = floor(turned_y + 0.5) as i64 as! i32;
    rays::drift_x = rays::follow(rays::drift_x, turned_x); rays::drift_y = rays::follow(rays::drift_y, turned_y);
    was = a; view = b;
    return true;
}
var was: View = View { rays::Vec { 1, 0, 0 }, rays::Vec { 0, 1, 0 }, rays::Vec { 0, 0, 1 }, 1, 8, 8, 0 };

fn push() -> Push {
    let w = &rays::world;
    let i = w.eye as! i32;
    tree = (view.first & 127) + bands * 256 + (if deep::prepared() != 0 { 65536 } else { 0 }) + half * 131072 + (if renewing { 262144 } else { 0 });
    return Push { now: i, before: (i - 1) & 63, width: w.width, height: w.height, at_now: w.places[w.slot], at_before: w.places[1 - w.slot], turn: w.turn, tree: tree, drift: drift,
        was_width: was.width, was_height: was.height, room: w.room, wishes: 1048576, most: w.room, .. };
}
fn every(pipe: i32, p: const Push&) { run(pipe, p, rays::world.width / 8, rays::world.height / 8); }

let AT_MAKE = 16; let AT_RAY = 32; let AT_SUN = 48; let AT_FILL = 96; let AT_THICK = 112;       // where the counts of groups are in CONTROL
struct Extra { renew: i32 = 0, bounces: i32 = 0, levels: i32 = 4096 }           // renew: groups of 64 rays that make stone ready. bounces: of 65536 tiles, how many look for light. levels: at most so many nodes at once for strokes

// The next picture, after `aim`. fresh: there is no picture before. tell: counts steps.
fn picture(share: rays::Share, extra: Extra, fresh: bool, tell: bool) {
    let w = &rays::world;
    var p = push();
    let q = pipes;
    p.holes = share.holes; p.poor = share.poor; p.check = share.check; p.check_at = w.check_at; p.wishes = share.wishes; p.fine = share.fine as f32;
    p.room = if share.room > 0 { share.room } else { 2 * w.room };
    p.shift_x = rays::shift_x; p.shift_y = rays::shift_y; p.bounces = extra.bounces;
    p.flags = 8 + (if fresh { 16 } else { 0 }) + (if share.half { 256 } else { 0 }) + (if deep::hand_here() { 512 } else { 0 });
    phone::stamp();
    phone::fill(phone::BLOCKS, 0x7fffffff, w.pixels); phone::then();
    var s = p;
    s.flags = 8 + fresh_halves + (if fresh { 16 } else { 0 }); fresh_halves = 0;
    run(q.plan, s, 1, 1); phone::then();
    if deep::works() > 0 {                  // windows that are new or moved, and stone that the hand has changed: all of it in this picture, level by level
        s.flags = 1024; s.wishes = extra.levels;
        for level in (if deep::hand_here() { LEVELS } else { 1 }) {
            run(q.plan, s, 1, 1); phone::then();
            run_counted(q.make, s, phone::CONTROL, AT_MAKE); phone::then();
        }
    }
    phone::stamp();
    if !fresh { run(q.move, p, (p.was_width + 7) / 8, (p.was_height + 7) / 8); }
    phone::then(); phone::stamp();
    every(q.settle, p); phone::then(); phone::stamp();
    run(q.far, p, 2, 1);
    let ahead = rays::lead(share.scouts);
    if ahead.groups_x + ahead.groups_y > 0 && !fresh {
        var s = p;
        s.lead_x = ahead.x; s.lead_y = ahead.y; s.scouts_x = ahead.groups_x; s.scout_at = w.scout_at;
        run(q.scout, s, ahead.groups_x + ahead.groups_y, 1);
        w.scout_at = (w.scout_at + ahead.groups_x + ahead.groups_y) & 1048575;
    }
    if extra.renew > 0 && !fresh && (renewing || deep::prepared() != 0) {
        var s = p;
        s.scout_at = renew_at;
        run(q.renew, s, extra.renew, 1);
        renew_at = (renew_at + extra.renew) & 1048575;
    }
    run_counted(if tell { q.thick_tell } else { q.thick }, p, phone::CONTROL, AT_THICK); phone::then();
    run_counted(if tell { q.ray_tell } else { q.ray }, p, phone::CONTROL, AT_RAY); phone::then();
    run_counted(q.fill, p, phone::CONTROL, AT_FILL); phone::then(); phone::stamp();
    run_counted(if tell { q.sun_tell } else { q.sun }, p, phone::CONTROL, AT_SUN); phone::then(); phone::stamp();
    var m = p;
    m.flags = 4;
    run(q.plan, m, 1, 1); phone::then();
    run_counted(q.make, m, phone::CONTROL, AT_MAKE); phone::then(); phone::stamp();
    run(q.bounce, p, (w.width / 8 + 7) / 8, (w.height / 8 + 7) / 8); phone::then();
    run(q.smooth, p, (w.width / 8 + 7) / 8, (w.height / 8 + 7) / 8); phone::then();
    phone::stamp();
    if !share.all { every(q.shade, p); phone::then(); }
    phone::stamp();
    w.check_at = (w.check_at + share.check) & 65535;
    rays::next();
}

struct Told { count: rays::Count, edited: i64, renewed: i64, unready: i64, bounced: i64, dark: i64, used: i64[2], full: i64, sun_free_from: i64 }
fn told(turn: i32) -> Told {                // of a finished picture, at most seven ago
    let at = 512 + (turn & 7) as i64 * 32;
    let t = phone::TOLD;
    return Told { rays::Count { phone::word(t, at), phone::word(t, at + 1), phone::word(t, at + 2), phone::word(t, at + 3), phone::word(t, at + 4), phone::word(t, at + 5), phone::word(t, at + 6), phone::word(t, at + 7), phone::word(t, at + 8), phone::word(t, at + 9), phone::word(t, at + 10), phone::word(t, at + 11), phone::word(t, at + 12) },
        phone::word(t, at + 13), phone::word(t, at + 14), phone::word(t, at + 15), phone::word(t, at + 16), phone::word(t, at + 17),
        [phone::word(t, at + 18) - 128 as i64, phone::word(t, at + 19) - half_nodes() - 128], phone::word(t, at + 20), phone::word(t, at + 21) };
}
fn used(t: const Told&) -> f64 { return t.used[half] as f64 / half_nodes(); }          // of this half of the memory, 0 to 1
