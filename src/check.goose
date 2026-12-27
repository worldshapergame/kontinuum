// Stage 0, the check of the phone. It answers what could break the whole plan (docs/08-STAGES.md):
// does the screen truly show 120 pictures a second, can the graphics chip fill them with real voxels, and may the app build and load code by itself?
// Everything in the report was measured in this run. Nothing leaves the phone.
import std;
import math;
import phone;
import numbers;
import rays;
import hold;
import trial;
import walk;
import kosmos;

let VERSION = "0.2.0";
let IN_TIME = 0.0125;                       // seconds: later than this after the one before, a picture missed its 120th of a second
let BUDGET = 8.333;
let CLEAN = 10.0;                           // per cent of the picture in blotches (rays::Match): so few are hard to see while it moves
let SMALL_CLEAN = 4.0;                      // per cent of the picture in small blotches while walking. Two right pictures differ by 1 to 2, because the grain falls into the pixels differently
let SMALL_NEARLY = 8.0;                     // 0.1.6 had 12 in the sprint of the test on a PC
let NEARLY = 25.0;                          // more than this is not clean. The first second of a fast turn had 57 in 0.1.2, and the owner saw smears and blotches

// ── 1. The screen ───────────────────────────────────────────────────────────────────────

struct Screen { fps: f64 = 0, in_time: f64 = 0, says: f64 = 0, beats: f64 = 0, from_screen: bool = false }

// How often a second something happened, from the times of all of them, and how many came in time.
struct Pace { fps: f64, in_time: f64 }
fn pace(times: const f64[:]) -> Pace {
    if times.len < 3 { return Pace { 0, 0 }; }
    var good = 0;
    for i in 1..times.len { if times[i] - times[i - 1] < IN_TIME { good += 1; } }
    return Pace { (times.len - 1) / max(times[times.len - 1] - times[0], 0.000001), 100.0 * good / (times.len - 1) };
}
fn take_shown(shown: f64[>..]&) {
    loop {
        let t = phone::next_shown();
        if t == 0 { break; }
        let s = t * 0.000000001;
        if shown.len == 0 || s > shown[shown.len - 1] { shown.push(s); }
    }
}
fn sweep(t: f64) -> f64 { let p = (t * 0.45) % 2; return 0.1 + 0.8 * (if p < 1 { p } else { 2 - p }); }

fn pattern(seconds: f64) -> Screen {
    var shown: f64[>..] = []; var sent: f64[>..] = [];
    take_shown(shown);
    let start = phone::now();
    var fresh = false;
    while phone::now() - start < seconds + 0.8 && !phone::stopped() {
        if !phone::frame() { break; }
        let t = phone::now();
        if !fresh && t - start > 0.8 { shown.clear(); sent.clear(); phone::forget_shown(); fresh = true; }  // the screen needs a moment to change its speed
        let p = phone::Push { a: sweep(t) as f32, b: sweep(floor(t * 60) / 60) as f32, .. };
        if !phone::show(true, p) { break; }
        sent.push(t);
        take_shown(shown);
    }
    let from_screen = phone::screen_clock() && shown.len > 20;
    let p = if from_screen { pace(shown) } else { pace(sent) };
    return Screen { p.fps, p.in_time, phone::ask(phone::ASK_HZ), phone::ask(phone::ASK_BEATS), from_screen };
}

// ── 2. The graphics chip ────────────────────────────────────────────────────────────────

// How often a second one run of speed.comp gets done, times `each`.
fn speed(pipe: i32, groups: i32, each: f64, entries: i32) -> f64 {
    var times: f64[>..] = [];
    for go in 7 {
        if phone::stopped() || !phone::begin() { break; }
        let p = phone::Push { width: entries, turn: go as i32, .. };
        let from = phone::now();
        phone::stamp();
        for i in 12 { phone::run(pipe, p, min(groups, 1024), max(groups / 1024, 1)); phone::then(); }
        phone::stamp();
        if !phone::end() { break; }
        if go > 0 { times.push(if phone::gpu_clock() { phone::ms(0) } else { (phone::now() - from) * 1000 }); }
    }
    let ms = numbers::middle(times);
    return if ms > 0 { each * 12 * 1000 / ms } else { 0.0 };
}
struct Speeds { sums: f64 = 0, shared: f64 = 0, near: f64 = 0, wide: f64 = 0, chain: f64 = 0, copy: f64 = 0 }    // all in thousand millions a second
fn speeds(software: bool) -> Speeds {
    let g: i32 = if software { 64 } else { 1024 };
    let threads = g * 64 * 0.000000001;
    let copied: i32 = if software { 1024 } else { 16384 };
    return Speeds { speed(phone::pipe("speed_0"), g, threads * 1024, 32768), speed(phone::pipe("speed_1"), g, threads * 256, 32768), speed(phone::pipe("speed_2"), g, threads * 64, 32768),
        speed(phone::pipe("speed_2"), g, threads * 64, 2097152), speed(phone::pipe("speed_3"), g, threads * 32, 32768), speed(phone::pipe("speed_4"), copied, copied * 64 * 32 * 0.000000001, 32768) };
}

