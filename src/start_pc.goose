// The start of a kosmos without a phone: the real code of play.goose opens a file with 118 strokes, as the owner did, and draws its first pictures. For tests/run.py, kosmos 3000 to 3003.
// docs/17-THE-START.md
import std;
import math;
import phone;
import rays;
import far;
import hold;
import kosmos;
import kosmos_pc;
import busy_pc;
import walk_pc;
import play;
import kept;
namespace start_pc;

extern fn pictures(n: i32) = "k_test_pictures";                                 // then the window goes away
extern fn silent(at: u8[>..]&) -> f64 = "k_test_silent";                        // the longest time without a sign of life, and where
extern fn remember(yes: bool) = "k_test_start";                                 // keeps start.txt, and begins without one
extern fn failed() = "k_test_failed";
extern fn stuck(after: i32) = "k_test_stuck";                                   // the chip never comes back from this piece of work
extern fn lose(after: i32, again: i32) = "k_test_lost";                          // the chip says that it was started anew, after so many pictures
extern fn told(what: i32) -> f64 = "k_test_told";

var strokes: i32 = 0;
fn has(text: const u8[:], what: const u8[:]) -> bool { for i in text.len - what.len + 1 { if text[i..i + what.len] == what { return true; } } return false; }
fn make_file() -> bool {
    if !phone::gpu_open() || !kosmos::open(true) { return false; }
    busy_pc::much_used(118);
    kosmos::keep_out();
    strokes = far::strokes();
    kept::whole_file(strokes);
    kept::write_file("start.kosmos", kept::file[..]);
    phone::gpu_close();
    return kept::wait("start.kosmos");
}
// One start and so many pictures. Gives back what was wrong.
fn start(name: const u8[:], n: i32, careful: bool, ends: i32) -> i32 {
    var at: u8[>..] = [];
    silent(at); at.clear();
    pictures(n);
    let begun = phone::now();
    let how = play::run("test");
    let took = phone::now() - begun;
    let longest = silent(at);
    failed();
    var why: u8[>..] = []; phone::trouble(why);
    print(name, ": ended with ", how, " after ", took, " s, the ", if kosmos::careful { "careful" } else { "usual" }, " way, ", far::strokes(), " strokes, picture ", rays::world.width, " wide. Longest without a sign of life: ", longest, " s at: ", at, " ", why);
    var wrong: i32 = 0;
    if how != ends || kosmos::careful != careful { print("WRONG: it should end with ", ends, if careful { ", the careful way" } else { ", the usual way" }); wrong += 1; }
    if ends != 2 || how != 2 { return wrong; }
    if far::strokes() != strokes || strokes < 100 { print("WRONG: strokes are missing"); wrong += 1; }
    if told(1) == 0 { print("WRONG: nobody told the shell that there is a picture"); wrong += 1; }
    let bad, sky = kosmos_pc::against_rule(5);
    kosmos_pc::save(name);
    print("  against the exact rule ", bad, " % wrong, sky ", sky, " %");
    if bad > (if careful { 15.0 } else { 3.0 }) { print("WRONG: the picture is not right"); wrong += 1; }       // the careful way is that of 0.2.2: specks where many strokes meet
    return wrong;
}
fn test(kind: i64) -> i32 {
    kosmos::times = 2;
    walk_pc::window();
    remember(true);
    if !make_file() { print("WRONG: no file to begin with"); return 1; }
    var wrong: i32 = 0;
    if kind == 0 {                          // as the owner does it, two times
        wrong += start("start", 60, false, 2); failed(); phone::gpu_close();
        wrong += start("start_again", 60, false, 2); failed(); phone::gpu_close();
    } else if kind == 1 {                   // the chip hangs in the first view: the next start has to go the careful way and work, and the ones after it, too
        stuck(9);
        wrong += start("hangs", 60, false, 1); failed(); phone::gpu_close();
        wrong += start("careful", 160, true, 2); failed(); phone::gpu_close();         // since 0.2.6 long rays wait for the next picture there, so it needs more of them until it is right
        wrong += start("careful_again", 60, true, 2); failed(); phone::gpu_close();
    } else if kind == 2 {                   // a chip that is far too slow: the first picture is small and there soon, and it grows
        kosmos::slow = 0.00003;
        wrong += start("slow", 10, false, 2);
        if rays::world.width > hold::usual_size() / 2 { print("WRONG: the first picture was too large for this chip"); wrong += 1; }
        failed(); phone::gpu_close();
        kosmos::slow = 0;
        wrong += start("not_slow", 60, false, 2); failed(); phone::gpu_close();
    } else if kind == 4 {                   // the chip stops in the middle of the play, once: the app opens it again by itself and goes on with the same kosmos
        lose(30, 0);
        wrong += start("lost_once", 90, false, 2);
        if play::lost != 1 { print("WRONG: it stopped ", play::lost, " times, and not once"); wrong += 1; }
        failed(); phone::gpu_close();
        lose(0, 0);
        wrong += start("after_that", 40, false, 2); failed(); phone::gpu_close();
    } else if kind == 5 {                   // it stops again and again: three times it is opened again, a little farther away each time. Then the next start is the careful one
        lose(12, 12);
        wrong += start("lost_again", 400, false, 1);
        if play::lost != 3 { print("WRONG: it was opened again ", play::lost, " times, and not 3"); wrong += 1; }
        failed(); phone::gpu_close();
        lose(0, 0);
        wrong += start("careful", 40, true, 2); failed(); phone::gpu_close();
    } else if kind == 6 {                   // the chip stops in the first view, once: up to 0.2.6 the app gave up then. Now it goes on by itself, farther out
        kosmos::times = 2;
        lose(-12, 0);
        wrong += start("lost_first", 60, false, 2);
        if play::lost != 1 { print("WRONG: it stopped ", play::lost, " times, and not once"); wrong += 1; }
        failed(); phone::gpu_close();
    } else if kind == 7 {                   // it stops in every first view: opened again two times, then the careful way, and the report of that start says why
        lose(-12, 12);
        wrong += start("lost_first_again", 60, false, 1);
        if play::lost != 2 { print("WRONG: it was opened again ", play::lost, " times, and not 2"); wrong += 1; }
        failed(); phone::gpu_close();
        lose(0, 0);
        wrong += start("careful", 160, true, 2);
        var about: u8[>..] = []; phone::start_about(about);
        print(about);
        if !has(about[..], "Vulkan says -4") || !has(about[..], "opened again 2 times") { print("WRONG: the report does not say why the last start stopped"); wrong += 1; }
        failed(); phone::gpu_close();
    } else {                                // closed too early: once does not count, two times in a row does
        let ways: i32[7] = [0, 0, 1, 1, 0, 0, 0];
        for want, i in ways {
            let version: const u8[:] = if i < 4 { "1" } else { "2" };
            let way = phone::start_begin(version);
            phone::note("first view", "a test");
            print("start ", i, " of version ", version, ": way ", way);
            if way != want { print("WRONG: it should be ", want); wrong += 1; }
            if i == 3 || i == 4 || i == 5 { phone::start_well(); }                // 4: a new version begins the usual way again
        }
    }
    return wrong;
}
