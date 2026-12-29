// Stage 1: being in a kosmos. Reads the fingers, moves the eye, lets the hand work, draws, holds 120 pictures a second (hold.goose), and keeps the file up to date.
import std;
import math;
import numbers;
import phone;
import rays;
import hold;
import walk;
import far;
import kosmos;
import hand;
import kept;
import witness;
namespace play;

extern fn asked(what: i32) -> f64 = "k_kosmos_in";                              // what the fingers do: native/kosmos.c has the list
extern fn finger(x: f64&, y: f64&) -> i32 = "k_kosmos_finger";
extern fn tell(what: i32, v: f64) = "k_kosmos_out";                             // for the words on the screen: see `tell_shell`
extern fn report_wanted() -> bool = "k_kosmos_report_wanted";
extern fn give_report(text: const u8[:]) = "k_kosmos_report";
extern fn file_name(out: u8[>..]&) = "k_kosmos_file";

let SLOW_ZOOM = 1.0; let FAST_ZOOM = 6.0; // + and - held: so many doublings a second at first, and after two and a half seconds
let GLIDES = 3.5;                           // after a pinch the zoom runs on and gets e times slower in a 3.5th of a second
let MOST_ZOOM = 10.0;                       // doublings a second, however fast the fingers are

var path: u8[>..];                          // of the kosmos file
var bytes: i64 = 0;                         // how large it is
var saved_at: f64 = 0; var saved_place: f64 = 0;
var held: f64 = 0;                          // seconds that + or - is held
var glide: f64 = 0;                         // doublings a second that a pinch left behind
var at_x: f64 = 0.5; var at_y: f64 = 0.5;   // where the last pinch was
var quick: f64 = 0; var more: f64 = 0; var right: f64 = 0; var ahead: f64 = 0;  // the stick, as in walk mode
var zooming: f64 = 0;                       // doublings a second, now. Below 0: in
var moved: f64 = 0;                         // since the file was written, as a rough sum

fn save() {
    bytes = kept::whole_file(hand::whole());
    kept::write_file(path[..], kept::file[..]);
    saved_at = phone::now(); moved = 0;
}

fn new_kosmos(start: u32) {
    kept::start = start; far::start_number(start);
    far::forget_strokes();
    kosmos::stand(rays::Vec { 0.3, 0.8, 0.52 }, 1.7);
    kosmos::turn_head(0, -0.22);
    kept::begin();
}
// Opens the file, or begins a new kosmos if there is none. false: there is one, but the phone cannot read it now.
fn open_file() -> bool {
    path.clear(); file_name(path);
    hand::busy = false; hand::events.clear(); hand::next = 0; hand::taking = 0;
    let there = kept::file_size(path[..]);
    var b: u8[>..] = [];
    if there >= 0 { kept::read_file(path[..], b); }
    if there == -2 || there >= 0 && b.len != there { return false; }            // the storage does not give it. It may be fine the next time: nothing is written over it
    if there > 0 && kept::from_file(b[..]) { bytes = b.len; }
    else {
        if there >= 0 {                     // it is damaged. It gets another name and is never thrown away
            var n = 1;
            loop { let other = str(path, ".damaged", n); if kept::file_size(other[..]) == -1 { if !kept::put_away(path[..], other[..]) { return false; } break; } n += 1; }
        }
        new_kosmos((phone::now() * 1000000) as i64 as! u32 * 2654435761);
        save();
    }
    kosmos::anchored = false; kosmos::forget_all = true;
    kosmos::keep_out();
    return true;
}
// Everything into the file, also the stroke that the finger was drawing. Waits until it is stored.
fn leave() {
    loop { var x = 0.0; var y = 0.0; let what = finger(x, y); if what == 0 { break; } hand::did(what, x, y); }
    hand::let_go();
    save();
    if !kept::wait(path[..]) { save(); kept::wait(path[..]); }
}

