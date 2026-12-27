// Stage 1: draws the endless stone. As src/rays.goose does for the small moon of Stage 0, but places have no end, the stone is forgotten when nobody looks at it, the hand
// can change it, and light goes on from stone to stone. The shaders are in shaders/endless/. See docs/13-ENDLESS-STONE.md.
import std;
import math;
import phone;
import rays;
import deep;
namespace endless;

let PAGES: i32 = 4; let FREE: i32 = 5; let WORLD: i32 = 8; let TABLES: i32 = 14; let TILES: i32 = 15;      // memories that Stage 0 used for something else, or not at all
let MIND: i32 = 360;                        // so many pictures the stone remembers what nobody sees: 3 seconds
let SWEEP = 128;                            // groups of 64 blocks that are looked at in each picture

struct Pipes { plan: i32, tables: i32, mend: i32, make: i32, sweep: i32, move: i32, settle: i32, fill: i32, thick: i32, ray: i32, sun: i32, scout: i32, bounce: i32, glow: i32, shade: i32, compare: i32, ray_on: i32, sun_on: i32, dive: i32 }
var pipes: Pipes;
struct Eye { right: rays::Vec, up: rays::Vec, ahead: rays::Vec, size: f64, unit: f64, width: i32, height: i32 }
var eyes: Eye[64];
var near: f64 = 1;                          // metres from the newest eye to the nearest stone, about
var exposure: f64 = 1;
var steps: i32 = 0;                         // of mend.comp, for the newest picture
var tells: bool = false;                    // tests want shaders that count

fn open(software: bool) -> bool {
    let w = &rays::world;
    w.most_width = if software { 128 } else { 512 };
    w.most_height = if software { 280 } else { 1112 };
    w.room = w.most_width * w.most_height;
    w.places = [0, w.room];
    rays::set_size(w.most_width);
    w.turn = 1;
    w.eye = rays::RING;
    let n = w.room as i64;
    w.most = if software { 2097152 } else { 8388608 };                                       // 128 MB
    let blocks = w.most / 8;
    phone::last_step(true);
    let fine = phone::buffer(phone::NODES, w.most * 16, false) && phone::buffer(phone::SEEN, n * 24, false) && phone::buffer(phone::CONTROL, 256, true)
        && phone::buffer(phone::WISHES, 524288 * 16, false) && phone::buffer(PAGES, blocks * 16, false) && phone::buffer(FREE, blocks * 4, false)
        && phone::buffer(phone::BLOCKS, n * 4, false) && phone::buffer(WORLD, deep::world_bytes(), true) && phone::buffer(phone::LIST, n * 12 + n / 8, false)
        && phone::buffer(phone::TOLD, 16777216, true) && phone::buffer(phone::CAMERAS, 64 * 160, true) && phone::buffer(TABLES, 21504, false) && phone::buffer(TILES, n / 4, false)
        && phone::pictures(w.most_width, w.most_height, if software { 240 } else { 960 }, if software { 520 } else { 2080 });
    guard fine else { return false; }
    let t = tells;
    pipes = Pipes { plan: phone::pipe("e_plan"), tables: phone::pipe("e_tables"), mend: phone::pipe("e_mend"), make: phone::pipe("e_make"), sweep: phone::pipe("e_sweep"), move: phone::pipe("e_move"), settle: phone::pipe("e_settle"), fill: phone::pipe("e_fill"),
        thick: phone::pipe(if t { "e_thick_tell" } else { "e_thick" }), ray: phone::pipe(if t { "e_ray_tell" } else { "e_ray" }), sun: phone::pipe(if t { "e_sun_tell" } else { "e_sun" }), scout: phone::pipe(if t { "e_scout_tell" } else { "e_scout" }),
        bounce: phone::pipe(if t { "e_bounce_tell" } else { "e_bounce" }), glow: phone::pipe("e_glow"), shade: phone::pipe("e_shade"), compare: if t { phone::pipe("e_compare") } else { 0 }, ray_on: phone::pipe("e_ray_on"), sun_on: phone::pipe("e_sun_on"), dive: phone::pipe("e_dive") };
    let p = pipes;
    guard min(min(min(p.plan, p.tables), min(p.mend, p.make)), min(min(p.sweep, p.move), min(min(p.settle, min(p.fill, p.thick)), min(min(p.ray, p.sun), min(min(p.scout, p.bounce), min(p.glow, min(min(p.shade, p.compare), min(p.dive, min(p.ray_on, p.sun_on))))))))) >= 0 else { return false; }
    guard phone::begin() else { return false; }
    phone::open_picture();
    phone::fill(PAGES, 0, 0); phone::fill(phone::NODES, 0, 0); phone::fill(TABLES, 0, 0); phone::fill(TILES, 0, 0);
    return phone::end();
}

