// Without a phone: the same tests on a computer, without a window. For tests/run.py; its speed says nothing about a phone.
import std;
import phone;
import rays;
import numbers;
import math;
import hold;
import steer;

// Gives back how many things were wrong. `only`: 0 to 3 one view, 4 to 7 a pretend phone, 8 to 10 the memory, 11 and 12 the zoom, 13 the hand and the file, 14 a long flight, 15 down into what the hand carved, from 100 on a replay (all below), -1 all views.
// `fine`: the largest voxel, in pixels.
export fn pc_check(software: bool, only: i32, fine: f64) -> i32 {
    var text: u8[>..] = [];
    if !phone::gpu_open() || !rays::open(software, true) || !rays::find_ground() { phone::trouble(text); print(text); return 1; }
    phone::gpu_about(text);
    print(text);
    print("the ground is ", rays::world.ground / rays::UNIT, " m above the smooth ball");
    var wrong: i32 = 0;
    let all = rays::views();
    if only >= 100 { return replay(only / 100 - 1, (only % 100) / 10.0, fine); }
    if only == 13 { return hand_and_file(fine); }
    if only == 15 { return dive(fine); }
    if only == 14 { return endure(fine); }
    if only == 11 || only == 12 { return zoom_through(only == 11, fine); }
    if only >= 8 { return fits(only - 8); }
    if only >= 4 { return pretend(only - 4); }
    for v, i in all {
        if only >= 0 && only != i { continue; }
        let made = rays::build(v, 3, 10000);
        print(v.name, ": ", made);
        if made.full { print("  WRONG: the memory for nodes is too small"); wrong += 1; }
        {
            let t = rays::tell(v);
            print("  from zero: ", t);
            if !rays::is_right(t, rays::right(i, software)) { print("  WRONG: this is not the stone. Right is: ", rays::right(i, software)); wrong += 1; }
        }
        {                                     // as the app does it
            let new = rays::try_new(v, 0);
            let m = rays::compared(1, false, 0);
            print("  as in the app: rays ", new.rays, " %, light ", new.suns, " %; wrong: shape ", m.far_shape, " light ", m.far_light, " not seen ", m.guess);
            if m.far_shape > 2 || m.far_light > 5 || m.guess > 0.5 || m.other > 0.5 { print("  WRONG PICTURE of the new way"); wrong += 1; }
        }
        rays::go_to(rays::pose_of(v, 0));
        if phone::begin() { rays::picture(rays::Share { .. }, true, false); phone::end(); }
        for pass in 2 {                       // the first time the land is new, too
            rays::forget();
            var c = rays::Count { .. };
            let many = if software { 60 } else { 16 };
            for k in many {
                rays::go_to(rays::pose_of(v, 1.0 + (if pass == 0 { k } else { many - 1 - k })));
                if phone::begin() { rays::picture(rays::Share { check: 1024, fine: fine, .. }, false, true); phone::end(); }
                c.add(rays::count_of(rays::world.turn - 1));
            }
            let n = rays::world.pixels * many / 100.0;
            text.clear();
            let list = [c.rays / n, c.suns / n, c.holes / n, c.poor / n, c.cracks / n, c.checks / n];
            let names: const u8[:][6] = ["  rays ", " light ", " holes ", " poor ", " cracks ", " checks "];
            for x, j in list { text.append(names[j]); numbers::put(text, x, 2); }
            text.append(str(" %; nodes ", c.wishes / many, "\n    reads for each pixel: rays "));
            let r = phone::word(phone::TOLD, 2) as f64; let q = phone::word(phone::TOLD, 6) as f64;
            numbers::put(text, phone::word(phone::TOLD, 1) / n / 100, 2); text.append(" thick "); numbers::put(text, phone::word(phone::TOLD, 9) / n / 100, 2); text.append(" light "); numbers::put(text, phone::word(phone::TOLD, 5) / n / 100, 2);
            text.append("; for each ray "); numbers::put(text, phone::word(phone::TOLD, 1) / r, 1); text.append(", from zero "); numbers::put(text, 100 * phone::word(phone::TOLD, 3) / r, 1);
            text.append(" %, light "); numbers::put(text, phone::word(phone::TOLD, 5) / q, 1); text.append("\n    wrong %: ");
            if pass == 1 && phone::begin() {   // the last moving picture, to look at
                phone::copy_picture(false, phone::TOLD);
                phone::end();
                phone::save(phone::TOLD, rays::world.room as i64 * 4, str("view", i, ".rgba"));
            }
            let m = rays::compared(fine, false, 0);
            let ml = [m.shape, m.light, m.far_shape, m.far_light, m.grey, m.guess, m.sky, m.later, m.other];
            let mn: const u8[:][9] = ["shape ", " light ", " | not near either: shape ", " light ", " | grey ", " guess ", " sky ", " later ", " yardstick itself "];
            for x, j in ml { text.append(mn[j]); numbers::put(text, x, 2); }
            print(text);
            if m.guess > 0 || m.other > 0.5 || (pass == 1 && (m.far_shape > 1 || m.far_light > 2)) { print("  WRONG: this moving picture is not right"); wrong += 1; }
        }
    }
    text.clear();
    phone::trouble(text);
    if text.len > 0 { print("WRONG: ", text); wrong += 1; }
    phone::gpu_close();
    return wrong;
}