// Zooms, turns and walks. dt: the time of one picture.
fn move(dt: f64) {
    let ground = kosmos::on_ground();
    let near = kosmos::two(min(kosmos::you.size - kosmos::RADIUS_LOG, 0));       // how large a step around the planet is, for a drag over the screen
    let x = asked(4); let y = asked(5);
    if x != 0 || y != 0 {
        if ground > 0 { kosmos::turn_head(x * ground, y * ground); }
        if ground < 1 { kosmos::go_round(x * near * (1 - ground), y * near * (1 - ground)); }
        moved += abs(x) + abs(y);
    }
    // Two fingers: the picture sticks to them.
    let high = 2 * tan(25.0 * PI / 180);
    let pan_x = asked(9) * high; let pan_y = asked(10) * high;
    if pan_x != 0 || pan_y != 0 {
        if ground > 0 { kosmos::turn_head(-pan_x * ground, pan_y * ground); }
        if ground < 1 { kosmos::go_round(-pan_x * near * (1 - ground), pan_y * near * (1 - ground)); }
        moved += abs(pan_x) + abs(pan_y);
    }
    let pinch = asked(6); let two_fingers = asked(11) > 0;
    var by = 0.0;
    if pinch != 0 || two_fingers {
        at_x = asked(7); at_y = asked(8);
        by = clamp(-pinch, -MOST_ZOOM * dt * 2, MOST_ZOOM * dt * 2);
        glide += (by / dt - glide) * min(1.0, 10 * dt);
    } else if glide != 0 { by = glide * dt; glide *= exp(-GLIDES * dt); if abs(glide) < 0.02 { glide = 0; } }
    let press = asked(3) - asked(2);         // - and +
    held = if press != 0 { held + dt } else { 0.0 };
    if press != 0 { by = press * min(SLOW_ZOOM + 2 * held, FAST_ZOOM) * dt; glide = 0; at_x = 0.5; at_y = 0.5; }
    by = kosmos::in_steps(by);
    zooming = by / dt;
    if by != 0 {
        let small = kosmos::you.low <= kosmos::SMALLEST && by < 0 && kosmos::you.near < 4096; let large = kosmos::reach() > kosmos::LARGEST && by > 0;
        if !small && !large { kosmos::zoom(at_x, at_y, by); moved += abs(by); }
    }
    // The stick: the speeds of walk mode, for the size that you have now.
    let sx = asked(0); let sy = asked(1);
    let out = sqrt(sx * sx + sy * sy);
    let soft = min(1.0, 16 * dt);
    right += ((if out > 0 { sx / max(out, 0.0001) } else { 0.0 }) - right) * soft;
    ahead += ((if out > 0 { sy / max(out, 0.0001) } else { 0.0 }) - ahead) * soft;
    more = if out >= walk::RING { min(more + dt * log(2.0), 40) } else { 0.0 };
    let wish = log(walk::SLOWEST) + walk::growth(out) + more;
    quick += (wish - quick) * soft;
    let push = min(sqrt(right * right + ahead * ahead), 1);
    if push > 0.001 {
        let up, off = kosmos::from_planet(kosmos::EYE);
        let forward = rays::cross(up, kosmos::you.right);
        let far_off = min(quick / log(2.0) + kosmos::log2_(push * dt / kosmos::STANDING) + kosmos::you.size, kosmos::RADIUS_LOG + 3 + kosmos::log2_(dt));      // eight times the radius of the planet in a second at most
        kosmos::glide(kosmos::you.right * right + forward * ahead, far_off);
        // The ground goes up and down: the eye stays about as far from it.
        let want = kosmos::two(kosmos::you.size - kosmos::you.low);
        far::move(kosmos::EYE, kosmos::you.out * ((want - kosmos::you.near) * min(3 * dt, 1)), kosmos::you.low);
        moved += push;
    }
    kosmos::keep_out();
}

// ── What it says about itself ───────────────────────────────────────────────────────────

struct Minute { pictures: i64 = 0, in_time: i64 = 0, longest: f64 = 0, ms: f64 = 0, width: f64 = 0, fine: f64 = 0, warmth: f64 = -1, clock: f64 = 0 }
var minutes: Minute[>..];
var shown: f64 = 0;                         // when the last picture reached the screen
var second_from: f64 = 0; var second: i64 = 0; var rate: f64 = 0;
let IN_TIME = 0.0125;

