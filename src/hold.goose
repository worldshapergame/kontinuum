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
let WAKING = 1.12;                          // A chip with time to spare lowers its clock. In 0.1.2 the app then did less, and the two held each other down at half the speed. So
                                            // while the chip runs slower than it can, a picture may take this much longer: 94 % of the time, and the chip has a reason to hurry
fn goal_now(h: Hold&) -> f64 {
    h.slow = if h.colour > 1.15 * h.best { (h.slow + 1) % 1440 } else { 0 };
    if h.slow == 1 { h.slow_at = h.colour; }
    if h.slow == 60 && h.colour > 0.93 * h.slow_at { h.slow = 240; }              // half a second, and it is not faster: a hot chip stays slow, however much it has to do
    return if h.slow > 0 && h.slow < 240 { goal * WAKING } else { goal };         // for 2 seconds at most, and 10 seconds later again
}
var coming: f64 = 0; var came: f64 = 0;     // so much of the next picture is new because the eye turns, and so much of the one that `learned` is told about was
var opening: f64 = 0;                       // so much of the next picture will be cracks, because you zoom in
var renewing: f64 = 0;                      // and so much of it gets a new grid of rays, because what is there is only copied (settle.comp)
var between: f64 = 1;                       // of the picture that `learned` is told about: so much of the ground between the rays asked the rule
var cracks: f64 = 1; var steps: f64 = 0; var fill_steps: f64 = 0;     // and of the cracks. Steps of all rays, and of those pixels
var lights: f64 = 0;                        // light rays for the bounced light of the next picture
var brush: f64 = 0;                         // and how much of that the brush took lately
var extra: f64 = 0;                         // ms of other work in the next picture: the brush of Stage 1
let FILL = 0.2;                            // the work to fill a crack, in rays
let RAY = 1.36;                             // In a kosmos work is counted in light rays: a ray is more, because it also asks the rule of the ground, and a pixel that only asks the rule is less
let RULE = 0.26;
let PLAIN = 0.04;                           // and one that is only drawn between the rays
let GRID = 1.25 * (RAY + 1) / 16;           // a new place there: one ray and one light ray for 4 x 4 pixels. A strip of them has a border on both sides, so it is a quarter more
fn shared(rule: f64, plain: f64, part: f64) -> f64 { return rule * part + plain * (1 - part); }       // of the new places `between` ask the rule. Of the cracks at least half do
let TILES = 0.06;                           // what the bounced light takes for each pixel, whatever happens, measured in h.pixel
let MISSING = 0.12;                         // When fewer rays than that miss their stone, every second new pixel gets no ray but is filled. Else each one asks for its stone, or a
                                            // coarse hill would stand before the sky for longer
let AGAIN = 0.008;                          // at least this share of the pixels is looked at again in each picture: each one about once a second
let MOST_AGAIN = 0.04;
let FOR_SCOUTS = 0.18;                       // so much of the work for rays may look ahead, to land that will soon come into view
let FOR_NODES = 0.2;                        // so much of the time may new detail take: 1.4 ms of 7. When rays for new places need the time, as little as this:
let LEAST_NODES = 0.1;
// When more than half of the memory for the stone is used, new detail gets less time, down to a third when 85 % are used: larger voxels for a while are better than a full memory.
fn sparing() -> f64 { return clamp(1 - (used() - 0.5) / 0.35 * 0.67, 0.33, 1); }
fn used() -> f64 { phone::word(phone::CONTROL, 0) as f64 / rays::world.most }

