// Stage 1: the endless stone. One bare ball with a sun, and no smallest and no largest size. The exact part is C++ (native/kosmos.cpp): places, strokes, the file. The pictures are made as in
// Stage 0 (src/rays.goose), by shaders of their own (shaders/kosmos/). This is the order of the work, and the memory for the stone, which never fills up and never makes a picture wait.
import std;
import math;
import phone;
import rays;
import hold;
import numbers;
namespace kosmos;

// The exact part
extern fn fresh_kosmos() = "k_kosmos_new";
extern fn send(camera: i32, bright: f64, memory: f64) = "k_kosmos_send";       // everything the next picture needs, onto the list of work
extern fn size(width: i32, height: i32, pixel: f64) = "k_kosmos_size";
extern fn move(right: f64, ahead: f64, rise: f64, yaw: f64, pitch: f64) = "k_kosmos_move";
extern fn zoom(x: f64, y: f64, ratio: f64, dx: f64, dy: f64, fresh: bool) = "k_kosmos_zoom";
extern fn zoomed() = "k_kosmos_zoomed";
extern fn home() = "k_kosmos_home";
extern fn tick(dt: f64) = "k_kosmos_tick";
extern fn brush(what: i32, x: f64, y: f64, size: f64, carve: bool) -> i32 = "k_kosmos_brush";
extern fn forget_view() = "k_kosmos_forget_view";
extern fn bytes() -> i64 = "k_kosmos_bytes";
extern fn tell(what: i32) -> f64 = "k_kosmos_tell";
extern fn cast(x: f64, y: f64) -> f64 = "k_kosmos_cast";
extern fn pose(up: f64, ahead: f64, pitch: f64, yaw: f64) = "k_kosmos_pose";
extern fn strokes() -> i64 = "k_kosmos_strokes";
extern fn lines() -> i64 = "k_kosmos_lines";
// Its file (native/file.cpp)
extern fn open_file(path: const u8[:]) -> i32 = "k_file_open";
extern fn add_stroke() = "k_file_add";
extern fn save_file(wait: bool) = "k_file_save";
extern fn close_file() = "k_file_close";
extern fn journal() -> i64 = "k_file_journal";
extern fn file_bytes() -> i64 = "k_file_would_be";

let WORLD: i32 = 7;
let KNOWN: i32 = 4; let LIGHT: i32 = 5;

struct Pipes {
    plan: i32, tables: i32, make: i32, seed: i32, edit: i32, copy: i32, link: i32, cut: i32, move: i32, settle: i32, scout: i32, thick: i32, ray: i32, fill: i32, sun: i32, light: i32, bounce: i32, shade: i32, compare: i32,
    ray_tell: i32, sun_tell: i32, scout_tell: i32, thick_tell: i32, bounce_tell: i32
}
var pipes: Pipes;
var was_width: i32 = 0; var was_height: i32 = 0;            // of the newest picture
var bright: f64 = 1;                                        // of the eye: it gets used to the dark
var for_tiles: f64 = 200000;                                // how many rays the tiles of the picture would like

// The memory for the stone has two halves. New stone goes into one of them. When that is more than half full, the other one gets its turn: what the rays still go through is copied over, piece by
// piece, as they meet it. When they meet nothing old any more, whatever still points back is cut, and the first half is free again. No picture has to wait for it.
struct Memory { half: i32 = 0, phase: i32 = 0, quiet: i64 = 0, pictures: i64 = 0, at: i64 = 0, turns: i64 = 0, voxel: f64 = 1 }      // phase 0: all in one half. 1: copying. 2: cutting. turns: how often the halves changed. voxel: the smallest voxel, in pixels. Larger than 1 only when one half cannot hold what the picture needs
var memory: Memory;
let CHANGE_AT = 0.55;                       // so full
let CUT = 65536;                            // nodes looked through in one picture
let COPIES = 1200.0;                        // blocks that move in one picture, about 20 nodes each