// The newest picture against native/far.cpp, which finds the stone without a graphics chip and with exact numbers: 64 pixels. Gives back how many differ by more than 3 % from
// everything that the exact numbers see in that pixel and beside it, and where one of them sees sky and the other does not. For 16 of them also: does the sun shine there? An exact eye
// stands at that place, 8 pixels off the ground, and looks. `wide`: pixels of the largest voxel.
let DEBUG = false;
struct Truth { asked: i64, far_off: i64, sky: i64, worst: f64, light: i64 }
fn truth(wide: f64) -> Truth {
    var out = Truth { 0, 0, 0, 0, 0 };
    let w = &rays::world;
    rays::forget();
    if !phone::begin() { return out; }
    var p = rays::push(w.eye, w.eye);
    p.flags = 1; p.at_now = w.places[1 - w.slot];
    phone::run(w.pipes.peek, p, 1, 1);
    if !phone::end() { return out; }
    let unit = log2(rays::float_of(phone::word(phone::TOLD, 31))) + w.aim.finest;
    for i in 64 {
        let x = ((i & 7) * 2 + 1) * w.width / 16; let y = ((i >> 3) * 2 + 1) * w.height / 16;
        let empty = (phone::word(phone::TOLD, 33 + 2 * i) & (1 << 30)) != 0;
        out.asked += 1;
        var low = 1e300; var high = -1e300; var any = false; var none = false;
        for k in 5 {                                                              // the pixel itself, then the four beside it
            let sx = (x + 0.5 + (if k == 1 { wide } else if k == 2 { -wide } else { 0.0 }) - w.width * 0.5) * w.size; let sy = (w.height * 0.5 - y - 0.5 + (if k == 3 { wide } else if k == 4 { -wide } else { 0.0 })) * w.size;
            steer::touch(w.eye as! i32, steer::ray_to(sx, sy));
            if steer::spot.hit != 0 {
                let deep = log2(steer::spot.far) + steer::spot.deep - 0.5 * log2(1 + sx * sx + sy * sy);
                low = min(low, deep); high = max(high, deep); any = true;
            } else { none = true; }
            if k == 0 && any != empty {                                           // the usual case: the first ray is right already
                if empty { break; }
                if abs(exp2(log2(rays::float_of(phone::word(phone::TOLD, 32 + 2 * i))) + unit - low) - 1) <= 0.03 { break; }
            }
        }
        if DEBUG { print("    ", x, " ", y, ": picture ", if empty { "sky" } else { "stone" }, " 2^", log2(rays::float_of(phone::word(phone::TOLD, 32 + 2 * i))), " exact ", any, " ", none, " 2^", low - unit, " to ", high - unit); }
        if !empty && (i + (i >> 3)) % 4 == 0 {
            let ray = steer::ray_to((x + 0.5 - w.width * 0.5) * w.size, (w.height * 0.5 - y - 0.5) * w.size);
            steer::touch(w.eye as! i32, ray);
            if steer::spot.hit != 0 {
                let side = rays::Vec { steer::spot.x, steer::spot.y, steer::spot.z }; let facing = rays::dot(side, w.sun); let other = ((w.eye + 32) & 63) as! i32;
                steer::step(other, w.eye as! i32, ray * (steer::spot.far / sqrt(rays::dot(ray, ray))) + side * (8 * w.size * steer::spot.far), steer::spot.deep);
                var lit = facing > 0;
                if lit { steer::touch(other, w.sun); lit = steer::spot.hit == 0; }
                let seen_lit = (phone::word(phone::TOLD, 160 + i) & (1 << 28)) != 0;
                if lit != seen_lit && abs(facing) > 0.08 { out.light += 1; }      // below that the grain of the stone decides
                if DEBUG { print("      light: exact ", lit, ", picture ", seen_lit, ", faces the sun by ", facing); }
            }
        }
        if empty { if !none { out.sky += 1; } continue; }
        if !any { out.sky += 1; continue; }
        let deep = log2(rays::float_of(phone::word(phone::TOLD, 32 + 2 * i))) + unit;
        if deep > unit + 40 && high > unit + 40 { continue; }                     // both are more than 10^9 times as far as the ground below the eye: no step of the eye can show how far. See AWAY in common.glsl
        let off = max(exp2(low - deep) - 1, exp2(deep - high) - 1);
        out.worst = max(out.worst, off);
        if off > 0.03 { out.far_off += 1; }
    }
    return out;
}

