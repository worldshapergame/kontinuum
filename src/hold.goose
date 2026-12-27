// Stage 0: holds 120 pictures a second. After each finished picture it learns what a pixel, a ray and a new node of the tree cost on this chip, now.
// Then it decides how much the next picture may do: how many rays, how large the voxels, how large the picture. It can always do less; it never waits.
import std;
import math;
import numbers;
import phone;
import rays;
namespace hold;

var goal: f64 = 7.0;                        // ms for a picture. What is left of 8.33 is for surprises
let LATE = 1.13;                            // times the goal, 7.9 ms: a picture that takes longer may miss its place on the screen
let ALMOST = 1.0;                           // in the endless stone, where a ray costs now more and now less: exactly the goal, or some of the pictures would still be late
let SURE = 7.5;                             // ms: work that takes longer than that is never given out in the endless stone. Before, a picture that raced over the ground in low sunlight, where
let LEAST = 0.08;                           // each ray costs twice as much, got 30 % of the work for a good one, whatever that took, and came late. Now it may be as little as this
let WAKING = 1.12;                          // A chip with time to spare lowers its clock. In 0.1.2 the app then did less, and the two held each other down at half the speed. So
                                            // while the chip runs slower than it can, a picture may take this much longer: 94 % of the time, and the chip has a reason to hurry
fn goal_now(h: Hold&) -> f64 {
    h.slow = if h.colour > 1.15 * h.best { (h.slow + 1) % 1440 } else { 0 };
    if h.slow == 1 { h.slow_at = h.colour; }
    if h.slow == 60 && h.colour > 0.93 * h.slow_at { h.slow = 240; }              // half a second, and it is not faster: a hot chip stays slow, however much it has to do
    return if h.slow > 0 && h.slow < 240 { goal * WAKING } else { goal };         // for 2 seconds at most, and 10 seconds later again
}
let FILL = 0.2;                            // the work to fill a crack, in rays
let MISSING = 0.12;                         // When fewer rays than that miss their stone, every second new pixel gets no ray but is filled. Else each one asks for its stone, or a
                                            // coarse hill would stand before the sky for longer
let AGAIN = 0.008;                          // at least this share of the pixels is looked at again in each picture: each one about once a second
let MOST_AGAIN = 0.04;
let FOR_SCOUTS = 0.18;                       // so much of the work for rays may look ahead, to land that will soon come into view
let FOR_LIGHT = 0.1;                         // and so much of it goes to the light from the stone around
let FOR_NODES = 0.2;                        // so much of the time may new detail take: 1.4 ms of 7. When rays for new places need the time, as little as this:
let LEAST_NODES = 0.1;
// When more than half of the memory for the stone is used, new detail gets less time, down to a third when 85 % are used: larger voxels for a while are better than a full memory.
fn sparing() -> f64 { return clamp(1 - (used() - 0.5) / 0.35 * 0.67, 0.33, 1); }
fn used() -> f64 { return rays::live(); }

struct Hold {
    known: bool = false,
    pixel: f64 = 0, ray: f64 = 0, node: f64 = 0, last: f64 = 0,       // ms for a pixel (move, settle, colour), for a ray with its light (a ray where nothing is known counts 2), for a node, and to enlarge the picture
    holes: f64 = 0, poor: f64 = 0, lent: f64 = 0, fills: f64 = 0,       // share of the pixels
    missing: f64 = 1,                       // share of the rays that met stone that is not made yet
    squares: f64 = 0, tiles: f64 = 0,       // squares of 2 x 2 pixels with a hole, and tiles that sent a ray for their light, for each pixel
    asked: f64 = 0,                         // nodes that the last pictures asked for
    for_nodes: f64 = 0.2,                   // the share of the time that new detail may take now
    colour: f64 = 0, best: f64 = 0,         // ms to colour a pixel, now and at best: the work is always the same, so this shows the clock of the chip
    fine: f64 = 1,                          // the largest voxel, in pixels
    calm: i64 = 0,                          // pictures in a row for which a larger one would have fitted
    since: i64 = 0, wait: i64 = 240,        // pictures since the last attempt with a larger picture, and how long to wait for the next one
    trial: i64 = 0,                         // pictures left of such an attempt
    slow: i64 = 0, slow_at: f64 = 0         // for how many pictures the chip has been slower than it can be, and what a colour took at the start of that
}

fn step_size() -> i32 { rays::world.most_width / 16 }
fn least_size() -> i32 { if rays::world.free { rays::world.most_width / 8 * 5 } else { rays::world.most_width / 4 * 3 } }               // 384 of 512, in the endless stone 320: never smaller, however slow the chip is
// But who races close over the ground sees a completely new picture 120 times a second. Nobody can see details there, so then it may have 256.
fn least_now(h: const Hold&) -> i32 { if rays::world.free && h.holes > 0.5 { rays::world.most_width / 2 } else { least_size() } }
fn first_size() -> i32 { rays::world.most_width / 4 * 3 }
fn pixels_of(width: i32) -> f64 { let exact = width as f64 * rays::world.most_height / rays::world.most_width; return width * ceil(exact / 8) * 8; }