fn open(software: bool) -> bool {
    let w = &rays::world;
    w.most_width = if software { 256 } else { 512 };
    w.most_height = if software { 560 } else { 1112 };
    return open_as(software, if software { 4194304 } else { 8388608 }, if software { 16777216 } else { 1048576 });
}
fn open_as(software: bool, nodes: i64, told: i64) -> bool {
    let w = &rays::world;
    w.room = w.most_width * w.most_height;
    w.places = [0, w.room]; w.slot = 0;
    rays::set_size(w.most_width);
    w.turn = 1; w.eye = rays::RING; w.check_at = 0; w.scout_at = 0;
    rays::drift_x = 0; rays::drift_y = 0;
    was_width = 0; was_height = 0; bright = 1; memory = Memory { .. };
    let n = w.room as i64;
    w.most = nodes / 2;                      // one half
    let fine = phone::buffer(phone::NODES, nodes * 16, false) && phone::buffer(phone::SEEN, n * 24, false) && phone::buffer(phone::CONTROL, 1408 * 4, true) && phone::buffer(phone::WISHES, 1048576 * 16, false)
        && phone::buffer(KNOWN, nodes * 8, false) && phone::buffer(LIGHT, n, false) && phone::buffer(phone::BLOCKS, n * 4, false) && phone::buffer(WORLD, bytes(), false)
        && phone::buffer(phone::LIST, n * 8 + n / 8, false) && phone::buffer(phone::TOLD, told, true) && phone::buffer(phone::CAMERAS, 64 * 160, true)
        && phone::pictures(w.most_width, w.most_height, if software { 240 } else { 960 }, if software { 520 } else { 2080 });
    guard fine else { return false; }
    pipes = Pipes {
        plan: phone::pipe("k_plan"), tables: phone::pipe("k_tables"), make: phone::pipe("k_make"), seed: phone::pipe("k_seed"), edit: phone::pipe("k_edit"), copy: phone::pipe("k_copy"), link: phone::pipe("k_link"), cut: phone::pipe("k_cut"),
        move: phone::pipe("k_move"), settle: phone::pipe("k_settle"), scout: phone::pipe("k_scout"), thick: phone::pipe("k_thick"), ray: phone::pipe("k_ray"), fill: phone::pipe("k_fill"), sun: phone::pipe("k_sun"),
        light: phone::pipe("k_light"), bounce: phone::pipe("k_bounce"), shade: phone::pipe("k_shade"), compare: -1, ray_tell: -1, sun_tell: -1, scout_tell: -1, thick_tell: -1, bounce_tell: -1 };
    let p = pipes;
    guard min(min(min(p.plan, p.tables), min(p.make, p.seed)), min(min(p.edit, min(p.copy, p.link)), min(p.cut, p.shade))) >= 0 else { return false; }
    guard min(min(min(p.move, p.settle), min(p.scout, p.thick)), min(min(p.ray, p.fill), min(p.sun, min(p.light, p.bounce)))) >= 0 else { return false; }
    guard phone::begin() else { return false; }
    phone::open_picture();
    phone::fill(phone::NODES, 0, 0); phone::fill(KNOWN, 0, 0); phone::fill(LIGHT, 0, 0); phone::fill(phone::SEEN, 0, 0);
    return phone::end();
}
fn open_tests() -> bool {                    // the same with counting, and the yardstick
    pipes.compare = phone::pipe("k_compare"); pipes.ray_tell = phone::pipe("k_ray_tell"); pipes.sun_tell = phone::pipe("k_sun_tell"); pipes.scout_tell = phone::pipe("k_scout_tell");
    pipes.thick_tell = phone::pipe("k_thick_tell"); pipes.bounce_tell = phone::pipe("k_bounce_tell");
    return min(min(pipes.compare, pipes.ray_tell), min(min(pipes.sun_tell, pipes.scout_tell), min(pipes.thick_tell, pipes.bounce_tell))) >= 0;
}

fn push() -> phone::Push {
    let w = &rays::world;
    return phone::Push { now: w.eye as! i32, before: 0, width: w.width, height: w.height, at_now: w.places[w.slot], at_before: w.places[1 - w.slot], turn: w.turn, flags: if memory.half == 1 { 512 } else { 0 },
        was_width: was_width, was_height: was_height, room: 2 * w.room, wishes: 262144, most: w.room, .. };
}

