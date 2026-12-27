// Stage 0: holds 120 pictures a second. After each finished picture it learns what a pixel, a ray and a new node of the tree cost on this chip, now.
// Then it decides how much the next picture may do: how many rays, how large the voxels, how large the picture. It can always do less; it never waits.
import std;
import math;
import numbers;
import phone;
import rays;
namespace hold;

var goal: f64 = 7.0;                        // ms for a picture. What is left of 8.33 is for surprises
let LATE = 1.08;                            // times the goal, 7.6 ms: a picture that takes longer may miss its place on the screen
let WAKING = 1.12;                          // A chip with time to spare lowers its clock. In 0.1.2 the app then did less, and the two held each other down at half the speed. So
                                            // while the chip runs slower than it can, a picture may take this much longer: 94 % of the time, and the chip has a reason to hurry
// One of a hundred pictures may be late, not more. Each late one makes the time for the next ones a little shorter, each one in time gives a tiny bit of it back: that settles where one is
// late for a hundred that are not, whatever the reason was. But never less time than the smallest right picture needs (spare_of): on a chip that is twice as slow new places would stay empty,
// they would cost time again in the next picture, and all pictures would be late.
let EDGE = 1.19;                            // times the goal: 8.33 ms
let LESS = 0.012; let MORE = 0.00012; let LEAST_SPARE = 0.84;
// A phone that gets hot slows its chips down, for minutes. So before that happens, a picture gets a little less work, and the phone stays below that point. Android says how
// close it is: 1 is where it begins to slow down.
var ease: f64 = 1;                          // of the goal
var asked_at: f64 = 0;
fn cool() {
    let now = phone::now();
    if now - asked_at < 2 { return; }
    asked_at = now;
    let warm = phone::ask(phone::ASK_WARMTH);
    if warm > 0.92 { ease = max(ease - 0.03, 0.6); } else if warm < 0.85 { ease = min(ease + 0.01, 1); }
}
fn goal_now(h: Hold&) -> f64 {
    let goal = hold::goal * spare_of(h);
    if ease < 0.95 { return goal * ease; }
    h.slow = if h.colour > 1.15 * h.best { (h.slow + 1) % 1440 } else { 0 };
    if h.slow == 1 { h.slow_at = h.colour; }
    if h.slow == 60 && h.colour > 0.93 * h.slow_at { h.slow = 240; }              // half a second, and it is not faster: a hot chip stays slow, however much it has to do
    return if h.slow > 0 && h.slow < 240 { goal * WAKING } else { goal };         // for 2 seconds at most, and 10 seconds later again
}
let GROW_RAY = 0.5;                         // the work for a ray of grow.comp, in nodes
let GLOW = 0.5;                             // the work for a ray of bounced light and its look at the sun, in rays: it is wide, so it is done after a few steps
let FILL = 0.2;                            // the work to fill a crack, in rays
let MISSING = 0.12;                         // When fewer rays than that miss their stone, every second new pixel gets no ray but is filled. Else each one asks for its stone, or a
                                            // coarse hill would stand before the sky for longer
let AGAIN = 0.008;                          // at least this share of the pixels is looked at again in each picture: each one about once a second
let MOST_AGAIN = 0.04;
let YOUNG_RAYS = 6.0;                       // as in shaders/glow.glsl
let FOR_SCOUTS = 0.18;                       // so much of the work for rays may look ahead, to land that will soon come into view
let FOR_NODES = 0.2;                        // so much of the time may new detail take: 1.4 ms of 7. When rays for new places need the time, as little as this:
let LEAST_NODES = 0.1;
let MANY_NODES = 0.35;                      // and as much as this, when more than twice as much is asked for: in a fast zoom everything is new
let LEAST_RAYS = 0.05;                      // work for rays that every picture gets, however late it is, for each pixel. When somebody zooms out fast, a tenth of each picture is new: the edge waits then
// Old stone goes away by itself (`grow` in rays.goose). Only when a single view already fills more than half of the memory, new detail gets less time: its voxels become larger.
fn sparing() -> f64 { return clamp(1 - (rays::world.base - 0.5) / 0.35 * 0.67, 0.33, 1); }