fn small(v: rays::Vec, w: f64) -> f32[4] { [v.x as f32, v.y as f32, v.z as f32, w as f32] }

var gone_far: f64 = 0;                      // metres that the eye moved between the two last pictures
var stir: f64 = 0; var fall: f64 = 0;       // how far the eye moved since then, and how far down, against its height: is what that picture saw still true?

// The next picture: the eye is where deep::EYE is, and looks this way.
fn go_to(right: rays::Vec, up: rays::Vec, ahead: rays::Vec) {
    let w = &rays::world;
    let before = w.eye;
    w.eye = if before == 63 { rays::RING } else { before + 1 };
    let was = near;
    look(w.eye, right, up, ahead);
    aim(w.eye, before);
    let least = max(min(abs(near), abs(was)), 1e-280);
    stir = max(abs(near - was), gone_far) / least;
    fall = max(was - near - 0.5 * gone_far, 0) / least;                         // flying low over hills is no fall
    rays::drift_x = rays::follow(rays::drift_x, rays::turned_x); rays::drift_y = rays::follow(rays::drift_y, rays::turned_y);
}
fn look(index: i64, right: rays::Vec, up: rays::Vec, ahead: rays::Vec) {
    let w = &rays::world;
    deep::exposure(exposure);
    near = deep::look(index as! i32, (index & 3) as! i32, right, up, ahead, w.size);
    steps = deep::number(deep::STEPS, 0) as i64 as! i32;
    eyes[index] = Eye { right, up, ahead, w.size, deep::number(deep::UNIT, index as! i32), w.width, w.height };
    aim(index, index);
}
// As in rays.goose, but each picture has its own unit for lengths.
fn aim(now: i64, before: i64) {
    let a = eyes[before]; let b = eyes[now];
    var c = phone::Camera { [0, 0, 0, 0], small(b.right, 0), small(b.up, 0), small(b.ahead, b.size), .. };
    var gone = rays::Vec { 0, 0, 0 };
    deep::moved(before as! i32, now as! i32, gone);
    gone_far = sqrt(rays::dot(gone, gone)) * pow(2, clamp(b.unit - 904, -1000, 1000));
    let k = pow(2, clamp(a.unit - b.unit, -100, 100));
    let x = b.right / b.size + b.ahead * (b.width / 2.0); let y = b.ahead * (b.height / 2.0) - b.up / b.size;
    let from_x = a.right * (a.size * k); let from_y = a.up * (-a.size * k);
    let from = a.ahead * k - from_x * (a.width / 2.0) - from_y * (a.height / 2.0);
    c.move[0] = small(rays::Vec { rays::dot(x, from_x), rays::dot(x, from_y), rays::dot(x, from) }, rays::dot(x, gone));
    c.move[1] = small(rays::Vec { rays::dot(y, from_x), rays::dot(y, from_y), rays::dot(y, from) }, rays::dot(y, gone));
    c.move[2] = small(rays::Vec { rays::dot(b.ahead, from_x), rays::dot(b.ahead, from_y), rays::dot(b.ahead, from) }, rays::dot(b.ahead, gone));
    let old_x = a.right / a.size + a.ahead * (a.width / 2.0); let old_y = a.ahead * (a.height / 2.0) - a.up / a.size;
    let to_x = b.right * b.size; let to_y = b.up * -b.size;
    let to = b.ahead - to_x * (b.width / 2.0) - to_y * (b.height / 2.0);
    c.back[0] = small(rays::Vec { rays::dot(old_x, to_x), rays::dot(old_x, to_y), rays::dot(old_x, to) }, 0);
    c.back[1] = small(rays::Vec { rays::dot(old_y, to_x), rays::dot(old_y, to_y), rays::dot(old_y, to) }, 0);
    c.back[2] = small(rays::Vec { rays::dot(a.ahead, to_x), rays::dot(a.ahead, to_y), rays::dot(a.ahead, to) }, 0);
    phone::camera(now as! i32, c);
    let far = max(rays::dot(a.ahead, b.ahead), 0.1);
    rays::turned_x = clamp(rays::dot(old_x, b.ahead) / far - a.width / 2.0, -4096, 4096); rays::turned_y = clamp(rays::dot(old_y, b.ahead) / far - a.height / 2.0, -4096, 4096);
    rays::shift_x = floor(rays::turned_x + 0.5) as i64 as! i32; rays::shift_y = floor(rays::turned_y + 0.5) as i64 as! i32;
}