// The stone from the whole world down to where the eye is: about fifty nodes one inside the other, and nothing else yet.
fn start_stone() -> bool {
    memory = Memory { .. };
    let w = &rays::world;
    size(w.width, w.height, w.size);
    for go in 12 {
        if !phone::begin() { return false; }
        send(w.eye as! i32, bright, 48); phone::then();
        var p = push();
        if go == 0 { phone::fill(phone::NODES, 0, 0); phone::fill(KNOWN, 0, 0); phone::then(); p.flags |= 1 + 4; phone::run(pipes.plan, p, 1, 1); phone::then(); phone::run_counted(pipes.make, p, phone::CONTROL, 16); phone::then(); }
        for round in 12 {
            p = push();
            p.flags |= 8; phone::run(pipes.plan, p, 1, 1); phone::then();
            phone::run(pipes.tables, p, 1, 1); phone::then();
            p.flags = 4; phone::run(pipes.plan, p, 1, 1); phone::then();
            phone::run_counted(pipes.make, p, phone::CONTROL, 16); phone::then();
        }
        if !phone::end() { return false; }
        if phone::word(phone::TOLD, 512 + (w.turn & 7) as i64 * 32 + 6) == 0 { break; }
    }
    return true;
}

let PARTS = 8;                              // what `picture` measures: move and changes of the stone, settle, rays, sun, what the tiles know about their light, bounces, make, colour
// The same in the seven parts that `hold` knows: the tiles are the same work in every picture, as the colours are.
fn times() -> f64[7] { return [phone::ms(0), phone::ms(1), phone::ms(2), phone::ms(3) + phone::ms(5), phone::ms(6), phone::ms(4) + phone::ms(7), phone::ms(8)]; }
let PASSES = 12;                            // so many levels of the tree a change may go down in one picture
let FOR_LIGHT = 0.13;                      // so much of the work for rays goes to the light from stone to stone (hold::for_light)
let CHANGED = 4096;                         // so many nodes may be made anew in each picture while the stone is changed