// Down to 10^-1100 m, or out to 10^30 m, and on the way the picture is compared with every ray from zero, and with the exact numbers. To each place the eye goes quickly, without pictures.
// There the land is made, and then comes what a person does: the zoom goes on for 9 doublings without a stop, four in a second, with the work that a picture of the phone may do. After
// the first three a new window begins. `place`: only this one (logarithm (2) of metres), 1: all of them.
fn zoom_through(inward: bool, place: f64) -> i32 {
    var wrong: i32 = 0;
    let down = [-0.5, -32.5, -48.5, -128.5, -400.5, -1200.5, -2496.5, -3664.5]; let away = [-5.0, 11, 27, 59];
    let one = [if place == 1000 { 15.0 } else { place }];                     // 1000: from the very deepest place up to 30 km in one go
    let list = if place != 1 { one[..] } else if inward { down[..] } else { away[..] };
    rays::world.least = steer::DEEPEST - 60;
    rays::set_size(rays::world.most_width);
    phone::new_tree();
    steer::begin(1.7, -0.6);
    if !phone::begin() { return 1; }
    rays::start_tree();
    rays::picture(rays::Share { .. }, true, false);
    if !phone::end() { return 1; }
    var steps = 0; var text: u8[>..] = [];
    let start = phone::now();
    if !inward { while rays::world.aim.near > -3664 && steps < 20000 && place == 1000 { steer::go(steer::Move { zoom: 0.5, turn_x: 0.001, .. }); steps += 1; } }
    for target, k in list {
        while abs(rays::world.aim.near - target) > 0.6 && steps < 20000 { steer::go(steer::Move { zoom: if target < rays::world.aim.near { 0.5 } else { -0.5 }, turn_x: 0.001, .. }); steps += 1; }
        var rounds = 0; let from = phone::now();
        for i in 200 {
            steer::go(steer::Move { .. });
            if !phone::begin() { return 1; }
            rays::picture(rays::Share { all: true, .. }, i == 0, false);
            if !phone::end() { return 1; }
            rounds += 1;
            if rays::count_of(rays::world.turn - 1).missing <= rays::few() { break; }
        }
        let made = phone::now() - from;
        var fine = 1.0; var coarsest = 1.0; var nodes = 0.0; var eye_ms = 0.0; var eye_most = 0.0; var reads: f64[4] = [0; 4]; let many = 9 * 30;
        for i in many {
            let went = phone::now();
            steer::go(steer::Move { zoom: if inward { 1.0 / 30 } else { -1.0 / 30 }, turn_y: 0.0002, .. }); steps += 1;
            let took = (phone::now() - went) * 1000; eye_ms += took / many; eye_most = max(eye_most, took);
            if !phone::begin() { return 1; }
            if i == many - 20 { rays::forget(); }
            rays::picture(rays::Share { check: 1024, wishes: rays::world.room / 100, fine: fine, .. }, i == 0, i >= many - 20);
            if !phone::end() { return 1; }
            if i == many - 1 { let n = 20.0 * rays::world.pixels; reads = [phone::word(phone::TOLD, 1) / n, phone::word(phone::TOLD, 1) / max(phone::word(phone::TOLD, 2), 1), phone::word(phone::TOLD, 5) / n, phone::word(phone::TOLD, 5) / max(phone::word(phone::TOLD, 6), 1)]; }
            let c = rays::count_of(rays::world.turn - 1);
            nodes += min(c.wishes, rays::world.room / 100);
            fine = hold::finer(fine, c.wishes, rays::world.room / 100);
            coarsest = max(coarsest, fine);
            if DEBUG && i % 30 == 0 { print("      ", i, ": ", floor((phone::now() - start) * 10) / 10, " s, near ", rays::world.aim.near, " finest ", rays::world.aim.finest, " wishes ", c.wishes, " missing ", c.missing, " fine ", fine); }
        }
        let c = rays::count_of(rays::world.turn - 1);
        phone::begin(); phone::copy_picture(false, phone::TOLD); phone::end();
        phone::save(phone::TOLD, rays::world.room as i64 * 4, str("zoom", if inward { "in" } else { "out" }, if place != 1 { place as i64 } else { k }, ".rgba"));
        let m = rays::compared(fine, false, 0);
        // Then one stops and looks, for half a second
        let near = rays::world.aim.near; let finest = rays::world.aim.finest;
        for i in 60 {
            if !go_on(1, steer::Move { .. }, rays::world.room / 100, false) { return 1; }
        }
        let still = rays::compared(1, false, 0);
        rays::world.slot = 1 - rays::world.slot;             // the yardstick takes the place of the picture: it has everything
        let t = truth(3);                                    // the skin of the stone is up to three voxels thick where it is steep
        rays::world.slot = 1 - rays::world.slot;
        text.clear();
        text.append(str("  10^", floor(near * log10(2.0) * 10) / 10, " m, ", rays::world.aim.windows, " windows, finest 2^", finest, ": "));
        let list_of = [m.seen, m.far_shape, m.far_light, m.guess, m.sky, m.later, 100.0 * c.holes / rays::world.pixels, nodes / many, fine, coarsest, reads[0], reads[1], reads[2], reads[3], still.seen, still.far_shape, still.far_light, still.other, 100 * t.worst];
        let names: const u8[:][19] = ["while it zooms, % that a person could see to be wrong: ", ", shape ", " light ", " unseen ", " | sky ", " later ", " | holes ", " nodes ", " voxels ", " to ", " | reads for each pixel: rays ", ", for each ray ", ", light ", ", for each ray ", "\n    half a second later: seen ", ", shape ", " light ", " yardstick itself ", " | exact: worst % "];
        for x, j in list_of { text.append(names[j]); numbers::put(text, x, 2); }
        text.append(str(", ", t.far_off, " and sky ", t.sky, " of ", t.asked, " wrong, light ", t.light, " of 16; made in ", rounds, " pictures, ", floor(made * 10) / 10, " s; for the eye the processor took ", floor(eye_ms * 1000) / 1000, " ms, at most ", floor(eye_most * 100) / 100));
        print(text);
        // While one zooms, the voxels may be up to four pixels large. On a slope that one sees from its edge, one pixel can mean a million times as far. So for the pictures it counts if a
        // person could see it, and for the stone what the exact numbers say
        if m.seen > 5 || m.guess > 3 || still.seen > 2 || still.other > 0.5 || t.far_off > 2 || t.sky > 1 || t.light > 2 { print("  WRONG"); wrong += 1; }
    }
    print(steps, " steps, ", floor((phone::now() - start) * 10) / 10, " s, memory ", rays::part_used() * rays::world.most * 16 / 1048576, " MB");
    text.clear();
    phone::trouble(text);
    if text.len > 0 { print("WRONG: ", text); wrong += 1; }
    phone::gpu_close();
    return wrong;
}

