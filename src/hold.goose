// Holds 120 pictures a second. After each finished picture it learns what a pixel, a ray and a new node of the tree cost on this chip, now.
// Then it decides how much the next picture may do: how many rays, how large the voxels, how large the picture. It can always do less; it never waits.
import std;
import math;
import numbers;
import phone;
import rays;
namespace hold;

var goal: f64 = 7.0;                        // ms for a picture. What is left of 8.33 is for surprises
let LATE = 1.13;                            // times the goal, 7.9 ms: a picture that takes longer may miss its place on the screen
let GENTLE = 0.45;                          // the zoom buttons start with this share of their speed. Near the ground the chip cannot follow more, and with 1 the first ten pictures were late
let LEAST = 0.45;                           // the smallest share of the work for new places in a picture that would be late
let WAKING = 1.12;                          // A chip with time to spare lowers its clock. In 0.1.2 the app then did less, and the two held each other down at half the speed. So
                                            // while the chip runs slower than it can, a picture may take this much longer: 94 % of the time, and the chip has a reason to hurry
fn goal_now(h: Hold&) -> f64 {
    h.slow = if h.colour > 1.15 * h.best { (h.slow + 1) % 1440 } else { 0 };
    if h.slow == 1 { h.slow_at = h.colour; }
    if h.slow == 60 && h.colour > 0.93 * h.slow_at { h.slow = 240; }              // half a second, and it is not faster: a hot chip stays slow, however much it has to do
    // Warm: 1 means that the phone slows its chip down. Before it comes to that, the work gets less: a fifth less at 1.05. A cooler chip that keeps its speed shows more than a hot one that lost it.
    let warm = phone::ask(phone::ASK_WARMTH);
    if warm > 0.85 { return goal * clamp(1.85 - warm, 0.75, 1); }
    return if h.slow > 0 && h.slow < 240 { goal * WAKING } else { goal };         // for 2 seconds at most, and 10 seconds later again
}
let FILL = 0.12;                           // the work to fill a crack, in rays
let MISSING = 0.12;                         // When fewer rays than that miss their stone, every second new pixel gets no ray but is filled. Else each one asks for its stone, or a
                                            // coarse hill would stand before the sky for longer
let AGAIN = 0.008;                          // at least this share of the pixels is looked at again in each picture: each one about once a second
let MOST_AGAIN = 0.04;
let FOR_SCOUTS = 0.18;                       // so much of the work for rays may look ahead, to land that will soon come into view
let FOR_LIGHT = 0.2;                        // and so much is for light that bounces
let FOR_NODES = 0.2;                        // so much of the time may new detail take: 1.4 ms of 7. When rays for new places need the time, as little as this:
let LEAST_NODES = 0.1;
let FOR_EDIT = 0.2;                         // and so much for the stone that the hand has changed. The finest of it may come some pictures later
let EDIT_EVERY = 3;                         // pictures: 40 times a second is often enough for a finger
// The memory forgets what nobody looks at, and so it is always 50 to 80 % full. Only if it gets fuller than that, new detail gets less time, down to a third at 90 %: larger voxels
// for a while are better than a full memory.
fn sparing() -> f64 { return clamp(1 - (used() - 0.8) / 0.1 * 0.67, 0.33, 1); }
fn used() -> f64 { phone::word(phone::CONTROL, 0) as f64 / rays::world.most }

struct Hold {
    said: f64[8] = [0; 8], chosen: i64 = 0, over: f64 = 0,              // what the last pictures should have taken, in ms, how many there were, and how much longer they took than that
    known: bool = false,
    pixel: f64 = 0, ray: f64 = 0, node: f64 = 0, last: f64 = 0,       // ms for a pixel (move, settle, colour), for a ray with its light (a ray where nothing is known counts 2), for a node, and to enlarge the picture
    holes: f64 = 0, poor: f64 = 0, lent: f64 = 0, cracks: f64 = 0,      // share of the pixels. holes: all new places, whether they got a ray or were filled
    missing: f64 = 1,                       // share of the rays that met stone that is not made yet
    asked: f64 = 0,                         // nodes that the last pictures asked for
    for_nodes: f64 = 0.2,                   // the share of the time that new detail may take now
    colour: f64 = 0, best: f64 = 0,         // ms to colour a pixel, now and at best: the work is always the same, so this shows the clock of the chip
    fine: f64 = 1,                          // the largest voxel, in pixels
    calm: i64 = 0,                          // pictures in a row for which a larger one would have fitted
    since: i64 = 0, wait: i64 = 240,        // pictures since the last attempt with a larger picture, and how long to wait for the next one
    trial: i64 = 0,                         // pictures left of such an attempt
    move: f64 = 0,                          // the part of `pixel` before the first ray, without the hand
    brake: f64 = GENTLE,                         // the buttons of the zoom go so much slower than they could: never faster than the chip can follow
    eager: f64 = 1,                         // so many times more rays for bounced light were sent than asked for: places where little is known send more
    cut: f64 = 0.02, cuts: bool = false,    // share of the pixels that see something new when the hand changes the stone, and whether it does in this picture
    edit: f64 = 0, edits: f64 = 0, edit_wait: i64 = -100,  // ms for a node that is made again because of the hand, how many of them the newest changes needed, and pictures until the next change
    slow: i64 = 0, slow_at: f64 = 0         // for how many pictures the chip has been slower than it can be, and what a colour took at the start of that
}