// ── 5. A whole picture, again and again ─────────────────────────────────────────────────

struct Live {
    ms: f64[8] = [0; 8],                    // the seven parts, then the whole picture. All of them middle values
    slow: f64 = 0,                          // slowest of 100
    fps: f64 = 0, in_time: f64 = 0, longest: f64 = 0, from_screen: bool = false, seconds: f64 = 0,
    width: i32 = 0, height: i32 = 0, least: i32 = 0, fine: f64 = 0,              // the usual size, the smallest, and the usual voxel in pixels
    rays: f64 = 0, made: i64 = 0, clock: f64 = 0,                                // per cent of the pixels, nodes a picture, and how fast the chip ran, of its best
    tree: rays::Made = rays::Made { 0, 0, 0, 0, 0, false, 0 }, used: f64 = 0, early: bool = false, unsure: bool = false,    // the stone at the start; memory at the end, MB
    at_end: rays::Match = NOTHING_WRONG,    // the last picture
    first: rays::Match = NOTHING_WRONG, first_unsure: bool = false              // the picture after the first second in new land
}
let NOTHING_WRONG = rays::Match { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 };
struct Way { name: u8[..40], what: u8[..90], seconds: f64 }
fn ways(software: bool) -> Way[3] {
    let s = if software { 5.0 } else { 12.0 };
    [Way { "looking around", "The eye looks around slowly, as in 0.1.1.", s }, Way { "turning fast", "The eye turns 90 degrees a second, forth and back.", s },
     Way { "walking fast", "The eye walks 5 metres a second.", s }]
}

// Straight ahead as in walk mode, at three speeds: one second each, then the last picture is checked. The owner saw blotches here in 0.1.6, and not while turning.
struct Walk { name: u8[..40], way: i64 }
fn walks() -> Walk[4] { return [Walk { "standing still", 6 }, Walk { "walking, 0.9 m/s", 3 }, Walk { "jogging, 2.5 m/s", 4 }, Walk { "sprinting, 8 m/s", 5 }]; }

// The first second of a way to move, in land that nobody has seen yet. In 0.1.2 only the last picture after 12 seconds was looked at, and so the check did not see the smears.
fn glance(way: i64, name: const u8[:], h: hold::Hold&, out: Live&) {
    let software = phone::gpu_software(); let goal = hold::goal; let learned = h;
    if software { hold::goal = 7; h = hold::Hold { .. }; }                       // as much work as the phone has time for, not as much as this chip can do in a quarter of a second
    look_at(way, name, h, software, out);
    if software { hold::goal = goal; h = learned; }
}
fn look_at(way: i64, name: const u8[:], h: hold::Hold&, software: bool, out: Live&) {
    phone::idle();
    phone::say(str("5 of 5: ", name), "Making the stone.");
    rays::set_size(hold::least_size());
    let place = [rays::moving(way, 0)];
    rays::build_at(place[..], 60, 1);
    rays::go_to(place[0]);
    if phone::begin() { rays::picture(rays::Share { .. }, true, false); phone::end(); }
    phone::say(str("5 of 5: ", name), "One second in new land. Look for smears and blotches.");
    var pixels: f64[8] = [0; 8]; var wishes: f64[8] = [0; 8];
    for k in 120 {
        if phone::stopped() || !phone::frame() { return; }
        if k >= 3 {
            let turn = rays::world.turn - 3;
            var ms: f64[7] = [0; 7];
            for j in 7 { ms[j] = phone::ms(j as! i32); }
            let i = (turn & 7) as i64;
            let c = rays::count_of(turn);
            if software { ms = hold::on_phone(c, wishes[i], pixels[i]); }
            hold::learned(h, ms, c, pixels[i], 0);
        }
        let s = hold::choose(h);
        rays::go_to(rays::moving(way, (k + 1) / 120.0));
        pixels[(rays::world.turn & 7) as i64] = rays::world.pixels; wishes[(rays::world.turn & 7) as i64] = s.wishes;
        rays::picture(s, false, false);
        let p = last_push();
        if !phone::show(false, p) { return; }
    }
    phone::idle();
    out.fine = h.fine; out.width = rays::world.width; out.height = rays::world.height;
    phone::say(str("5 of 5: ", name), "Checking this picture. This may take up to a minute.");
    if !phone::stopped() { out.first = rays::compared(1, true, 120); }
    out.first_unsure = rays::world.unsure;
}