fn learn(old: f64&, new: f64, up: f64) { old += (new - old) * (if new > old { up } else { 0.06 }); }       // quick when it gets worse, slow when it gets better

// `ms`: move, settle, rays, light, make, colour, enlarge, of a finished picture with so many pixels and room for so much work.
fn learned(h: Hold&, ms: const f64[:], c: rays::Count, pixels: f64, room: f64) {
    let pixel = (ms[0] + ms[1] + ms[5]) / pixels;
    let ray = (ms[2] + ms[3]) / (c.load + FILL * c.fills + 0.001 * pixels);
    let made = min(c.wishes as f64, limit(h));
    let colour = ms[5] / pixels;
    var sum = 0.0;
    for x in ms { sum += x; }
    let up = if sum > goal * 1.1 { 0.7 } else { 0.3 };                           // too late already: believe it at once
    if !h.known { h.pixel = pixel; h.ray = ray; h.last = ms[6]; h.colour = colour; h.best = colour; h.known = true; }
    learn(h.pixel, pixel, up); learn(h.ray, ray, up); learn(h.last, ms[6], up); learn(h.colour, colour, up);
    if made * 5600 > rays::world.room { if h.node == 0 { h.node = ms[4] / made; } learn(h.node, ms[4] / made, up); }
    h.best = min(h.best * 1.0002, h.colour);
    h.holes = max(c.holes / pixels, h.holes * 0.7); h.poor = max(c.poor / pixels, h.poor * 0.7); h.lent = max(c.lent / pixels, h.lent * 0.7); h.fills = max(c.fills / pixels, h.fills * 0.7);
    h.squares = max(c.squares / pixels, h.squares * 0.7); h.tiles += 0.3 * (c.lights / pixels - h.tiles);
    h.asked = max(c.wishes as f64, h.asked * 0.7);
    // Without new places nobody knows if the stone beside the picture is ready. So a turn begins with a ray for each new pixel.
    h.missing = if c.holes < 0.002 * pixels { 1.0 } else { max(c.missing as f64 / max(c.rays, 1), h.missing * 0.95) };
}
// What this much work would take on the owner's phone, in ms for each part. The prices are those of its report, run 3 in docs/11, with its chip at full speed. For chips made of
// software, which have other prices: so a test there has as little time as a phone. Since 0.1.8 a ray also asks the rule of the ground (about 40 waves), and a crack asks it (28
// waves). Those two are not measured but counted: a wave is about 156 simple sums, and the phone did 124 of them in a ns.
let RAY_NS = 50.0;
let FILL_NS = 35.0;
fn on_phone(c: rays::Count, wishes: f64, pixels: f64) -> f64[7] {
    let ns = 0.000001 * 569344 / rays::world.room;                               // to ms. Pictures here may be smaller than those of the phone
    let n = pixels;
    let out: f64[7] = [2.0 * n * ns, 3.6 * n * ns, (c.rays * (137.0 + RAY_NS) + c.fills * FILL_NS) * ns, 0.03 + (c.suns + c.scouts) * 137.0 * ns, 0.02 + min(c.wishes as f64, wishes) * 390.0 * ns, 0.8 * n * ns, 0.68];
    return out;
}
// Nodes for one picture: what fits into its time, and into the memory that is left. A node takes 2 to 3 places there, and three pictures are on their way at once.
fn limit(h: const Hold&) -> f64 {
    let left = max((0.95 * rays::world.most - phone::word(phone::CONTROL, 20)) / 9, 0);
    if h.node == 0 { return min(rays::world.room / 280.0, left); }
    return min(clamp(h.for_nodes * sparing() * goal / max(h.node, 0.000001), rays::world.room / 2800.0, 100000), left);
}

// Work for rays that a good picture needs at least, for each pixel. The picture has to be right even on a chip that is too slow for it.
// In the endless stone one ray for each square of new pixels is enough for a moment: a ray, and a light ray.
fn least_work(h: const Hold&) -> f64 { 2.2 * (if rays::world.free { h.squares } else { h.holes }) + FILL * h.fills + 0.25 * min(h.poor, 0.08) + AGAIN }
// ms for a picture of this width with that.
fn least_ms(h: const Hold&, width: i32) -> f64 {
    let n = pixels_of(width);
    return h.last + min(h.node * min(h.asked, limit(h)), LEAST_NODES * goal) + n * (h.pixel + h.ray * least_work(h));
}

// Voxels grow when more new detail is asked for than fits, the more the faster, and shrink again slowly.
fn finer(fine: f64, asked: f64, nodes: f64) -> f64 { return if asked > nodes { min(fine * clamp(pow(asked / max(nodes, 1), 0.15), 1.03, 1.2), 4) } else if asked < 0.6 * nodes { max(fine * 0.97, if rays::world.free { 2.0 } else { 1.0 }) } else { fine }; }