// The newest picture as numbers from 0 to 255 for each pixel, how bright it is.
fn brightness(name: const u8[:]) -> f64[>..] {
    phone::begin(); phone::copy_picture(false, phone::TOLD); phone::end();
    phone::save(phone::TOLD, rays::world.room as i64 * 4, name);
    var out: f64[>..] = [];
    for i in rays::world.room { out.push((phone::word(phone::TOLD, i) >> 8) & 255); }
    return out;
}
fn go_on(pictures: i64, m: steer::Move, wishes: i32, fresh: bool) -> bool {           // as the app does it
    for i in pictures {
        steer::go(m);
        if !phone::begin() { return false; }
        rays::picture(rays::Share { check: 1024, wishes: wishes, bounces: 16, .. }, fresh && i == 0, false);
        if !phone::end() { return false; }
    }
    return true;
}
// Zooms in, carves, adds, writes the file, opens it again, and looks: is the stone right with the strokes of the hand, is the file tiny, and is everything as it was? `place`: how
// deep, logarithm (2) of metres; 1: at the size of a hand.
fn hand_and_file(place: f64) -> i32 {
    var wrong: i32 = 0;
    let w = &rays::world;
    let mark = str("hand", if place == 1 { 0 } else { -place as! i64 });            // every place has its own files: they run side by side
    let file = str(mark, ".kosmos");
    phone::kosmos_aside(file);                                                    // of the last test
    if !phone::kosmos_open(file) { print("WRONG: no new file"); return 1; }
    w.least = steer::DEEPEST - 60;
    rays::set_size(w.most_width);
    steer::begin(1.7, -0.6);
    let target = if place == 1 { -2.0 } else { place };
    while w.aim.near - target > 0.6 { steer::go(steer::Move { zoom: min(0.5, w.aim.near - target), .. }); }
    if !phone::begin() { return 1; }
    rays::start_tree(); rays::picture(rays::Share { all: true, .. }, true, false);
    if !phone::end() { return 1; }
    if !go_on(60, steer::Move { .. }, w.room, false) { return 1; }
    let before = brightness(str(mark, "_0.rgba"));
    var sides: i32[2] = [1, 0]; var slowest = 0.0; var moves = 0;
    for kind, k in sides {
        for line in 3 {
            let y = 0.35 - 0.3 * line; let x = -0.3 + 0.12 * k;
            var ray = rays::words(steer::ray_to(x * 0.4, y * 0.4 + 0.1 * k));
            if phone::hand_down(w.eye as! i32, kind, ray, 0.1) == 0 { print("WRONG: the hand met no stone"); wrong += 1; }
            for i in 20 {
                ray = rays::words(steer::ray_to((x + 0.03 * i) * 0.4, (y + 0.1 * sin(i * 0.3)) * 0.4 + 0.1 * k));
                let from = phone::now();
                phone::hand_move(w.eye as! i32, ray); moves += 1;
                slowest = max(slowest, phone::now() - from);
                if !go_on(1, steer::Move { .. }, w.room / 100, false) { return 1; }
            }
            phone::hand_up();
        }
        if !go_on(60, steer::Move { .. }, w.room / 100, false) { return 1; }
        let now = brightness(str(mark, "_", k + 1, ".rgba"));
        var other = 0.0;
        for b, i in now { if abs(b - before[i]) > 24 { other += 1; } }
        let m = rays::compared(1, false, 0);
        w.slot = 1 - w.slot; let t = truth(1); w.slot = 1 - w.slot;
        print(if k == 0 { "  carved: " } else { "  added:  " }, floor(100 * other / w.pixels), " % of the picture is another one; wrong %: shape ", m.far_shape, " light ", m.far_light, " later ", m.later, " yardstick itself ", m.other, "; exact: ", t.far_off, " of 64 wrong, worst % ", floor(1000 * t.worst) / 10);
        if other < 0.05 * w.pixels || m.far_shape > 3 || m.other > 0.5 || t.far_off > 3 || t.sky > 1 { print("  WRONG"); wrong += 1; }
    }
    let last = brightness(str(mark, "_2.rgba"));
    let bytes = phone::kosmos_save(w.eye as! i32);
    let near = w.aim.near; let strokes = phone::strokes();
    // Closed, and opened again
    if !phone::kosmos_open(file) || !steer::return_to_view() { print("WRONG: the file cannot be opened again"); return wrong + 1; }
    if !steer::first_look(w.width, 1000, 4) { return 1; }                          // as the app does it. A whole round takes the phone about 40 ms, so four of them have time
    for i in 6 {
        if !go_on(if i == 0 { 14 } else { 30 }, steer::Move { .. }, w.room / 100, false) { return 1; }
        let again = brightness(str(mark, "_", 3 + i, ".rgba"));
        var off = 0.0; var sum = 0.0; var sum_was = 0.0;
        for b, j in again { off += abs(b - last[j]); sum += b; sum_was += last[j]; }
        print("  opened again, after ", 15 + 30 * i, " pictures: each pixel differs by ", floor(10 * off / w.room) / 10, " of 255; how bright: ", floor(sum / w.room), ", before ", floor(sum_was / w.room));
        if i == 5 && off / w.room > 12 { print("  WRONG: that is not the place that was saved"); wrong += 1; }
    }
    print("  ", bytes, " bytes for ", strokes, " strokes with ", moves, " moves at 10^", floor(near * log10(2.0) * 10) / 10, " m; the slowest move of the hand took ", floor(slowest * 10000) / 10, " ms");
    // The file keeps the place of the eye to a 256th of the way to the stone. So little moves the ground by nothing that one sees, but the smallest waves below lean another way there,
    // and the estimate of how near the stone is jumps by up to 2^0.2 (measured at 400 places)
    if bytes > 4000 || phone::strokes() != strokes || abs(w.aim.near - near) > 0.3 { print("  WRONG: not the same kosmos: ", phone::strokes(), " strokes, the nearest stone at 2^", w.aim.near, " m and before at 2^", near); wrong += 1; }
    var text: u8[>..] = [];
    phone::trouble(text);
    if text.len > 0 { print("WRONG: ", text); wrong += 1; }
    phone::gpu_close();
    return wrong;
}