// Does the phone run its graphics chip faster when the app asks for it (native/hurry.c)? The same light work, 120 times a second, twice without asking and twice with it, in
// turns. The time for the colours shows the clock of the chip, because that is always the same number of sums.
struct Listens { without: f64, asked: f64 }
fn listens(v: const rays::View&) -> Listens {
    var out = Listens { 0, 0 };
    phone::say("5 of 5: whole pictures", "Does the phone run faster when the app asks for it? Eight seconds.");
    rays::set_size(hold::least_size());
    var before: f64[>..] = []; var after: f64[>..] = [];
    for go in 4 {
        let ask = go % 2 == 1;
        phone::hurry(ask);
        let start = phone::now();
        var k = 0;
        while phone::now() - start < 2 && !phone::stopped() {
            if !phone::frame() { break; }
            if k >= 3 && phone::now() - start > 1 { if ask { after.push(phone::ms(5)); } else { before.push(phone::ms(5)); } }
            rays::go_to(rays::pose_of(v, 0));
            rays::picture(rays::Share { check: 1024, .. }, k == 0, false);
            let p = last_push();
            if !phone::show(false, p) { break; }
            k += 1;
        }
        phone::idle();
    }
    out.without = numbers::middle(before); out.asked = numbers::middle(after);
    return out;
}