struct Hold {
    known: bool = false,
    pixel: f64 = 0, ray: f64 = 0, node: f64 = 0, last: f64 = 0,       // ms for a pixel (move, settle, colour), for a ray with its light (a ray where nothing is known counts 2), for a node, and to enlarge the picture
    holes: f64 = 0, poor: f64 = 0, lent: f64 = 0, fills: f64 = 0,       // share of the pixels
    missing: f64 = 1,                       // share of the rays that met stone that is not made yet
    asked: f64 = 0,                         // nodes that the last pictures asked for
    for_nodes: f64 = 0.2,                   // the share of the time that new detail may take now
    colour: f64 = 0, best: f64 = 0,         // ms to colour a pixel, now and at best: the work is always the same, so this shows the clock of the chip
    fine: f64 = 1,                          // the largest voxel, in pixels
    calm: i64 = 0,                          // pictures in a row for which a larger one would have fitted
    behind: i64 = 0,                        // and so many more were too late than in time, in a kosmos
    since: i64 = 0, wait: i64 = 240,        // pictures since the last attempt with a larger picture, and how long to wait for the next one
    trial: i64 = 0,                         // pictures left of such an attempt
    took: f64 = 0,                          // what the second round took, for each pixel of the picture
    second: f64 = 0.1, longer: f64 = 0.5,   // rays of the second round for each new pixel (fill.comp), and how much more than a usual ray one of them takes
    changed: i64 = 9,                       // pictures since the size changed
    step: f64 = 0,                          // ms for one step of a ray, in a kosmos
    rule: f64 = RULE,                       // what it costs there to ask the rule for one pixel, in light rays: more than usual where many strokes meet
    slow: i64 = 0, slow_at: f64 = 0         // for how many pictures the chip has been slower than it can be, and what a colour took at the start of that
}

fn step_size() -> i32 { rays::world.most_width / 16 }
fn usual_size() -> i32 { rays::world.most_width / 4 * 3 }               // 384 of 512
var smallest: i32 = 12;                     // of 16 steps. 12: never smaller than the usual size, however slow the chip is. In a kosmos 8, that is 256: on a hot phone 120 pictures a second come first
let ANEW = 0.6;                              // each place about once while the picture grows to three times its size. With 0.36 up to 89 % of an edge was not where the stone is (kosmos 3120)
let LOWEST: i32 = 5;                         // of 16: 160 of 512. Only when the clock says that the pictures are late: deep in a corner of many strokes. Half as many pixels, but right ones, are better than copies of copies
fn least_size() -> i32 { rays::world.most_width / 16 * smallest }
fn too_much(h: const Hold&, width: i32, goal: f64) -> bool { return least_ms(h, width) > (if width > usual_size() { goal } else { goal * 1.07 }); }     // below the usual size only when there is no other way
fn pixels_of(width: i32) -> f64 { let exact = width as f64 * rays::world.most_height / rays::world.most_width; return width * ceil(exact / 8) * 8; }

fn ms_of(ms: const f64[:]) -> f64 { var sum = 0.0; for x in ms { sum += x; } return sum; }
fn learn(old: f64&, new: f64, up: f64) { old += (new - old) * (if new > old { up } else { 0.06 }); }       // quick when it gets worse, slow when it gets better