fn push(now: i64, before: i64) -> phone::Push {
    let w = &rays::world;
    return phone::Push { now: now as! i32, before: before as! i32, width: w.width, height: w.height, at_now: w.places[w.slot], at_before: w.places[1 - w.slot], turn: w.turn,
        was_width: eyes[before].width, was_height: eyes[before].height, room: w.room, wishes: 131072, most: w.room, .. };
}

// A new tree: the first picture of a kosmos, and tests.
fn start_tree() {
    phone::fill(phone::NODES, 0, 0); phone::fill(PAGES, 0, 0); phone::then();
    var p = push(rays::world.eye, rays::world.eye);
    for k in 8 * deep::number(deep::WINDOWS, 0) as i64 + 16 {       // straight down to the eye, one size of nodes after the other
        p.flags = if k == 0 { 5 } else { 4 };
        phone::run(pipes.plan, p, 1, 1); phone::then();
        phone::run_counted(pipes.dive, p, phone::CONTROL, 16); phone::then();
    }
}

let FILL_AT = 224;                          // where fill_x is in CONTROL
let PARTS = 6;                              // what `picture` measures: move, settle, rays, light, make, colour. As in Stage 0, so src/hold.goose needs no change
struct More { fresh: bool = false, bounces: i32 = 0, mind: i32 = 360, tree_only: bool = false, from_zero: bool = false }       // fresh: there is no picture before. bounces: groups of 64 rays for the light from all around

// The next picture, from the newest one, seen from where go_to put the eye.
fn picture(share: rays::Share, more: More) {
    let w = &rays::world;
    let before = if w.eye == rays::RING { 63 } else { w.eye - 1 };
    var p = push(w.eye, before);
    let q = pipes;
    p.holes = share.holes; p.poor = share.poor; p.check = share.check; p.check_at = w.check_at; p.wishes = min(share.wishes, 131072); p.fine = share.fine as f32;
    p.room = if share.room > 0 { share.room } else { 2 * w.room };
    p.shift_x = rays::shift_x; p.shift_y = rays::shift_y;
    p.flags = (if more.fresh { 8 + 16 } else { 8 }) + (if more.from_zero { 64 } else { 0 }) + (if share.half { 256 } else { 0 });
    p.reach = 0; p.a = clamp(1.5 * (fall - 0.02), 0, 1) as f32; p.b = clamp(4 * stir, 0.125, 1) as f32; p.c = clamp(fall - 0.5, 0.02, 1) as f32;
    phone::stamp();
    if steps > 0 {                          // the hand has changed the stone: that comes first, so this very picture shows it
        var m = p;
        m.flags = 4096;
        phone::run(q.plan, m, 1, 1); phone::then();
        for i in 0..steps {
            m.flags = (if i % 2 == 1 { 1024 } else { 0 }) + (if i == steps - 1 { 2048 } else { 0 });
            phone::run_counted(q.mend, m, phone::CONTROL, 144); phone::then();
            m.flags = 8192;
            phone::run(q.plan, m, 1, 1); phone::then();
        }
    }
    phone::fill(phone::BLOCKS, 0x7fffffff, w.pixels);
    phone::run(q.plan, p, 1, 1); phone::then();
    phone::run(q.tables, p, 1, 1);
    if !more.fresh { phone::run(q.move, p, (p.was_width + 7) / 8, (p.was_height + 7) / 8); }
    phone::then();
    var t = p;
    t.flags = 512;
    phone::run(q.tables, t, 1, 1);
    phone::stamp();
    all(q.settle, p); phone::then(); phone::stamp();
    let ahead = rays::lead(share.scouts);
    if ahead.groups_x + ahead.groups_y > 0 {
        var s = p;
        s.lead_x = ahead.x; s.lead_y = ahead.y; s.scouts_x = ahead.groups_x; s.scout_at = w.scout_at;
        phone::run(q.scout, s, ahead.groups_x + ahead.groups_y, 1);
        w.scout_at = (w.scout_at + ahead.groups_x + ahead.groups_y) & 1048575;
    }
    phone::run_counted(q.thick, p, phone::CONTROL, 160); phone::then();
    let on = more.tree_only;                // where nothing is known yet, a ray that goes on behind the first thing it misses finds more things to ask for
    phone::run_counted(if on { q.ray_on } else { q.ray }, p, phone::CONTROL, 32); phone::then();
    phone::run_counted(q.fill, p, phone::CONTROL, FILL_AT); phone::then(); phone::stamp();
    phone::run_counted(if on { q.sun_on } else { q.sun }, p, phone::CONTROL, 48); phone::then();
    if more.bounces > 0 { phone::run(q.bounce, p, more.bounces, 1); phone::then(); }
    phone::stamp();
    var m = p;
    m.flags = 4;
    phone::run(q.plan, m, 1, 1); phone::then();
    phone::run_counted(q.make, m, phone::CONTROL, 16); phone::then(); phone::stamp();
    if !more.tree_only {
        phone::run(q.glow, p, (w.pixels / 64 + 63) / 64, 1); phone::then();
        all(q.shade, p);
    }
    var s = p;
    s.shift_x = more.mind;
    phone::run(q.sweep, s, SWEEP, 1); phone::then();
    phone::stamp();
    w.check_at = (w.check_at + share.check) & 65535;
    rays::next();
}
fn all(pipe: i32, p: const phone::Push&) { phone::run(pipe, p, rays::world.width / 8, rays::world.height / 8); }

