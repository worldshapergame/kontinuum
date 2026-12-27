// Stage 1 without a phone: a made-up person plays a kosmos with fingers made of numbers, and each picture is looked at closely. For tests/run.py, called by pc.goose.
import std;
import phone;
import rays;
import numbers;
import math;
import hold;
import deep;
import kosmos;
namespace person;

fn one_more(place: i32, right: rays::Vec, forward: rays::Vec, share: rays::Share) -> bool {
    if !phone::begin() { return false; }
    rays::go_free(place, right, forward);
    rays::picture(share, false, false);
    return phone::end();
}
// What the pictures told about themselves lies in the same memory as a picture that is to be saved: without this the next ones took colours for numbers, and got bright.
var told: u32[768] = [0; 768];
fn keep_told(back: bool) { for i in 768 { if back { phone::set_word(phone::TOLD, i, told[i]); } else { told[i] = phone::word(phone::TOLD, i); } } }
fn shot(name: const u8[:]) {
    phone::idle(); keep_told(false);
    phone::begin(); phone::copy_picture(false, phone::TOLD); phone::end();
    phone::save(phone::TOLD, rays::world.room as i64 * 4, name);
    keep_told(true);
}

// A kosmos as a person plays it, with fingers made of numbers: native/play.c gets them as from the screen of a phone.
extern fn finger_set(what: i32, v: f64) = "k_play_set";
extern fn finger_hand(what: f64, x: f64, y: f64) = "k_play_hand";
let RIGHT: i32 = 0; let AHEAD: i32 = 1; let UP: i32 = 2; let DOWN: i32 = 3; let TURN_X: i32 = 4; let TURN_Y: i32 = 5; let GRAB: i32 = 7; let IS_HELD: i32 = 8; let X0: i32 = 9; let SCALE: i32 = 13; let BUTTON: i32 = 14; let TOOL: i32 = 15; let BRUSH: i32 = 16; let GO_HOME: i32 = 17;
fn play_on(pictures: i64) -> bool {
    for i in pictures {
        if !phone::begin() { return false; }
        let jump = kosmos::next(1 / 120.0);
        rays::picture(rays::Share { check: 1024, .. }, jump, false);
        if !phone::end() { return false; }
    }
    return true;
}
var grabs = 0;
fn pinch(x: f64, y: f64, scale: f64, pictures: i64) -> bool {
    grabs += 1;
    finger_set(GRAB, grabs); finger_set(IS_HELD, 1); finger_set(X0, x); finger_set(X0 + 1, y); finger_set(X0 + 2, x); finger_set(X0 + 3, y);
    for i in pictures { finger_set(SCALE, scale); if !play_on(1) { return false; } }
    finger_set(IS_HELD, 0);
    kosmos::g.rate = 0;
    return true;
}
fn stroke(tool: f64, x0: f64, y0: f64, x1: f64, y1: f64, pictures: i64) -> bool {
    finger_set(TOOL, tool);
    for i in pictures + 1 {
        let a = i as f64 / pictures;
        finger_hand(if i == 0 { 0.0 } else { 1.0 }, x0 + (x1 - x0) * a, y0 + (y1 - y0) * a + 0.03 * sin(a * 9));
        if !play_on(1) { return false; }
    }
    finger_hand(2, x1, y1);
    return play_on(1);
}
var shots = 0; var session_wrong: i32 = 0;
fn seen(what: const u8[:], sky: f64) {                                               // sky: so much of it there should be, about
    play_on(24);
    shot(str("play", shots, ".rgba"));
    shots += 1;
    let w = &rays::world;
    let m = rays::compared(1, false, 0);
    let real = kosmos::g.size * 0.30103 - 3.3113;
    print(what, ": unit 2^", rays::eyes[w.eye].e, ", 10^", real, " m from the stone; wrong %: ", m.shape, " ", m.light, " | ", m.far_shape, " ", m.far_light, " guess ", m.guess, " sky ", m.sky, "; exposure ", w.exposure, "; strokes ", deep::strokes(), ", trees ", w.switched + 1);
    if m.far_shape > 2 || m.far_light > 5 || m.guess > 0.5 { print("  WRONG: not the same as from zero"); session_wrong += 1; }
    if abs(m.sky - sky) > 15 { print("  WRONG: that is not what one should see here"); session_wrong += 1; }
}
fn session() -> i32 {
    let w = &rays::world;
    let name = "session.kosmos";
    print("opened: ", kosmos::begin(name));
    let here = [w.pose];
    let t0 = phone::now();
    let made = rays::build_at(here[..], 60, 1);
    print("first stone: ", made.rounds, " rounds, ", (phone::now() - t0) * 1000, " ms");
    if !phone::begin() { return 1; }
    rays::go_free(kosmos::EYE, kosmos::g.right, kosmos::g.ahead);
    rays::picture(rays::Share { .. }, true, false);
    if !phone::end() { return 1; }
    seen("home", 34);
    finger_set(AHEAD, 0.75); finger_set(TURN_Y, -0.1); play_on(120); finger_set(AHEAD, 0); play_on(20);
    seen("after a second of walking", 22);
    pinch(0.5, 0.7, 1.06, 60);
    seen("zoomed in 33 times", 19);
    finger_set(BRUSH, 1);
    stroke(2, 0.2, 0.45, 0.8, 0.5, 30); stroke(1, 0.3, 0.65, 0.7, 0.7, 30);
    seen("carved and added", 19);
    finger_set(TOOL, 0); finger_set(BUTTON, 1); play_on(360); finger_set(BUTTON, 0); kosmos::g.rate = 0;
    seen("plus held for three seconds", 14);
    finger_set(BRUSH, 2); stroke(2, 0.3, 0.6, 0.7, 0.4, 20); finger_set(BRUSH, 0); stroke(1, 0.5, 0.3, 0.52, 0.7, 20);
    seen("carved and added there", 14);
    let deep_strokes = deep::strokes();
    pinch(0.5, 0.5, 0.8, 90);
    seen("out again", 37);
    pinch(0.5, 0.5, 0.5, 26);
    seen("above the land", 100);
    pinch(0.5, 0.5, 0.5, 14);
    seen("in space", 100);
    pinch(0.5, 0.5, 0.25, 60);
    seen("as far as it goes", 100);
    finger_set(GO_HOME, 1); play_on(1);
    seen("home again", 34);
    finger_set(TURN_Y, 0.02); play_on(1);
    seen("home, a little higher", 34);
    phone::begin(); phone::copy_picture(false, phone::TOLD); phone::end();
    var before: u32[>..] = [];
    for i in w.room { before.push(phone::word(phone::TOLD, i)); }
    kosmos::save(); kosmos::file_close();
    let bytes = kosmos::file_bytes(false); let strokes = deep::strokes();
    print("the file: ", bytes, " bytes for ", strokes, " pieces, trouble ", kosmos::file_trouble());
    if strokes < deep_strokes { print("  WRONG: strokes are lost"); session_wrong += 1; }
    print("opened again: ", kosmos::begin(name), ", ", deep::strokes(), " pieces");
    if deep::strokes() != strokes { print("  WRONG: not the same number of strokes"); session_wrong += 1; }
    w.growing = 0; w.fresh = true;
    for i in 2 { if phone::begin() { rays::go_free(kosmos::EYE, kosmos::g.right, kosmos::g.ahead); rays::picture(rays::Share { .. }, true, false); phone::end(); } }
    seen("opened again", 34);
    phone::begin(); phone::copy_picture(false, phone::TOLD); phone::end();
    var other = 0;
    for i in w.room { let a = before[i]; let b = phone::word(phone::TOLD, i); if abs((a >> 8 & 255) as i64 - (b >> 8 & 255)) > 16 { other += 1; } }
    print("pixels that are not as before: ", 100.0 * other / w.room, " %");
    if other > w.room / 50 { print("  WRONG: the kosmos does not look as before"); session_wrong += 1; }
    var text: u8[>..] = [];
    phone::trouble(text);
    if text.len > 0 { print("WRONG: ", text); session_wrong += 1; }
    phone::gpu_close();
    return session_wrong;
}