// `ms`: move, settle, rays, light, make, colour, enlarge, of a finished picture with so many pixels and room for so much work.
fn learned(h: Hold&, ms: const f64[:], c: rays::Count, pixels: f64, room: f64) {
    let pixel = (ms[0] + ms[1] + ms[5]) / pixels;
    let endless = smallest < 12;
    let sight = max(ms[2] + ms[3] - TILES * pixel * pixels, 0.2 * (ms[2] + ms[3]));
    if endless && steps > 0 {
        // Up to 0.2.6 the price of the rule was a fixed number. In a corner of many strokes it takes up to ten times as many steps, and those pixels are most of the work while you zoom: the plan thought
        // that the rays were dear, sent fewer and fewer, and was late all the same.
        let price = sight / steps;
        h.step += (price - h.step) * (if h.step == 0 { 1.0 } else if price > h.step { 0.5 } else { 0.1 });
        let asked = cracks * c.cracks + between * (c.fills - c.cracks);
        if asked > 0.003 * pixels && c.load > 0 && steps > fill_steps {
            let one = fill_steps / asked / ((steps - fill_steps) / c.load);
            let rule = if one < 2 * RULE { RULE } else { min(one, 40 * RULE) };
            // Only the clock counts: as long as the pictures are in time, the plan is right, whatever the steps say.
            if ms_of(ms) > 1.1 * goal { h.rule += (max(rule, h.rule) - h.rule) * 0.5; } else if ms_of(ms) < 0.9 * goal { h.rule += (RULE - h.rule) * 0.03; }
        }                                    // nothing was asked: the price stays as it was
    }
    let work = c.load + (if endless { shared(h.rule, PLAIN, cracks) * c.cracks + shared(h.rule, PLAIN, between) * (c.fills - c.cracks) } else { FILL * c.fills }) + 0.001 * pixels;
    // Up to 0.2.0 everything that rays and light took was divided by the rays. Some of it is always there. So when a turn left time for few rays, each seemed to cost far more, the next picture
    // got fewer still, and only every tenth new pixel had a ray while more than half of the time was free.
    let ray = max(ms[2] + ms[3] - (if endless { TILES * pixel * pixels } else { 0.0 }), 0.2 * (ms[2] + ms[3])) / work;
    let made = min(c.wishes as f64, limit(h));
    let colour = ms[5] / pixels;
    var sum = 0.0;
    for x in ms { sum += x; }
    let up = if sum > goal * 1.1 { 0.7 } else { 0.3 };                           // too late already: believe it at once
    h.behind = if endless && sum > 1.17 * goal { h.behind + 1 } else { max(h.behind - 1, 0) };
    if !h.known { h.pixel = pixel; h.ray = ray; h.last = ms[6]; h.colour = colour; h.best = colour; h.known = true; }
    let trust = if endless { clamp(work / (0.12 * pixels), 0.1, 1) } else { 1.0 };         // from a few rays one learns little about their price
    learn(h.pixel, pixel, up); if endless && ray < h.ray { h.ray += (ray - h.ray) * 0.15 * trust; } else { learn(h.ray, ray, if sum > goal * 1.1 { up } else { up * trust }); } learn(h.last, ms[6], up); learn(h.colour, colour, up);
    if made * 5600 > rays::world.room { if h.node == 0 { h.node = ms[4] / made; } learn(h.node, ms[4] / made, up); }
    h.best = min(h.best * 1.0002, h.colour);
    h.holes = max(max(c.holes / pixels - (if endless { came } else { 0.0 }), 0), h.holes * 0.7); h.poor = max(c.poor / pixels, h.poor * 0.7); h.lent = max(c.lent / pixels, h.lent * 0.7); h.fills = max((if endless { c.cracks } else { c.fills }) / pixels, h.fills * 0.7);
    if c.holes > 0.01 * pixels {
        let second = clamp(c.late as f64 / c.holes, 0.01, 1);
        h.second += (second - h.second) * (if second > h.second { 0.5 } else { 0.1 });
        if c.late > 100 { h.longer += (clamp(c.longer as f64 / c.late, 0, 12) - h.longer) * 0.3; }
    }
    let took = (c.late * (RAY + 0.7) + c.longer * RAY) / pixels;
    h.took += (took - h.took) * (if took > h.took { 0.3 } else { 0.15 });
    h.asked = max(c.wishes as f64, h.asked * 0.7);
    // Without new places nobody knows if the stone beside the picture is ready. So a turn begins with a ray for each new pixel.
    h.missing = if c.holes < 0.002 * pixels { 1.0 } else { max(c.missing as f64 / max(c.rays, 1), h.missing * 0.95) };
}
// What this much work would take on the owner's phone, in ms for each part. The prices are those of its report, run 3 in docs/11, with its chip at full speed. For chips made of
// software, which have other prices: so a test there has as little time as a phone. Since 0.1.8 a ray also asks the rule of the ground (about 40 waves), and a crack asks it (28
// waves). Those two are not measured but counted: a wave is about 156 simple sums, and the phone did 124 of them in a ns.
let RAY_NS = 50.0;
let FILL_NS = 35.0;
let PLAIN_NS = 6.0;
fn fill_ns(c: rays::Count, s: rays::Share) -> f64 { let b = s.between / 65536.0; return c.cracks * shared(FILL_NS, PLAIN_NS, 0.5 + 0.5 * b) + max(c.fills - c.cracks, 0) * shared(FILL_NS, PLAIN_NS, b); }      // in a kosmos
fn on_phone(c: rays::Count, wishes: f64, pixels: f64) -> f64[7] {
    let ns = 0.000001 * 569344 / rays::world.room;                               // to ms. Pictures here may be smaller than those of the phone
    let n = pixels;
    let out: f64[7] = [2.0 * n * ns, 3.6 * n * ns, (c.rays * (137.0 + RAY_NS) + c.fills * FILL_NS) * ns, 0.03 + (c.suns + c.scouts) * 137.0 * ns, 0.02 + min(c.wishes as f64, wishes) * 390.0 * ns, 0.8 * n * ns, 0.68];
    return out;
}
// Nodes for one picture: what fits into its time, and into the memory that is left. A node takes 2 to 3 places there, and three pictures are on their way at once.
fn limit(h: const Hold&) -> f64 {
    let left = max((0.95 * rays::world.most - phone::word(phone::CONTROL, 0)) / 9, 0);
    if h.node == 0 { return min(rays::world.room / 280.0, left); }
    return min(clamp(h.for_nodes * sparing() * goal / max(h.node, 0.000001), rays::world.room / 2800.0, 100000), left);
}