// Carves at the size of a hand, goes down into it, carves again on the way, and goes on to `place`: is it still the bottom of the hole that one sees there, in the right light?
fn dive(place: f64) -> i32 {
    var wrong: i32 = 0;
    let w = &rays::world;
    phone::kosmos_aside("dive.kosmos");
    w.least = steer::DEEPEST - 60;
    rays::set_size(w.most_width);
    steer::begin(1.7, -1.2);
    var strokes = 0; var stop = -2.0; var bottom = w.aim.near;
    loop {
        while w.aim.near - max(stop, place) > 0.3 { steer::go(steer::Move { zoom: min(0.5, w.aim.near - max(stop, place)), .. }); }
        if stop <= place { break; }
        for kind in 2 {                                                           // a hole where one looks, and beside it a hill
            for i in 6 {
                let ray = rays::words(steer::ray_to(0.05 * i + (if kind == 0 { 0.0 } else { 0.5 }) - 0.12, 0.02 * i));
                if i == 0 { if phone::hand_down(w.eye as! i32, (1 - kind) as! i32, ray, 0.2) == 0 { print("  WRONG: the hand met no stone"); wrong += 1; } }
                else { phone::hand_move(w.eye as! i32, ray); }
            }
            phone::hand_up(); strokes += 1;
        }
        steer::go(steer::Move { .. });
        bottom = w.aim.near;
        stop -= 230;
    }
    for i in 200 {
        steer::go(steer::Move { .. });
        if !phone::begin() { return 1; }
        if i == 0 { rays::start_tree(); }
        rays::picture(rays::Share { all: true, .. }, i == 0, false);
        if !phone::end() { return 1; }
        if i > 20 && rays::count_of(rays::world.turn - 1).missing <= rays::few() { break; }
    }
    if !go_on(60, steer::Move { .. }, w.room / 100, false) { return 1; }
    var bright = 0.0;
    for b in brightness(str("dive", -place as! i64, ".rgba")) { bright += b / w.room; }
    let m = rays::compared(1, false, 0);
    w.slot = 1 - w.slot; let t = truth(1); w.slot = 1 - w.slot;
    print("  10^", floor(w.aim.near * log10(2.0) * 10) / 10, " m, below ", strokes, " strokes: wrong %: shape ", m.far_shape, " light ", m.far_light, " yardstick itself ", m.other, "; exact: ", t.far_off, " and sky ", t.sky, " of ", t.asked, " wrong, light ", t.light, " of 16, worst % ", 100 * t.worst, "; how bright: ", floor(bright), " of 255");
    if m.far_shape > 3 || m.other > 0.5 || t.far_off > 3 || t.sky > 1 || t.light > 2 { print("  WRONG"); wrong += 1; }
    if bright < 60 { print("  WRONG: nobody could see that"); wrong += 1; }        // down there it is night, and the eye has to be open
    phone::gpu_close();
    return wrong;
}