struct Hold {
    known: bool = false,
    pixel: f64 = 0, ray: f64 = 0, node: f64 = 0, last: f64 = 0,       // ms for a pixel (move, settle, colour), for a ray with its light (a ray where nothing is known counts 2), for a node, and to enlarge the picture
    holes: f64 = 0, poor: f64 = 0, lent: f64 = 0, fills: f64 = 0,       // share of the pixels
    missing: f64 = 1,                       // share of the rays that met stone that is not made yet
    asked: f64 = 0,                         // nodes that the last pictures asked for
    young: f64 = 0, glows: f64 = 0,         // tiles that know next to nothing about their bounced light. Rays for the others
    for_nodes: f64 = 0.2,                   // the share of the time that new detail may take now
    colour: f64 = 0, best: f64 = 0,         // ms to colour a pixel, now and at best: the work is always the same, so this shows the clock of the chip
    fine: f64 = 1,                          // the largest voxel, in pixels
    calm: i64 = 0,                          // pictures in a row for which a larger one would have fitted
    since: i64 = 0, wait: i64 = 240,        // pictures since the last attempt with a larger picture, and how long to wait for the next one
    trial: i64 = 0,                         // pictures left of such an attempt
    spare: f64 = 1,                         // so much of the goal is used: less when pictures were late
    took: f64 = 0, shrunk: i64 = 0,         // ms of the last pictures, and how many pictures ago it went below small_size
    slow: i64 = 0, slow_at: f64 = 0         // for how many pictures the chip has been slower than it can be, and what a colour took at the start of that
}

fn step_size() -> i32 { rays::world.most_width / 16 }
fn least_size() -> i32 { rays::world.most_width / 2 }                   // 256 of 512: never smaller. Only a hot or very slow chip gets there: 120 pictures a second come first
fn small_size() -> i32 { rays::world.most_width / 16 * 10 }              // 320: below that it goes only when pictures truly take too long, not when they might
fn first_size() -> i32 { rays::world.most_width / 4 * 3 }               // 384: where it begins, and what the phone of run 3 has time for
fn pixels_of(width: i32) -> f64 { let exact = width as f64 * rays::world.most_height / rays::world.most_width; return width * ceil(exact / 8) * 8; }

fn learn(old: f64&, new: f64, up: f64) { old += (new - old) * (if new > old { up } else { 0.06 }); }       // quick when it gets worse, slow when it gets better

