// Stage 1: a kosmos on the screen: picture after picture at 120 a second, for as long as the person likes, and what is measured meanwhile for the report.
import std;
import math;
import phone;
import numbers;
import rays;
import deep;
import hold;
import pace;
import kosmos;
namespace play;

extern fn file(out: u8[>..]&) = "k_play_file";
extern fn tell_report(text: const u8[:]) = "k_play_report";

// Every minute of play is one line of the report.
struct Minute { fps: f64, in_time: f64, ms: f64, slow: f64, width: f64, fine: f64, clock: f64, warmth: f64, size: f64 }
var minutes: Minute[>..];
var ready: f64; var opened: i32; var deepest: f64; var highest: f64;

fn num(v: f64, decimals: i64) -> u8[>..] { var s: u8[>..] = []; numbers::put(s, v, decimals); return s; }
fn metres(size: f64) -> f64 { return size * 0.30103 - 3.3113; }                    // log10 of metres, from log2 of units
fn report(version: const u8[:]) {
    var r: u8[>..] = [];
    r.append(str("KONTINUUM ", version, ", a kosmos\n"));
    phone::about(r); phone::gpu_about(r); r.push('\n');
    if phone::gpu_software() { r.append("THIS IS NOT A REAL GRAPHICS CHIP. The speeds below say nothing about a phone.\n"); }
    var least = 1000.0; var in_time = 0.0;
    for m in minutes { least = min(least, m.fps); in_time += m.in_time / minutes.len; }
    r.append(str("\nDoes it hold 120? ", if minutes.len == 0 { "not a whole minute yet" } else if least > 115 && in_time > 95 { "YES" } else { "NO" }, ", after ", minutes.len, " minutes"));
    if minutes.len > 0 { r.append(str(". The slowest minute ", num(least, 1), " pictures a second, ", num(in_time, 1), " % in time")); }
    r.append(str("\nThe first picture came ", num(ready * 1000, 0), " ms after the tap, ", num(opened, 0), " ms of that for the graphics chip"));
    r.append(str("\nThe file: ", kosmos::file_bytes(false) + kosmos::file_bytes(true), " bytes, ", deep::strokes(), " pieces of strokes"));
    r.append(str("\nThe eye was between 10^", num(metres(deepest), 0), " m and 10^", num(metres(highest), 0), " m from the stone"));
    if kosmos::file_trouble() != 0 { r.append(str("\nTHE FILE COULD NOT BE WRITTEN, error ", kosmos::file_trouble())); }
    r.append(str("\nThe stone took over a new memory ", rays::world.switched, " times\n"));
    phone::hurried(r);
    r.append("\nminute: pictures a second, in time %, ms, slowest of 100, wide, voxel, clock %, warmth, 10^ m from the stone\n");
    for m, i in minutes {
        r.append(str(i + 1, ": ", num(m.fps, 1), "  ", num(m.in_time, 1), "  ", num(m.ms, 2), "  ", num(m.slow, 2), "  ", num(m.width, 0), "  ", num(m.fine, 2), "  ", num(100 * m.clock, 0), "  ", num(m.warmth, 2), "  ", num(metres(m.size), 1), "\n"));
    }
    tell_report(r);
}

fn show() -> bool {
    var p = rays::push(rays::world.eye, rays::world.eye);
    p.reach = rays::world.exact as f32;
    p.a = rays::world.exposure as f32;
    return phone::show(false, p);
}