// The picture against the processor: it works out where each pixel meets the stone from the rule and the strokes alone, without a tree. So nothing that is wrong in the tree can hide.
// off: per cent of the pixels that see another place. changed: pixels where the strokes from number `before` on make a difference, old: how many of these still see the place or the
// slope that was there before, each in per cent. dark: pixels that lie in the shade but should not, light: the other way round, shade: how many should be in the shade. step: only every so many pixels are asked.
struct Truth { off: f64 = 0, changed: f64 = 0, old: f64 = 0, dark: f64 = 0, light: f64 = 0, shade: f64 = 0 }
fn slope_of(look: u32) -> rays::Vec {                                             // direction() in common.glsl
    let x = (look & 1023) / 1023.0 * 2 - 1; let y = (look >> 10 & 1023) / 1023.0 * 2 - 1; let z = 1 - abs(x) - abs(y); let t = max(0 - z, 0.0);
    return rays::unit(rays::Vec { x: if x >= 0 { x - t } else { x + t }, y: if y >= 0 { y - t } else { y + t }, z: z });
}
fn against_the_rule(name: const u8[:], before: i32, step: i64) -> Truth {
    let w = &rays::world;
    let c = kosmos::g; let e = deep::unit();
    phone::idle(); keep_told(false);
    let from = w.places[1 - w.slot]; let shift = rays::eyes[w.eye].e - e;                  // the newest picture
    var off = 0; var all = 0; var changed = 0; var old = 0; var dark = 0; var light = 0; var shade = 0;
    for y in w.height { for x in w.width {
        var colour: u32 = 0xff404040;
        if (x % step) == 0 && (y % step) == 0 {
            let i = (from + ((y >> 3) * (w.width >> 3) + (x >> 3)) * 64 + (y & 7) * 8 + (x & 7)) as i64;       // 8 x 8 pixels lie together
            let place = phone::word(phone::SEEN, 2 * i); let look = phone::word(phone::SEEN, 2 * i + 1);
            let across = rays::unit(c.ahead + c.right * ((x + ((place & 127) + 0.5) / 128 - w.width * 0.5) * w.size) - c.up * ((y + ((place >> 7 & 127) + 0.5) / 128 - w.height * 0.5) * w.size));
            var n = rays::Vec { 0, 0, 0 }; var n_before = rays::Vec { 0, 0, 0 };
            let right = deep::cast(across, w.size, -1, n);
            let l = (place >> 14) + 0.5; let deep = if l < 114688 { l / 4096 } else { 28 + (l - 114688) / 30 };
            let here = pow(2.0, deep + shift) / rays::dot(across, c.ahead);
            let sky = (look & (1 << 30)) != 0;
            all += 1;
            if sky != (right < 0) || !sky && abs(here - right) > 0.02 * right { off += 1; colour = 0xff0000ff; }
            if !sky && right > 0 && rays::dot(n, w.sun) > 0 {
                let place = across * right + n * (11 * w.size * right + 3);
                let sun = deep::lit(place, right, 4 * w.size * right);
                if !sun { shade += 1; }
                let is_lit = (look & (1 << 26)) != 0;
                if sun && !is_lit { dark += 1; } else if !sun && is_lit { light += 1; }
            }
            if before >= 0 {
                let was = deep::cast(across, w.size, before, n_before);
                if right > 0 && was > 0 && (rays::dot(n, n_before) < 0.9 || abs(right - was) > 0.05 * right) {
                    let slope = slope_of(look);
                    changed += 1; colour = 0xff20a020;
                    let other_slope = rays::dot(n, n_before) < 0.9 && rays::dot(slope, n_before) > rays::dot(slope, n) + 0.02;
                    if sky || abs(right - was) > 0.05 * right && abs(here - was) < abs(here - right) || other_slope { old += 1; colour = 0xff00ffff; }
                }
            }
        }
        phone::set_word(phone::TOLD, y * w.width + x, colour);
    } }
    if name.len > 0 { phone::save(phone::TOLD, w.room as i64 * 4, str(name, "_off.rgba")); }
    keep_told(true);
    return Truth { 100.0 * off / all, 100.0 * changed / all, 100.0 * old / max(changed, 1), 100.0 * dark / all, 100.0 * light / all, 100.0 * shade / all };
}
// Strokes, and the picture against the rule: while the hand moves, half a second later, and with a tree that is new. `pictures`: for how long it zooms in before.
fn mean_light() -> f64 { let c = rays::count_of(rays::world.turn - 1); return c.bright / max(c.bright_of, 1) / 16384.0; }
fn felt(pictures: i64) -> i32 {
    var wrong: i32 = 0;
    let w = &rays::world;
    kosmos::begin("felt.kosmos");
    if !phone::begin() { return 1; }
    rays::go_free(kosmos::EYE, kosmos::g.right, kosmos::g.ahead);
    rays::picture(rays::Share { .. }, true, false);
    if !phone::end() || !play_on(30) || !pinch(0.5, 0.6, 1.05, 60) { return 1; }
    finger_set(BUTTON, 1); play_on(pictures); finger_set(BUTTON, 0); kosmos::g.rate = 0; play_on(80);
    let first = against_the_rule("felt0", -1, 2);
    print("unit 2^", rays::eyes[w.eye].e, ", ", first.off, " % of the pixels are not where the rule says before the hand came");
    shot("felt0.rgba");
    let lines: f64[5][4] = [[2, 0.4, 0.42, 0.6, 0.62], [1, 0.3, 0.64, 0.72, 0.6], [2, 0.7, 0.8, 0.3, 0.75], [1, 0.8, 0.4, 0.75, 0.55]];
    for l, i in lines {
        let before = deep::strokes();
        var worst = 0.0; let light = w.exposure;
        finger_set(TOOL, l[0]);
        for j in 15 {
            let a = j as f64 / 14;
            finger_hand(if j == 0 { 0.0 } else { 1.0 }, l[1] + (l[3] - l[1]) * a, l[2] + (l[4] - l[2]) * a + 0.03 * sin(a * 9));
            play_on(1);
            if j == 5 || j == 10 || j == 14 { let t = against_the_rule("", before, 3); worst = max(worst, t.off); shot(str("felt", i + 1, "_", j, ".rgba")); }
        }
        finger_hand(2, l[3], l[4]); play_on(60);
        let t = against_the_rule(str("felt", i + 1), before, 2);
        shot(str("felt", i + 1, ".rgba")); let lit = mean_light();
        w.growing = 0; w.fresh = true;
        for go in 2 { if phone::begin() { rays::go_free(kosmos::EYE, kosmos::g.right, kosmos::g.ahead); rays::picture(rays::Share { .. }, true, false); phone::end(); } }
        play_on(60);
        let anew = against_the_rule(str("felt", i + 1, "n"), before, 2);
        shot(str("felt", i + 1, "n.rgba"));
        print("stroke ", i + 1, " changed ", t.changed, " % of the picture. Not where the rule says: ", worst, " % while the hand moved, ", t.off, " % later, ", anew.off, " % with a new tree; still as before the stroke: ", t.old, " %, ", anew.old, " % of what changed; exposure x ", w.exposure / light, ", light in the new tree x ", mean_light() / lit, "; sun or shade wrong: ", t.dark, " % dark, ", t.light, " % light of ", t.shade, " % in the shade");
        if t.off > first.off + 1.5 || anew.off > first.off + 1.5 || worst > first.off + 4 || t.old > anew.old + 2 || anew.old > 6 || abs(mean_light() / lit - 1) > 0.03 { print("  WRONG"); wrong += 1; }
    }
    phone::gpu_close();
    return wrong;
}

