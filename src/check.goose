// Stage 0, the check of the phone. It answers what could break the whole plan (docs/08-STAGES.md):
// does the screen truly show 120 pictures a second, is one of three ways to trace rays fast enough, and may the app build and load code by itself?
// Everything in the report was measured in this run. Nothing leaves the phone.
import std;
import math;
import phone;
import numbers;
import rays;
import trial;

let VERSION = "0.1.1";
let IN_TIME = 0.0125;                       // seconds: later than this after the one before, a picture missed its 120th of a second
let BUDGET = 8.333;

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

struct Live { ms: f64[6] = [0; 6], start: f64 = 0, end: f64 = 0, worst: f64 = 0, fps: f64 = 0, in_time: f64 = 0, last_fps: f64 = 0, last_in_time: f64 = 0, seconds: f64 = 0, warm_before: f64 = -1, warm_after: f64 = -1, slowed: f64 = -1, full: bool = false, longest: f64 = 0, made: i64 = 0 }

// The eye walks a little forth and back and looks around. Missing detail is made in the same picture, as in the game.
fn live(seconds: f64, fine: bool) -> Live {
    var out = Live { .. };
    var parts: f64[>..] = [];                // 6 for each picture
    var shown: f64[>..] = []; var sent: f64[>..] = [];
    let q = rays::world.pipes;
    out.warm_before = phone::ask(phone::ASK_WARMTH);
    phone::forget_shown();                   // 0.1.0 counted five old pictures, from 14 s before: its 88.5 pictures a second were wrong
    let start = phone::now();
    var k = 0;
    var told = -1;
    phone::idle();
    if phone::begin() { rays::look(0, 1.7, 0, -6, 0); rays::picture(rays::ZERO, 0, 0, false); phone::end(); }
    let made_before: i64 = phone::word(phone::CONTROL, 12);
    loop {
        let t = phone::now() - start;
        if t > seconds || phone::stopped() || !phone::frame() { break; }
        if t as i64 / 5 != told { told = t as i64 / 5; phone::say("5 of 5: a whole picture, 120 times a second", str("You should see gray stones and a black sky, moving. This part shows if the phone gets too warm.\n", (seconds - t) as i64 + 1, " seconds left")); }
        k += 1;
        rays::look(k, 1.7, 0.5 * sin(t * 0.9), -6 + 4 * sin(t * 0.37), 20 * sin(t * 0.5));
        var p = rays::push(k, k - 1);
        p.reach = 1; p.a = rays::eye_height as f32; p.flags = 4;
        phone::stamp();
        rays::carry(p, fine);
        rays::all(if fine { q.fine_ask } else { q.last_ask }, p); phone::then(); phone::stamp();
        phone::run(q.plan, p, 1, 1); phone::then();
        phone::run_counted(q.make, p, phone::CONTROL, 16); phone::then(); phone::stamp();
        let l = rays::sunlight(p);
        phone::run(q.shadow, l, rays::world.width / 16, (rays::world.height + 31) / 32); phone::then(); phone::stamp();
        rays::all(q.shade, l); phone::then(); phone::stamp();
        if !phone::show(false, l) { break; }
        rays::next();
        sent.push(phone::now());
        take_shown(shown);
        if k > 4 { for i: i32 in 0..5 { parts.push(phone::ms(i)); } parts.push(phone::ms(0) + phone::ms(1) + phone::ms(2) + phone::ms(3) + phone::ms(4)); }
    }
    phone::idle();
    out.seconds = phone::now() - start;
    out.warm_after = phone::ask(phone::ASK_WARMTH);
    out.slowed = phone::ask(phone::ASK_SLOWED);
    out.full = phone::word(phone::CONTROL, 2) != 0;
    out.made = phone::word(phone::CONTROL, 12) - made_before;
    let pictures = parts.len / 6;
    let some = min(pictures, 600);           // about 5 seconds
    for i in 6 { out.ms[i] = numbers::middle(every_sixth(parts, i, 0, pictures)); }
    out.start = numbers::middle(every_sixth(parts, 5, 0, some));
    out.end = numbers::middle(every_sixth(parts, 5, pictures - some, pictures));
    out.worst = numbers::at_share(every_sixth(parts, 5, 0, pictures), 0.99);
    let real = if phone::screen_clock() && shown.len > 20 { shown[..] } else { sent[..] };
    for i in 1..real.len { out.longest = max(out.longest, (real[i] - real[i - 1]) * 1000); }
    let whole = pace(real);
    let last = pace(real[max(real.len - 1200, 0)..]);
    out.fps = whole.fps; out.in_time = whole.in_time; out.last_fps = last.fps; out.last_in_time = last.in_time;
    return out;
}
fn every_sixth(list: const f64[:], which: i64, from: i64, to: i64) -> f64[>..] {
    var out: f64[>..] = [];
    for i in from..to { out.push(list[i * 6 + which]); }
    return out;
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
    rays::picture(rays::ZERO, 0, 0, false);
    rays::world.slot = 1 - rays::world.slot;
    let p = rays::sunlight(rays::push(0, 0));
    phone::run(rays::world.pipes.shadow, p, rays::world.width / 16, (rays::world.height + 31) / 32); phone::then();
    rays::all(rays::world.pipes.shade, p); phone::then();
    rays::world.slot = 1 - rays::world.slot;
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
    let why = rays::why();
    line(str("nodes after 6 rounds: now ", why.now, ", as in 0.1.0 ", why.both, ", only its size bits ", why.top, ", only its two names ", why.names, " (7 or more is right)"));
    phone::keep(report);
    let all = rays::views();
    var slowest: f64[4] = [0; 4];
    var stone = true;                                                         // is the picture right in every view?
    for v, i in all {
        if phone::stopped() { phone::gpu_close(); return 2; }
        let where = str("Now: ", v.name, " (", i + 1, " of ", all.len, ")");
        phone::say("3 of 5: rays", str("Making the stone. This may take up to a minute. The picture changes when it is ready.\n", where));
        let made = rays::build(v, 3, if software { 60 } else { 40 });
        show_view(); phone::idle();
        phone::say("3 of 5: rays", str(if i == 0 { "You should see gray stone from very near, with light and shadow." } else { "You should see gray stones and a black sky." }, "\n", where));
        let t: f64 = if software { 0.1 } else { 0.8 };
        for w in 4 {
            let way = rays::try(w + 1, t);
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
            report.append("  "); left(rays::NAMES[w], 20); right(num(way.ms, 2), 6); right(str("(", num(way.slow, 2), ")"), 9);
            report.append("  steps "); report.append(num(told.steps, 1));
            if w > 0 { report.append(", differs "); report.append(num(told.wrong, 3)); report.append(" %"); }
            line("");
        }
        line(str("  tree: ", made.nodes, " nodes in ", num(made.ms, 1), " ms = ", num(if made.ms > 0 { made.nodes / made.ms } else { 0.0 }, 0), " a ms; ", num(made.used * 16 / 1048576.0, 0), " MB, ready after ", num(made.seconds, 1), " s", if made.missing > 0 { str(", ", made.missing, " STILL MISSING") } else { str("") }, if made.full { ", FULL" } else { "" }));
        phone::keep(report);
    }
    let rest = rays::rest(if software { 0.1 } else { 0.6 });
    line(str("one light ray for 8 pixels ", num(rest.light, 2), ", colour ", num(rest.shade, 2), ", enlarge ", num(rest.last, 2), " ms"));
    phone::keep(report);
    if phone::stopped() { phone::gpu_close(); return 2; }

    phone::say("4 of 5: own code", "The app writes a small program, builds it and runs it. Mods need this.");
    let own = own_code();
    line("");
    line("OWN CODE");
    line(str("translated: ", yes(own.translated), " in ", num(own.translate_ms, 0), " ms, built: ", yes(own.built), " in ", num(own.build_ms, 0), " ms, right answer: ", yes(own.right)));
    line(str("its speed: ", num(own.here_ms, 1), " ms, the same built on a PC: ", num(own.pc_ms, 1), " ms"));
    line(str("a library that the app wrote itself loads: ", yes(own.file)));
    phone::keep(report);

    var winner = 0;
    for w in 1..4 { if slowest[w] < slowest[winner] { winner = w; } }
    let fine = slowest[2] < slowest[1];
    let alive = live(if software { 12 } else { 40 }, fine);
    if phone::stopped() { phone::gpu_close(); return 2; }
    line("");
    line(str("WHOLE PICTURE for ", num(alive.seconds, 0), " s, ms (", rays::NAMES[if fine { 2 } else { 1 }], ")"));
    line(str("see ", num(alive.ms[0], 2), ", make ", num(alive.ms[1], 2), ", light ", num(alive.ms[2], 2), ", colour ", num(alive.ms[3], 2), ", enlarge ", num(alive.ms[4], 2)));
    line(str("together ", num(alive.ms[5], 2), ", first 5 s ", num(alive.start, 2), ", last 5 s ", num(alive.end, 2), ", slowest of 100 ", num(alive.worst, 2)));
    line(str(num(alive.fps, 1), " pictures a second, ", num(alive.in_time, 1), " % in time; at the end ", num(alive.last_fps, 1), " and ", num(alive.last_in_time, 1), " %; longest wait ", num(alive.longest, 0), " ms"));
    line(str("new detail made on the way: ", alive.made, " nodes"));
    line(str("warmth (1 = slows down): ", warmth(warm), " at the start, ", warmth(alive.warm_before), " before, ", warmth(alive.warm_after), " after; slowed down: ", num(max(alive.slowed, 0), 0), if alive.full { "; MEMORY FULL" } else { "" }));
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
    line(str("Is the stone on the picture right? ", if stone { "YES" } else { "NO, see RAYS. So the times for rays and for a whole picture do not count" }));
    if stone {
        line(str("Fastest way to trace: ", rays::NAMES[winner], ", at most ", num(slowest[winner], 2), " ms (the plan hopes for 1.6)"));
        line(str("A whole picture: ", num(alive.ms[5], 2), " ms of 8.33"));
    }
    line(str("Does code made on this phone run? ", if own.right { "YES" } else { "NO" }));
    report.append(numbers_after);
    phone::gpu_close();
    return 0;
}
fn warmth(v: f64) -> u8[>..] { if v < 0 { return str("unknown"); } return num(v, 2); }
export fn check_report() -> const u8[:] { return report; }
