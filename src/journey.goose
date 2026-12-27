// Stage 1 without a phone: a made-up hand plays with the endless stone (src/kosmos.goose), picture by picture, and made-up times stand for those of the phone. For tests/run.py.
import std;
import math;
import numbers;
import phone;
import rays;
import hold;
import walk;
import kosmos;
namespace journey;

extern fn set_pad(what: i32, v: f64) = "k_set_pad";
extern fn set_touch(what: i32, v: f64) = "k_set_touch";
extern fn draws(down: bool, x: f64, y: f64) = "k_draws";
extern fn exact_error() -> f64 = "k_exact_error";

var h: hold::Hold = hold::Hold { .. };
var cost: f64[>..]; var pixels: f64[>..]; var counts: rays::Count[>..]; var rooms: f64[>..]; var told: f64[>..];           // told: six numbers for each picture, what its rays had to do
var sums: f64[>..];                         // ms of each picture on the made-up phone
var wrong: i32 = 0;
var pace: f64 = 120;                        // pictures in a second
var clock: f64 = 1;                         // how fast the made-up chip is, 1: as the owner's phone at its best
var cpu: f64 = 0; var cpu_most: f64 = 0;                // seconds of the processor here, for all pictures and for the slowest

let WAVE = 1.7;                             // ns for one wave of the rule in a ray: about 170 sums, and the phone did 124 thousand million of them a second (docs/11), so 1.4, and some more to be on the safe side
fn problem(text: const u8[:]) { print("  WRONG: ", text); wrong += 1; }