fn step_size() -> i32 { rays::world.most_width / 16 }
fn least_size() -> i32 { rays::world.most_width / 4 * 3 }               // 384 of 512: never smaller, however slow the chip is
fn pixels_of(width: i32) -> f64 { let exact = width as f64 * rays::world.most_height / rays::world.most_width; return width * ceil(exact / 8) * 8; }

fn learn(old: f64&, new: f64, up: f64) { old += (new - old) * (if new > old { up } else { 0.06 }); }       // quick when it gets worse, slow when it gets better

// `ms`: move, settle, rays, light, make, colour, enlarge, of a finished picture with so many pixels and room for so much work.
fn learned(h: Hold&, ms: const f64[:], c: rays::Count, pixels: f64, room: f64) {
    // A picture in which the hand has changed the stone tells what that costs, and nothing about a pixel.
    let by_hand = c.edits > 0 && h.known;
    let move = if by_hand { h.move } else { ms[0] / pixels };
    if by_hand {
        let one = max(ms[0] - h.move * pixels, 0) / max(c.edits as f64, rays::world.room / 1900.0);
        if h.edit == 0 { h.edit = one; }
        learn(h.edit, one, 0.5); h.edits = max(c.edits as f64, h.edits * 0.8);
    }
    let pixel = move + (ms[1] + ms[5]) / pixels;
    let ray = (ms[2] + ms[3]) / (c.load + 2 * c.bounces + FILL * c.fills + 0.001 * pixels);
    let made = min(c.wishes as f64, limit(h));
    let colour = ms[5] / pixels;
    var sum = 0.0;
    for x in ms { sum += x; }
    h.brake = clamp(if sum > 1.18 * goal { h.brake * 0.92 } else if sum > 1.1 * goal { h.brake * 0.97 } else if sum < 1.07 * goal { h.brake * 1.01 } else { h.brake }, 0.25, 1);
    // The guess before a picture is never exact: a gap alone needs a ray to the sun for itself, and four beside each other share one. So as much time as it was wrong by stays free.
    if h.known && !by_hand && h.chosen >= 3 { let e = sum - h.said[(h.chosen - 3) % 8]; h.over = if e > h.over { h.over + (e - h.over) * 0.5 } else { max(h.over * 0.985, 0) }; }
    let up = if sum > goal * 1.1 { 0.7 } else { 0.3 };                           // too late already: believe it at once
    if !h.known { h.pixel = pixel; h.ray = ray; h.last = ms[6]; h.colour = colour; h.best = colour; h.move = move; h.known = true; }
    learn(h.move, move, up);
    learn(h.pixel, pixel, up); learn(h.ray, ray, up); learn(h.last, ms[6], up); learn(h.colour, colour, up);
    if made * 5600 > rays::world.room { if h.node == 0 { h.node = ms[4] / made; } learn(h.node, ms[4] / made, up); }
    h.best = min(h.best * 1.0002, h.colour);
    let halved = max(c.fills - c.cracks, 0);                                     // new places that were filled because their neighbours got a ray
    if by_hand { h.cut = max(c.holes / pixels - h.holes, h.cut * 0.8); } else { h.holes = max((c.holes + halved) / pixels, h.holes * 0.7); }
    h.poor = max(c.poor / pixels, h.poor * 0.7); h.lent = max(c.lent / pixels, h.lent * 0.7); h.cracks = max(c.cracks / pixels, h.cracks * 0.7);
    h.asked = max(c.wishes as f64, h.asked * 0.7);
    if c.bounced > 0 { h.eager += (clamp(c.bounces / c.bounced, 0.5, 5) - h.eager) * 0.4; }
    // Without new places nobody knows if the stone beside the picture is ready. So a turn begins with a ray for each new pixel.
    h.missing = if c.holes + halved < 0.002 * pixels { 1.0 } else { max(c.missing as f64 / max(c.rays, 1), h.missing * 0.95) };
}
// What this much work would take on the owner's phone, in ms for each part. The prices are those of its report, run 3 in docs/11, with its chip at full speed. For chips made of
// software, which have other prices: so a test there has as little time as a phone. Since 0.1.8 a ray also asks the rule of the ground, and a crack asks it. Those two are not
// measured but counted: a wave is about 156 simple sums, and the phone did 124 of them in a ns. A ray asks 33 waves, a crack 17. Since 0.2.0 2 to 4 of 100 rays go on over the
// crest of a hill and walk 3 to 5 % more steps: 8 ns more.
let RAY_NS = 50.0;
let FILL_NS = 21.0;
fn on_phone(c: rays::Count, wishes: f64, pixels: f64) -> f64[7] {
    let ns = 0.000001 * 569344 / rays::world.room;                               // to ms. Pictures here may be smaller than those of the phone
    let n = pixels; let light = rays::lights;                                    // with bounced light and strokes of the hand: Stage 1
    let out: f64[7] = [(2.0 * n + 585.0 * c.edits) * ns, 3.6 * n * ns + (if light { 0.1 } else { 0.0 }), (c.rays * (137.0 + RAY_NS) + c.fills * FILL_NS) * ns, 0.03 + ((c.suns + c.scouts + 2 * c.bounces) * 137.0 + (if light { n / 64 * 15 } else { 0.0 })) * ns, 0.02 + min(c.wishes as f64, wishes) * 390.0 * ns, (if light { 2.3 } else { 0.8 }) * n * ns, 0.68];
    return out;
}
// Nodes for one picture: what fits into its time, and into the memory that is left. A node takes 2 to 3 places there, and three pictures are on their way at once.
fn limit(h: const Hold&) -> f64 {
    let left = max((0.95 * rays::world.most - phone::word(phone::CONTROL, 0)) / 9, 0);
    if h.node == 0 { return min(rays::world.room / 280.0, left); }
    return min(clamp(h.for_nodes * sparing() * goal / max(h.node, 0.000001), rays::world.room / 2800.0, 100000), left);
}