// Work for rays that a good picture needs at least, for each pixel. The picture has to be right even on a chip that is too slow for it.
fn price(h: const Hold&) -> f64 { return RAY * (1 + h.longer) + 0.7; }            // of a ray of the second round. More than half of them ask the sun, too
fn least_work(h: const Hold&) -> f64 { if smallest < 12 { (GRID + 0.94 * RULE) * (h.holes + coming + renewing) + max(h.took, price(h) * h.second * coming) + (if h.rule < 1.5 * RULE { RULE } else { shared(h.rule, PLAIN, 0.3) }) * h.fills + 0.25 * min(h.poor, 0.08) + AGAIN } else { 2.2 * h.holes + FILL * h.fills + 0.25 * min(h.poor, 0.08) + AGAIN } }
// ms for a picture of this width with that.
fn least_ms(h: const Hold&, width: i32) -> f64 {
    let n = pixels_of(width);
    return h.last + min(h.node * min(h.asked, limit(h)), (if smallest < 12 { 0.05 } else { LEAST_NODES }) * goal) + n * (h.pixel + h.ray * least_work(h));
}

// Voxels grow when more new detail is asked for than fits, the more the faster, and shrink again slowly.
fn finer(fine: f64, asked: f64, nodes: f64) -> f64 { return if asked > nodes { min(fine * clamp(pow(asked / max(nodes, 1), 0.15), 1.03, 1.2), 4) } else if asked < 0.6 * nodes { max(fine * 0.97, 1) } else { fine }; }