// One way to move, for some seconds. hold.goose decides for each picture how much it may do. Missing detail is made in the same picture, as in the game.
fn live(way: i64, w: const Way&, h: hold::Hold&) -> Live {
    var out = Live { .. };
    glance(way, w.name, h, out);
    if phone::stopped() { return out; }
    var parts: f64[>..] = [];                // 8 for each picture
    var shown: f64[>..] = []; var sent: f64[>..] = [];
    var pixels: f64[8] = [0; 8]; var rooms: f64[8] = [0; 8];                    // of the last eight pictures
    var widths: f64[>..] = []; var fines: f64[>..] = []; var clocks: f64[>..] = [];
    phone::idle();
    // Each way gets a new tree. One for all three would outgrow its memory: throwing away what nobody sees any more is work for Stage 1.
    phone::say(str("5 of 5: ", w.name), "Making the stone. This may take up to a minute.");
    rays::set_size(rays::world.most_width);
    let place = [rays::moving(way, 0)];
    out.tree = rays::build_at(place[..], 60, 1);
    rays::go_to(place[0]);
    if phone::begin() { rays::picture(rays::Share { .. }, true, false); phone::end(); }     // the first one is finished before the clock starts
    phone::forget_shown();                   // 0.1.0 counted five old pictures, from 14 s before: its 88.5 pictures a second were wrong
    let start = phone::now();
    var t = 0.0;                             // moves on in whole 120ths of a second, so that the movement is even
    var k = 0;
    var told = -1;
    var rays_all = 0.0; var made = 0.0; var counted = 0.0;
    loop {
        let now = phone::now() - start;
        if now > w.seconds || phone::stopped() { break; }
        // A full tree cannot make the ground before the eye any more: a gray block would cover the view. So this way ends before that.
        if phone::word(phone::CONTROL, 20) > 0.9 * rays::world.most { out.early = true; break; }
        if !phone::frame() { break; }                                            // last: a picture of the screen that is taken has to be shown, too
        if now as i64 / 3 != told { told = now as i64 / 3; phone::say(str("5 of 5: ", w.name), str(w.what, " Look for: jumps, smears, gray or black holes.\n", (w.seconds - now) as i64 + 1, " seconds left")); }
        if k >= 3 {                          // the picture three before this one is finished now
            let turn = rays::world.turn - 3;
            let i = (turn & 7) as i64;
            var ms: f64[7] = [0; 7];
            var sum = 0.0;
            for j in 7 { ms[j] = phone::ms(j as! i32); parts.push(ms[j]); sum += ms[j]; }
            parts.push(sum);
            let c = rays::count_of(turn);
            hold::learned(h, ms, c, pixels[i], rooms[i]);
            rays_all += c.rays / pixels[i]; made += min(c.wishes as f64, hold::limit(h)); counted += 1;
            clocks.push(if h.colour > 0 { h.best / h.colour } else { 0.0 });
        }
        let s = hold::choose(h);
        t += clamp(floor((phone::now() - start - t) * 120 + 0.5), 1, 12) / 120;
        rays::go_to(rays::moving(way, t));
        let i = (rays::world.turn & 7) as i64;
        pixels[i] = rays::world.pixels; rooms[i] = if s.room > 0 { s.room } else { 1e9 };
        widths.push(rays::world.width); fines.push(h.fine);
        rays::picture(s, false, false);
        let p = last_push();
        if !phone::show(false, p) { break; }
        k += 1;
        sent.push(phone::now());
        take_shown(shown);
    }
    phone::idle();
    out.seconds = phone::now() - start;
    for j in 8 { out.ms[j] = numbers::middle(numbers::every(parts, 8, j)); }
    out.slow = numbers::at_share(numbers::every(parts, 8, 7), 0.99);
    out.from_screen = phone::screen_clock() && shown.len > 20;
    let real = if out.from_screen { shown[..] } else { sent[..] };
    for i in 1..real.len { out.longest = max(out.longest, (real[i] - real[i - 1]) * 1000); }
    let p = pace(real);
    out.fps = p.fps; out.in_time = p.in_time;
    out.width = numbers::middle(widths) as i64 as! i32; out.least = numbers::at_share(widths, 0) as i64 as! i32;
    out.height = (hold::pixels_of(max(out.width, 8)) / max(out.width, 8)) as i64 as! i32;
    out.fine = numbers::middle(fines); out.clock = numbers::middle(clocks);
    out.rays = 100 * rays_all / max(counted, 1); out.made = (made / max(counted, 1)) as i64;
    out.used = phone::word(phone::CONTROL, 20) * 16.0 / 1048576;
    phone::say(str("5 of 5: ", w.name), "Checking the last picture. This may take up to a minute.");
    if !phone::stopped() { out.at_end = rays::compared(1, true, 120); }                      // was the last picture right?
    out.unsure = rays::world.unsure;
    return out;
}
fn last_push() -> phone::Push {
    var p = rays::push(rays::world.eye, rays::world.eye);
    p.reach = rays::world.exact as f32;
    return p;
}

// ── 4. Code that is made here ───────────────────────────────────────────────────────────

struct Own { translated: bool = false, translate_ms: f64 = 0, built: bool = false, build_ms: f64 = 0, right: bool = false, here_ms: f64 = 0, pc_ms: f64 = 0, file: bool = false }
fn own_code() -> Own {
    var out = Own { .. };
    let source = embed_file("trial.goose");
    var t = phone::now();
    out.translated = phone::translate(source);
    out.translate_ms = (phone::now() - t) * 1000;
    if out.translated {
        t = phone::now();
        out.built = phone::build_here();
        out.build_ms = (phone::now() - t) * 1000;
    }
    if out.built {
        let n = 3000000;
        trial(n);                             // so that both find a warm processor
        t = phone::now();
        let right = trial(n);
        out.pc_ms = (phone::now() - t) * 1000;
        t = phone::now();
        out.right = phone::call_made(n) == right;
        out.here_ms = (phone::now() - t) * 1000;
    }
    out.file = phone::build_file();
    return out;
}

// ── The report ──────────────────────────────────────────────────────────────────────────