// Nodes that one picture may make again because of the hand. Before it is known what they cost, they cost as much as others and half of that again.
fn edits_now(h: const Hold&) -> f64 {
    let one = if h.edit > 0 { h.edit } else { 1.5 * h.node };
    return if one == 0 { 3000.0 } else { clamp(FOR_EDIT * goal / one, rays::world.room / 700.0, 60000) };
}

// Work for rays that a good picture needs at least, for each pixel. The picture has to be right even on a chip that is too slow for it.
// Until 0.1.8 only the rays were counted. So when it changed between a ray for each new place and one for every second, the next picture had twice the work, or half.
fn half(h: const Hold&) -> bool { h.missing < MISSING }
fn new_rays(h: const Hold&) -> f64 { h.holes * (if half(h) { 0.5 } else { 1.0 }) + (if h.cuts { h.cut } else { 0.0 }) }
fn new_fills(h: const Hold&) -> f64 { h.cracks + h.holes * (if half(h) { 0.5 } else { 0.0 }) }
fn least_work(h: const Hold&) -> f64 { 2.2 * new_rays(h) + FILL * new_fills(h) + 0.25 * min(h.poor, 0.08) + AGAIN }
// ms for a picture of this width with that.
fn least_ms(h: const Hold&, width: i32) -> f64 {
    let n = pixels_of(width);
    return h.last + min(h.node * min(h.asked, limit(h)), LEAST_NODES * goal) + n * (h.pixel + h.ray * least_work(h));
}

// Voxels grow when more new detail is asked for than fits, the more the faster, and shrink again slowly.
fn finer(fine: f64, asked: f64, nodes: f64) -> f64 { return if asked > nodes { min(fine * clamp(pow(asked / max(nodes, 1), 0.15), 1.03, 1.2), 4) } else if asked < 0.6 * nodes { max(fine * 0.97, 1) } else { fine }; }