// One picture, 1/120 s later. What each part would take on the phone: docs/11, run 3. A ray there took 137 ns, with 63 reads of the tree for one from the eye and 174 for one to
// the sun (tests/run.py replay). Where rays are longer here, they cost more.
fn step(fresh: bool) {
    if counts.len >= 4 { let n = counts.len - 3; hold::learned(h, cost[n * 7..n * 7 + 7], counts[n], pixels[n], rooms[n]); }
    rays::forget();
    if !phone::begin() { problem("the chip does not begin"); return; }
    let from = phone::now();
    let s = if fresh { rays::Share { .. } } else { hold::choose(h) };
    if fresh { rays::go_to(rays::world.pose); rays::world.sun = kosmos::vec(rays::world.here.sun); rays::picture(s, true, true); }
    else { kosmos::next(s, 1.0 / pace, true); }
    let took = phone::now() - from;
    cpu += took; cpu_most = max(cpu_most, took);
    if !phone::end() { problem("the chip does not finish"); return; }
    let c = rays::count_of(rays::world.turn - 1);
    let n = rays::world.pixels as f64;
    let more = 569344.0 / rays::world.room;  // the pictures here may be smaller than those of the phone
    let ns = 0.000001 * more / clock;
    let w = phone::TOLD;
    let reads = (phone::word(w, 1) + phone::word(w, 9)) as f64;
    let light_reads = (phone::word(w, 5) + phone::word(w, 15)) as f64;
    let one: f64[7] = [2.0 * n * ns, 3.6 * n * ns, (reads * 2.2 + phone::word(w, 16) * WAVE) * ns, 0.03 + (light_reads * 0.8 + c.scouts * 137.0 + phone::word(w, 17) * WAVE) * ns + 0.1 * n * ns, 0.02 + min(c.wishes, s.wishes) * 390.0 * ns * (if rays::world.here.strokes > 0 { 1.3 } else { 1.0 }), 0.9 * n * ns, 0.68 / clock];
    var sum = 0.0;
    for x in one { sum += x; cost.push(x); }
    for x in [reads, phone::word(w, 16) as f64, phone::word(w, 5) as f64, phone::word(w, 17) as f64, phone::word(w, 15) as f64, 0.0] { told.push(x); }
    counts.push(c); pixels.push(n); rooms.push(if s.room > 0 { s.room } else { 1e9 });
    sums.push(sum);
}
fn save(name: const u8[:]) {
    phone::begin(); phone::copy_picture(false, phone::TOLD); phone::end();
    phone::save(phone::TOLD, rays::world.room as i64 * 4, str(name, "_", rays::world.width, ".rgba"));
}
// Some words about where we are and how the last pictures went.
fn about(name: const u8[:], last: i64) {
    let w = &rays::world.here;
    let from = max(sums.len - last, 0);
    let some = sums[from..sums.len];
    var late = 0.0; var c = rays::Count { .. }; var all_pixels = 0.0;
    for x, i in some { if x > 8.333 { late += 1; } c.add(counts[from + i]); c.lights += counts[from + i].lights; all_pixels += pixels[from + i]; }
    let n = max(some.len, 1) as f64;
    var list: f64[>..] = []; for x in some { list.push(x); }
    var text: u8[>..] = [];
    text.append(str(name, ": step 2^", w.unit, " units, windows ", w.windows, ", near ", w.near, ", strokes ", w.strokes, " (", w.large, " large)"));
    var parts: f64[7] = [0; 7];
    for i in some.len { for j in 7 { parts[j] += cost[(from + i) * 7 + j] / n; } }
    let v = [log(max(w.clear, 1)) / log(2.0), log(max(kosmos::size, 1e-300)) / log(10.0), w.pixels[0], w.pixels[1], rays::world.width, h.fine, numbers::middle(list), numbers::at_share(list, 0.99), 100 * late / n, 100 * c.rays / all_pixels, 100 * c.holes / all_pixels, c.wishes / n, c.lights / n, 100 * hold::used(),
             log(rays::world.exposure) / log(2.0), 100 * kosmos::last_stone, rays::world.around];
    let t: const u8[:][17] = ["\n    clear 2^", " hand 10^", " moon px ", " sun px ", " | width ", " voxel ", " | ms ", " slowest ", " late % ", " | rays % ", " new % ", " nodes ", " light rays ", " | memory % ", " | exposure 2^", " stone % ", " around "];
    for x, i in v { text.append(t[i]); numbers::put(text, x, 2); }
    let names: const u8[:][7] = ["\n    ms: move ", " settle ", " rays ", " light ", " new stone ", " colour ", " enlarge "];
    for x, j in parts { text.append(names[j]); numbers::put(text, x, 2); }
    let reads = phone::word(phone::TOLD, 1) + phone::word(phone::TOLD, 9); let last = counts[counts.len - 1];
    text.append(str("; reads a ray ", reads / max(last.rays, 1), ", a light ray ", phone::word(phone::TOLD, 5) / max(last.suns, 1), ", from the stone ", phone::word(phone::TOLD, 15) / max(last.lights, 1), "; missing % ")); numbers::put(text, 100.0 * last.missing / max(last.rays, 1), 1);
    text.append("; waves a ray "); numbers::put(text, phone::word(phone::TOLD, 16) as f64 / max(last.rays, 1), 1); text.append(", a light ray "); numbers::put(text, phone::word(phone::TOLD, 17) as f64 / max(last.suns, 1), 1);
    text.append("; too often % "); numbers::put(text, 100.0 * phone::word(phone::TOLD, 18) / max(last.rays, 1), 2);
    text.append("; poor % "); numbers::put(text, 100.0 * last.poor / pixels[pixels.len - 1], 1);
    print(text);
    if phone::word(phone::CONTROL, 2) != 0 { problem("the memory is full"); }
    var said: u8[>..] = [];
    phone::trouble(said);
    if said.len > 0 { problem(said); }
}
// The middle of the picture before the newest one: how far away is the stone there? On the processor, with all digits, and on the chip. log2 of steps.
fn middle(what: const u8[:]) {
    let v = rays::world.view.ahead;
    let x = phone::word(phone::TOLD, 498); let c = x >> 14;
    let chip = if (phone::word(phone::TOLD, 499) & 1073741824) != 0 { -1.0 } else if c < 98304 { c / 1024.0 } else { 96 + ((c - 98304) * 64 + ((x >> 8) & 63)) / 2048.0 };
    let far = phone::ray(v.x, v.y, v.z, 0, 1e30, rays::world.size, false);
    print("    ", what, ": the middle is 2^", chip, " steps away for the chip, 2^", if far > 0 { log(far) / log(2.0) } else { -1.0 }, " for the processor");
}
// Is the newest picture the one that rays from zero through a new tree show?
fn right(name: const u8[:], most_shape: f64, most_light: f64) {
    let m = rays::compared(1, true, 300);                                         // seconds: large pictures on a busy computer take their time
    var text: u8[>..] = [];
    text.append("    against the same view from zero, wrong %");
    let v = [m.far_shape, m.far_light, m.guess, m.later, m.sky, m.other, m.seen, m.blotch, rays::world.rounds];
    let t: const u8[:][9] = [": shape ", " light ", " unseen ", " coarse ", " sky ", " yardstick itself ", " | SEEN ", " BLOTCHES ", " | rounds "];
    for x, i in v { text.append(t[i]); numbers::put(text, x, 2); }
    print(text);
    if phone::begin() { rays::picture(rays::Share { .. }, true, false); phone::end(); }
    for i in 40 { rays::go_to(rays::world.pose); if phone::begin() { rays::picture(rays::Share { check: 2000, .. }, false, false); phone::end(); } }        // its light needs a while
    middle("from zero"); save(str(name, "_right"));
    if rays::world.unsure { problem("the yardstick is not finished"); }
    if m.far_shape > most_shape || m.far_light > most_light { problem("not the right picture"); }
}
fn hold_zoom(v: f64) { set_touch(kosmos::HELD, v); }