var report: u8[>..];
fn line(s: const u8[:]) { report.append(s); report.push('\n'); }
fn num(v: f64, decimals: i64) -> u8[>..] { var s: u8[>..] = []; numbers::put(s, v, decimals); return s; }
fn yes(b: bool) -> const u8[:] { if b { "yes" } else { "NO" } }
fn screen_line(name: const u8[:], s: const Screen&) {
    if s.fps == 0 { line(str(name, "too few pictures to count")); return; }
    report.append(name); report.append(num(s.fps, 1)); report.append(" pictures a second, "); report.append(num(s.in_time, 1)); report.append(" % in time");
    if s.says > 0 { report.append(" (system says "); report.append(num(s.says, 0)); report.append(")"); }
    line(if s.from_screen { "" } else { " [counted by the app]" });
}
fn left(s: const u8[:], n: i64) { report.append(s); for i in max(n - s.len, 0) { report.push(' '); } }
fn right(s: const u8[:], n: i64) { for i in max(n - s.len, 0) { report.push(' '); } report.append(s); }

fn show_view() {                              // the person sees what is being measured
    if !phone::frame() { return; }
    rays::picture(rays::Share { .. }, true, false);
    let p = last_push();
    phone::show(false, p);
}

fn failed(what: const u8[:]) -> i32 {
    line(str("STOPPED: ", what));
    phone::trouble(report);
    phone::gpu_close();
    return 1;
}