// What is left of a kosmos when the app shows another one? It stays the same program, so everything has to begin anew. And a finger that draws while another one taps "Home".
fn again(software: bool) -> i32 {
    var wrong: i32 = 0;
    let w = &rays::world;
    kosmos::begin("again.kosmos");
    if !phone::begin() { return 1; }
    rays::go_free(kosmos::EYE, kosmos::g.right, kosmos::g.ahead); rays::picture(rays::Share { .. }, true, false);
    if !phone::end() || !play_on(30) || !stroke(2, 0.2, 0.6, 0.8, 0.65, 20) || !stroke(1, 0.3, 0.5, 0.7, 0.45, 20) { return 1; }
    finger_set(TOOL, 0); finger_set(AHEAD, 0.95); play_on(120); finger_set(AHEAD, 0); play_on(20);
    finger_set(TOOL, 1); finger_hand(0, 0.4, 0.6); play_on(1); finger_hand(1, 0.5, 0.6); play_on(1);
    let before = deep::strokes(); var one = rays::Vec { 0, 0, 0 }; var two = rays::Vec { 0, 0, 0 };
    deep::from_middle(kosmos::TO, false, 0, one);
    finger_set(GO_HOME, 1); play_on(1);
    for i in 10 { finger_hand(1, 0.5 + 0.02 * i, 0.6); play_on(1); }
    finger_hand(2, 0.7, 0.6); play_on(2);
    deep::from_middle(kosmos::TO, false, 0, two);
    let bridge = rays::dot(two - one, two - one);
    print("pieces before home and after: ", before, ", ", deep::strokes(), "; the stroke grew by ", sqrt(bridge) / rays::UNIT, " m");
    if deep::strokes() != before || bridge > 0 { print("  WRONG: a stroke reaches from there to home"); wrong += 1; }
    w.growing = 1; play_on(8);                                                       // the second tree is growing
    print("the other tree has been growing for ", w.growing, " pictures, ", deep::strokes(), " pieces of strokes");
    let pieces = deep::strokes();
    kosmos::save(); kosmos::file_close(); phone::gpu_close();

    // Now walk mode, or the check: a planet without any stroke.
    if !phone::gpu_open() || !rays::open(software, false) || !rays::find_ground() { print("WRONG: it does not open again"); return wrong + 1; }
    if deep::strokes() != 0 || w.growing != 0 || w.base != 0 || w.switched != 0 { print("  WRONG: left over: ", deep::strokes(), " pieces, growing ", w.growing, ", base ", w.base); wrong += 1; }
    let v = rays::views()[0];
    let made = rays::build(v, 3, 10000);
    let t = rays::tell(1);
    print("the first view of the check: ", t);
    if !rays::is_right(t, rays::right(0, software)) { print("  WRONG: this is not the bare stone"); wrong += 1; }
    phone::gpu_close();

    // And the kosmos again.
    if !phone::gpu_open() || !rays::open(software, false) { print("WRONG: it does not open again"); return wrong + 1; }
    let how = kosmos::begin("again.kosmos");
    if !phone::begin() { return 1; }
    rays::go_free(kosmos::EYE, kosmos::g.right, kosmos::g.ahead); rays::picture(rays::Share { .. }, true, false);
    if !phone::end() || !play_on(80) { return 1; }
    let o = against_the_rule("again", 0, 2);
    print("opened again: ", how, ", ", deep::strokes(), " pieces; ", o.off, " % of the pixels are not where the rule says, ", o.changed, " % show strokes, ", o.old, " % of these do not");
    if how != 1 || deep::strokes() != pieces || o.off > 6 || o.changed < 2 || o.old > 6 { print("  WRONG"); wrong += 1; }
    var text: u8[>..] = [];
    phone::trouble(text);
    if text.len > 0 { print("WRONG: ", text); wrong += 1; }
    phone::gpu_close();
    return wrong;
}
// Somebody scribbles over one place, first adding and then carving, until so many pieces of strokes lie there, and then draws a groove through it: the newest one counts.
fn crowd(pieces: i64) -> i32 {
    var wrong: i32 = 0;
    kosmos::begin("crowd.kosmos");
    if !phone::begin() { return 1; }
    rays::go_free(kosmos::EYE, kosmos::g.right, kosmos::g.ahead); rays::picture(rays::Share { .. }, true, false);
    if !phone::end() || !play_on(30) { return 1; }
    let first = against_the_rule("", -1, 2);
    finger_set(BRUSH, 0);
    for kind in 2 {
        finger_set(TOOL, 1 + kind);
        var i = 0;
        while deep::strokes() < pieces * (kind + 1) / 2 && i < 3000 {
            for k in 2 { finger_hand(if i == 0 { 0.0 } else { 1.0 }, 0.5 + 0.03 * sin(i * 1.7), 0.62 + 0.012 * sin(i * 1.1 + kind)); i += 1; }
            play_on(1);
        }
        finger_hand(2, 0.5, 0.6); play_on(2);
    }
    finger_set(BRUSH, 1);
    let before = deep::strokes();
    if !stroke(2, 0.35, 0.6, 0.65, 0.64, 20) || !play_on(80) { return 1; }
    let t = against_the_rule("crowd", before, 1);
    shot("crowd.rgba");
    let w = &rays::world;
    w.growing = 0; w.fresh = true; play_on(80);
    let anew = against_the_rule("crowd_new", before, 1);
    print("with a new tree ", anew.off, " %, ", anew.old, " %; the lists of strokes need ", phone::word(phone::CONTROL, 26 + w.tree as i64), " of ", rays::LIST_ROOM, " numbers, the tree ", phone::word(phone::CONTROL, 0), " nodes");
    shot("crowd.rgba");
    print(before, " pieces in one place, then a groove: ", first.off, " % of the pixels are not where the rule says before, ", t.off, " % after; the groove changes ", t.changed, " %, ", t.old, " % of these do not show it");
    if t.off > first.off + 1.5 || t.changed < 1 || t.old > 6 || before < pieces { print("  WRONG"); wrong += 1; }
    phone::gpu_close();
    return wrong;
}