// The flight of the app's own test, for so many minutes: does the memory for the stone stay the same for as long as one plays, and is the picture still right at the end? One picture here
// stands for six of a phone that holds 120.
fn endure(minutes: f64) -> i32 {
    let w = &rays::world;
    w.least = steer::DEEPEST - 60;
    rays::set_size(w.most_width);
    steer::begin(1.7, -0.12);
    if !phone::begin() { return 1; }
    rays::start_tree(); rays::picture(rays::Share { all: true, .. }, true, false);
    if !phone::end() { return 1; }
    var fine = 1.0; var all = 0.0; var finest = 0.0; var most = 0.0; var last = 0.0; var deepest = 1e9; var farthest = -1e9; var wrong: i32 = 0;
    let dt = 1 / 20.0; let many = (minutes * 60 * 20) as i64;
    for i in many {
        steer::go(steer::flight(i * dt, dt));
        // As in hold::limit: what six pictures of the phone have time for, and never more than there is room for
        let live = phone::word(phone::CONTROL, 20) as f64;
        let six = min(6 * hold::FOR_NODES * hold::sparing() * hold::goal * 2829 * (w.room / 569344.0), max((0.95 * w.most - live) / 3, 0)) as i64;
        if !phone::begin() { return 1; }
        rays::picture(rays::Share { wishes: six as! i32, fine: fine, steps: 6, .. }, false, false);
        if !phone::end() { return 1; }
        let c = rays::count_of(rays::world.turn - 1);
        w.turn += 5;                         // six pictures of the phone: what nobody looks at is forgotten after so many pictures
        all += min(c.wishes, six); finest += fine; last = max(last, rays::part_used());
        deepest = min(deepest, w.aim.near); farthest = max(farthest, w.aim.near);
        for again in 6 { fine = hold::finer(fine, c.wishes, six); }
        if i % 200 == 199 {
            print("  after ", (i + 1) / 20, " s: ", floor(1000 * last) / 10, " % of the memory, ", all as i64, " new nodes, voxels ", floor(finest / 2) / 100, " pixels, from 2^", floor(deepest), " to 2^", floor(farthest), " m");
            most = max(most, last); last = 0; finest = 0; deepest = 1e9; farthest = -1e9;
        }
    }
    if phone::word(phone::CONTROL, 2) != 0 { print("  WRONG: the memory was full"); wrong += 1; }
    let m = rays::compared(fine, false, 0);
    print("  its last picture, wrong %: shape ", m.far_shape, " light ", m.far_light, ", not seen yet ", m.guess, "; memory at most ", floor(1000 * most) / 10, " % of ", rays::world.most * 16 / 1048576, " MB");
    if m.far_shape > 8 || m.guess > 3 { print("  WRONG"); wrong += 1; }
    phone::gpu_close();
    return wrong;
}

// Does the stone of the whole pictures fit into its memory? One picture here stands for four of a phone that holds 120: four times the way, and four times
// the new detail. The phone made 2,611 to 2,829 nodes in a millisecond.
fn fits(way: i64) -> i32 {
    let names: const u8[:][3] = ["looking around", "turning fast", "walking fast"];
    let place = [rays::moving(way, 0)];
    let made = rays::build_at(place[..], 10000, 1);
    print(names[way], ": ", made.nodes, " nodes at the start");
    var fine = 1.0; var all = 0.0; var finest = 0.0;
    for i in 12 * 30 {
        rays::go_to(rays::moving(way, i / 30.0));
        // As in hold::limit: what four pictures of the phone have time for, and never more than there is room for
        let live = phone::word(phone::CONTROL, 20) as f64;
        let four = min(4 * hold::FOR_NODES * hold::sparing() * hold::goal * 2829, max((0.95 * rays::world.most - live) / 3, 0)) as i64;
        if !phone::begin() { return 1; }
        rays::picture(rays::Share { wishes: four as! i32, fine: fine, .. }, i == 0, false);
        if !phone::end() { return 1; }
        let c = rays::count_of(rays::world.turn - 1);
        rays::world.turn += 3;                   // four pictures of the phone: what nobody looks at is forgotten after so many pictures
        all += min(c.wishes, four); finest += fine;
        for again in 4 { fine = hold::finer(fine, c.wishes, four); }
        if i % 60 == 59 { print("  after ", (i + 1) / 30, " s: ", rays::part_used() * rays::world.most * 16 / 1048576, " MB, ", all as i64, " new nodes, voxels ", floor(100 * finest / (i + 1)) / 100, " pixels"); }
    }
    if phone::word(phone::CONTROL, 2) != 0 { print("  WRONG: the memory is full"); return 1; }
    let m = rays::compared(fine, true, 10000);     // as the app does at the end
    print("  its last picture, wrong %: shape ", m.far_shape, " light ", m.far_light, ", not seen yet ", m.guess, "; the check took ", rays::world.rounds, " rounds and ", phone::word(phone::CONTROL, 20) * 16 / 1048576, " MB");
    if rays::world.unsure || m.guess > 0.5 { print("  WRONG"); return 1; }
    return 0;
}