var most_rounds: i64 = 400;                 // for tests: what a slower chip gets done in its time
// Until next to nothing is missing from here, or `most` seconds are over. But at least a few rounds: with fewer, the first pictures are only noise. As rays::build_at.
let LEAST_ROUNDS = 4;
fn build(right: rays::Vec, up: rays::Vec, ahead: rays::Vec, most: f64, fine: f64, new_tree: bool) -> rays::Made {
    var made = rays::Made { 0, 0, 0, 0, 0, false, 0 };
    var many = 4;
    let start = phone::now();
    var fresh = true;
    for round in 400 {
        let gone = phone::now() - start;
        if made.rounds >= most_rounds || (gone > most && (made.rounds >= LEAST_ROUNDS || gone > 5 * most)) { break; }
        if phone::stopped() || !phone::begin() { break; }
        let from = phone::now();
        let rounds = if fresh { 1 } else { many };
        for r in rounds {
            go_to(right, up, ahead);
            if round == 0 && r == 0 && new_tree { start_tree(); }
            picture(rays::Share { fine: fine, .. }, More { fresh: fresh, tree_only: true, .. });
        }
        if !phone::end() { return made; }
        many = clamp((0.15 * rounds / max(phone::now() - from, 0.0001)) as i64, 1, if fresh { 4 } else { 8 });
        for r in rounds { made.ms += phone::ms((r * (PARTS + 1) + 4) as! i32); }
        made.rounds += rounds;
        made.missing = rays::count_of(rays::world.turn - 1).missing;
        if made.missing <= rays::few() && fresh && round > 0 { break; }
        fresh = made.missing <= rays::few();
    }
    made.nodes = phone::word(phone::CONTROL, 16);
    made.used = phone::word(phone::CONTROL, 0);
    made.full = phone::word(phone::CONTROL, 2) != 0;
    made.seconds = phone::now() - start;
    return made;
}

// What the picture `turn` told (plan.comp): at most seven ago.
struct Pick { deep: f64 = 0, sky: bool = true, sun: bool = false, sun_seen: i64 = 0, bright: f64 = 0, stone: f64 = 0 }       // stone: share of the pixels that see stone. deep: metres from the eye along the ray of that pixel
fn picked(turn: i32) -> Pick {
    let at = 640 + (turn & 7) as i64 * 8;
    let where = phone::word(phone::TOLD, at); let look = phone::word(phone::TOLD, at + 1);
    let many = phone::word(phone::TOLD, at + 5) as f64;
    return Pick { deep: pow(2, ((where >> 14) as f64 + 0.5) / 4096), sky: (look & 0x40000000) != 0, sun: (look & 0x41ffffff) == 0x1ffffff, sun_seen: phone::word(phone::TOLD, at + 3), bright: if many > 0 { pow(phone::word(phone::TOLD, at + 4) / many / 4096, 2) } else { 0 }, stone: many as f64 / max(rays::world.pixels, 1) };
}