// In a kosmos: who gets the work. can: so much fits into the picture. most: so much at the very latest. The grid of rays in new places and the rays where stone meets sky are not asked: without them
// the picture would be wrong (settle.comp, fill.comp).
let TEAR = 0.15 * RULE + 0.08 * (GRID + 0.94 * RULE) + 0.02;                    // what a picture of a new size needs more than usual, for each pixel
let SECOND_LEAST = 0.15; let LONGER_LEAST = 1.5;
fn share_out(h: Hold&, n: f64, nodes: f64, can: f64, most: f64) -> rays::Share {
    let holes = h.holes + coming + renewing;
    var least = 0.5;                         // so many of the cracks ask the rule at least. Where it is dear, fewer: the others are drawn between their neighbours
    if h.rule > 1.5 * RULE { least = clamp((0.4 * (can + most) - n * ((GRID + PLAIN) * holes + PLAIN * h.fills)) / max(n * h.fills * (h.rule - PLAIN), 1), 0.1, 0.5); }
    if renewing > 0 { least = 0.1; }         // the new rays see to it that the stone is right, and they have to fit in, too
    let grid = n * ((GRID + PLAIN) * holes + shared(h.rule, PLAIN, least) * h.fills);
    let late = clamp(0.85 * (most - grid) / max(price(h), RAY * 3.5 + 0.7), 0.004 * n, 0.25 * n);   // when hills far away come into view, the ways are suddenly three times as long
    // When a swipe begins, or hills come into view, more rays than usual need the second round, and longer ways. The numbers of the last pictures do not know that yet. So some time is kept for them: the
    // ground between the rays is drawn a little smoother instead. Up to 0.2.1 the list or the purse was too small in the first pictures, and a line of stone stood above the hills for a moment.
    // That is for places that a turn brings into view. When you zoom in, every seventh pixel is new, too, but in the middle of the ground, and hardly any of those needs a ray of its own. Up to 0.2.2 the
    // plan kept up to half of the picture for such rays. Nobody used it, and all new pixels were only drawn between their neighbours, without the rule of the ground: the picture smeared.
    let long_one = RAY * (1 + max(h.longer, LONGER_LEAST)) + 0.7;
    let second = min(max(1.3 * n * h.took, n * coming * max(h.second, SECOND_LEAST) * long_one), late * long_one);
    let must = grid + second;
    let rule = ((0.94 * h.rule - PLAIN) * holes + (1 - least) * (h.rule - PLAIN) * h.fills) * n;
    let always = 100 + 0.0008 * n * RAY + 0.25 * lights;                          // one group that looks ahead, a few checks and a little bounced light: they are there whatever happens
    let between = clamp((0.5 * (can + most) - must - always) / max(rule, 1), 0, 1);                      // the ground between the rays
    var left = max(can - must - between * rule - (if between < 1 { 0.25 } else { 1.0 }) * lights, 0.01 * n);
    let scouts = clamp(FOR_SCOUTS * left / 100, if between < 1 { 1 } else { 2 }, 64) as i64;       // looking ahead. A group is 64 rays, and light rays from half of them
    left = max(left - 100 * scouts, 0.007 * n);
    let one = RAY + 0.3;
    let waiting = (max(h.poor, 0.3 * h.holes) + 0.3 * coming) * n;               // what is new now, and only nearly right, waits for the next picture
    let poor = if renewing > 0 && between <= 0 { 0.0 } else { clamp(0.7 * left / max(waiting * one, 1), 0, 1) };      // where all places get new rays in turn, single ones are wasted
    left = max(left - poor * waiting * one, 0);
    let again = clamp(left / n / one / (1 + 4 * h.lent), (if between < 1 { 0.1 } else { 0.5 }) * AGAIN, MOST_AGAIN);
    let room = max(1.2 * (max(can, 0.0) - must), 0.02 * n);
    let purse = 64 * max(most - 0.03 * hold::goal / h.ray - grid - between * rule - always - 0.13 * second, 0.02 * n) / RAY;
    return rays::Share { anew: (renewing * 65536) as! i32, holes: (clamp(between, 0.1, 1) * 65536) as! i32, poor: (poor * 65536) as! i32, check: (again * 65536) as! i32, room: room as! i32, wishes: nodes as! i32, fine: h.fine, scouts: scouts as! i32,
                         between: (between * 65536) as! i32, late: max(late, min(0.9 * purse / 84, 0.25 * n)) as! i32, purse: purse as! i32, most: if h.step > 0 { fence(max(most * h.ray, 0.4 * hold::goal) / h.step) } else { most_steps() },
                         cracks: least + (1 - least) * between, .. };       // 84: what ray.comp keeps for the first step of each of them
}