fn step_eye() { let w = &rays::world; w.eye = if w.eye == 63 { rays::RING } else { w.eye + 1 }; }
// The next picture, from where the eye is now. `fresh`: there is no picture before.
fn picture(share: rays::Share, fresh: bool, telling: bool) {
    let w = &rays::world; let q = &pipes;
    step_eye();
    size(w.width, w.height, w.size);
    if fresh { forget_view(); }
    let since = tell(22);
    send(w.eye as! i32, bright, if since < 90 { 16.0 } else { 63.0 });             // when the stone was just changed, places forget their old light sooner
    phone::then();
    rays::drift_x = rays::follow(rays::drift_x, tell(0)); rays::drift_y = rays::follow(rays::drift_y, tell(1));
    var flip = false;
    if memory.phase == 0 && hold::used() > CHANGE_AT && !fresh { memory = Memory { half: 1 - memory.half, phase: 1, turns: memory.turns + 1, voxel: memory.voxel, .. }; flip = true; }
    let keeps: i32 = if memory.phase == 1 { 1024 } else if memory.phase == 2 { 4096 } else { 0 };
    var p = push();
    let base = p.flags | keeps;
    p.holes = share.holes; p.poor = share.poor; p.check = share.check; p.check_at = w.check_at; p.wishes = share.wishes; p.fine = max(share.fine, memory.voxel) as f32;
    p.room = if share.room > 0 { share.room } else { 2 * w.room };
    p.c = (COPIES * share_of_room()) as f32;
    p.shift_x = tell(2) as i64 as! i32; p.shift_y = tell(3) as i64 as! i32;
    p.flags = base | on(fresh, 16) | on(share.half, 256);
    phone::stamp();
    phone::fill(phone::BLOCKS, 0x7fffffff, w.pixels); phone::then();
    var s = p;
    s.flags = base | 8 | on(flip, 2048);
    phone::run(q.plan, s, 1, 1); phone::then();
    phone::run(q.tables, p, 1, 1); phone::then();
    if tell(21) > 0 {                       // the stone was changed: the nodes it reaches are made anew at once, from the large ones to the small ones
        var e = p;
        e.wishes = CHANGED;
        phone::run(q.seed, e, 1, 1); phone::then();
        for pass in PASSES {
            e.flags = base | 32; phone::run(q.plan, e, 1, 1); phone::then();
            e.flags = base | on(pass == PASSES - 1, 64); phone::run_counted(q.edit, e, phone::CONTROL, 128); phone::then();
        }
        phone::run(q.tables, p, 1, 1); phone::then();
    }
    if !fresh { phone::run(q.move, p, (p.was_width + 7) / 8, (p.was_height + 7) / 8); }
    phone::then(); phone::stamp();
    all(q.settle, p); phone::then(); phone::stamp();
    let ahead = rays::lead(share.scouts);
    if ahead.groups_x + ahead.groups_y > 0 {
        s = p;
        s.lead_x = ahead.x; s.lead_y = ahead.y; s.scouts_x = ahead.groups_x; s.scout_at = w.scout_at;
        phone::run(if telling { q.scout_tell } else { q.scout }, s, ahead.groups_x + ahead.groups_y, 1);
        w.scout_at = (w.scout_at + ahead.groups_x + ahead.groups_y) & 1048575;
    }
    phone::run_counted(if telling { q.thick_tell } else { q.thick }, p, phone::CONTROL, 160); phone::then();
    phone::run_counted(if telling { q.ray_tell } else { q.ray }, p, phone::CONTROL, 32); phone::then();
    phone::run_counted(q.fill, p, phone::CONTROL, rays::FILL_AT); phone::then(); phone::stamp();
    phone::run_counted(if telling { q.sun_tell } else { q.sun }, p, phone::CONTROL, 48); phone::then(); phone::stamp();
    s = p;
    s.reach = (clamp(share.light / max(for_tiles, 1), 0, 1) * 65536) as f32;
    phone::run(q.light, s, (w.width / 4 + 7) / 8, (w.height / 4 + 7) / 8); phone::then(); phone::stamp();
    if share.light > 0 { phone::run_counted(if telling { q.bounce_tell } else { q.bounce }, p, phone::CONTROL, 96); phone::then(); }
    phone::stamp();
    s = p;
    s.flags = base | 4;
    phone::run(q.plan, s, 1, 1); phone::then();
    phone::run_counted(q.make, p, phone::CONTROL, 16); phone::then();
    if memory.phase == 1 { phone::run_counted(q.copy, p, phone::CONTROL, 112); phone::then(); phone::run(q.link, p, (p.c as i64 as! i32 + 63) / 64, 1); phone::then(); }
    if memory.phase == 2 {
        s = p;
        s.check_at = memory.at as! i32; s.check = w.most as! i32;
        phone::run(q.cut, s, CUT / 4096, 1); phone::then();
    }
    phone::stamp();
    all(q.shade, p); phone::then(); phone::stamp();
    w.check_at = (w.check_at + share.check) & 65535;
    next_phase();
    was_width = w.width; was_height = w.height;
    rays::next();
}
fn on(is: bool, flag: i32) -> i32 { return if is { flag } else { 0 }; }
fn all(pipe: i32, p: const phone::Push&) { phone::run(pipe, p, rays::world.width / 8, rays::world.height / 8); }
fn share_of_room() -> f64 { return max(rays::world.room / 569344.0, 0.2); }     // pictures of the tests are smaller
fn next_phase() {
    let m = &memory;
    m.pictures += 1;
    if m.phase == 1 {
        let copies = told_of(rays::world.turn - 3).copied;      // three pictures ago: that one is finished
        m.quiet = if m.pictures > 5 && copies < 12 { m.quiet + 1 } else { 0 };
        let full = m.pictures > 5 && phone::word(phone::CONTROL, 2) != 0;
        if m.quiet >= 24 || m.pictures > 600 || full {
            // What did this picture need? If it is so much that the next change would come at once, its voxels get larger for a while. Better than a full memory.
            if full { m.voxel = min(m.voxel * 1.3, 4); } else if hold::used() > 0.45 { m.voxel = min(m.voxel * 1.12, 4); } else if hold::used() < 0.33 { m.voxel = max(m.voxel * 0.85, 1); }
            m.phase = 2; m.at = 0; m.pictures = 0;
        }               // each pixel had its turn (light.comp), and the ways of light met nothing old either
    } else if m.phase == 2 {
        m.at += CUT;
        if m.at > phone::word(phone::CONTROL, 0) as i64 + CUT && m.pictures > 4 { m.phase = 0; }
    }
}

