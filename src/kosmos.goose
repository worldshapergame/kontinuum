// Stage 1: a kosmos. One bare planet with a sun, without a smallest and without a largest size.
// One finger looks around, or adds and carves stone. Two fingers take hold of the stone: apart is nearer, together is farther away, and the place between them stays between them.
// The stick and the arrows move, with the speeds of walk mode (0.1.7), made as much smaller or larger as the eye is: so a grain feels as a hill does.
// All of it is kept in a small file (native/kosmos.cpp). Only what the hands did is in it.
import std;
import math;
import phone;
import numbers;
import rays;
import deep;
import hold;
import walk;
namespace kosmos;

struct Touch {                              // what the fingers did since the last picture (native/play.c). x, y: of the screen, 0 to 1
    right: f64 = 0, ahead: f64 = 0, up: f64 = 0, down: f64 = 0,          // the stick and the arrows
    turn_x: f64 = 0, turn_y: f64 = 0,                                    // turned, right and up
    fingers: f64 = 0,                                                    // on the world, not on a button
    grab: f64 = 0,                                                       // counts how often two fingers took hold of the stone
    held: f64 = 0,                                                       // 1: they still do
    x0: f64 = 0, y0: f64 = 0, x1: f64 = 0, y1: f64 = 0, scale: f64 = 1,   // the middle between them, when they took hold and now, and how much farther apart they are than in the last picture
    button: f64 = 0,                                                     // 1: plus is held, -1: minus
    tool: f64 = 0, brush: f64 = 1,                                       // 0: look, 1: add, 2: carve. brush: 0 to 2, small to large
    home: f64 = 0                                                        // counts how often "Home" was tapped
}
struct Hand { what: f64 = 0, x: f64 = 0, y: f64 = 0 }                         // 0: the finger comes, 1: it moves, 2: it leaves
struct Seen { v: f64[12] }                  // for the file: right, up, ahead, then log2 of how far the ground is
extern fn touched(out: Touch&) = "k_touched";
extern fn hand(out: Hand&) -> bool = "k_hand";
extern fn tell(what: i32, v: f64) = "k_play_tell";     // for the words on the screen, in the order of TELL_*
extern fn file_open(path: const u8[:]) -> i32 = "k_kosmos_open";
extern fn file_view(out: Seen&) = "k_kosmos_view";
extern fn file_save(view: const Seen&) = "k_kosmos_save";
extern fn file_add() -> bool = "k_kosmos_add";                                  // true: that is not possible now, the whole file has to be written
extern fn file_bytes(of_journal: bool) -> i64 = "k_kosmos_bytes";
extern fn file_trouble() -> i32 = "k_kosmos_trouble";
extern fn file_close() = "k_kosmos_close";
let TELL_SPEED: i32 = 0; let TELL_WIDTH: i32 = 1; let TELL_FPS: i32 = 2; let TELL_BYTES: i32 = 3; let TELL_STROKES: i32 = 4; let TELL_END: i32 = 5; let TELL_TROUBLE: i32 = 6; let TELL_FULL: i32 = 7;

let EYE: i32 = 64; let HOME: i32 = 70;        // places (deep.goose). 71 and 72 belong to the file
let HELD: i32 = 73; let FROM: i32 = 74; let TO: i32 = 75;                       // what the fingers hold; the two ends of the newest piece of a stroke
let TALL = 0.9326153163;                    // 2 tan 25 degrees: how high the picture is, one unit away
let STAND = 1.7;                            // metres: the eye of a person. All speeds are meant for this height
let FARTHEST = 100.6;                       // log2 of units: 10^27 m, more than what light has seen since the beginning
let DEEPEST: i32 = -3900;                   // the smallest unit is 2^this: 10^-1177 m. The numbers of a place end soon after it

struct Game {
    right: rays::Vec, up: rays::Vec, ahead: rays::Vec,        // how the head is turned
    level: rays::Vec, leveled: bool,          // which way was up in the last picture, if that is known
    size: f64,                              // log2 of how far the stone is, in units, when the eye last stood still or zoomed: that says how large the eye is
    grab: f64, sky: bool, star: bool, rate: f64,      // the last hold; there was only sky under the fingers; and there it is the sun that is held; how fast it zooms, as a logarithm for each second
    aimed: f64, pressed: f64,               // seconds since the buttons looked where they zoom to, and since one is held
    home: f64,
    drawing: bool, first: i32, piece: i32, kind: i32, thick: f64, grid: i32, deep_at: f64,      // the stroke: strokes before it, its newest piece, its size (log2), its grid, and how far away the last place was (log2)
    end_at: i32,                            // 0, 1: the zoom has come to the last size there is, inward or outward. Else -1
    speed: f64,                             // m/s, log10
    lost: bool,                             // the eye jumped away while a finger was drawing: that finger does nothing any more
    changed: bool                           // since the file was written
}
var g: Game;
var trail: rays::Vec[>..];                        // where the finger was since the newest piece began, in steps of its grid