// Nothing holds the rays of one picture together but the plan, and the plan knows only the last ones. When you come to a place where every ray is ten times as long, one picture took more than half a second.
// So all rays of a picture count their steps, and when so many are used up, those that are left do only what has to be (shaders/ray.comp). The phone of the owner needs about 30 ns for a step where many
// strokes meet, and a usual picture has 200 to 400 thousand. This is only the last fence: the plan has to keep the pictures in time. Where it was as tight as the plan, the light rays, which come last, got
// nothing any more (kosmos 2006).
let MOST_STEPS = 5000000.0;                   // for a picture of the usual size there: 150 ms, and a chip is started anew after about 2,000
let FIRST_STEPS = 350000.0;                   // for each of the first pictures, before anything is known: 10 ms
fn most_steps() -> i32 { return (MOST_STEPS * min(rays::world.room / 569344.0, 1)) as! i32; }
// A picture has so many steps in its plan. On a virtual phone a picture may take 250 ms, and there the fence stood right where the plan ended: white specks in the shade, and a bright line around each stroke.
fn fence(planned: f64) -> i32 { let most = most_steps() as f64; return min(max(clamp(8 * planned, 0.3 * most, most), 4 * planned), 100000000) as! i32; }
// The first pictures, before anything is known about this chip. Up to 0.2.6 every pixel that was not perfect sent a ray then: four pictures of 624 ms each on the phone of the owner.
fn first_share() -> rays::Share {
    let n = rays::world.pixels as f64;
    return rays::Share { poor: 650, check: 130, wishes: rays::world.room / 280, scouts: 1, between: 16384, late: (0.004 * n) as! i32, purse: (64 * 0.01 * n) as! i32, most: (FIRST_STEPS * min(rays::world.room / 569344.0, 1) * max(hold::goal / 7, 1)) as! i32, cracks: 0.4, .. };
}