// 0: finished. 1: something did not work, the report says what. 2: the person left.
export fn check() -> i32 {
    report.clear();
    let begun = phone::now();
    line(str("KONTINUUM CHECK ", VERSION, ", stage 0"));
    phone::about(report);
    phone::say("Getting ready", "Nothing to do for you. It takes a few minutes. Please do not leave the app.");
    phone::keep(report);
    if !phone::gpu_open() { return failed("the graphics chip could not be opened"); }
    phone::gpu_about(report); line("");
    let software = phone::gpu_software();
    if software { line("THIS IS NOT A REAL GRAPHICS CHIP. The speeds below say nothing about a phone."); }
    let answers_at = report.len;                                              // they go here, before the numbers
    phone::keep(report);
    if !rays::open(software) || !rays::find_ground() { return failed("the tests could not be prepared"); }
    if !phone::screen_open() { return failed("the window could not be opened"); }
    let ready = phone::now() - begun;
    let warm = phone::ask(phone::ASK_WARMTH);

    phone::say("1 of 5: the screen", "Watch the two bars. At a true 120, the upper one looks sharper and smoother than the lower one.");
    phone::wish(0); let free = pattern(2.5);
    phone::wish(1); let asked = pattern(2.5);
    phone::wish(2); let fastest = pattern(2.5);
    let held = pattern(8);
    var touched = Screen { .. };
    if held.fps < 100 && !phone::stopped() {
        phone::say("1 of 5: the screen", "PLEASE HELP: slide a finger over the screen until this text changes.");
        phone::sleep(1.5);
        touched = pattern(6);
    }
    if phone::stopped() { phone::gpu_close(); return 2; }
    line("");
    line("SCREEN");
    line(str("window ", phone::screen_width(), " x ", phone::screen_height(), ", offers up to ", num(phone::ask(phone::ASK_BEST), 0), " Hz"));
    screen_line("no wish:      ", free);
    screen_line("120 wished:   ", asked);
    screen_line("fastest mode: ", fastest);
    screen_line("held 8 s:     ", held);
    if touched.fps > 0 { screen_line("with finger:  ", touched); }
    line(str("the system wakes the app ", num(held.beats, 1), " times a second"));
    phone::keep(report);

    phone::say("2 of 5: the graphics chip", "Counting how much it can do in a second.");
    phone::idle();
    let fast = speeds(software);
    line("");
    line("CHIP, thousand millions a second");
    line(str("sums ", num(fast.sums, 0), ", shared sums ", num(fast.shared, 2)));
    line(str("reads in 0.5 MB ", num(fast.near, 2), ", in 32 MB ", num(fast.wide, 2), ", chained ", num(fast.chain, 2)));
    line(str("copies ", num(fast.copy, 1), " GB a second"));
    phone::keep(report);

    line("");
    line(str("RAYS, ms for ", rays::world.width, " x ", rays::world.height, " pixels: middle (slowest of 20)"));
    phone::keep(report);
    let all = rays::views();
    var slowest: f64[3] = [0; 3];                                             // from zero, as in 0.1.1, new
    var stone = true;                                                         // is the picture right in every view?
    for v, i in all {
        if phone::stopped() { phone::gpu_close(); return 2; }
        let where = str("Now: ", v.name, " (", i + 1, " of ", all.len, ")");
        phone::say("3 of 5: rays", str("Making the stone. This may take up to a minute. The picture changes when it is ready.\n", where));
        let made = rays::build(v, 3, if software { 60 } else { 40 });
        show_view(); phone::idle();
        phone::say("3 of 5: rays", str(if i == 0 { "You should see gray stone from very near, with light and shadow." } else { "You should see gray stones and a black sky." }, "\n", where));
        let time: f64 = if software { 0.1 } else { 0.8 };
        for w in 2 {
            let way = rays::try(w + 1, time);
            let told = rays::tell(w + 1);
            slowest[w] = max(slowest[w], way.ms);
            if w == 0 {
                line(str(v.name, ": sky ", num(told.sky, 0), " %"));
                let r = rays::right(i, software);
                if !rays::is_right(told, r) {
                    stone = false;
                    line(str(if made.missing > 0 && told.steps > 3 { "  THE STONE WAS NOT READY IN TIME, its times are only a hint" } else { "  WRONG PICTURE, its times are worth nothing" }, ". Right: steps ", num(r.steps, 1), ", sky ", num(r.sky, 0), " %"));
                    rays::beginning(report);
                }
            }
            report.append("  "); left(if w == 0 { "every ray from zero" } else { "as in 0.1.1" }, 20); right(num(way.ms, 2), 6); right(str("(", num(way.slow, 2), ")"), 9);
            report.append("  steps "); report.append(num(told.steps, 1));
            if w > 0 { report.append(", differs "); report.append(num(told.wrong, 3)); report.append(" %"); }
            line("");
        }
        let new = rays::try_new(v, time);
        let seeing = new.ms[0] + new.ms[1] + new.ms[2];
        slowest[2] = max(slowest[2], seeing);
        report.append("  "); left("new way", 20); right(num(seeing, 2), 6);
        line(str("  = move ", num(new.ms[0], 2), " + settle ", num(new.ms[1], 2), " + rays ", num(new.ms[2], 2), ", for ", num(new.rays, 1), " % of the pixels"));
        line(str("  with light ", num(new.ms[3], 2), ", new detail ", num(new.ms[4], 2), ", colour ", num(new.ms[5], 2), ": ", num(new.ms[6], 2), " (", num(new.ms[7], 2), ")"));
        let m = rays::compared(1, false, 0);
        line(str("  its picture: ", match_words(m)));
        if m.far_shape > 2 || m.far_light > 5 || m.guess > 0.5 || m.other > 0.5 { stone = false; line("  WRONG PICTURE of the new way"); }
        line(str("  tree: ", made.nodes, " nodes in ", num(made.ms, 1), " ms = ", num(if made.ms > 0 { made.nodes / made.ms } else { 0.0 }, 0), " a ms; ", num(made.used * 16 / 1048576.0, 0), " MB, ready after ", num(made.seconds, 1), " s", if made.missing > rays::few() { str(", ", made.missing, " STILL MISSING") } else { str("") }, if made.full { ", FULL" } else { "" }));
        phone::keep(report);
    }
    if phone::stopped() { phone::gpu_close(); return 2; }

    phone::say("4 of 5: own code", "The app writes a small program, builds it and runs it. Mods need this.");
    let own = own_code();
    line("");
    line("OWN CODE");
    line(str("translated: ", yes(own.translated), " in ", num(own.translate_ms, 0), " ms, built: ", yes(own.built), " in ", num(own.build_ms, 0), " ms, right answer: ", yes(own.right)));
    line(str("its speed: ", num(own.here_ms, 1), " ms, the same built on a PC: ", num(own.pc_ms, 1), " ms"));
    line(str("a library that the app wrote itself loads: ", yes(own.file)));
    phone::keep(report);

    if software { hold::goal = 250; }                                           // this chip is made of software. The way to 120 is tried, but at its own speed
    var h = hold::Hold { .. };
    let warm_before = phone::ask(phone::ASK_WARMTH);
    var lives: Live[>..] = [];
    let list = ways(software);
    line("");
    line(str("WHOLE PICTURES, held at 120: how much each one does is chosen from what the last ones cost"));
    let heard = listens(all[3]);
    if phone::stopped() { phone::gpu_close(); return 2; }
    let faster = if heard.asked > 0 { heard.without / heard.asked } else { 0.0 };
    report.append("a faster chip, please: "); phone::hurried(report); line("");
    line(str("  the same work took ", num(heard.without, 2), " ms before, ", num(heard.asked, 2), " after asking"));
    for w, i in list {
        lives.push(live(i, w, h));
        if phone::stopped() { phone::gpu_close(); return 2; }
        let a = &lives[i];
        line(str(w.name, ", ", num(a.seconds, 0), " s: ", num(a.fps, 1), " pictures a second, ", num(a.in_time, 1), " % in time; longest wait ", num(a.longest, 0), " ms", if a.from_screen { "" } else { " [counted by the app]" }));
        line(str("  ms: move ", num(a.ms[0], 2), ", settle ", num(a.ms[1], 2), ", rays ", num(a.ms[2], 2), ", light ", num(a.ms[3], 2), ", make ", num(a.ms[4], 2), ", colour ", num(a.ms[5], 2), ", enlarge ", num(a.ms[6], 2)));
        line(str("  together ", num(a.ms[7], 2), " of 8.33, slowest of 100 ", num(a.slow, 2), "; clock ", num(100 * a.clock, 0), " % of its best"));
        line(str("  size ", a.width, " x ", a.height, ", smallest width ", a.least, "; voxels up to ", num(a.fine, 1), " pixels; rays for ", num(a.rays, 1), " % of the pixels; ", a.made, " new nodes a picture"));
        line(str("  after 1 s in new land: ", if a.first_unsure { str(NOT_CHECKED) } else { clean_words(a.first) }));
        line(str("  its last picture:      ", if a.unsure { str(NOT_CHECKED) } else { clean_words(a.at_end) }));
        line(str("  tree: ready after ", num(a.tree.seconds, 1), " s, ", num(a.used, 0), " of ", rays::world.most * 16 / 1048576, " MB at the end", if a.early { ". ENDED EARLY, before the memory was full" } else { "" }));
        phone::keep(report);
    }
    let on_foot = walks();
    var walked: Live[>..] = [];
    line(str("standing, and walking straight ahead, one second each", if software { " [this chip is made of software: as much work as the phone of run 3 has time for]" } else { "" }));
    for w, i in on_foot {
        walked.push(Live { .. });
        glance(w.way, w.name, h, walked[i]);
        if phone::stopped() { phone::gpu_close(); return 2; }
        line(str("  ", w.name, ": ", if walked[i].first_unsure { str(NOT_CHECKED) } else { clean_words(walked[i].first) }, "; ", walked[i].width, " x ", walked[i].height, ", voxels up to ", num(walked[i].fine, 1), " pixels"));
        phone::keep(report);
    }
    let slowed = phone::ask(phone::ASK_SLOWED);
    line(str("warmth (1 = slows down): ", warmth(warm), " at the start, ", warmth(warm_before), " before, ", warmth(phone::ask(phone::ASK_WARMTH)), " after; slowed down: ", num(max(slowed, 0), 0)));
    line("");
    line(str("getting ready ", num(ready, 1), " s, everything ", num(phone::now() - begun, 0), " s"));
    var odd: u8[>..] = [];
    phone::trouble(odd);
    if odd.len > 0 { line("TROUBLE"); report.append(odd); }

    // The answers first, then the numbers.
    var numbers_after: u8[>..] = [];
    numbers_after.append(report[answers_at..]);
    report.resize(answers_at);
    let best = max(max(held.fps, touched.fps), max(max(free.fps, asked.fps), fastest.fps));
    line("");
    line("ANSWERS");
    line(str("Does the screen show 120? ", if held.fps > 115 { "YES" } else if best > 115 { "ONLY SOMETIMES" } else { "NO" }, ", ", num(held.fps, 1), " without touching it"));
    line(str("Is the stone right? ", if stone { "YES" } else { "NO: see WRONG PICTURE below RAYS. So the times do not count" }));
    if stone {
        line(str("Seeing the stone: at most ", num(slowest[2], 2), " ms; as in 0.1.1 ", num(slowest[1], 2), "; from zero ", num(slowest[0], 2)));
    }
    var good = 0;
    for a in lives { if a.fps > 115 && a.in_time > 95 { good += 1; } }
    line(str("Does the stone hold 120? ", if good == lives.len { "YES" } else if good > 0 { "ONLY SOMETIMES" } else { "NO" }));
    for a, i in lives { line(str("  ", list[i].name, ": ", num(a.fps, 1), " a second, ", num(a.in_time, 1), " % in time, ", num(a.ms[7], 2), " ms of 8.33, ", a.width, " x ", a.height)); }
    var worst = 0.0; var unseen = 0.0; var where = 0; var at_first = true; var unsure = false;
    for a, i in lives {
        if a.first_unsure || a.unsure { unsure = true; }
        if !a.first_unsure { if a.first.blotch > worst { worst = a.first.blotch; where = i; at_first = true; } unseen = max(unseen, a.first.guess); }
        if !a.unsure { if a.at_end.blotch > worst { worst = a.at_end.blotch; where = i; at_first = false; } unseen = max(unseen, a.at_end.guess); }
    }
    let clean = if worst > NEARLY || unseen > 2 { "NO" } else if worst > CLEAN || unseen > 0.5 { "ALMOST" } else { "YES" };
    line(str("Is it clean while it moves? ", clean, ", at worst ", num(worst, 1), " % in blotches (", list[where].name, if at_first { ", new land)" } else { ", at the end)" }, if unsure { ". Not all could be checked" } else { "" }));
    var small = 0.0; var small_unsure = false;
    for a in walked { if a.first_unsure { small_unsure = true; } else { small = max(small, a.first.small); } }
    line(str("Is it clean while it walks? ", if small > SMALL_NEARLY { "NO" } else if small > SMALL_CLEAN { "ALMOST" } else { "YES" }, ", small blotches at worst ", num(small, 1), " %", if small_unsure { ". Not all could be checked" } else { "" }));
    for a, i in walked { line(str("  ", on_foot[i].name, ": ", if a.first_unsure { str("?") } else { num(a.first.small, 1) }, " %")); }
    for a, i in lives { line(str("  ", list[i].name, ": in new land ", if a.first_unsure { str("?") } else { num(a.first.blotch, 1) }, " %, at the end ", if a.unsure { str("?") } else { num(a.at_end.blotch, 1) }, " %")); }
    line(str("Does the chip run faster when asked? ", if software { "THIS CHIP CANNOT TELL" } else if faster > 1.1 { "YES" } else { "NO" }, ", ", num(faster, 2), " times as fast"));
    line(str("Does code made on this phone run? ", if own.right { "YES" } else { "NO" }));
    report.append(numbers_after);
    phone::gpu_close();
    return 0;
}
fn warmth(v: f64) -> u8[>..] { if v < 0 { return str("unknown"); } return num(v, 2); }
// Walk mode (src/walk.goose). The numbers it gives back are those of `check`.
export fn walk_about() -> i32 {
    let how = walk::run();
    if how == 1 { var why: u8[>..] = []; phone::trouble(why); phone::say("Walk", why); }
    phone::gpu_close();
    return how;
}
// The endless stone (src/kosmos.goose). Its report takes the place of the one of the check.
export fn kosmos_play() -> i32 {
    let how = kosmos::play(VERSION);
    if how == 1 { var why: u8[>..] = []; phone::trouble(why); phone::say("Kosmos", why); kosmos::report.append("STOPPED: "); kosmos::report.append(why); kosmos::report.push('\n'); }
    report.clear(); report.append(kosmos::report);
    phone::gpu_close();
    return how;
}
export fn check_report() -> const u8[:] { return report; }
let NOT_CHECKED = "could not be checked, making the stone for it was not finished";
fn clean_words(m: const rays::Match&) -> u8[>..] {
    return str("blotches ", num(m.blotch, 1), " %, small ones ", num(m.small, 1), " %; pixels one would see are wrong ", num(m.seen, 2), " % (light ", num(m.seen_light, 2), ", coarse ", num(m.seen_coarse, 2), "); not seen yet ", num(m.guess, 2), " %, waiting for a ray ", num(m.later, 2), " %");
}
fn match_words(m: const rays::Match&) -> u8[>..] {
    return str("wrong by more than a pixel: shape ", num(m.far_shape, 2), " %, light ", num(m.far_light, 2), " %; not seen yet ", num(m.guess, 2), " %, still coarse ", num(m.later, 2), " %");
}