// A finger draws a line on the screen, in so many pictures.
fn drag(tool: f64, brush: f64, x0: f64, y0: f64, x1: f64, y1: f64, many: i64) {
    set_touch(kosmos::BRUSH, brush); set_touch(kosmos::TOOL, tool);
    for i in many { let f = (i + 1.0) / many; draws(true, x0 + (x1 - x0) * f, y0 + (y1 - y0) * f); step(false); }
    draws(false, 0, 0); step(false);
    set_touch(kosmos::TOOL, 0);
}
// Steps to the stone at a place of the picture.
fn far_at(x: f64, y: f64) -> f64 { let d = kosmos::way(x, y); return phone::ray(d.x, d.y, d.z, 0, 1e18, rays::world.size, false); }
// Carves, adds, goes in, writes the file, closes it, opens it again. Is everything as it was?
fn carve(path: const u8[:]) -> i32 {
    let before = far_at(0.5, 0.66);
    drag(1, 0.1, 0.25, 0.62, 0.75, 0.7, 50);
    let hole = far_at(0.5, 0.66);
    print("the stone in the middle of the first stroke: ", before, " steps away, carved: ", hole);
    if hole < before * 1.02 { problem("carving does not take stone away"); }
    drag(1, 0.06, 0.6, 0.9, 0.35, 0.8, 40);
    about("carved", 90); save("j2_01");
    let ground = far_at(0.45, 0.525);
    drag(2, 0.08, 0.3, 0.5, 0.6, 0.55, 40);
    let heap = far_at(0.45, 0.525);
    print("the stone in the middle of the third stroke: ", ground, " steps away, added to: ", heap);
    if heap > ground * 0.98 { problem("adding does not put stone there"); }
    drag(2, 0.05, 0.6, 0.55, 0.75, 0.85, 40);
    for i in 40 { step(false); }
    about("carved and added", 120); middle("moving"); save("j2_02");
    right("j2_02", 3, 4);
    // Closed and opened again while a long shadow of new stone is in view. Only the tree knows what casts it, and the tree is not there yet.
    kosmos::keep_look(); phone::kosmos_save(); phone::kosmos_leave();
    if !kosmos::open(path, 0) { problem("the file cannot be opened"); }
    kosmos::first_picture(); h.fine = 2; save("j2_021"); step(false);
    right("j2_021", 3, 4);
    set_touch(kosmos::PINCH_X, 0.5); set_touch(kosmos::PINCH_Y, 0.67);
    for i in 100 { set_touch(kosmos::PINCH, 0.035); step(false); }
    save("j2_025");
    for i in 60 { step(false); }                                                // half a second
    about("closer to the carved place", 160); middle("moving"); save("j2_03");
    right("j2_03", if rays::world.most_width < 200 { 6.0 } else { 3.0 }, 4);     // what the hand made gets fine last. A pixel of the smallest pictures is four of the phone's
    drag(1, 0.08, 0.3, 0.4, 0.7, 0.6, 50);
    for i in 30 { step(false); }
    about("carved again, much smaller", 80); save("j2_04");
    let strokes = phone::strokes(); let unit = rays::world.here.unit;
    kosmos::keep_look(); phone::kosmos_look(); phone::kosmos_wait();
    print("the file while one plays: ", phone::kosmos_bytes(), " bytes, ", strokes, " strokes");
    phone::kosmos_save(); phone::kosmos_leave();
    print("the file: ", phone::kosmos_bytes(), " bytes");
    if phone::kosmos_bytes() > 4096 || phone::kosmos_bytes() < 60 { problem("the file is too large, or nothing was written"); }
    let v = rays::world.view; let size = kosmos::size;
    if !kosmos::open(path, 0) { problem("the file cannot be opened"); }
    let from = phone::now();
    kosmos::first_picture(); h.fine = 2; save("j2_05");
    print("opening it again took ", kosmos::opening, " pictures, ", phone::now() - from, " s here");
    step(false); right("j2_05", 3, 4);                                           // the very first picture has to be right, also where the hand was
    if phone::strokes() != strokes || rays::world.here.unit != unit || abs(kosmos::size / size - 1) > 0.001 || rays::dot(v.ahead, rays::world.view.ahead) < 0.99999999 { problem("it is not as it was"); }
    for i in 60 { step(false); }
    about("opened again", 60); middle("moving"); save("j2_06");
    right("j2_06", 3, 4);

    // The game hangs for a moment. Meanwhile the hand carves, takes the other tool, adds, and taps once: three strokes, and not one.
    for tool in [1.0, 2.0] { set_touch(kosmos::TOOL, tool); for i in 30 { draws(true, 0.3 + 0.01 * i, 0.3 + 0.2 * tool); } draws(false, 0, 0); }
    draws(true, 0.5, 0.8); draws(false, 0, 0); set_touch(kosmos::TOOL, 0);
    for i in 40 { step(false); }
    about("carved, added and tapped while the game hung", 30); middle("moving"); save("j2_07");
    if phone::strokes() != strokes + 3 { problem("strokes got lost, or became one"); }
    right("j2_07", 3, 4);
    phone::gpu_close();
    return wrong;
}