fn turned(v: rays::Vec, axis: rays::Vec, a: f64) -> rays::Vec { return v * cos(a) + rays::cross(axis, v) * sin(a) + axis * (rays::dot(axis, v) * (1 - cos(a))); }
fn turn(axis: rays::Vec, a: f64) {
    if a == 0 { return; }
    g.ahead = rays::unit(turned(g.ahead, axis, a)); let up = turned(g.up, axis, a);
    g.right = rays::unit(rays::cross(g.ahead, up)); g.up = rays::cross(g.right, g.ahead);
}
fn wide() -> f64 { return TALL * rays::world.most_width / rays::world.most_height; }
fn direction(x: f64, y: f64) -> rays::Vec { return rays::unit(g.ahead + g.right * ((x - 0.5) * wide()) - g.up * ((y - 0.5) * TALL)); }
fn log2_of(v: f64) -> f64 { return log(max(v, 1e-300)) / log(2.0); }

// ── The zoom ────────────────────────────────────────────────────────────────────────────

// The fingers take hold of what is there in this direction. In the sky there is nothing to hold: then it is the ground below, the planet, or the sun.
fn take(d: rays::Vec) {
    var n = rays::Vec { 0, 0, 0 };
    let far = deep::cast(d, rays::world.size, -1, n);
    let e = deep::unit();
    var to = d * far;
    g.sky = far <= 0;
    if g.sky {
        var down = rays::Vec { 0, 0, 0 }; var sun = rays::Vec { 0, 0, 0 };
        deep::from_middle(EYE, false, e, down); deep::from_middle(EYE, true, e, sun);
        let to_sun = rays::unit(sun * -1.0);
        g.star = rays::dot(d, to_sun) > 0.985;
        to = if g.star { to_sun * max(deep::near(true), 0) } else { rays::unit(down) * (0 - abs(deep::near(false))) };
    }
    deep::same(HELD, EYE); deep::go(HELD, to, e);
}
// So many times nearer to what is held, and it stands in direction `to` afterwards.
fn zoom(scale: f64, to: rays::Vec, straight: bool) {
    let e = deep::unit();
    g.end_at = -1;
    if scale > 1 && e <= DEEPEST { g.end_at = 0; return; }
    var v = rays::Vec { 0, 0, 0 };
    deep::apart(HELD, EYE, e, v);
    let far = sqrt(rays::dot(v, v));
    if !(far > 0) { return; }
    if scale < 1 && log2_of(far) + e > FARTHEST { g.end_at = 1; return; }
    let s = clamp(scale, 0.2, 5);
    let way = v - (if straight || g.sky { v / far } else { to }) * (far / s);
    deep::go(EYE, way, e);
}

// ── One picture ─────────────────────────────────────────────────────────────────────────