// The next picture: its size is set, and its rays are given back.
fn choose(h: Hold&) -> rays::Share {
    var width = rays::world.width;
    // What the hand has changed: not in every picture, and only so many nodes as there is time for
    rays::edit_most = 0;
    h.edit_wait -= 1;
    if rays::edited >= 0 && h.edit_wait <= 0 { rays::edit_most = edits_now(h) as! i32; h.edit_wait = EDIT_EVERY; }
    h.cuts = false;                                                              // the size of the picture does not follow the hand
    if !h.known { return rays::Share { check: 512, wishes: rays::world.room / 280, .. }; }
    let step = step_size();
    let goal = goal_now(h);
    let most = rays::world.most_width;
    h.since += 1;
    if h.trial > 0 {
        h.trial -= 1;
        if h.trial == 0 && least_ms(h, width) <= goal { h.wait = 240; h.since = h.wait - 60; }      // it fits: try the next one soon
    }
    if h.trial == 0 && least_ms(h, width) > goal && width > least_size() {
        while least_ms(h, width) > goal && width > least_size() { width -= step; }
        h.calm = 0;
        if h.since < 120 { h.wait = min(h.wait * 2, 7680); }                   // the last attempt was one too many: wait longer next time
    } else if h.trial == 0 && width < most {                                     // but not while the hand works: a picture that grows tears for a moment
        h.calm = if least_ms(h, width + step) < 0.95 * goal && h.edit_wait < -60 { h.calm + 1 } else { 0 };
        if h.calm > 60 { width += step; h.calm = 0; }
        else if h.colour > 1.12 * h.best && h.since > h.wait && h.edit_wait < -60 && least_ms(h, width + step) < 1.2 * goal {
            width += step; h.since = 0; h.trial = 30;                           // the chip runs slowly because it has little to do. More work may wake it up
        }
    }
    if width != rays::world.width {
        if width > rays::world.width { h.holes += 0.05; h.poor += 0.07; }          // the old picture does not fill the larger one: it tears, and that is work for one picture
        rays::set_size(width);
    }

    h.cuts = rays::edit_most > 0;
    let need = h.last + rays::world.pixels * (h.pixel + h.ray * least_work(h));
    let hand = if rays::edit_most > 0 { min(rays::edit_most as f64, 1.2 * h.edits) * h.edit } else { 0.0 };       // ms
    h.for_nodes = clamp((goal - need - hand) / goal, LEAST_NODES, FOR_NODES);
    let nodes = limit(h);
    // When nothing new comes into view, a burst of wishes is no reason for larger voxels: they are made in the next pictures. Else the size went up and down between 2 and 3 pixels for ever.
    h.fine = finer(h.fine, h.asked, if h.holes < 0.003 { 4 * nodes } else { nodes });

    // New stone comes in bursts. What is more than the last pictures asked for waits for the next one: that is 8 ms nobody sees, and else this picture would be late.
    let now = if h.node > 0 { min(nodes, max(1.2 * h.asked, LEAST_NODES * goal / h.node)) } else { nodes };
    let n = rays::world.pixels as f64;
    let others = h.last + hand + h.node * min(h.asked, nodes) + n * h.pixel;      // ms for everything but rays
    let good = least_work(h) * n;
    var can = max((goal - others) / h.ray, good);                                 // work for rays
    // If that would be too late for the screen, a few of the newest pixels, at the edge, wait for one more picture. Better than a late picture.
    let late = LATE * hold::goal + 0.3 - min(h.over, 0.9);
    if others + can * h.ray > late { can = max((late - others) / h.ray, LEAST * good); }
    h.said[h.chosen % 8] = others + can * h.ray; h.chosen += 1;
    if h.cuts { h.poor = max(h.poor, 0.6 * h.cut); }                              // the next pictures have to look at some of that again
    let light = if rays::lights { clamp(min(FOR_LIGHT * can, (goal - others) / h.ray - 0.7 * good) / 2, rays::world.room / 2800.0, rays::world.room / 142.0) } else { 0.0 };              // rays for bounced light: each of them also asks the sun
    can -= 2 * light;
    can = max(can - FILL * new_fills(h) * n, 0.5 * can);                               // the cracks are filled whatever happens
    // More new places than expected may take a fifth more. But never so many that the picture would be late: the last of them wait for one more picture.
    let room = min(1.2 * can, max((late - others) / h.ray - 2 * light - FILL * new_fills(h) * n, LEAST * good));
    let scouts = clamp(FOR_SCOUTS * can / 100, 2, 64) as i64;                     // looking ahead comes first. A group is 64 rays, and light rays from half of them
    let holes = clamp((can - 100 * scouts) / max(2 * new_rays(h) * n, 1), 0.25, 1);   // then new places: they show nothing right yet
    var left = max(can - 100 * scouts - 2 * holes * new_rays(h) * n, 0.05 * can);
    let poor = clamp(0.7 * left / max(h.poor * n, 1), 0.02, 1);
    left = max(left - poor * h.poor * n, 0);
    let again = clamp(left / n / (1 + 4 * h.lent), 0.5 * AGAIN, MOST_AGAIN);
    return rays::Share { holes: (holes * 65536) as! i32, poor: (poor * 65536) as! i32, check: (again * 65536) as! i32, room: room as! i32, wishes: now as! i32, fine: h.fine, scouts: scouts as! i32, bounces: (light / h.eager) as! i32, half: half(h), .. };
}
