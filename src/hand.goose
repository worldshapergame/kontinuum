// Stage 1: the hand. A finger on the stone carves or adds with a round brush that is always as wide on the screen as a finger. So it is a grain or a mountain, just as the view is.
// A stroke is the way of the finger over the stone as it was before the stroke. Only a few points of it are kept, exact to an eighth of the brush (docs/05-KOSMOS-FILE.md).
import std;
import math;
import rays;
import far;
import kosmos;
namespace hand;

let CARVE: i32 = 0; let ADD: i32 = 1;
let WIDE = 0.042;                           // the radius of the brush, of the height of the screen
let MOST_SIZE: i32 = 113;                   // the largest brush: 730 km, a bit less than the planet

var busy: bool = false;                     // a stroke is being drawn
var kind: i32 = 0; var size: i32 = 0; var grid: i32 = 0;
var first: i32 = 0;                         // its first piece: what is behind that does not count for the finger
var fixed: rays::Vec; var newest: rays::Vec; // the last two points, in units of the grid, seen from where the stroke began
var open_end: bool = false;                 // the newest point may still move on
var between: rays::Vec[>..];                 // where the finger was since the fixed point
var at_x: f64 = 0; var at_y: f64 = 0;       // where the finger was in the last picture
var taking: i32 = 0;                        // so many strokes are still to be taken away

fn radius() -> f64 { return 8.0 + 2 * (size & 3); }                             // of the brush, in units of the grid

// What the finger points at: in units of the grid, seen from the start of the stroke. t: how far, below 0: nothing is there.
fn pointed(x: f64, y: f64, skip: i32) -> f64, rays::Vec {
    let d = kosmos::look_through(x, y);
    let l = far::list(d);
    let t = far::trace(kosmos::DRAWN, l, kosmos::pixel(), 1e30, skip);
    if t < 0 || far::hit() == 1 { return -1, d; }                               // not the sun
    return t, d * t;
}
// The stone changes where this piece is. back: it is taken away.
fn touch(piece: i32, back: bool) {
    if kosmos::changes >= 4 { return; }
    var one: f64[3] = [0; 3]; var two: f64[3] = [0; 3];
    let r = far::piece(piece, kosmos::DRAWN, kosmos::you.low, one, two);
    kosmos::change(one, two, r, (far::piece_kind(piece) == ADD) != back);
}
fn put(p: rays::Vec, replace: bool) { far::point(floor(p.x + 0.5) as i64 as! i32, floor(p.y + 0.5) as i64 as! i32, floor(p.z + 0.5) as i64 as! i32, replace); }

fn begin(x: f64, y: f64) -> bool {
    let t, v = pointed(x, y, 2147483647);
    if t < 0 { return false; }
    let r = clamp(kosmos::log2_(t * WIDE * 2 * tan(25.0 * PI / 180)) + kosmos::you.low, -4000, 40);
    let whole = floor(r);
    size = min(4 * (whole as i64 as! i32 - 2) + floor(4 * (kosmos::two(r - whole) - 1) + 0.5) as i64 as! i32, MOST_SIZE);
    grid = (size >> 2) - 1;
    let l = far::list(v);
    far::round_to(kosmos::BASE, kosmos::DRAWN, l, kosmos::you.low, grid);
    far::begin_stroke(kind, size, grid, kosmos::BASE);
    first = far::pieces();
    far::point(0, 0, 0, false);
    fixed = rays::Vec { 0, 0, 0 }; newest = fixed; open_end = false; between.clear();
    touch(first, false);
    busy = true;
    return true;
}
fn away(a: rays::Vec, b: rays::Vec, p: rays::Vec) -> f64 {                      // from the line a b
    let v = b - a; let all = rays::dot(v, v);
    let k = if all > 0 { clamp(rays::dot(p - a, v) / all, 0, 1) } else { 0.0 };
    return kosmos::length(p - a - v * k);
}
// One more place where the finger is. false: it jumped, to stone that is far behind or before the last one.
fn go_on(x: f64, y: f64) -> bool {
    let t, v = pointed(x, y, first);
    if t < 0 { return true; }
    let to_grid = kosmos::two(kosmos::you.low - grid);
    let p = far::way(kosmos::DRAWN, kosmos::BASE, grid) + v * to_grid;
    let last = if between.len > 0 { between[between.len - 1] } else { fixed };
    let gone = kosmos::length(p - last);
    if gone > 12 * radius() || kosmos::length(p) > 1e9 { return false; }
    if gone < 0.15 * radius() { return true; }
    var good = open_end;                    // is one straight piece still enough?
    if good { for q in between { if away(fixed, p, q) > 0.125 * radius() { good = false; break; } } }
    if good { touch(far::pieces() - 1, true); }
    else if open_end { fixed = newest; between.clear(); }
    put(p, good);
    touch(far::pieces() - 1, false);
    newest = p; between.push(p); open_end = true;
    return true;
}
fn finish() { busy = false; }

// What the finger did since the last picture. A picture has room for four changes: what is left waits for the next one.
struct Event { what: i32, x: f64, y: f64 }
let DOWN: i32 = 1; let MOVED: i32 = 2; let UP: i32 = 3; let NOT_MEANT: i32 = 4;  // the last: a second finger came, it is a pinch
var events: Event[>..];
var next: i64 = 0;
fn did(what: i32, x: f64, y: f64) { events.push(Event { what, x, y }); }

// Between kosmos::aim and kosmos::picture. Gives back whether a stroke is finished now, or taken away.
fn step() -> bool {
    let before = kosmos::changes;
    var done = false;
    if taking > 0 && !busy { done = take_away(); }
    else {
        while next < events.len && kosmos::changes <= 2 {
            let e = events[next];
            if e.what == DOWN { if !busy && begin(e.x, e.y) { at_x = e.x; at_y = e.y; } }
            else if e.what == MOVED && busy {
                let dx = e.x - at_x; let dy = e.y - at_y;
                let far_off = sqrt(dx * dx * 0.2 + dy * dy) / WIDE;              // brushes on the screen
                let part = min(0.6 / max(far_off, 0.001), 1);                    // the way of a fast finger is cut into pieces
                at_x += dx * part; at_y += dy * part;
                if !go_on(at_x, at_y) { finish(); done = true; begin(at_x, at_y); continue; }        // it jumped to other stone: a new stroke
                if part < 1 { continue; }
            } else if (e.what == UP || e.what == NOT_MEANT) && busy {
                finish(); done = true;
                if e.what == NOT_MEANT { taking += 1; }
            }
            next += 1;
        }
        if next >= events.len { events.clear(); next = 0; }
    }
    if kosmos::changes != before || done { far::anchor_strokes(); kosmos::sent = false; }
    return done;
}
fn whole() -> i32 { return far::strokes() - (if busy { 1 } else { 0 }); }       // strokes that are finished
// Undo: the newest stroke goes back the way it came, point by point.
fn take_away() -> bool {
    if far::strokes() == 0 { taking = 0; return false; }
    while kosmos::changes < 4 {
        let n = far::strokes();
        touch(far::pieces() - 1, true);
        if far::take_point() < n { taking -= 1; return true; }
    }
    return false;
}