// A made-up phone, to see if the picture rate would hold: how long each part would take there, from what the owner's phone measured with 0.1.1.
// 0: as measured. 1: everything twice as slow. 2: the chip lowers its clock when it has little to do. 3: it gets hot in the middle and slows down to 60 %.
fn pretend(kind: i32) -> i32 {
    let names: const u8[:][4] = ["as measured", "twice as slow", "clock goes up and down", "gets hot"];
    let v = rays::views();
    let made = rays::build(v[3], 1, 10000);
    print("pretend phone, ", names[kind], ": ", made.nodes, " nodes");
    var h = hold::Hold { .. };
    var cost: f64[>..] = []; var pixels: f64[>..] = []; var counts: rays::Count[>..] = []; var rooms: f64[>..] = [];
    var clock = 1.0;
    let more = 569344.0 / rays::world.room;  // the pictures here are smaller
    var k = 0;
    var ahead = 0.0;
    var wrong: i32 = 0;
    let parts: const u8[:][4] = ["look around", "turn 90 a second", "stand still", "walk 5 m/s"];
    let long: i64[4] = [150, 240, 90, 240];
    for part in 4 {
        var ms_all: f64[>..] = []; var width = 0.0; var fine = 0.0; var least = 9999; var share = 0.0; var asked = 0.0; var rays_all = 0.0;
        for i in long[part] {
            let t = i / 120.0;
            if part == 3 { ahead += 5.0 / 120; }
            var pose = rays::on_foot(1.7, ahead, -6, 0);
            if part == 0 { let x = sin(PI * t / 1.25); pose = rays::on_foot(1.7, 0.5 * x, -6 + 4 * x, 20 * x); ahead = 0; }
            if part == 1 { let x = t % 1; pose = rays::on_foot(1.7, 0, -6, 90 * (if t < 1 { x } else { 1 - x })); }
            if counts.len >= 4 { let n = counts.len - 3; hold::learned(h, cost[n * 7..n * 7 + 7], counts[n], pixels[n], rooms[n]); }
            let s = hold::choose(h);
            rays::go_to(pose);
            rays::forget();
            if !phone::begin() { return 1; }
            rays::picture(s, counts.len == 0, true);
            if !phone::end() { return 1; }
            let c = rays::count_of(rays::world.turn - 1);
            let n = rays::world.pixels as f64;
            let w = phone::TOLD;
            let ns = 0.000001 * more * (if kind == 1 { 2.0 } else { 1.0 }) / clock * (if kind == 3 && counts.len > 300 { 1 / 0.6 } else { 1.0 });      // to ms
            let one: f64[7] = [1.6 * n * ns, 1.6 * n * ns, (phone::word(w, 1) + phone::word(w, 9)) * 1.2 * ns, (phone::word(w, 6) + 128.0 * s.bounces) * 100.0 * ns + n / 64 * (s.warms * 25.0) * ns, hold::made_of(c.wishes, c.again, s.wishes) * 380.0 * ns, 0.755 * n * ns, 570000.0 * ns / more];
            var sum = 0.0;
            for x in one { sum += x; cost.push(x); }
            pixels.push(n); counts.push(c); rooms.push(if s.room > 0 { s.room } else { 1e9 });
            if kind == 2 { let busy = sum / 8.333; if busy < 0.75 { clock = max(clock * 0.97, 0.35); } else if busy > 0.9 { clock = min(clock * 1.08, 1); } }
            ms_all.push(sum); width += rays::world.width; fine += h.fine; least = min(least, rays::world.width); share += s.holes / 65536.0; asked += c.wishes; rays_all += 100.0 * min(c.rays, s.room) / n;
        }
        var good = 0.0;
        for x in ms_all { if x < 8.333 { good += 1; } }
        let n = long[part] as f64;
        var text: u8[>..] = [];
        let values = [100 * good / n, numbers::middle(ms_all), numbers::at_share(ms_all, 0.99), 100 * width / n / rays::world.most_width, 100.0 * least / rays::world.most_width, fine / n, 100 * share / n, rays_all / n, asked / n, clock];
        let titles: const u8[:][10] = [" in time %: ", " ms: ", " slowest of 100: ", " width %: ", " least %: ", " voxel: ", " holes done %: ", " rays %: ", " nodes: ", " clock: "];
        for x, j in values { text.append(titles[j]); numbers::put(text, x, if j == 0 || j == 7 { 1 } else { 2 }); }
        print("  ", parts[part], text);
        let m = rays::compared(h.fine, false, 0);
        text.clear();
        text.append("     its last picture, wrong %: shape "); numbers::put(text, m.far_shape, 2); text.append(" light "); numbers::put(text, m.far_light, 2); text.append(", not seen yet "); numbers::put(text, m.guess, 2);
        text.append("; sky "); numbers::put(text, m.sky, 1);
        print(text);
        // The first pictures of all still have to learn. The hot phone loses 40 % of its speed from one picture to the next: some late pictures are fair there.
        if part > 0 && 100 * good / n < (if kind == 3 && part == 1 { 92.0 } else { 97.0 }) { print("  WRONG: this would not hold 120"); wrong += 1; }
        // Turning fast, the newest 3 % at the edge may wait for one picture if there is no time.
        if m.guess > 5 || abs(m.sky - 32) > 4 { print("  WRONG: this picture is not right"); wrong += 1; }
    }
    var text: u8[>..] = [];
    phone::trouble(text);
    if text.len > 0 { print("WRONG: ", text); wrong += 1; }
    phone::gpu_close();
    return wrong;
}