// Far down and far out, in jumps: between two stations nothing is drawn, only the eye moves, picture by picture.
fn stations(kind: i32, seconds: f64) -> i32 {
    let down: i64[4] = [-60, -250, -600, -896]; let up: i64[5] = [17, 24, 34, 60, 270];
    let many = if kind == 4 { 4 } else { 5 };
    for k in many {
        let to = if kind == 4 { down[k] } else { up[k] };
        let only = floor(seconds * 10 + 0.5) as i64;                              // 0.1 to 0.4: only this station
        if kind == 4 && only > 0 && only != k + 1 { continue; }
        hold_zoom(if kind == 4 { 1.0 } else { -1.0 });
        let from = phone::now(); var jumps = 0; var most = 0.0;
        while (if kind == 4 { rays::world.here.unit > to } else { rays::world.here.unit < to }) && jumps < 40000 {
            let one = phone::now();
            kosmos::move(1.0 / 120); rays::go_to(rays::world.pose); jumps += 1;
            most = max(most, phone::now() - one);
        }
        print("-- ", jumps, " pictures without drawing: ", (phone::now() - from) / max(jumps, 1) * 1000000, " µs of the processor each, slowest ", most * 1000, " ms; the quick way is off by ", exact_error(), " steps");
        if exact_error() > 0.05 { problem("the place of the eye is not exact"); }
        let here = [rays::world.pose];
        hold_zoom(0);
        rays::build_at(here[..], 2, 2);
        step(true);
        hold_zoom(if kind == 4 { 1.0 } else { -1.0 });
        for i in 40 { step(false); }
        about(str("at 2^", rays::world.here.unit, " units"), 40);
        save(str("j", kind, "_0", k));
        hold_zoom(0); kosmos::settle_down(); step(false); step(false); middle("moving");
        right(str("j", kind, "_0", k), 4, 5);
    }
    phone::gpu_close();
    return wrong;
}

// Opens a new kosmos the way the app does it: with nothing made before. Is the first picture whole, does the stone get finer, and is a stroke there at once?
fn as_the_app(path: const u8[:], seconds: f64) -> i32 {
    kosmos::open(path, max(floor(seconds), 1) as i64 as! u32);                   // seconds: which kosmos
    rays::set_size(hold::first_size());
    kosmos::first_picture(); save("j6_000");
    step(true); print("the first picture would take about ", sums[0], " ms on the phone");
    for i in 4 { step(false); }
    save("j6_001");
    for i in 116 { step(false); }
    about("a second after the start", 100); middle("moving"); save("j6_002"); right("j6_002", 3, 5);
    drag(1, 0.09, 0.25, 0.65, 0.75, 0.72, 60);
    drag(2, 0.07, 0.35, 0.85, 0.65, 0.8, 60);
    about("carved and added", 100); save("j6_003");
    for i in 30 { step(false); }
    right("j6_003", 3, 5);
    phone::kosmos_leave(); phone::gpu_close();
    return wrong;
}