fn move(dt: f64, t: const Touch&) {
    var middle = rays::Vec { 0, 0, 0 };
    deep::from_middle(EYE, false, 0, middle);
    let far = max(sqrt(rays::dot(middle, middle)), 1);
    var up = middle / far;
    if !g.leveled { deep::look(EYE); }                                               // after a jump nothing is known about this place yet
    deep::upright(g.size, up);
    if g.leveled {                                                                  // up is somewhere else for the smaller eye: the head goes along, around what the fingers hold
        let axis = rays::cross(g.level, up); let much = sqrt(rays::dot(axis, axis));
        if much > 1e-9 {
            let a = atan2(much, rays::dot(g.level, up));
            turn(axis / much, a);
            if t.held != 0 || t.button != 0 || abs(g.rate) > 0.08 {
                var v = rays::Vec { 0, 0, 0 }; let now = deep::unit();
                deep::apart(HELD, EYE, now, v);
                if log2_of(rays::dot(v, v)) < 60 { let way = v - turned(v, axis / much, a); deep::go(EYE, way, now); }
            }
        }
    }
    g.level = up; g.leveled = true;
    let near_ground = clamp(1.4 - (far - rays::RADIUS) / rays::RADIUS, 0, 1);       // 1: there is an up and a down. 0: this is space

    // The head.
    if t.turn_x != 0 || t.turn_y != 0 {
        turn(rays::unit(g.up * (1 - near_ground) + up * near_ground), 0 - t.turn_x);
        var tilt = t.turn_y;
        if near_ground > 0.5 { let p = asin(clamp(rays::dot(g.ahead, up), -1, 1)); tilt = clamp(p + tilt, -1.55, 1.55) - p; }
        turn(g.right, tilt);
    }
    if near_ground > 0 && t.held == 0 {                                             // it comes level again by itself
        let level = 1 - rays::dot(g.ahead, up) * rays::dot(g.ahead, up);
        turn(g.ahead, atan2(rays::dot(g.right, up), rays::dot(g.up, up)) * min(1.0, 4 * dt) * near_ground * level * level);
    }

    // The stick and the arrows. Lengths in units of 2^e.
    let d = walk::drive(t.right, t.ahead, t.up - t.down, dt);
    let e = floor(g.size) as i64 as! i32;
    let much = pow(2.0, g.size - e) / STAND * dt;
    var least = g.size - 1.8;                                                       // log2: how near the stone may come
    var stood = t.right == 0 && t.ahead == 0 && t.up == t.down;
    if d.flat > 0 {
        let long = d.flat * much;
        if near_ground > 0.5 {                                                     // over the ball
            var ahead = g.ahead - up * rays::dot(g.ahead, up);
            if rays::dot(ahead, ahead) < 0.06 { ahead = (g.up - up * rays::dot(g.up, up)) * (if rays::dot(g.ahead, up) < 0 { 1.0 } else { -1.0 }); }
            ahead = rays::unit(ahead);
            let go = rays::unit(rays::cross(ahead, up) * walk::right + ahead * walk::ahead);
            let angle = long * pow(2.0, e as f64) / far;
            var way = go * long;
            if angle > 0.000001 { way = (go * sin(angle) - up * (1 - cos(angle))) * (long / angle); }
            deep::go(EYE, way, e);
            turn(rays::cross(up, go), angle);
        } else { let way = rays::unit(g.right * walk::right + g.ahead * walk::ahead) * long; if log2_of(far) < FARTHEST { deep::go(EYE, way, e); } }
    }
    if d.lift != 0 && (d.lift < 0 || log2_of(far) < FARTHEST) { let way = up * (d.lift * much); deep::go(EYE, way, e); }
    g.speed = log2_of(max(d.flat, abs(d.lift)) * pow(2.0, g.size - e) / STAND) * 0.30103 + e * 0.30103 - 3.3113;

    // Two fingers, the buttons, and what is left of a swing.
    var zoomed = false; var by = 1.0;
    if t.grab != g.grab { g.grab = t.grab; g.rate = 0; take(direction(t.x0, t.y0)); }
    if t.held != 0 || t.scale != 1 {
        by = t.scale;
        zoom(by, direction(t.x1, t.y1), false);
        g.rate += (log(t.scale) / dt - g.rate) * 0.3;
        zoomed = true;
    } else if t.button != 0 {
        if g.pressed == 0 || g.aimed > 0.25 { take(g.ahead); g.aimed = 0; }
        g.pressed += dt; g.aimed += dt;
        g.rate = t.button * min(1.2 + 1.2 * g.pressed, 5.0);                         // at first twice as near in half a second, later 7 times twice in each second
        by = exp(g.rate * dt);
        zoom(by, g.ahead, true);
        zoomed = true;
    } else {
        if t.fingers > 0 { g.rate = 0; }
        if g.pressed > 0 { g.rate *= 0.3; }
        g.pressed = 0;
        if abs(g.rate) > 0.08 { by = exp(g.rate * dt); zoom(by, g.ahead, true); g.rate *= exp(-2.5 * dt); zoomed = true; } else { g.rate = 0; }
    }
    if by < 1 && g.sky && !g.star && far > 1.2 * rays::RADIUS {                      // out into space: the head turns to the planet, so that one sees it get small
        let axis = rays::cross(g.ahead, up * -1.0); let much = sqrt(rays::dot(axis, axis));
        if much > 1e-6 { turn(axis / much, atan2(much, 0 - rays::dot(g.ahead, up)) * (1 - pow(by, 1.5))); }
    }
    if zoomed {
        var v = rays::Vec { 0, 0, 0 };
        deep::apart(HELD, EYE, deep::unit(), v);
        least = 0.5 * log2_of(rays::dot(v, v)) + deep::unit() - 4.5;
        g.changed = true;
    } else if !stood { g.changed = true; }

    // Never into the stone, and never into the sun.
    let at = floor(least) as i64 as! i32;
    var near = deep::keep_out(EYE, pow(2.0, least - at), at);
    let real = log2_of(near) + at;                                                  // log2 of how far the stone is
    if d.flat > 0 && d.lift == 0 && !zoomed && near_ground > 0.5 && real > g.size && real < 25 {      // the ground goes down: so does the eye, softly
        let way = up * (0 - (pow(2.0, real - e) - pow(2.0, g.size - e)) * min(1.0, 2 * dt));
        deep::go(EYE, way, e);
    }
    let into = deep::near(true);
    let sun_e = deep::unit();
    let hot = 0.2 * rays::SUN_WIDE * pow(2.0, 0.0 - sun_e);
    if into < hot { var out = rays::Vec { 0, 0, 0 }; deep::from_middle(EYE, true, sun_e, out); let way = rays::unit(out) * (hot - into); deep::go(EYE, way, sun_e); }
    if zoomed || stood { g.size = real; }
}