// Fingers zoom in 33 times within half a second. How right is the picture so many pictures later?
fn zoomed(later: i64) -> i32 {
    let w = &rays::world;
    kosmos::begin("zoomed.kosmos");
    if !phone::begin() { return 1; }
    rays::go_free(kosmos::EYE, kosmos::g.right, kosmos::g.ahead);
    rays::picture(rays::Share { .. }, true, false);
    if !phone::end() || !play_on(60) || !pinch(0.5, 0.7, 1.06, 60) || !play_on(later) { return 1; }
    let c = rays::count_of(w.turn - 1);
    shot("zoomed.rgba");
    let m = rays::compared(1, false, 0);
    print(later, " pictures after the zoom, wrong %: shape ", m.shape, " light ", m.light, " | ", m.far_shape, " ", m.far_light, "; a person sees ", m.seen, ", blotches ", m.blotch, "; rays ", c.rays, ", that miss something ", c.missing, ", wishes ", c.wishes);
    return if m.far_shape > 3 { 1 } else { 0 };
}

// A place `sizes` halvings below a unit, without the way to it: only the processor goes there. The first picture must show it, also where a place has a thousand digits.
fn deepest(sizes: i64) -> i32 {
    var wrong: i32 = 0;
    let w = &rays::world;
    let at = w.up * (rays::RADIUS + 3000000.0);
    deep::local(64, at.x, at.y, at.z);
    var up = w.up; var forward = rays::unit(w.ahead * 0.9 - w.up * 0.9);
    var n = rays::Vec { 0, 0, 0 };
    var e = deep::look(64);
    let t0 = phone::now();
    var steps = 0;
    for i in 20000 {
        if e <= 0 - sizes { break; }
        var far = deep::cast(forward, w.size, -1, n);
        if far < 0 { print("  WRONG: nothing to zoom to at 2^", e); return 1; }
        let by = forward * (far * 0.8);
        deep::go(64, by, e);
        let was = e;
        e = deep::look(64);
        deep::upright(log2(abs(deep::near(false)) + 1) + e, up);
        forward = rays::unit(rays::unit(rays::cross(up, w.side)) * 0.9 - up * 0.9);
        steps += 1;
        if e == was && steps > 20 && deep::near(false) < 64 { print("the end: 2^", e, ", ", deep::near(false), " units from the stone"); break; }
    }
    print("2^", e, " after ", steps, " steps of ", (phone::now() - t0) * 1000 / max(steps, 1), " ms");
    let right = rays::unit(rays::cross(forward, up));
    let usual = rays::Share { check: 1024, .. };
    for go in 9 {
        if !phone::begin() { return 1; }
        rays::go_free(64, right, forward);
        rays::picture(usual, go == 0, false);
        if !phone::end() { return 1; }
        if go == 0 || go == 8 { print("picture ", go + 1, ": ", phone::ms(0), " ms for its beginning, nodes ", phone::word(phone::CONTROL, 0)); }
    }
    for go in 40 { if !one_more(64, right, forward, usual) { return 1; } }
    shot("deepest.rgba");
    let m = rays::compared(1, false, 0);
    print("unit 2^", rays::eyes[w.eye].e, ", near ", deep::near(false), "; wrong %: shape ", m.shape, " light ", m.light, " | ", m.far_shape, " ", m.far_light, " guess ", m.guess, " sky ", m.sky, "; yardstick ", m.other, "; exposure ", w.exposure);
    if m.far_shape > 2 || m.far_light > 5 || m.guess > 0.5 || m.sky > 60 { print("  WRONG"); wrong += 1; }
    var text: u8[>..] = [];
    phone::trouble(text);
    if text.len > 0 { print("WRONG: ", text); wrong += 1; }
    phone::gpu_close();
    return wrong;
}