// The next picture: its size is set, and its rays are given back.
fn choose(h: Hold&) -> rays::Share {
    var width = rays::world.width;
    if !h.known { return rays::Share { check: 512, wishes: rays::world.room / 280, .. }; }
    let step = step_size();
    let goal = goal_now(h);
    let most = rays::world.most_width;
    h.since += 1;
    if h.trial > 0 {
        h.trial -= 1;
        if h.trial == 0 && least_ms(h, width) <= goal { h.wait = 240; h.since = h.wait - 60; }      // it fits: try the next one soon
    }
    let least = least_now(h);
    if h.trial == 0 && least_ms(h, width) > goal && width > least {
        while least_ms(h, width) > goal && width > least { width -= step; }
        h.calm = 0;
        if h.since < 120 { h.wait = min(h.wait * 2, 7680); }                   // the last attempt was one too many: wait longer next time
    } else if h.trial == 0 && width < most {
        h.calm = if least_ms(h, width + step) < 0.95 * goal { h.calm + 1 } else { 0 };
        if h.calm > (if rays::world.free { 30 } else { 60 }) { width += step; h.calm = 0; if rays::world.free { h.trial = 24; } }      // the work of tearing passes: look at it only when it is over, or the picture would shrink again at once
        else if h.colour > 1.12 * h.best && h.since > h.wait && least_ms(h, width + step) < 1.2 * goal {
            width += step; h.since = 0; h.trial = 30;                           // the chip runs slowly because it has little to do. More work may wake it up
        }
    }
    if width != rays::world.width {
        if width > rays::world.width { h.holes += 0.05; h.squares += 0.03; h.poor += 0.07; }          // the old picture does not fill the larger one: it tears, and that is work for one picture
        rays::set_size(width);
    }

    let need = h.last + rays::world.pixels * (h.pixel + h.ray * least_work(h));
    h.for_nodes = clamp((goal - need) / goal, LEAST_NODES, FOR_NODES);
    let nodes = limit(h);
    h.fine = finer(h.fine, h.asked, nodes);

    let n = rays::world.pixels as f64;
    let others = h.last + h.node * min(h.asked, nodes) + n * h.pixel;             // ms for everything but rays
    let good = least_work(h) * n;
    var can = max((goal - others) / h.ray, good);                                 // work for rays
    // If that would be too late for the screen, a few of the newest pixels, at the edge, wait for one more picture. Better than a late picture.
    let late = (if rays::world.free { ALMOST } else { LATE }) * hold::goal;
    if others + can * h.ray > late { can = max((late - others) / h.ray, (if rays::world.free { 0.3 } else { 0.6 }) * good); }
    let fits = (SURE - others) / h.ray;
    if rays::world.free && fits > LEAST * good { can = min(can, fits); }          // if not even that fits, it comes late anyway, and doing less would only leave mistakes in the picture for longer
    can = max(can - FILL * h.fills * n, 0.5 * can);                               // the cracks are filled whatever happens
    if rays::world.free {                    // light from the stone around: a tile that gets a ray needs about two, one more for the sun
        let tiles = n / 64;
        rays::world.tiles = clamp(FOR_LIGHT * can / (2 * tiles), 0.02, 0.3);
        can -= 2 * max(tiles * rays::world.tiles, min(h.tiles * n, 0.2 * can / 2));      // tiles that know next to nothing ask, too
    }
    let short = rays::world.free && can < 2.4 * h.squares * n;                    // the endless stone does not wait for detail: there, what is on the screen comes first
    let scouts = if short || rays::world.free && can < 400 { 0 } else { clamp(FOR_SCOUTS * can / 100, 2, 64) as i64 };      // looking ahead comes first, unless it would take all there is. A group is 64 rays, and light rays from half of them
    var holes = clamp((can - 100 * scouts) / max(2 * h.holes * n, 1), 0.25, 1);   // then new places: they show nothing right yet
    var used = 2 * holes * h.holes * n;
    if rays::world.free {                    // first a ray and a light ray for each square of them, then one for each of its other pixels. They may take most of what is left: a pixel that has to wait costs as much later
        let room = max(can - 100 * scouts, 0.0); let firsts = max(2 * h.squares * n, 1); let rest = max((h.holes - h.squares) * n, 1);
        let most = 0.85 * room; let more = clamp((most - firsts) / rest, 0, 1);
        holes = if most < firsts { 0.25 * most / firsts } else { 0.25 + 0.75 * more };
        used = min(most, firsts) + more * rest;
    }
    var left = max(can - 100 * scouts - used, 0.05 * can);
    let poor = clamp(0.7 * left / max(h.poor * n, 1), if rays::world.free { 0.004 } else { 0.02 }, 1);
    left = max(left - poor * h.poor * n, 0);
    let again = clamp(left / n / (1 + 4 * h.lent), 0.5 * AGAIN, MOST_AGAIN);
    return rays::Share { holes: (holes * 65536) as! i32, poor: (poor * 65536) as! i32, check: (again * 65536) as! i32, room: (if rays::world.free { max(can - 100 * scouts, 0.0) * 1.1 + 64 } else { can * 1.2 }) as! i32, wishes: nodes as! i32, fine: h.fine, scouts: scouts as! i32, half: !rays::world.free && h.missing < MISSING, .. };
}