// 1: something did not work, `phone::trouble` says what. 2: the person left.
fn run(version: const u8[:]) -> i32 {
    let tapped = phone::now();
    phone::say("Kosmos", "");
    if !phone::gpu_open() { return 1; }
    let software = phone::gpu_software();
    if !rays::open(software, true) || !phone::screen_open() { return 1; }
    if software { hold::goal = 250; }
    phone::wish(2);
    opened = ((phone::now() - tapped) * 1000) as! i32;
    var path: u8[>..] = [];
    file(path);
    let how = kosmos::begin(path);
    if how == -2 { phone::say("Kosmos", "This kosmos was made by a newer version of the game. Please update."); return 1; }
    var h = hold::Hold { .. };
    rays::set_size(hold::first_size());      // from there it grows or shrinks by itself
    if phone::begin() { rays::go_free(kosmos::EYE, kosmos::g.right, kosmos::g.ahead); rays::picture(rays::Share { wishes: 16384, .. }, true, false); phone::end(); }
    phone::say("Kosmos", if how == -1 { "The file of this kosmos was damaged. It is kept beside a new one." } else { "" });
    minutes.clear();
    deepest = kosmos::g.size; highest = deepest;
    let start = phone::now();
    var t = 0.0;                             // in whole 120ths of a second, so that the movement is even
    var k = 0;
    var pixels: f64[8] = [0; 8]; var rooms: f64[8] = [0; 8];                    // of the last eight pictures
    var shown: f64[>..] = []; var sent: f64[>..] = []; var took: f64[>..] = []; var fines: f64[>..] = []; var widths: f64[>..] = [];      // of this minute
    var minute = phone::now(); var said = 0.0; var saved = phone::now(); var fps = 0.0;
    phone::forget_shown();
    while !phone::stopped() {
        if !phone::frame() { return leave(version, if phone::stopped() { 2 } else { 1 }); }
        if k >= 3 {                          // the picture three before this one is finished now
            let turn = rays::world.turn - 3;
            let i = (turn & 7) as i64;
            var ms: f64[7] = [0; 7];
            var sum = 0.0;
            for j in 7 { ms[j] = phone::ms(j as! i32); sum += ms[j]; }
            if turn != rays::world.jumped { hold::learned(h, ms, rays::count_of(turn), pixels[i], rooms[i]); }
            took.push(sum);
        }
        hold::cool();
        let s = hold::choose(h);
        let dt = clamp(floor((phone::now() - start - t) * 120 + 0.5), 1, 12) / 120;
        t += dt;
        if phone::now() - start - t > 0.2 { t = phone::now() - start; }          // it stood still for a while: do not run after the lost time
        let jump = kosmos::next(dt);
        let i = (rays::world.turn & 7) as i64;
        pixels[i] = rays::world.pixels; rooms[i] = if s.room > 0 { s.room } else { 1e9 };
        rays::picture(s, jump, false);
        if !show() { return leave(version, if phone::stopped() { 2 } else { 1 }); }
        k += 1;
        let now = phone::now();
        if k == 1 { ready = now - tapped; }
        sent.push(now); fines.push(h.fine); widths.push(rays::world.width);
        pace::take_shown(shown);
        deepest = min(deepest, kosmos::g.size); highest = max(highest, kosmos::g.size);
        if now - said > 0.1 {
            said = now;
            let from = max(sent.len - 121, 0);
            if sent.len - from > 10 { fps = (sent.len - 1 - from) / max(sent[sent.len - 1] - sent[from], 0.001); }
            kosmos::say_all(fps);
        }
        if now - saved > 20 {
            saved = now;
            if (kosmos::g.changed || kosmos::file_trouble() != 0) && !kosmos::g.drawing { kosmos::save(); }          // what did not work is tried again
            report(version);
        }
        if now - minute >= 60 {
            minute = now;
            let real = pace::of(if phone::screen_clock() && shown.len > 60 { shown[..] } else { sent[..] });
            minutes.push(Minute { real.fps, real.in_time, numbers::middle(took), numbers::at_share(took, 0.99), numbers::middle(widths), numbers::middle(fines), if h.colour > 0 { h.best / h.colour } else { 0.0 }, phone::ask(phone::ASK_WARMTH), kosmos::g.size });
            shown.clear(); sent.clear(); took.clear(); fines.clear(); widths.clear();
            report(version);
        }
    }
    return leave(version, 2);
}
fn leave(version: const u8[:], how: i32) -> i32 {
    phone::idle();
    kosmos::g.drawing = false;
    kosmos::save();
    report(version);
    kosmos::file_close();
    return how;
}