// Long play: a hand that walks, looks around, goes in, comes out, carves and adds, again and again. The made-up phone gets warm from its work, and slows down when it is too warm,
// as real ones do. Does 120 hold, does the memory hold, and is the picture still right at the end?
var warm: f64 = 0.3;
// part: only this minute, 1 to 9, and it begins with going in and out, so that it runs from where that ended. So several can be tested side by side. 0: all, one after the other.
fn long_play(seconds: f64, part: i64) -> i32 {
    let minutes = if part > 0 { part + 1 } else { max(ceil(seconds / 60) as i64, 1) };
    let least = if seconds < 60 { max(seconds, 1) as i64 as! i32 } else { 60 };         // less than a minute: only its first seconds, to look at them closely
    var worst = 0.0; var fullest = 0.0; var slowest_clock = 1.0; var hottest = 0.0;
    for minute in part..minutes {
        let first = sums.len;
        for second in least {
            // down to the ground, half a minute walking and looking, ten seconds in, out until the hand is that of a person again, ten seconds with the tools
            let s = if part > 0 { (second + 30) % 60 } else { second };
            set_pad(0, if s < 30 { 0.25 * sin(s * 0.7 + minute) } else { 0.0 }); set_pad(1, if s < 25 { if s % 10 < 7 { 0.85 } else { 1.0 } } else { 0.0 });
            hold_zoom(if s >= 30 && s < 40 { if s < 30 + 3 + minute % 7 { 1.0 } else { 0.0 } } else { 0.0 });
            if s >= 50 && s % 2 == 0 { set_touch(kosmos::BRUSH, 0.03 + 0.02 * (s % 6)); set_touch(kosmos::TOOL, if s % 4 == 0 { 1.0 } else { 2.0 }); }
            for i in 120 {
                if s < 30 { let at = minute * 7200 + sums.len; set_pad(4, 0.006 * sin(at * 0.004)); set_pad(5, 0.002 * cos(at * 0.007)); }
                let drawing = s >= 50 && s % 2 == 0;
                if drawing { draws(true, 0.2 + 0.005 * i, 0.55 + 0.1 * sin(i * 0.05 + s)); }
                set_pad(3, if s < 5 && rays::world.here.clear * kosmos::step() > 1.3 * kosmos::PERSON * kosmos::size { 1.0 } else { 0.0 });
                if s >= 40 && s < 50 { hold_zoom(if kosmos::size < 1 { -1.0 } else { 0.0 }); }
                step(false);
                clock = if warm > 1 { max(clock - 0.0005, 0.6) } else { min(clock + 0.0005, 1) };
            }
            draws(false, 0, 0); set_touch(kosmos::TOOL, 0);
            if least < 60 { save(str("j7_", second)); }
            var ms = 0.0; for x in sums[sums.len - 120..sums.len] { ms += min(x, 8.333) / 120; }
            warm += (1.2 * ms / 7 - warm) / 150;                                  // two and a half minutes to get warm
            hottest = max(hottest, warm); slowest_clock = min(slowest_clock, clock); fullest = max(fullest, hold::used());
            kosmos::cooler(warm, warm > 1);
            var many = 0; var parts: f64[7] = [0; 7]; var c = rays::Count { .. };             // which second was late, and with what?
            var worked: f64[6] = [0; 6]; var late_ones = 0; for x in sums[sums.len - 120..sums.len] { if x > 8.333 { late_ones += 1; } }
            for i in sums.len - 120..sums.len { if sums[i] > 8.333 || least < 60 { many += 1; for j in 7 { parts[j] += cost[i * 7 + j]; } for j in 6 { worked[j] += told[i * 6 + j]; } c.add(counts[i]); c.lights += counts[i].lights; } }
            if many > 2 {
                var text: u8[>..] = []; text.append(str("  second ", s, ": ", late_ones, if least < 60 { " of 120 late; ms of all:" } else { " of 120 late; ms of those:" }));
                for x in parts { text.push(' '); numbers::put(text, x / many, 2); }
                text.append(str("; rays ", c.rays / many, " suns ", c.suns / many, " holes ", c.holes / many, " in ", c.squares / many, " squares, poor ", c.poor / many, " nodes ", c.wishes / many, " scouts ", c.scouts / many, "; width ", rays::world.width, " unit ", rays::world.here.unit, " voxel ")); numbers::put(text, h.fine, 1);
                text.append("; speed "); numbers::put(text, kosmos::speed, 1); text.append(" m/s, clear 2^"); numbers::put(text, log(max(rays::world.here.clear, 1)) / log(2.0), 1);
                text.append(str("; of the rays ", c.missing / many, " not sure; reads ")); numbers::put(text, worked[0] / max(c.rays, 1), 0); text.append(" and waves "); numbers::put(text, worked[1] / max(c.rays, 1), 0);
                text.append(" a ray, reads "); numbers::put(text, worked[2] / max(c.suns, 1), 0); text.append(" and waves "); numbers::put(text, worked[3] / max(c.suns, 1), 0); text.append(" a sun ray, reads "); numbers::put(text, worked[4] / max(c.lights, 1), 0);
                text.append(" a ray from the stone ("); numbers::put(text, c.lights as f64 / many, 0); text.append(")");
                print(text);
            }
        }
        let n = sums.len - first; var late = 0.0; var width = 0.0;
        for x in sums[first..sums.len] { if x > 8.333 { late += 1; } }
        for x in pixels[first..pixels.len] { width += x / n; }
        var jumps = 0; for i in first + 1..pixels.len { if pixels[i] < pixels[i - 1] { jumps += 1; } }        // how often did the picture get smaller?
        var list: f64[>..] = []; list.append(sums[first..sums.len]);
        var text: u8[>..] = []; text.append(str("minute ", minute + 1, ": in time "));
        numbers::put(text, 100 - 100 * late / n, 2); text.append(" %, middle "); numbers::put(text, numbers::middle(list), 2); text.append(" ms, slowest of 100 "); numbers::put(text, numbers::at_share(list, 0.99), 2);
        text.append("; pixels "); numbers::put(text, 100 * width / rays::world.room, 0); text.append(str(" %, ", jumps, " times smaller; warmth ")); numbers::put(text, warm, 2); text.append(", goal "); numbers::put(text, hold::goal, 2); text.append(", clock "); numbers::put(text, clock, 2);
        text.append("; memory "); numbers::put(text, 100 * hold::used(), 0); text.append(str(" %; ", phone::strokes(), " strokes, file ", phone::kosmos_bytes(), " bytes; hand 10^")); numbers::put(text, log(kosmos::size) / log(10.0), 1);
        text.append(", the eye "); numbers::put(text, rays::world.here.clear * kosmos::step(), 1); text.append(" m over the stone");
        print(text);
        worst = max(worst, 100 * late / n);
        if phone::word(phone::CONTROL, 2) != 0 { problem("the memory is full"); }
        cost.clear(); told.clear(); counts.clear(); pixels.clear(); rooms.clear(); sums.clear();
    }
    if least < 60 { save("j7_moving"); right("j7_moving", 100, 100); }                   // how right is a picture in the middle of it all?
    clock = 1; hold::goal = kosmos::GOAL;
    set_pad(0, 0); set_pad(1, 0); hold_zoom(0);
    for i in 120 { step(false); }
    about("at the end", 100); save("j7_end"); right("j7_end", 3, 4);
    phone::kosmos_save(); phone::kosmos_leave();
    print("at worst ", worst, " % late in a minute; memory at most ", 100 * fullest, " %; warmth at most ", hottest, ", clock at least ", slowest_clock, "; file ", phone::kosmos_bytes(), " bytes; processor ", cpu / max((minutes - part) * least * 120, 1) * 1000, " ms a picture, slowest ", cpu_most * 1000);
    if worst > 1 { problem("120 does not hold"); }
    phone::gpu_close();
    return wrong;
}