// The next picture: its size is set, and its rays are given back.
fn choose(h: Hold&) -> rays::Share {
    var width = rays::world.width;
    if !h.known && smallest < 12 { return first_share(); }
    if !h.known { return rays::Share { check: 512, wishes: rays::world.room / 280, .. }; }
    let step = step_size();
    let goal = goal_now(h);
    renewing = if smallest < 12 && h.rule > 1.5 * RULE && opening > 0.01 { min(ANEW * opening, renewing + 0.005) } else { 0.0 };      // the first pictures of a zoom have enough to do
    h.fills = max(h.fills, opening);         // Up to 0.2.6 the control learned of that three pictures later, and the first three of each zoom came at a quarter of the speed
    let most = rays::world.most_width;
    h.since += 1; h.changed += 1;
    // What a new size really takes is known four pictures later. Until then there is only the guess below, for one torn picture, and that is no reason to shrink again. In Stage 0 it still
    // is one: there the picture cannot get smaller than usual. In a kosmos it can, and in a slow walk it fell from 416 to 288.
    let guessed = smallest < 12 && h.changed < 5;
    if h.trial > 0 {
        h.trial -= 1;
        if h.trial == 0 && least_ms(h, width) <= goal { h.wait = 240; h.since = h.wait - 60; }      // it fits: try the next one soon
    }
    let turning = smallest < 12 && coming > 0.02;                                  // how much will be new is known before the picture is made: no guess
    if h.trial == 0 && (!guessed || turning) && too_much(h, width, goal) && (width > least_size() || smallest < 12 && width == least_size() && least_ms(h, width) > LATE * hold::goal) {
        while too_much(h, width, goal) && width > least_size() { width -= step; }
        if smallest < 12 && width == least_size() && least_ms(h, width) > LATE * hold::goal { width -= step; }      // one step more, and only when it would be late for certain
        h.calm = 0;
        if h.since < 120 { h.wait = min(h.wait * 2, 7680); }                   // the last attempt was one too many: wait longer next time
    } else if h.behind > 2 && !guessed && width > (if smallest < 12 { LOWEST * step } else { least_size() }) {                // by the guess it fits, but by the clock it does not, only just. Without this a whole second was late
        width -= step; h.calm = -120; h.behind = 0;
    } else if h.trial == 0 && !guessed && width < most {
        // Each new size tears the picture for a moment. So while you move it only grows when there is time to mend that, and for the brush. Up to 0.2.2 it grew while you carved, was too slow, and shrank again.
        let still = h.holes + h.fills < 0.01;
        let fits = least_ms(h, width + step) < 0.95 * goal && (smallest == 12 || least_ms(h, width + step) + brush < 0.95 * goal && (still || least_ms(h, width + step) + extra + pixels_of(width + step) * h.ray * (TEAR + 0.15 * (h.rule - RULE)) < LATE * hold::goal));
        h.calm = if fits { h.calm + 1 } else { min(h.calm, 0) };
        if h.calm > (if width < usual_size() { 12 } else { 60 }) { width += step; h.calm = 0; }          // back to the usual size soon: a fast turn is over in a moment
        else if h.colour > 1.12 * h.best && h.since > h.wait && least_ms(h, width + step) < 1.2 * goal {
            width += step; h.since = 0; h.trial = 30;                           // the chip runs slowly because it has little to do. More work may wake it up
        }
    }
    if width != rays::world.width {
        if width > rays::world.width { h.holes += 0.05; h.poor += 0.07; if smallest < 12 { h.holes += 0.03; h.fills += 0.15; } }      // the old picture does not fill the larger one: it tears, and that is work for one picture
        rays::set_size(width); h.changed = 0;
    }

    let need = h.last + extra + rays::world.pixels * (h.pixel + h.ray * least_work(h));
    h.for_nodes = clamp((goal - need) / goal, if smallest < 12 { 0.05 } else { LEAST_NODES }, FOR_NODES);
    let nodes = limit(h);
    h.fine = finer(h.fine, h.asked, nodes);

    let n = rays::world.pixels as f64;
    // While you zoom in a kosmos, a whole new level of cells is asked for now and then, all in one picture. So some time for that is kept even when nothing was asked for.
    let asked = if smallest < 12 { max(h.asked, 0.4 * nodes) } else { h.asked };
    let others = h.last + extra + h.node * min(asked, nodes) + n * h.pixel;               // ms for everything but rays
    if smallest < 12 { return share_out(h, n, nodes, (goal - others) / h.ray, (LATE * hold::goal - others) / h.ray); }
    let good = least_work(h) * n;
    var can = max((goal - others) / h.ray, good);                                 // work for rays
    // If that would be too late for the screen, a few of the newest pixels, at the edge, wait for one more picture. Better than a late picture.
    let late = LATE * hold::goal;
    if others + can * h.ray > late {
        can = max((late - others) / h.ray, 0.6 * good);
    }
    can = max(can - FILL * h.fills * n, 0.5 * can);                               // the cracks are filled whatever happens
    let scouts = clamp(FOR_SCOUTS * can / 100, 2, 64) as i64;                     // looking ahead comes first. A group is 64 rays, and light rays from half of them
    let waiting = n * h.poor;
    let holes = clamp((can - 100 * scouts) / max(2 * h.holes * n, 1), 0.25, 1);  // then new places: they show nothing right yet
    var left = max(can - 100 * scouts - 2 * holes * h.holes * n, 0.05 * can);
    let poor = clamp(0.7 * left / max(waiting, 1), 0.02, 1);
    left = max(left - poor * waiting, 0);
    let again = clamp(left / n / (1 + 4 * h.lent), 0.5 * AGAIN, MOST_AGAIN);
    return rays::Share { holes: (holes * 65536) as! i32, poor: (poor * 65536) as! i32, check: (again * 65536) as! i32, room: (can * 1.2) as! i32, wishes: nodes as! i32, fine: h.fine, scouts: scouts as! i32, half: h.missing < MISSING, .. };
}