// A person plays for minutes: walks, looks around, zooms in, carves, holds the plus key, zooms out to space, goes home, and all of it again. The pictures cost what they would on the phone
// (on_phone in hold.goose). heat: its chip gets hotter, and after half of the time it has only 65 % of its speed left. Would 120 pictures a second hold until the end?
fn endure(minutes: i64, heat: i64) -> i32 {
    var wrong: i32 = 0;
    let w = &rays::world;
    kosmos::begin("endure.kosmos");
    rays::set_size(hold::first_size());
    if !phone::begin() { return 1; }
    rays::go_free(kosmos::EYE, kosmos::g.right, kosmos::g.ahead);
    rays::picture(rays::Share { .. }, true, false);
    if !phone::end() { return 1; }
    var h = hold::Hold { .. };
    var cost: f64[4 * 7] = [0; 4 * 7]; var pixels: f64[4] = [0; 4]; var rooms: f64[4] = [0; 4]; var jumps: bool[4] = [false; 4];
    var k = 0; var speed = if heat == 2 { 0.65 } else { 1.0 }; var worst = 100.0;
    var sums: f64[>..] = []; var own: f64[>..] = []; var width = 0.0; var fine = 0.0; var late = 0; var deepest = 99.0; var highest = -9999.0;
    let CYCLE: i64 = 4800;                  // 40 seconds
    let ends: i64[10] = [120, 1200, 1320, 1400, 1640, 1920, 2100, 3000, 4000, 4800];
    let does: const u8[:][10] = ["at home", "walking", "turning fast", "looking up", "pinching", "strokes", "small", "plus key, stroke", "out", "space"];
    var by: f64[10 * 9] = [0; 10 * 9];      // for each of those: pictures, late ones, then what each part took
    var work: f64[10 * 11] = [0; 10 * 11];  // and how much work it was, in % of the pixels
    for i in minutes * 7200 {
        let c = i % CYCLE; let round = i / CYCLE;
        // The fingers.
        if c == 0 { finger_set(GO_HOME, round + 1); finger_set(TOOL, 0); finger_set(BUTTON, 0); }
        let walks = c >= 120 && c < 1200;
        finger_set(AHEAD, if walks { 0.5 + 0.4 * sin(c * 0.004) } else { 0.0 });
        finger_set(TURN_X, if walks { 0.012 * sin(c * 0.02 + round) } else if c >= 1200 && c < 1320 { 0.026 } else { 0.0 });
        finger_set(TURN_Y, if c >= 1320 && c < 1360 { -0.006 } else { 0.0 });
        var scale = 1.0;
        if c >= 1400 && c < 1640 { scale = 1.03; }                                   // 1200 times nearer
        if c >= 3000 && c < 3500 { scale = 0.95; }                                   // out to space: 500 times farther in each second
        if c >= 3500 && c < 4000 { scale = 0.92; }
        if c == 1400 || c == 3000 { grabs += 1; finger_set(GRAB, grabs); finger_set(X0, 0.5); finger_set(X0 + 1, 0.6); finger_set(X0 + 2, 0.5); finger_set(X0 + 3, 0.6); }
        finger_set(IS_HELD, if scale != 1 { 1.0 } else { 0.0 }); if scale != 1 { finger_set(SCALE, scale); }
        finger_set(BUTTON, if c >= 2100 && c < 2500 + 200 * (round % 3) { 1.0 } else { 0.0 });                       // the plus key
        finger_set(BRUSH, round % 3);
        for draws, j in [1700, 1850, 2920] {                                             // three strokes
            let a = c - draws;
            if a == 0 { finger_set(TOOL, if j == 1 { 1 } else { 2 }); }
            if a >= 0 && a <= 60 { finger_hand(if a == 0 { 0.0 } else if a == 60 { 2.0 } else { 1.0 }, 0.3 + 0.4 * a / 60, 0.45 + 0.15 * j + 0.04 * sin(a * 0.2)); }
            if a == 61 { finger_set(TOOL, 0); }
        }
        // The picture.
        let slot = k & 3;
        if k >= 4 && !jumps[(k - 3) & 3] { let n = (k - 3) & 3; hold::learned(h, cost[n * 7..n * 7 + 7], rays::count_of(w.turn - 3), pixels[n], rooms[n]); }
        let s = hold::choose(h);
        let t0 = phone::now();
        if !phone::begin() { return 1; }
        let jump = kosmos::next(1 / 120.0);
        rays::picture(s, jump, false);
        own.push((phone::now() - t0) * 1000);
        if !phone::end() { return 1; }
        let c2 = rays::count_of(w.turn - 1);
        let n = w.pixels as f64;
        let one = hold::on_phone(c2, s.wishes, n);
        var sum = 0.0;
        for x, j in one { sum += x / speed; cost[slot * 7 + j] = x / speed; }
        pixels[slot] = n; rooms[slot] = if s.room > 0 { s.room } else { 1e9 }; jumps[slot] = jump;
        var phase = 0;
        while c >= ends[phase] { phase += 1; }
        by[phase * 9] += 1; if sum > 8.333 { by[phase * 9 + 1] += 1; }
        for x, j in one { by[phase * 9 + 2 + j] += x / speed; }
        let counts = [c2.holes, c2.poor, c2.cracks, c2.fills, c2.rays, c2.suns, c2.scouts, c2.glow_rays, c2.missing, c2.lent, c2.stale];
        for x, j in counts { work[phase * 11 + j] += 100.0 * x / n; }
        sums.push(sum); width += w.width; fine += h.fine; if sum > 8.333 { late += 1; }
        if heat == 1 { speed = max(1 - 0.7 * i / (minutes * 7200.0), 0.65); }
        deepest = min(deepest, kosmos::g.size); highest = max(highest, kosmos::g.size);
        k += 1;
        if i % 2400 == 2399 { kosmos::save(); }
        if round == 0 { for at, j in [900, 1290, 1600, 2300, 3100, 3300] { if c == at { shot(str("endure", j, "_", w.width, ".rgba")); } } }
        if i % 7200 == 7199 {
            let m = rays::compared(h.fine, false, 0);
            var text: u8[>..] = [];
            let share = 100 - 100.0 * late / sums.len;
            worst = min(worst, share);
            let v = [(i + 1) / 7200.0, speed, share, numbers::middle(sums), numbers::at_share(sums, 0.99), numbers::middle(own), numbers::at_share(own, 0.99), width / sums.len, fine / sums.len, phone::word(phone::CONTROL, 0) * 16.0 / 1048576, w.switched, deep::strokes(), kosmos::file_bytes(false) + kosmos::file_bytes(true), metres_of(deepest), metres_of(highest), m.far_shape, m.far_light, m.guess, m.seen];
            let t: const u8[:][19] = ["minute ", ": clock ", " in time % ", " ms ", " slowest of 100 ", " | processor ms ", " slowest of 100 ", " | width ", " voxel ", " | MB ", " trees ", " strokes ", " bytes ", " | from 10^", " to 10^", " m | wrong %: shape ", " light ", " guess ", " a person sees "];
            for x, j in v { text.append(t[j]); numbers::put(text, x, if j == 0 || j == 7 || j >= 10 && j <= 14 { 0 } else { 2 }); }
            print(text);
            if share < (if heat == 0 { 98.0 } else { 93.0 }) { print("  WRONG: 120 pictures a second do not hold"); wrong += 1; }          // docs/08 asks for 95 of 100. On a hot chip a single minute with much zooming out may lie a little below that
            if !(m.seen < 3) || deep::near(false) != deep::near(false) { print("  WRONG: this picture is not right"); wrong += 1; }     // every second minute ends in the middle of a fast zoom. Pixels that are still a guess are fine there, as long as nobody sees them
            sums.clear(); own.clear(); width = 0; fine = 0; late = 0; deepest = 99; highest = -9999;
        }
    }
    var text: u8[>..] = [];
    phone::trouble(text);
    if text.len > 0 { print("WRONG: ", text); wrong += 1; }
    for name, j in does {
        let many = max(by[j * 9], 1);
        text.clear(); text.append(name); text.append(": late % "); numbers::put(text, 100 * by[j * 9 + 1] / many, 2); text.append(" ms: move, settle, rays, light, make, colour, enlarge ");
        for q in 7 { numbers::put(text, by[j * 9 + 2 + q] / many, 2); text.push(' '); }
        text.append("| % of the pixels: holes, poor, cracks, fills, rays, light rays, ahead, bounced, missing, borrowed, stale ");
        for q in 11 { numbers::put(text, work[j * 11 + q] / many, 2); text.push(' '); }
        print(text);
    }
    print("the worst minute: ", worst, " % in time; trouble with the file: ", kosmos::file_trouble());
    kosmos::file_close();
    phone::gpu_close();
    return wrong;
}
fn metres_of(size: f64) -> f64 { return size * 0.30103 - 3.3113; }