// `ms`: move, settle, rays, light, make, colour, enlarge, of a finished picture with so many pixels and room for so much work.
fn learned(h: Hold&, ms: const f64[:], c: rays::Count, pixels: f64, room: f64) {
    h.young = max(c.young as f64, h.young * 0.7); h.glows = pixels / 64;
    let pixel = (ms[0] + ms[1] + ms[5]) / pixels;
    let ray = (ms[2] + ms[3]) / (c.load + FILL * c.fills + GLOW * c.glow_rays + 0.001 * pixels);
    let made = min(c.wishes as f64, limit(h));
    let colour = ms[5] / pixels;
    var sum = 0.0;
    for x in ms { sum += x; }
    let up = if sum > goal * 1.1 { 0.7 } else { 0.3 };                           // too late already: believe it at once
    h.took += (sum - h.took) * 0.25;
    h.spare = if sum > EDGE * goal { max(h.spare - LESS, LEAST_SPARE) } else { min(h.spare + MORE, 1) };
    if !h.known { h.pixel = pixel; h.ray = ray; h.last = ms[6]; h.colour = colour; h.best = colour; h.known = true; }
    learn(h.pixel, pixel, up); learn(h.ray, ray, up); learn(h.last, ms[6], up); learn(h.colour, colour, up);
    let all_made = made + c.grow + (if c.grow > 0 { GROW_RAY * 64 * rays::grow_groups() } else { 0.0 });
    if all_made * 5600 > rays::world.room { if h.node == 0 { h.node = ms[4] / all_made; } learn(h.node, ms[4] / all_made, up); }
    h.best = min(h.best * 1.0002, h.colour);
    h.holes = max(c.holes / pixels, h.holes * 0.7); h.poor = max(c.poor / pixels, h.poor * 0.7); h.lent = max(c.lent / pixels, h.lent * 0.7); h.fills = max(c.fills / pixels, h.fills * 0.7);
    h.asked = max(c.wishes as f64, h.asked * 0.7);
    // Without new places nobody knows if the stone beside the picture is ready. So a turn begins with a ray for each new pixel.
    h.missing = if c.holes < 0.002 * pixels { 1.0 } else { max(c.missing as f64 / max(c.rays, 1), h.missing * 0.95) };
}
// What this much work would take on the owner's phone, in ms for each part. The prices are those of its report, run 3 in docs/11, with its chip at full speed. For chips made of
// software, which have other prices: so a test there has as little time as a phone. Since 0.1.8 a ray also asks the rule of the ground (about 40 waves), and a crack asks it (28
// waves). Those two are not measured but counted: a wave is about 156 simple sums, and the phone did 124 of them in a ns.
let RAY_NS = 50.0;
let FILL_NS = 35.0;
let SHADE_NS = 1.6;                         // it was 0.8 before there was bounced light: each pixel now also asks nine tiles for that, and nine pixels for its shadow
fn on_phone(c: rays::Count, wishes: f64, pixels: f64) -> f64[7] {
    let ns = 0.000001 * 569344 / rays::world.room;                               // to ms. Pictures here may be smaller than those of the phone
    let n = pixels;
    let out: f64[7] = [2.0 * n * ns, 3.6 * n * ns, (c.rays * (137.0 + RAY_NS) + c.fills * FILL_NS) * ns, 0.05 + (c.suns + c.scouts) * 137.0 * ns + c.glow_rays * GLOW * 187.0 * ns, 0.02 + (min(c.wishes as f64, wishes) + c.grow + (if c.grow > 0 { GROW_RAY * 64 * rays::grow_groups() } else { 0.0 })) * 390.0 * ns, SHADE_NS * n * ns, 0.68];
    return out;
}
// Nodes for one picture: what fits into its time, and into the memory that is left. A node takes 2 to 3 places there, and three pictures are on their way at once.
fn limit(h: const Hold&) -> f64 {
    let left = max((0.98 * rays::world.most - phone::word(phone::CONTROL, 0)) / 9, 0);
    if h.node == 0 { return min(rays::world.room / 280.0, left); }
    return min(clamp(h.for_nodes * sparing() * goal / max(h.node, 0.000001), rays::world.room / 2800.0, 100000), left);
}

// Work for rays that a good picture needs at least, for each pixel. The picture has to be right even on a chip that is too slow for it.
fn least_work(h: const Hold&) -> f64 { 2.2 * h.holes + FILL * h.fills + 0.25 * min(h.poor, 0.08) + AGAIN }
// ms for a picture of this width with that.
fn least_ms(h: const Hold&, width: i32) -> f64 {
    let n = pixels_of(width);
    return h.last + min(h.node * min(h.asked, limit(h)), LEAST_NODES * goal) + n * (h.pixel + h.ray * least_work(h));
}
fn spare_of(h: const Hold&) -> f64 { return max(h.spare, min(least_ms(h, least_size()) / goal, 0.95)); }

// Voxels grow when more new detail is asked for than fits, the more the faster, and shrink again slowly.
fn finer(fine: f64, asked: f64, nodes: f64) -> f64 { return if asked > nodes { min(fine * clamp(pow(asked / max(nodes, 1), 0.15), 1.03, 1.2), 4) } else if asked < 0.6 * nodes { max(fine * 0.97, 1) } else { fine }; }