// The three moving parts of the check in the size of the phone, with what each part of a picture costs there. Counts of work are the same here as on the phone, so this
// shows what the phone has time for, and if the picture is clean then. only: 100 * (way + 1) + tenths of a second. In 0.1.2 nobody looked at the first second of a fast
// turn like this, and it smeared.
// `clock`: of the chip, 1 is its best (numbers of "RAYS", run 3 in docs/11). 0.45: as slow as in the whole pictures of run 3. 0: it is at its best at first and slows down whenever it has time to spare.
fn replay(way: i64, seconds: f64, clock: f64) -> i32 {
    let names: const u8[:][8] = ["looking around", "turning fast", "walking fast", "slow, 0.9 m/s", "jog, 2.5 m/s", "sprint, 8 m/s", "standing still", "carving"];
    if way == 7 {                                                                 // the hand strokes over the ground without a pause, half a second each: it carves, it adds, ...
        phone::kosmos_aside("replay.kosmos"); phone::kosmos_open("replay.kosmos");
        steer::begin(1.7, -0.6);
    }
    let place = [if way == 7 { rays::world.pose } else { rays::moving(way, 0) }];
    if way != 7 { rays::build_at(place[..], 10000, 1); }
    else if !steer::first_look(rays::world.most_width, 1000, 40) { return 1; }
    rays::set_size(hold::least_size());
    var h = hold::Hold { .. };
    var cost: f64[>..] = []; var pixels: f64[>..] = []; var counts: rays::Count[>..] = []; var rooms: f64[>..] = [];
    var sums: f64[>..] = [];
    var speed = if clock > 0 { clock } else { 1.0 };
    var share = 0.0; var least = 1.0; var fine = 0.0; var asked = 0.0; var width = 0.0; var late = 0.0; var drawn = 0.0; var scouts = 0.0; var unready = 0.0;
    let many = (seconds * 120) as i64 + 1;
    var halves = 0; var again = 0.0; var parts: f64[7] = [0, 0, 0, 0, 0, 0, 0];
    for i in many {
        if counts.len >= 4 { let n = counts.len - 3; hold::learned(h, cost[n * 7..n * 7 + 7], counts[n], pixels[n], rooms[n]); }
        var s = hold::choose(h);
        if way == 7 {
            let at = i % 60; let x = -0.25 + 0.01 * at; let y = -0.1 + 0.08 * (i / 60 % 4) + 0.03 * sin(at * 0.2);
            let ray = rays::words(steer::ray_to(x, y)); let eye = rays::world.eye as! i32;
            if i >= many - 60 { phone::hand_up(); }                              // the last half a second it rests
            else if at == 0 && i > 0 { phone::hand_down(eye, (1 - i / 60 % 2) as! i32, ray, 0.1); } else if at == 59 { phone::hand_up(); } else if i > 60 { phone::hand_move(eye, ray); }
            steer::go(steer::Move { .. });
        } else { rays::go_to(rays::moving(way, i / 120.0)); }
        rays::forget();
        if !phone::begin() { return 1; }
        rays::picture(s, i == 0, true);
        if !phone::end() { return 1; }
        let c = rays::count_of(rays::world.turn - 1);
        let n = rays::world.pixels as f64;
        let one = hold::on_phone(c, s, n);
        if s.half { halves += 1; }
        var sum = 0.0;
        for x, j in one { sum += x / speed; cost.push(x / speed); parts[j] += x / speed / many; }
        again += c.again as f64 / many;
        counts.push(c); pixels.push(n); rooms.push(if s.room > 0 { s.room } else { 1e9 });
        if clock == 0 { let busy = sum / 8.333; if busy < 0.75 { speed = max(speed * 0.98, 0.35); } else if busy > 0.9 { speed = min(speed * 1.08, 1); } }
        if i > 3 { sums.push(sum); share += s.holes / 65536.0; least = min(least, s.holes / 65536.0); fine += h.fine; asked += c.wishes; width += rays::world.width; drawn += 100.0 * c.rays / n; scouts += c.scouts; unready += c.unready; if sum > 8.333 { late += 1; } }
    }
    let k = max(many - 4, 1) as f64;
    phone::begin(); phone::copy_picture(false, phone::TOLD); phone::end();
    phone::save(phone::TOLD, rays::world.room as i64 * 4, str("replay", way, "_", rays::world.width, "_new.rgba"));
    let used = phone::word(phone::CONTROL, 20) * 16.0 / 1048576;
    let last = counts[counts.len - 1];
    let n = rays::world.pixels / 100.0;
    let m = rays::compared(1, way != 7, 10000);
    var text: u8[>..] = [];
    let v = [seconds, clock, speed, numbers::middle(sums), numbers::at_share(sums, 0.99), 100 * late / k, width / k, fine / k, asked / k, used, drawn / k, scouts / k, 100 * unready / max(scouts, 1), 100 * least,
             last.holes / n, last.poor / n, m.far_shape, m.far_light, m.guess, m.later, m.seen, m.seen_light, m.seen_coarse, m.blotch, m.even, m.small, m.small_even, last.cracks / n, last.fills / n, last.checks / n, last.suns / n, last.lent / n, last.rays / n, 100.0 * halves / k, 100 * h.missing];
    let t: const u8[:][35] = [" ", " s, clock ", " -> ", ": ms ", " slowest ", " late % ", " | width ", " voxel ", " nodes ", " MB ", " rays % ", " ahead ", " unready % ", " holes done, least % ",
                               " | last: holes ", " poor ", " | shape ", " light ", " unseen ", " coarse ", " | SEEN ", " light ", " coarse ", " BLOTCHES ", " in the light of Stage 0 ", " SMALL ", " in the light of Stage 0 ", " | cracks ", " filled ", " checks ", " | light rays ", " borrowed ", " rays ", " half % ", " missing % "];
    text.append(names[way]);
    for x, j in v { text.append(t[j]); numbers::put(text, x, if j == 0 { 1 } else { 2 }); }
    text.append(" | nodes changed "); numbers::put(text, again, 0); text.append(" | ms: move ");
    let of: const u8[:][7] = ["", " settle ", " rays ", " light ", " nodes ", " colour ", " screen "];
    for x, j in parts { text.append(of[j]); numbers::put(text, x, 2); }
    print(text);
    if phone::begin() { rays::picture(rays::Share { all: false, .. }, true, false); phone::copy_picture(false, phone::TOLD); phone::end(); }
    phone::save(phone::TOLD, rays::world.room as i64 * 4, str("replay", way, "_", rays::world.width, "_right.rgba"));
    return 0;
}