fn count_shown(start: f64) {
    loop {
        let t = phone::next_shown() * 0.000000001;
        if t == 0 { break; }
        seen_at(t, start);
    }
}
fn seen_at(t: f64, start: f64) {
    if shown > 0 && t > shown {
        let m = &minutes[minutes.len - 1];
        m.pictures += 1;
        if t - shown < IN_TIME { m.in_time += 1; }
        m.longest = max(m.longest, t - shown);
    }
    if t > shown { shown = t; second += 1; }
    if t - second_from >= 1 { rate = second / (t - second_from); second = 0; second_from = t; }
}
fn tell_shell(h: const hold::Hold&) {
    tell(0, kosmos::reach() - kosmos::METRE + kosmos::log2_(2 * tan(25.0 * PI / 180) * rays::world.most_width / rays::world.most_height));     // how wide the view is, in metres, a logarithm
    tell(1, bytes); tell(2, hand::whole()); tell(3, rate); tell(4, rays::world.width); tell(5, h.fine); tell(6, hold::used()); tell(7, if hand::busy { 1 } else { 0 }); tell(8, if kept::bad(path[..]) { 1 } else { 0 }); tell(9, if kosmos::careful { 1 } else { 0 });
    tell(10, if phone::now() - lost_at < 15 { 1 } else { 0 });
}
fn put_report(version: const u8[:], h: const hold::Hold&, parts: const f64[:]) {
    var out: u8[>..] = [];
    out.append(str("KONTINUUM KOSMOS ", version, ", stage 1\n"));
    phone::about(out); phone::gpu_about(out); out.push('\n'); phone::start_about(out);
    if lost > 0 { out.append(str("\nTHE GRAPHICS CHIP STOPPED ", lost, " times and was opened again. The last time: ", lost_why)); }
    out.append("\n\nMINUTES: pictures a second, in time for 120, longest wait, ms for a picture, picture width, largest voxel, speed of the chip, warmth\n");
    for m, i in minutes {
        if m.pictures < 30 { continue; }
        let n = m.pictures as f64;
        out.append(str(i + 1, ": "));
        let long = if i + 1 < minutes.len { 60.0 } else { max(phone::now() - minute_from, 1) };
        numbers::put(out, n / long, 1); out.append(", "); numbers::put(out, 100 * m.in_time / n, 1); out.append(" %, "); numbers::put(out, m.longest * 1000, 0); out.append(" ms, ");
        numbers::put(out, m.ms / n, 2); out.append(" ms, "); numbers::put(out, m.width / n, 0); out.append(", "); numbers::put(out, m.fine / n, 2); out.append(", "); numbers::put(out, 100 * m.clock / n, 0); out.append(" %, "); numbers::put(out, m.warmth, 2); out.append("\n");
    }
    out.append("\nNOW, ms: ");
    let names: const u8[:][7] = ["move ", ", settle and change ", ", see ", ", light ", ", make ", ", colour ", ", enlarge "];
    for x, j in parts { out.append(names[j]); numbers::put(out, x, 2); }
    out.push('\n');
    witness::tell(out);
    out.append("\nmemory for the stone: "); numbers::put(out, 100 * hold::used(), 0);
    out.append(str(" %\nthe unit of the picture is 2^", kosmos::you.low, " half millimetres, the next stone is 2^")); numbers::put(out, kosmos::reach() - kosmos::METRE, 1);
    out.append(str(" m away\nfile: ", bytes, " bytes, ", hand::whole(), " strokes, ", far::pieces(), " pieces\na faster chip, please: "));
    phone::hurried(out);
    out.push('\n');
    phone::trouble(out);
    give_report(out[..]);
}
var minute_from: f64 = 0;

// ── The loop ────────────────────────────────────────────────────────────────────────────