// Races close over the ground on a phone that is so warm that it has slowed down: almost every pixel is new in every picture. Nothing costs more. Does 120 hold there, too?
fn race(seconds: f64) -> i32 {
    hold::goal = kosmos::LEAST_GOAL; clock = 0.8;
    set_pad(1, 1);
    var late = 0.0; let first = sums.len; let every = max(ceil(seconds) as i64, 1);
    for s in every {
        for i in 120 { let at = s * 120 + i; set_pad(4, 0.006 * sin(at * 0.004)); set_pad(5, 0.002 * cos(at * 0.007)); step(false); }
        about(str("second ", s + 1, ", ", kosmos::speed, " m/s, ", rays::world.here.clear * kosmos::step(), " m over the stone"), 120); save(str("j8_", if s < 9 { "00" } else { "0" }, s + 1));
    }
    for x in sums[first..sums.len] { if x > 8.333 { late += 100.0 / (sums.len - first); } }
    right("j8_end", 100, 100);                                                    // only to look at it
    print("late: ", late, " %");
    if late > 1 { problem("120 does not hold"); }
    phone::gpu_close();
    return wrong;
}

// Goes in, carves, adds, and goes out until sun and moon are points, on a chip with a tenth of the speed that makes only 12 pictures a second. So everything jumps far from one
// picture to the next, and there is next to no time to clean up. Does something stay behind in the sky?
fn jumps(seconds: f64) -> i32 {
    pace = 12; clock = 0.1;
    hold_zoom(1.0); for i in 80 { step(false); }
    hold_zoom(0); for i in 20 { step(false); }
    drag(1, 0.09, 0.25, 0.45, 0.7, 0.55, 30); drag(2, 0.09, 0.3, 0.65, 0.6, 0.72, 30);
    for i in 20 { step(false); }
    hold_zoom(-1.0);
    var gone = 0; var dirty = 0;             // pictures since the moon is smaller than a pixel, and how many of them still showed stone
    for i in (seconds * 12) as i64 {
        step(false);
        if rays::world.here.pixels[0] < 1 { gone += 1; if kosmos::last_stone > 0 { dirty += 1; } }
        if i % 24 == 23 { save(str("j9_", if i < 239 { "00" } else { "0" }, i / 24 + 1)); }
    }
    print("the moon is only a point since ", gone, " pictures, ", dirty, " of them still showed stone somewhere, the last one ", 100 * kosmos::last_stone, " %");
    if gone < 24 || kosmos::last_stone > 0 { problem("something stays behind in the sky"); }
    phone::gpu_close();
    return wrong;
}