// ── The hand ────────────────────────────────────────────────────────────────────────────

let BRUSHES: f64[3] = [0.016, 0.05, 0.15];  // the radius of the ball, of how far away the stone is: the same on the screen at every size
let THIN = 1.0;                             // steps of the grid, each an eighth of the ball or less: so much a stroke may differ from the way of the finger

// The stroke is finished, and it is in the file at once.
fn end_stroke() {
    if !g.drawing { return; }
    g.drawing = false;
    if file_add() { save(); }
}
fn draw(t: const Touch&) {
    var h = Hand { .. };
    for go in 3 {                           // of a fast finger the last places wait for the next picture
        if !hand(h) { return; }
        if h.what == 2 { end_stroke(); g.lost = false; continue; }
        if h.what == 0 { g.drawing = false; g.lost = false; g.first = deep::strokes(); }
        if g.lost { continue; }
        var n = rays::Vec { 0, 0, 0 };
        let look = direction(h.x, h.y);
        let far = deep::cast(look, rays::world.size, g.first, n);                        // the stone as it was before this stroke
        if far <= 0 { continue; }
        let e = deep::unit();
        let away = log2_of(far) + e;
        let to = look * far;
        if !g.drawing {
            if h.what != 0 && g.first == deep::strokes() && t.tool == 0 { continue; }
            g.kind = if t.tool == 2 { 2 } else { 1 };
            g.thick = min(floor((away + log2_of(BRUSHES[clamp(t.brush as i64, 0, 2)])) * 4 + 0.5) / 4, 29);
            g.grid = (floor(g.thick) as i64 - 3) as! i32;
        }
        deep::same(TO, EYE); deep::go(TO, to, e); deep::snap(TO, g.grid);
        var way = rays::Vec { 0, 0, 0 };
        if g.drawing {
            deep::apart(TO, FROM, g.grid, way);
            let last = if trail.len > 0 { trail[trail.len - 1] } else { rays::Vec { 0, 0, 0 } };
            let on = way - last;
            let moved = sqrt(rays::dot(on, on));
            if moved < 1 { continue; }                                               // too little to matter
            if abs(away - g.deep_at) > 0.7 && moved > 32 { g.drawing = false; }           // from a near rock to a far hill: a new stroke, not a bridge
        }
        g.deep_at = away;
        g.changed = true;
        if !g.drawing {
            g.drawing = true;
            deep::same(FROM, TO);
            trail.clear();
            g.piece = deep::stroke(g.kind, g.thick, FROM, TO, false);
        } else {
            // Does a straight line from the beginning of this piece to here pass all places in between?
            let long = rays::dot(way, way);
            var straight = trail.len < 64;
            for p in trail {
                let along = clamp(rays::dot(p, way) / max(long, 1), 0, 1);
                let off = p - way * along;
                if rays::dot(off, off) > THIN * THIN { straight = false; break; }
            }
            if straight { deep::stroke_to(g.piece, TO); trail.push(way); }
            else {
                let last = trail[trail.len - 1];
                deep::go(FROM, last, g.grid); deep::snap(FROM, g.grid);
                g.piece = deep::stroke(g.kind, g.thick, FROM, TO, true);
                trail.clear(); trail.push(way - last);
            }
        }
        if g.piece < 0 { tell(TELL_FULL, 1); end_stroke(); return; }
    }
}