let FIRST = 8;                              // so many pictures belong to the start
let WELL = "the kosmos runs";               // CheckActivity.java knows these words: the app was closed while all was well
fn show() -> bool {
    var p = rays::push(rays::world.eye, rays::world.eye);
    p.reach = rays::world.exact as f32;
    return phone::show(false, p);
}
var lost: i32 = 0; var lost_at: f64 = -1000; var lost_why: u8[>..];         // how often the graphics chip stopped, when, and what it said
var went_well: bool = false; var away: i64 = 0; let FARTHER: i32[4] = [0, 3, 10, 24];          // away: start so many doublings farther out
// 1: something did not work, `phone::trouble` says what. 2: the person left.
fn run(version: const u8[:]) -> i32 {
    kosmos::careful = phone::start_begin(version) > 0;
    lost = 0; lost_why.clear(); kosmos::opened_again = 0;
    var how = played(version);
    var in_a_row: i64 = 0; var never: i32 = 0;                             // never: so often it did not even come to its first pictures
    // The graphics chip stopped, and Android started it anew. Everything is in the file already (`leave`), so it is read again, and it goes on where it was. When that happens once more soon, the eye goes a
    // little away from that place first. After three times in a row it is no accident: the app starts again in the careful way.
    // Up to 0.2.6 that was only so when it had stopped while you played. When it stopped once more in the first view after that, or at the start of the app, the app gave up, and the report did not say why.
    while how == 1 && phone::gpu_lost() && !phone::stopped() && !kept::bad(path[..]) {
        let now = phone::now();
        in_a_row = if now - lost_at < 30 { in_a_row + 1 } else { 1 };
        never = if went_well { 0 } else { never + 1 };
        if in_a_row > 3 || never > 2 { break; }
        lost += 1; lost_at = now;
        lost_why.clear(); phone::trouble(lost_why);
        phone::note("the graphics chip stopped,", "once more");
        phone::gpu_close();
        away = if went_well { in_a_row - 1 } else { in_a_row };
        kosmos::opened_again = lost;
        how = played(version);
    }
    away = 0;
    phone::start_left();                    // when it did not come to its first pictures, and did not hang either
    hold::smallest = 12; hold::extra = 0; hold::coming = 0;    // as the check and walk mode want it
    return how;
}
fn played(version: const u8[:]) -> i32 {
    went_well = false;
    phone::say("Kosmos", "");
    if !phone::gpu_open() { return 1; }
    let software = phone::gpu_software();
    if !kosmos::open(software) || !phone::screen_open() { return 1; }
    if software { hold::goal = 250; }
    phone::note("keeping", "the shaders");
    phone::gpu_remember();
    phone::wish(2);
    phone::note("reading", "the file");
    if !open_file() { return 1; }
    for i in FARTHER[away] { kosmos::zoom(0.5, 0.5, 1); kosmos::keep_out(); }
    held = 0; glide = 0; kosmos::to_go = 0; quick = log(walk::SLOWEST); more = 0; right = 0; ahead = 0;
    minutes.clear(); minutes.push(Minute { .. }); shown = 0; second = 0; second_from = phone::now(); minute_from = second_from; rate = 0;
    witness::forget();
    var h = hold::Hold { .. };
    rays::set_size(hold::usual_size());
    // No loading: a fifth of a second for the first view, and it is there. Everything finer comes while you look.
    if kosmos::first_view(if software { 1.5 } else { 0.2 }) == 0 { return 1; }
    phone::forget_shown();
    let start = phone::now();
    var t = 0.0;                             // in whole 120ths of a second, so that the movement is even
    var k = 0; var told = 0.0;
    var pixels: f64[8] = [0; 8]; var rooms: f64[8] = [0; 8];                    // of the last eight pictures
    var parts: f64[7] = [0; 7];
    while !phone::stopped() {
        if k < FIRST { let where = str(k + 1); phone::note("picture", where[..]); }
        if !phone::frame() { if phone::stopped() { break; } leave(); return 1; }
        if k == FIRST { phone::start_well(); phone::note(WELL, ""); went_well = true; }             // some whole pictures are finished: the start went well
        if k >= 3 {                          // the picture three before this one is finished now
            let turn = rays::world.turn - 3;
            let i = (turn & 7) as i64;
            var ms: f64[7] = [0; 7];
            var sum = 0.0;
            for j in 7 { ms[j] = phone::ms(j as! i32); sum += ms[j]; parts[j] += (ms[j] - parts[j]) * 0.05; }
            kosmos::learned(h, ms[..], turn, pixels[i], rooms[i]);
            let m = &minutes[minutes.len - 1];
            m.ms += sum; m.width += rays::world.width; m.fine += h.fine; m.clock += h.best / max(h.colour, 0.000000001);
        }
        witness::think(zooming != 0 || hand::busy || hold::coming > 0);
        hand::wanted = if asked(12) > 0 { hand::ADD } else { hand::CARVE };
        let back = asked(13) as i64 as! i32;
        if back > 0 { hand::taking = min(hand::taking + back, far::strokes()); }
        loop { var x = 0.0; var y = 0.0; let what = finger(x, y); if what == 0 { break; } hand::did(what, x, y); }
        hold::extra = hand::needs(h.node);
        let dt = clamp(floor((phone::now() - start - t) * 120 + 0.5), 1, 12) / 120;
        t += dt;
        if phone::now() - start - t > 0.2 { t = phone::now() - start; }          // it stood still for a while: do not run after the lost time
        move(dt);
        let s = kosmos::plan(h);
        kosmos::aim();
        let done = hand::step();
        let i = (rays::world.turn & 7) as i64;
        pixels[i] = rays::world.pixels; rooms[i] = if s.room > 0 { s.room } else { 1e9 };
        kosmos::picture(s, false);
        if hand::busy || hand::taking > 0 || kosmos::can_work() { witness::forget(); } else { witness::look(false, hold::coming, zooming); }
        if !show() { if phone::stopped() { break; } leave(); return 1; }
        k += 1;
        let now = phone::now();
        if phone::screen_clock() { count_shown(start); } else { seen_at(now, start); }
        if now - minute_from >= 60 { minutes[minutes.len - 1].warmth = phone::ask(phone::ASK_WARMTH); minutes.push(Minute { .. }); minute_from += 60; }
        // Every finished stroke goes into the file at once, and where you are goes there now and then.
        if done && hand::taking == 0 || now - saved_at > 5 && !hand::busy && (moved > 0 || kept::bad(path[..])) { save(); }
        if now - told > 0.1 { told = now; tell_shell(h); }
        if report_wanted() { minutes[minutes.len - 1].warmth = phone::ask(phone::ASK_WARMTH); put_report(version, h, parts[..]); }
    }
    leave();
    return 2;
}