// size: 0 small, 1 the middle size, 2 as on the phone.
export fn pc_journey(size: i32, kind: i32, seconds: f64) -> i32 {
    rays::middle_size = size == 1;
    let software = size == 0;
    var text: u8[>..] = [];
    if !phone::gpu_open() || !rays::open(software) { phone::trouble(text); print(text); return 1; }
    walk::stand();
    set_touch(kosmos::BRUSH, 0.12);
    let path = str("journey", kind, ".kosmos");
    phone::remove(path);
    if kind == 6 { return as_the_app(path, seconds); }
    kosmos::open(path, 0);
    rays::set_size(hold::first_size());
    let here = [rays::world.pose];
    let made = rays::build_at(here[..], 10, 1);
    print("the beginning: ", made.nodes, " nodes, ", made.rounds, " rounds");
    step(true);
    for i in 60 { step(false); }
    about("the ground", 60);
    save(str("j", kind, "_000"));
    if kind == 3 { right(str("j", kind, "_000"), 1.5, 2.5); }
    if kind == 4 || kind == 5 { return stations(kind, seconds); }
    if kind == 2 { return carve(path); }
    if kind == 7 { return long_play(seconds, 0); }
    if kind == 8 { return race(seconds); }
    if kind == 9 { return jumps(seconds); }
    if kind > 70 { return long_play(60, kind - 70); }
    let every = 240;
    let many = (seconds * 120) as i64;
    if kind == 0 || kind == 1 { hold_zoom(if kind == 0 { 1.0 } else { -1.0 }); }
    for i in many {
        step(false);
        if i % every == every - 1 {
            let k = i / every + 1;
            about(str("after ", (i + 1) / 120, " s"), every);
            save(str("j", kind, "_", if k < 10 { "00" } else { "0" }, k));
        }
    }
    hold_zoom(0);
    for i in 60 { step(false); }
    about("half a second later", 60);
    save(str("j", kind, "_end"));
    right(str("j", kind, "_end"), 3, 4);
    print("processor: ", cpu / max(sums.len, 1) * 1000, " ms a picture, slowest ", cpu_most * 1000, " ms");
    phone::gpu_close();
    return wrong;
}