// The next picture: its size is set, and its rays are given back.
fn choose(h: Hold&) -> rays::Share {
    var width = rays::world.width;
    if !h.known { return rays::Share { check: 512, wishes: rays::world.room / 280, .. }; }
    let step = step_size();
    let goal = goal_now(h);
    let most = rays::world.most_width;
    h.since += 1; h.shrunk += 1;
    if h.trial > 0 {
        h.trial -= 1;
        if h.trial == 0 && least_ms(h, width) <= goal { h.wait = 240; h.since = h.wait - 60; }      // it fits: try the next one soon
    }
    if h.trial == 0 && least_ms(h, width) > goal && width > least_size() {
        while least_ms(h, width) > goal && width > small_size() { width -= step; }
        if width <= small_size() && h.took > 1.05 * goal && h.shrunk > 16 { width = max(width - step, least_size()); h.shrunk = 0; }
        h.calm = 0;
        if h.since < 120 { h.wait = min(h.wait * 2, 7680); }                   // the last attempt was one too many: wait longer next time
    } else if h.trial == 0 && width < most {
        h.calm = if least_ms(h, width + step) < 0.95 * goal { h.calm + 1 } else { 0 };
        if h.calm > 60 { width += step; h.calm = 0; }
        else if h.colour > 1.12 * h.best && h.since > h.wait && least_ms(h, width + step) < 1.2 * goal {
            width += step; h.since = 0; h.trial = 30;                           // the chip runs slowly because it has little to do. More work may wake it up
        }
    }
    if width != rays::world.width {
        if width > rays::world.width { h.holes += 0.05; h.poor += 0.07; }          // the old picture does not fill the larger one: it tears, and that is work for one picture
        rays::set_size(width);
    }

    let need = h.last + rays::world.pixels * (h.pixel + h.ray * least_work(h));
    h.for_nodes = clamp((goal - need) / goal, LEAST_NODES, if h.asked * h.node > 2 * FOR_NODES * goal { MANY_NODES } else { FOR_NODES });
    var nodes = limit(h);
    var grow = 0.0;
    if rays::world.growing > 0 { grow = 0.4 * nodes; nodes -= grow; }
    h.fine = finer(h.fine, h.asked, nodes);

    let n = rays::world.pixels as f64;
    let calm = if need > 0.9 * goal { 0.1 } else { 0.25 };                        // of the tiles that know their light, so many ask again
    let others = h.last + h.node * (min(h.asked, nodes) + grow) + n * h.pixel + h.ray * GLOW * calm * h.glows;       // ms for everything but rays
    let good = least_work(h) * n;
    var can = max((goal - others) / h.ray, good);                                 // work for rays
    // If that would be too late for the screen, a few of the newest pixels, at the edge, wait for one more picture. Better than a late picture.
    let late = LATE * hold::goal * spare_of(h);
    let tight = width <= small_size() && need > goal && h.took > goal;                             // a chip that is hot or slow: then every second new pixel is filled, and the edge waits longer
    if others + can * h.ray > late { can = max((late - others) / h.ray, min((if tight { 0.35 } else { 0.6 }) * good, LEAST_RAYS * n)); }
    // New places come faster than known when somebody zooms out: then there is up to a fifth more work than planned. But never more than fits before the screen wants its picture.
    var most_work = max((0.985 * EDGE * hold::goal - others) / h.ray - FILL * h.fills * n, 0);
    can = max(can - FILL * h.fills * n, 0.5 * can);                               // the cracks are filled whatever happens
    // New tiles want their light, but in a fast turn they can wait: until then they have the light of those beside them.
    let light = GLOW * YOUNG_RAYS * h.young; let young = clamp(0.2 * can / max(light, 1), 0.1, 1);
    can = max(can - young * light, 0.7 * can); most_work = clamp(most_work - young * light, can, 1.2 * can);
    let scouts = clamp((if tight { 0.5 } else { 1.0 }) * FOR_SCOUTS * can / 100, rays::world.room / 284672.0, 64) as i64;                     // looking ahead comes first. A group is 64 rays, and light rays from half of them
    let holes = clamp((can - 100 * scouts) / max(2 * h.holes * n, 1), 0.08, 1);   // then new places: they show nothing right yet
    var left = max(can - 100 * scouts - 2 * holes * h.holes * n, 0.05 * can);
    let poor = clamp(0.7 * left / max(h.poor * n, 1), 0.02, 1);
    left = max(left - poor * h.poor * n, 0);
    let again = clamp(left / n / (1 + 4 * h.lent), 0.5 * AGAIN, MOST_AGAIN);
    return rays::Share { holes: (holes * 65536) as! i32, poor: (poor * 65536) as! i32, check: (again * 65536) as! i32, room: most_work as! i32, wishes: nodes as! i32, fine: h.fine, scouts: scouts as! i32, half: tight || h.missing < MISSING, grow: grow as! i32, glow: calm, young: young, .. };
}