// ── From the beginning to the end ───────────────────────────────────────────────────────

fn save() {
    var s = Seen { [0; 12] };
    for v, i in [g.right, g.up, g.ahead] { s.v[3 * i] = v.x; s.v[3 * i + 1] = v.y; s.v[3 * i + 2] = v.z; }
    s.v[9] = g.size;
    file_save(s);
    g.changed = false;
}
fn go_home() {
    if g.drawing { end_stroke(); g.lost = true; }
    let w = &rays::world;
    deep::same(EYE, HOME);
    let tilt = 0.12;
    g.right = w.side; g.ahead = rays::unit(w.ahead * cos(tilt) - w.up * sin(tilt)); g.up = rays::cross(g.right, g.ahead);
    g.size = log2_of(STAND * rays::UNIT); g.rate = 0; g.end_at = -1; g.leveled = false;
}
// Opens the kosmos in this file, or begins a new one. Gives back what `file_open` says.
fn begin(path: const u8[:]) -> i32 {
    let w = &rays::world;
    rays::sun_at(w.up * 0.58 + w.side * 0.62 - w.ahead * 0.53);                      // morning, with the sun behind the right shoulder: so stone shows its shape
    let ground = deep::ground(w.up.x * rays::RADIUS, w.up.y * rays::RADIUS, w.up.z * rays::RADIUS, w.up.x, w.up.y, w.up.z);
    let home = w.up * (rays::RADIUS + ground + STAND * rays::UNIT);
    deep::local(HOME, home.x, home.y, home.z); deep::snap(HOME, 0);
    g = Game { right: w.side, up: w.up, ahead: w.ahead, level: w.up, leveled: false, size: 0, grab: 0, sky: false, star: false, rate: 0, aimed: 0, pressed: 0, home: 0, drawing: false, first: 0, piece: -1, kind: 1, thick: 0, grid: 0, deep_at: 0, end_at: -1, speed: 0, lost: false, changed: true };
    go_home();
    let how = file_open(path);
    deep::cuts_done();
    if how == 1 {
        var s = Seen { [0; 12] };
        file_view(s);
        g.right = rays::unit(rays::Vec { s.v[0], s.v[1], s.v[2] }); g.ahead = rays::unit(rays::Vec { s.v[6], s.v[7], s.v[8] });
        g.up = rays::unit(rays::cross(g.right, g.ahead)); g.right = rays::cross(g.ahead, g.up);
        g.size = s.v[9]; g.leveled = false;
        g.changed = false;
    } else if how != -2 { save(); }
    var t = Touch { .. };
    touched(t);                             // forget what came before
    g.grab = t.grab; g.home = t.home;
    var h = Hand { .. };
    while hand(h) {}
    walk::stand_still();
    rays::go_free(EYE, g.right, g.ahead);
    return how;
}
// Moves everything on by dt seconds and sets the eye for the next picture. Gives back if it is a jump, so that nothing of the picture before can be used.
fn next(dt: f64) -> bool {
    var t = Touch { .. };
    touched(t);
    var jump = false;
    if t.home != g.home { g.home = t.home; go_home(); jump = true; }
    move(dt, t);
    draw(t);
    rays::go_free(EYE, g.right, g.ahead);
    return jump;
}
// Numbers for the words on the screen.
fn say_all(fps: f64) {
    var n = rays::Vec { 0, 0, 0 };
    let far = deep::cast(g.ahead, rays::world.size, -1, n);
    let e = deep::unit();
    tell(TELL_WIDTH, (log2_of((if far > 0 { far } else { abs(deep::near(false)) }) * wide()) + e) * 0.30103 - 3.3113);
    tell(TELL_SPEED, g.speed); tell(TELL_FPS, fps); tell(TELL_BYTES, file_bytes(false) + file_bytes(true)); tell(TELL_STROKES, deep::strokes()); tell(TELL_END, g.end_at); tell(TELL_TROUBLE, file_trouble());
}