var complete: Exact;                        // the yardstick itself against the rule
// The newest picture against the same view where every pixel gets its own ray from zero. The stone is complete before that: fine as it should be. As rays::compared.
fn compared(right: rays::Vec, up: rays::Vec, ahead: rays::Vec, fine: f64) -> rays::Match {
    let w = &rays::world;
    rays::forget();
    let nothing = rays::Match { 100, 100, 100, 100, 255, 100, 0, 100, 100, 100, 0, 0, 100, 100 };
    let places = w.places; let slot = w.slot;
    let newest = places[1 - slot];
    w.places = [places[slot], 2 * w.room];
    let made = build(right, up, ahead, 10000, fine, false);
    if made.full { return nothing; }
    if !phone::begin() { return nothing; }
    go_to(right, up, ahead);
    picture(rays::Share { fine: fine, .. }, More { fresh: true, tree_only: true, from_zero: true, .. });
    if !phone::end() { return nothing; }
    complete = exact(1500, true);
    if !phone::begin() { return nothing; }
    rays::forget();
    var p = push(w.eye, w.eye);
    p.at_now = newest; p.at_before = w.places[1 - w.slot];
    all(pipes.compare, p); phone::then();
    if !phone::end() { return nothing; }
    w.places = places; w.slot = slot;
    let n = w.pixels / 100.0;
    let t = phone::TOLD;
    return rays::Match { phone::word(t, 16) / n, phone::word(t, 17) / n, phone::word(t, 18) / n, phone::word(t, 19) / n, phone::word(t, 20) / n / 100, phone::word(t, 21) / n, phone::word(t, 22) / n,
                         phone::word(t, 23) / n, 0, phone::word(t, 25) / n, phone::word(t, 27) / n, phone::word(t, 28) / n, phone::word(t, 30) * 64 / n, phone::word(t, 31) * 16 / n };
}

// Is that really the stone of the rule? Some pixels of the newest picture: the processor works out the field there, with all its digits. It must be next to nothing.
struct Exact { points: i64 = 0, wrong: i64 = 0, worst: f64 = 0, middle: f64 = 0, looked: i64 = 0, through: i64 = 0 }        // worst, middle: how far off the stone a point is, in pixels there. looked: rays, and how many of them went through stone
extern fn float_of(w: u32) -> f64 = "k_float";
fn exact(many: i64, tell: bool) -> Exact {
    let w = &rays::world;
    var out = Exact { .. };
    guard phone::begin() else { return out; }
    var p = push(w.eye, w.eye);
    p.at_now = w.places[1 - w.slot]; p.flags = 32;
    all(pipes.compare, p); phone::then();
    guard phone::end() else { return out; }
    let e = eyes[w.eye];
    let unit = pow(2, e.unit - 904);
    for i in many {
        let x = (i * 7919 + 13) % w.width; let y = (i * 104729 + 7) % w.height;
        let deep = float_of(phone::word(phone::TOLD, 1024 + y * w.width + x));
        if deep == -1 { continue; }
        let way = e.ahead + e.right * ((x + 0.5 - w.width / 2.0) * e.size) - e.up * ((y + 0.5 - w.height / 2.0) * e.size);
        out.looked += 1;
        for k in 1..(if deep < 0 { 24 } else { 9 }) {                               // is there stone before it?
            let s = if deep < 0 { near * pow(1.7, k as f64) } else { pow(2, deep) * unit * (1 - pow(0.6, k as f64)) };
            let before = way * s;
            let f = deep::field_from_eye(before, s * e.size) / (s * e.size);
            if f < -4 { out.through += 1; if tell && out.through < 6 { print("    pixel ", x, " ", y, " looks through stone at ", s, " m: ", f, " pixels deep. It sees ", if deep < 0 { 0.0 } else { pow(2, deep) * unit }, " m"); } break; }
        }
        if deep < 0 { continue; }
        let t = pow(2, deep) * unit;
        let at = way * t;
        let pixel = t * e.size;
        let off = abs(deep::field_from_eye(at, pixel)) / pixel;
        out.points += 1; out.middle += off; out.worst = max(out.worst, off);
        if off > 4 { out.wrong += 1; if tell && out.wrong < 12 { print("    pixel ", x, " ", y, " is ", t, " m away and ", off, " pixels off the stone"); } }
    }
    out.middle /= max(out.points, 1);
    return out;
}