// What this much work would take on the owner's phone, as hold::on_phone: the prices of Stage 0 where the work is the same, and for the new work its price here, on a chip made of software,
// times what the phone was faster than that chip in Stage 0 (docs/11). flat: ms for what every picture does whatever happens: tables, seven small steps.
let TILE_NS = 18.0; let SHADE_NS = 2.2; let NODE_NS = 480.0; let WINDOW = 1.1; let SEARCH_NS = 150.0;      // a search by the rule: five times about twelve waves, and the way through the tree once more
fn on_phone(t: Told, wishes: f64, pixels: f64) -> f64[7] {
    var c = t.count;
    let ns = 0.000001 * 569344 / rays::world.room;
    var out = hold::on_phone(c, wishes, pixels);
    out[0] += 0.08 + (if t.changed > 0 { 0.2 + t.changed * NODE_NS * ns } else { 0.0 });
    out[2] = (out[2] + t.searched * SEARCH_NS * ns) * WINDOW;
    out[3] = (out[3] + t.bounces * BOUNCE * 137.0 * ns) * WINDOW;
    out[4] += min(c.wishes as f64, wishes) * (NODE_NS - 390) * ns + (if memory.phase == 1 { 0.05 + min(t.copied as f64, COPIES * share_of_room()) * 120.0 * ns } else if memory.phase == 2 { 0.1 } else { 0.0 });
    out[5] = (SHADE_NS + TILE_NS / 16) * pixels * ns;
    return out;
}

struct Told { count: rays::Count, bounces: i64, changed: i64, copied: i64, tiles: i64, used: i64, searched: i64 }
fn told_of(turn: i32) -> Told {             // of a finished picture, at most seven ago
    let at = 512 + (turn & 7) as i64 * 32;
    let w = phone::TOLD;
    let c = rays::Count { phone::word(w, at), phone::word(w, at + 1), phone::word(w, at + 2), phone::word(w, at + 3), phone::word(w, at + 4), phone::word(w, at + 5), phone::word(w, at + 6), phone::word(w, at + 7), phone::word(w, at + 8), phone::word(w, at + 9), phone::word(w, at + 10), phone::word(w, at + 11), phone::word(w, at + 12) };
    return Told { c, phone::word(w, at + 13), phone::word(w, at + 14), phone::word(w, at + 15), phone::word(w, at + 18), phone::word(w, at + 19), phone::word(w, at + 20) };
}
let BOUNCE = 1.6;                           // the work of a ray for the light around, with the ray to the sun that it often needs, in rays
fn for_hold(t: Told) -> rays::Count { var c = t.count; c.load += (t.bounces * BOUNCE) as i64; return c; }

// What the next picture may do: as `hold` says. And the eye gets used to how bright it is.
fn learn(t: Told, dt: f64) {
    if t.tiles > 0 { for_tiles += (t.tiles - for_tiles) * 0.3; }
    let glows = phone::word(phone::TOLD, 901) as f64;
    if glows > 0 {
        let mean = exp2(phone::word(phone::TOLD, 900) / glows / 64 - 20);
        let wish = clamp(pow(0.3 / max(mean, 0.0001), 0.75), 0.75, 14);
        bright *= exp2(clamp(log2(wish / bright), -3, 3) * min(1, dt * (if wish < bright { 5.0 } else { 1.6 })));         // quickly from the dark into the light, slowly the other way
    }
}
extern fn exp2(x: f64) -> f64 = "exp2";
extern fn log2(x: f64) -> f64 = "log2";
