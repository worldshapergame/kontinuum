// The tests of Stage 1, the endless stone, on a computer: pc.goose says which one runs. tests/run.py endless, hand, light and game.
import std;
import phone;
import rays;
import numbers;
import math;
import hold;
import fly;
import kosmos;
namespace endless;

// The zoom without an end: the eye goes down to a size (or out to it), the stone is made there, then somebody zooms on while the pictures are drawn as in the app.
// Is the last moving picture the same as one from zero?
fn depth(which: i64) -> i32 {
    let sizes: f64[10] = [1.7, 0.001, 1.0e-12, 1.0e-30, 1.0e-90, 1.0e-250, 30000.0, 3.0e6, 1.0e9, 1.0e21];
    let size = sizes[which];
    fly::start(1.7);
    go_to_size(size);
    fly::look();
    var rounds = 0; var missing = 0;
    let begin = phone::now();
    rays::arrive();
    print("down to the eye after ", (phone::now() - begin) as f32, " s, ", phone::word(phone::CONTROL, 16) as i64, " nodes");
    for r in 3000 {
        if !phone::begin() { return 1; }
        rays::picture(rays::Share { all: true, .. }, true, false);
        if !phone::end() { return 1; }
        rounds += 1;
        missing = rays::count_of(rays::world.turn - 1).missing;
        if missing <= rays::few() { break; }
        if r >= 79 && missing < rays::world.pixels / 25 { break; }          // rays to a low sun, over land of 90 sizes: each size takes a round. What is seen is compared below
        if r % 40 == 39 { print("  round ", r + 1, ": missing ", missing, ", asked for ", rays::count_of(rays::world.turn - 1).wishes, ", nodes ", phone::word(phone::CONTROL, 0) as i64, " full ", phone::word(phone::CONTROL, 2) as i64); }
        if phone::now() - begin > 90 { print("  WRONG: still not finished"); return 1; }
    }
    let eye = rays::world.eye as! i32;
    print("the view is ", size, " m from the stone (", phone::eye_info(eye, 3), "), bands ", phone::eye_info(eye, 0), " to ", phone::eye_info(eye, 1), ": ", rounds, " rounds, ", (phone::now() - begin) as f32, " s, ", phone::word(phone::CONTROL, 16) as i64, " nodes made, ", missing, " missing");
    let first = rays::compared(1, false, 0);
    print("  standing still, wrong %: shape ", first.far_shape, " light ", first.far_light, " yardstick itself ", first.other, " sky ", first.sky);
    var wrong: i32 = 0;
    if first.far_shape > (if missing <= rays::few() { 0.5 } else { 1.5 }) || first.other > 0.5 { print("  WRONG"); wrong += 1; }
    for go in 2 {
        rays::forget();
        var c = rays::Count { .. };
        let many = 40;
        for k in many {
            fly::zoom(0.5, 0.5, if go == 0 { 1.05 } else { 1 / 1.05 });
            fly::look();
            if !phone::begin() { return 1; }
            rays::picture(rays::Share { check: 1024, .. }, false, true);
            if !phone::end() { return 1; }
            c.add(rays::count_of(rays::world.turn - 1));
        }
        let n = rays::world.pixels * many / 100.0;
        let r = max(phone::word(phone::TOLD, 2) as f64, 1); let q = max(phone::word(phone::TOLD, 6) as f64, 1);
        print(if go == 0 { "  zooming in " } else { "  zooming out " }, "to ", fly::way, " m: rays ", (c.rays / n) as f32, " % light ", (c.suns / n) as f32, " % holes ", (c.holes / n) as f32, " %, nodes a picture ", c.wishes / many, "; steps a ray ", (phone::word(phone::TOLD, 0) / r) as f32, ", a light ray ", (phone::word(phone::TOLD, 4) / q) as f32);
        if phone::begin() { phone::copy_picture(false, phone::TOLD); phone::end(); phone::save(phone::TOLD, rays::world.room as i64 * 4, str("depth", which, if go == 0 { "in" } else { "out" }, ".rgba")); }
        let m = rays::compared(1, false, 0);
        print("    wrong %: shape ", m.far_shape, " light ", m.far_light, " not seen ", m.guess, " sky ", m.sky, " coarse ", m.later, " yardstick itself ", m.other);
        if m.guess > 1 || m.other > 0.5 || m.far_shape > 6 || m.far_light > 4 { print("  WRONG: this moving picture is not right"); wrong += 1; }
    }
    var text: u8[>..] = [];
    phone::trouble(text);
    if text.len > 0 { print("WRONG: ", text); wrong += 1; }
    phone::gpu_close();
    return wrong;
}

// Carving and adding: after each stroke only the stone around it is made again. Is that the same as if all of it were made anew with the strokes?
fn stroke_at(sign: i32, x: f64, y: f64, x2: f64, y2: f64, wide: f64) -> bool {            // wide: the radius, as a part of the width of the view
    let a = fly::through(x, y);
    let t = fly::pick(a);
    if t < 0 { return false; }
    let b = fly::through(x2, y2);
    let u = fly::pick(b);
    if u < 0 { return false; }
    let r = wide * min(t, u) * rays::world.width * rays::world.size;
    let bit = floor(phone::bit_of(r)) as i64 as! i32;
    let size = clamp(floor((pow(2.0, phone::bit_of(r) - bit) - 1) * 8), 0, 7) as i64 as! i32;
    let p = a * t; let q = b * u;
    let from_eye: f64[3] = [p.x, p.y, p.z]; let to_eye: f64[3] = [q.x, q.y, q.z];
    for i: i32 in 0..3 { var way: u8[>..] = []; phone::mark_way(i, from_eye[i], bit - 3, way); phone::mark_go(i, bit - 3, way[..]); }
    var to: i32[3] = [0, 0, 0];
    for i: i32 in 0..3 { to[i] = floor(phone::mark_to(i, to_eye[i], bit - 3) + 0.5) as i64 as! i32; }
    let before = phone::strokes();
    let start: i32[3] = [0, 0, 0];
    if !phone::stroke(sign, bit, size, start, to) { return false; }
    if rays::edited < 0 { rays::edited = before; }
    return true;
}
fn edits(which: i64) -> i32 {
    let sizes: f64[4] = [1.7, 1.0e-20, 3.0e6, 1.0e-100];
    let size = sizes[which];
    fly::start(1.7);
    go_to_size(size);
    fly::look();
    let nowhere: rays::Pose[>..] = [];
    let made = rays::build_at(nowhere[..], 30, 1);
    print("carving at ", size, " m: ", made.nodes, " nodes, ", made.rounds, " rounds");
    var wrong: i32 = 0; var worst = 0.0; var many = 0; var fine = 1.0;
    if phone::begin() { rays::picture(rays::Share { .. }, true, false); phone::end(); }
    for k in 24 {
        let a = 0.25 + 0.5 * (k % 5) / 4.0; let b = 0.3 + 0.5 * (k % 7) / 6.0;
        if !stroke_at(if k % 3 == 2 { 1 } else { -1 }, a, b, a + 0.1 * (k % 4), b + 0.05 * (k % 3), 0.02 + 0.03 * (k % 6)) { print("  no stone at ", k); continue; }
        let before = phone::word(phone::CONTROL, 16);
        for again in (if k == 23 { 48 } else if k % 8 == 7 { 24 } else { 12 }) {           // as in the game: only a part of it at once, and then so much new stone as a picture has time for. Before it is compared, all of it
            rays::edit_most = rays::world.room / 100;
            fly::look();
            if !phone::begin() { return 1; }
            rays::picture(rays::Share { check: if again < 12 { 1024 } else { 8192 }, wishes: if again < 12 { rays::world.room / 150 } else { 1048576 }, fine: if again < 12 { fine } else { 1.0 }, .. }, false, false);
            if !phone::end() { return 1; }
            fine = hold::finer(fine, rays::count_of(rays::world.turn - 1).wishes, rays::world.room / 150.0);
            if again == 0 { let c = rays::count_of(rays::world.turn - 1); worst = max(worst, c.edits); many += c.edits; }
            if k == 23 && (again < 2 || (again < 12 && again % 3 == 2)) && phone::begin() { phone::copy_picture(false, phone::TOLD); phone::end(); phone::save(phone::TOLD, rays::world.room as i64 * 4, str("edits", which, "_", 10 + again, ".rgba")); }
        }
        if k % 8 == 7 {
            let old = rays::compared(1, false, 0);
            print("  after ", k + 1, " strokes, wrong %: shape ", old.far_shape as f32, " light ", old.far_light as f32, " not seen ", old.guess as f32, " yardstick itself ", old.other as f32);
        }
    }
    if phone::begin() { phone::copy_picture(false, phone::TOLD); phone::end(); phone::save(phone::TOLD, rays::world.room as i64 * 4, str("edits", which, ".rgba")); }
    let new = rays::compared(1, true, 30);
    print("  ", phone::strokes(), " strokes; against stone that is made anew, wrong %: shape ", new.far_shape as f32, " light ", new.far_light as f32, " not seen ", new.guess as f32, " yardstick itself ", new.other as f32, "; nodes made again at once ", many / 24, ", at most ", worst as i64, ", nodes in all for a stroke ", (phone::word(phone::CONTROL, 16) - made.nodes) / 24);
    if new.far_shape > 0.5 || new.far_light > 4 || new.guess > 0.5 || new.other > 0.5 { print("  WRONG"); wrong += 1; }
    var text: u8[>..] = [];
    phone::trouble(text);
    if text.len > 0 { print("WRONG: ", text); wrong += 1; }
    return wrong;
}

// Where strokes meet, the edge between them is round. Deep down in such an edge the stone is made of both. Does the picture show it where the long numbers say that it is?
fn edges() -> i32 {
    var wrong: i32 = 0; var found = 0;
    fly::start(1.7);
    for k in 10 { let a = 0.3 + 0.04 * k; stroke_at(if k % 4 == 3 { 1 } else { -1 }, a, 0.6 + 0.02 * (k % 3), a + 0.05, 0.62, 0.06 + 0.01 * (k % 3)); }
    let sizes: f64[4] = [1.0e-6, 1.0e-12, 1.0e-30, 1.0e-120];
    for try_ in 60 {
        if found == 4 { break; }
        let x = 0.32 + 0.008 * try_; let y = 0.57 + 0.013 * (try_ % 9);
        fly::start(1.7);
        for k in 30 { if !fly::zoom(x, y, 1.7) { break; } }
        if phone::eye_info(-1, 15) == 0 { continue; }
        let size = sizes[found];
        found += 1;
        while fly::way > size * 1.01 { if !fly::zoom(x, y, min(fly::way / size, 1.7)) { break; } }
        while fly::way < size * 0.99 { if !fly::zoom(x, y, max(fly::way / size, 0.6)) { break; } }
        fly::look();
        let nowhere: rays::Pose[>..] = [];
        let made = rays::build_at(nowhere[..], 12, 1);
        if !rays::read_depth() { return 1; }
        let w = &rays::world;
        let unit = pow(2.0, phone::eye_info(-1, 2) - phone::bit_of(1));                        // so many metres are one unit of the picture
        var all = 0; var beside = 0; var most = 0.0;
        for i in 512 {
            let at = rays::depth_at(i); let deep = at.z;
            let d = fly::through(at.x / w.width, 0.5 + (at.y - w.height / 2.0) / w.exact);
            all += 1;
            if deep == 0 { if fly::pick(d) > 0 { beside += 1; } continue; }
            let q = d * (deep * unit / rays::dot(d, fly::ahead));                              // there the chip has found stone. How high above the land is that?
            let off = abs(phone::land(q.x, q.y, q.z, deep * unit * w.size)) / (deep * unit * w.size);
            if off > 3 { beside += 1; } else { most = max(most, off); }
        }
        print("  ", fly::way, " m from an edge of ", phone::eye_info(-1, 15) + 1, " strokes: ", made.nodes, " nodes, missing ", made.missing, "; of ", all, " places ", beside, " are more than 3 pixels above or below the land, the others ", most as f32, " at most");
        fly::look();
        if phone::begin() { rays::picture(rays::Share { check: 1024, .. }, false, true); phone::copy_picture(false, phone::TOLD); phone::end(); phone::save(phone::TOLD, rays::world.room as i64 * 4, str("edge", found, ".rgba")); }
        if beside > 5 { print("  WRONG"); wrong += 1; }
    }
    if found < 4 { print("  WRONG: found only ", found, " edges"); wrong += 1; }
    return wrong;
}

// What the hand draws, saved and opened again: is every stroke the same to the last bit, and how large is the file? Fingers tremble here, too.
// Strokes that are made at one size, seen from so far away that they are smaller than a pixel, and then from near again. The tree forgets them on the way out, and has to learn them again
// on the way in, although nobody draws: or added stone would be cut off where the old cells were empty. `adds`: all of them add.
fn come_back(adds: bool) -> i32 {
    fly::start(1.7);
    go_to_size(1.0e-3);
    fly::look();
    let nowhere: rays::Pose[>..] = [];
    rays::build_at(nowhere[..], 30, 1);
    if phone::begin() { rays::picture(rays::Share { .. }, true, false); phone::end(); }
    for k in 6 { let a = 0.25 + 0.1 * k; stroke_at(if adds || k % 2 == 0 { 1 } else { -1 }, a, 0.7 - 0.05 * k, a + 0.1, 0.6, 0.05 + 0.01 * k); }
    var again = 0; var fine = 1.0;
    for k in 300 {
        if k >= 20 && k < 270 {
            if !fly::zoom(0.5, 0.6, if k < 145 { 1 / 1.09 } else { 1.09 }) { print("  WRONG: no way on"); return 1; }
        }
        rays::edit_most = rays::world.room / 100;
        fly::look();
        if rays::edited >= phone::strokes() { again += 1; }
        if !phone::begin() { return 1; }
        rays::picture(rays::Share { check: if k < 285 { 1024 } else { 8192 }, wishes: if k < 285 { rays::world.room / 150 } else { 1048576 }, fine: if k < 285 { fine } else { 1.0 }, .. }, false, false);
        if !phone::end() { return 1; }
        fine = hold::finer(fine, rays::count_of(rays::world.turn - 1).wishes, rays::world.room / 150.0);
        if k == 19 || k == 144 || k == 299 { if phone::begin() { phone::copy_picture(false, phone::TOLD); phone::end(); phone::save(phone::TOLD, rays::world.room as i64 * 4, str("back", if adds { 1 } else { 0 }, "_", 100 + k, ".rgba")); } }
        if k == 144 { print("from ", phone::eye_info(-1, 3), " m away, ", phone::eye_info(-1, 10), " of ", phone::strokes(), " strokes matter"); }
    }
    let m = rays::compared(1, true, 30);
    print("back again: the tree learned old strokes ", again, " times; wrong %: shape ", m.far_shape as f32, " light ", m.far_light as f32, " not seen ", m.guess as f32, " yardstick itself ", m.other as f32);
    if again == 0 || m.far_shape > 2.5 || m.far_light > 4 { print("  WRONG"); return 1; }
    return 0;
}

fn kosmos_file() -> i32 {
    var wrong: i32 = 0;
    fly::start(1.7);
    kosmos::start_new();
    var out: u8[>..<] = [];
    kosmos::bytes(out);
    print("an empty kosmos: ", out.len, " bytes");
    var random: u32 = 12345;
    var drawn = 0; var length = 0.0;
    let sizes: f64[6] = [1.7, 0.004, 1.0e-9, 1.0e-40, 200.0, 1.0e6];
    for size, j in sizes {
        while size < fly::way * 0.99 { if !fly::zoom(0.45, 0.6, min(fly::way / size, 1.7)) { break; } }
        while size > fly::way * 1.01 { if !fly::zoom(0.45, 0.6, max(fly::way / size, 0.6)) { break; } }
        for k in 10 {
            // half a second to a second of a finger, 120 places a second, in a curve
            let n = 60 + 6 * k; let turn = k * 0.7; let wide = 0.03 + 0.01 * (k % 4);
            phone::strokes_until(phone::strokes());
            for i in n {
                let t = i / 120.0;
                random = random * 1664525 + 1013904223; let a = ((random >> 16) & 255) / 255.0 - 0.5; let b = ((random >> 8) & 255) / 255.0 - 0.5;
                let x = 0.5 + 0.3 * cos(turn + 2 * t) * (0.6 + 0.4 * t) + a * 0.004; let y = 0.55 + 0.2 * sin(turn + 2.6 * t) + b * 0.004;
                let d = fly::through(x, y);
                let far = fly::pick(d);
                if far < 0 { continue; }
                if i == 0 || !kosmos::hand.down { kosmos::hand_down(k % 3 == 2, kosmos::thick(wide * far * rays::world.width * rays::world.size), d * far); } else { kosmos::hand_moves(d * far, i == n - 1); }
            }
            kosmos::hand_up();
            drawn += 1;
        }
        phone::strokes_until(-1);
        kosmos::bytes(out);
        print("  after ", drawn, " strokes, the last ones ", size, " m away: ", phone::strokes(), " pieces, ", kosmos::strokes.len, " bytes of strokes, the file ", out.len, " bytes");
    }
    let sum = phone::strokes_sum(); let many = phone::strokes(); let here = phone::land_here();
    print("  that is ", (kosmos::strokes.len as f64 / drawn) as f32, " bytes for a stroke of the finger, ", (kosmos::strokes.len as f64 / many) as f32, " for a piece");
    kosmos::save();
    if !kosmos::file_done() { print("  WRONG: the file could not be written"); wrong += 1; }
    fly::start(100);
    kosmos::start_new();
    if !kosmos::load() { print("  WRONG: the file could not be opened"); return 1; }
    if phone::strokes_sum() != sum || phone::strokes() != many { print("  WRONG: other strokes than before"); wrong += 1; }
    print("  opened again: ", phone::strokes(), " pieces, the same to the last bit: ", phone::strokes_sum() == sum, "; the eye is ", phone::land_here(), " m above the ground, it was ", here);
    if abs(phone::land_here() / here - 1) > 0.01 { print("  WRONG: the eye is somewhere else"); wrong += 1; }
    var again: u8[>..<] = [];
    kosmos::bytes(again);
    if again[..] != out[..] { print("  WRONG: saved again, it is another file, ", again.len, " bytes"); wrong += 1; }
    // Broken files: never a crash, never a wrong kosmos
    var bad = 0;
    for i in out.len { let old = again[i]; again[i] = old ^ 64; if kosmos::open(again[..]) { bad += 1; } again[i] = old; }
    for i in 40 { if kosmos::open(again[..i * again.len / 40]) { bad += 1; } }
    if bad > 0 { print("  WRONG: ", bad, " broken files were taken for good ones"); wrong += 1; }
    return wrong;
}

// Light that bounces: what the picture knows after two seconds, against many long paths from every pixel. 0: standing on the ground, 1: low sun in a carved cave, 2: in a small deep place,
// 3: the furnace: white stone under a white sky. Whatever its shape is, everything there has to be exactly as bright as the sky. 4: the whole moon.
fn light(which: i64) -> i32 {
    var wrong: i32 = 0;
    rays::lights = true;
    fly::real_sun();
    let sizes: f64[6] = [1.7, 1.7, 1.0e-12, 1.7, 3.0e6, 1.7];           // 5: as 0, three times as long
    fly::start(1.7);
    go_to_size(sizes[which]);
    if which == 1 || which == 3 {            // a deep hole, and in it one looks at the shadow
        for k in 14 { let a = 0.35 + 0.3 * (k % 4) / 3.0; stroke_at(-1, a, 0.5 + 0.012 * k, a + 0.05, 0.5 + 0.02 * k, 0.16); }
        rays::edited = -1;
        fly::zoom(0.5, 0.55, 2);
    }
    rays::furnace = which == 3;
    fly::look();
    let nowhere: rays::Pose[>..] = [];
    rays::build_at(nowhere[..], 20, 1);
    let start = phone::now();
    var rays_all = 0;
    let long = if which == 5 || which == 2 { 720 } else { 240 };
    for k in long {
        fly::look();
        if !phone::begin() { return 1; }
        rays::picture(rays::Share { check: 512, .. }, k == 0, false);
        if !phone::end() { return 1; }
        rays_all += rays::count_of(rays::world.turn - 1).bounces;
        rays::get_used(rays::world.turn - 1, 0.05);
        rays::debug = k == 239; if k == 4 || k == 20 || k == 60 || k >= 238 { if phone::begin() { phone::copy_picture(false, phone::TOLD); phone::end(); phone::save(phone::TOLD, rays::world.room as i64 * 4, str("light", which, "_", k, ".rgba")); } }
        if phone::now() - start > (if which == 5 || which == 2 { 25.0 } else { 15.0 }) { print("  only ", k, " pictures"); break; }
    }
    let ms = (phone::now() - start) * 1000 / long;
    // The proof: into the memory of the picture before
    let newest = rays::world.places[1 - rays::world.slot]; let other = rays::world.places[rays::world.slot];
    var p = rays::sunlight(rays::push(rays::world.eye, rays::world.eye));
    p.at_now = newest; p.at_before = other; p.flags = if rays::furnace { 256 } else { 0 };
    var many = 0;
    for i in 12 {                            // first of all, the stone that these paths need is made
        if !phone::begin() { return 1; }
        p.shift_x = 0; p.turn = i as! i32; rays::all(rays::world.pipes.proof, p); phone::then();
        var m = p;
        m.reach = 1; m.flags = 4; m.wishes = 60000;
        phone::run(rays::world.pipes.plan, m, 1, 1); phone::then(); phone::run_counted(rays::world.pipes.make, m, phone::CONTROL, 16); phone::then();
        if !phone::end() { return 1; }
    }
    for i: i64 in 32..48 { phone::set_word(phone::TOLD, i, 0); }
    let begin = phone::now();
    while many < 256 && phone::now() - begin < 20 {
        if !phone::begin() { return 1; }
        for i in 4 { p.shift_x = many as! i32; rays::all(rays::world.pipes.proof, p); phone::then(); many += 1; }
        if !phone::end() { return 1; }
    }
    let lost = phone::word(phone::TOLD, 45) / max(many, 1) as f64 / rays::world.pixels;
    p.shift_x = many as! i32; p.flags = p.flags | 512; p.reach = if which == 3 { 0.5 } else if which == 1 { 6.0 } else { 10.0 };
    if !phone::begin() { return 1; }
    rays::all(rays::world.pipes.proof, p); phone::then();
    if !phone::end() { return 1; }
    let w = phone::TOLD; let n = max(phone::word(w, 42), 1) * 4096.0;
    let here = phone::word(w, 40) / n; let right = phone::word(w, 41) / n; let off = phone::word(w, 43) / max(phone::word(w, 44), 1) / 4096.0;
    print("light ", which, ": ", rays_all / long, " rays a picture, ", ms as f32, " ms each here; as bright as ", here as f32, ", right is ", right as f32, " (", many, " paths a pixel); the patches are off by ", (100 * off / max(right, 0.000001)) as f32, " % on average; the eye makes it ", rays::exposure as f32, " times as bright; paths that met stone not made yet: ", (100 * lost) as f32, " %");
    if phone::begin() { phone::copy_picture(false, phone::TOLD); phone::end(); phone::save(phone::TOLD, rays::world.room as i64 * 4, str("proof", which, ".rgba")); }
    // A white wall in the sun has 1 to 2: a hundredth of that nobody can see
    if abs(here - right) > 0.1 * right + 0.01 || off > 0.3 * right + 0.01 || (which == 3 && abs(here - 1) > 0.05) { print("  WRONG"); wrong += 1; }
    var text: u8[>..] = [];
    phone::trouble(text);
    if text.len > 0 { print("WRONG: ", text); wrong += 1; }
    return wrong;
}
// On the way out, as the player sees it: the ground, the whole moon, a point with a ring, the sun as a disc, as a point. Only pictures, and that nothing breaks. 81: the same on the phone's size.
// What the light of the game costs, against the parts whose cost on the phone is known: the same place, without it, with it but without its rays, and with 1000 of them.
fn light_cost() -> i32 {
    fly::real_sun(); fly::start(1.7);
    fly::look();
    let nowhere: rays::Pose[>..] = [];
    rays::build_at(nowhere[..], 25, 1);
    for way in 4 {
        rays::lights = way > 0;
        var parts: f64[>..] = [];
        var rays_all = 0;
        for k in 26 {
            fly::look();
            if !phone::begin() { return 1; }
            rays::picture(rays::Share { check: 512, bounces: if way == 1 { 0 } else if way == 2 { 1000 } else { 4000 }, .. }, k == 0, false);
            if !phone::end() { return 1; }
            if k >= 8 { for j in 6 { parts.push(phone::ms(j as! i32)); } rays_all += rays::count_of(rays::world.turn - 1).bounces; }
        }
        let names: const u8[:][4] = ["without light", "light, no rays", "light, some rays", "light, more rays"];
        var text: u8[>..] = [];
        text.append(names[way]); text.append(": rays "); numbers::put(text, rays_all / 18.0, 0);
        let titles: const u8[:][6] = [" | move ", " settle ", " rays ", " light ", " make ", " colour "];
        for j in 6 { text.append(titles[j]); numbers::put(text, numbers::middle(numbers::every(parts, 6, j)), 3); }
        print(text);
    }
    return 0;
}

// Would the game hold 120 pictures a second? The finger moves as a person's would, src/hold.goose decides as on the phone, and each part is given the time that it took on the
// owner's phone in run 3 (docs/11): a pixel 2.0 + 3.6 + 0.8 billionths of a second, a ray 137, a node 390. What is new since then is reckoned from what it costs on this computer
// against those parts (`light_cost`). So this is an estimate, and no proof.
fn game(which: i64, seconds: f64) -> i32 {
    let names: const u8[:][5] = ["zooming in, as fast as it gets", "zooming out, as fast as it gets", "pulling and turning", "carving", "standing in a cave"];
    rays::lights = true;
    fly::real_sun(); kosmos::start_new(); fly::start(1.7);
    if which == 1 { go_to_size(1.0e-4); }
    if which == 4 { for k in 14 { let a = 0.35 + 0.3 * (k % 4) / 3.0; stroke_at(-1, a, 0.5 + 0.012 * k, a + 0.05, 0.5 + 0.02 * k, 0.16); } rays::edited = -1; }
    fly::look();
    let nowhere: rays::Pose[>..] = [];
    rays::build_at(nowhere[..], 60, 1);            // it ends when the stone is ready
    rays::set_size(hold::least_size());
    var h = hold::Hold { .. };
    var cost: f64[>..] = []; var pixels: f64[>..] = []; var counts: rays::Count[>..] = []; var rooms: f64[>..] = []; var sums: f64[>..] = [];
    let more = 569344.0 / rays::world.room; // the small pictures count as if they were as large as on the phone

    var width = 0.0; var fine = 0.0; var nodes = 0.0; var late = 0.0; var edits = 0.0; var bounced = 0.0; var worst = 1.0; var braked = 0.0;
    let start = phone::now();
    var i = 0;
    while i < (seconds * 120) as i64 && phone::now() - start < 32 {
        if counts.len >= 4 { let n = counts.len - 3; hold::learned(h, cost[n * 7..n * 7 + 7], counts[n], pixels[n], rooms[n]); }
        let t = i / 120.0;
        if which < 2 { if !fly::zoom(0.5, 0.6, exp((if which == 0 { 3.0 } else { -3.0 }) * h.brake / 120)) { print("  WRONG: no way on"); return 1; } }
        if which == 2 { let v = 0.6 * sin(t * 2.5) / 120; fly::pull(0.5, 0.6, 0.5 + v, 0.6 + 0.4 * v); fly::around(0.5, 0.6, 0.8 * cos(t * 1.7) / 120, 0.2 * cos(t * 3) / 120); }
        if which == 3 && i < 300 {
            // A finger draws circles, two a second, one stroke for each half second
            let x = 0.5 + 0.25 * cos(t * 4 * PI); let y = 0.6 + 0.12 * sin(t * 4 * PI);
            let part = i % 60;
            if part == 0 { phone::strokes_until(phone::strokes()); }
            let d = fly::through(x, y); let far = fly::pick(d);
            if far > 0 {
                if part == 0 { kosmos::hand_down(false, kosmos::thick(0.06 * far * rays::world.width * rays::world.size), d * far); } else { kosmos::hand_moves(d * far, part == 59); }
            }
            if part == 59 { kosmos::hand_up(); phone::strokes_until(-1); }
        }
        let s = hold::choose(h);
        fly::look();
        if !phone::begin() { return 1; }
        rays::picture(s, i == 0, false);
        if !phone::end() { return 1; }
        let c = rays::count_of(rays::world.turn - 1);
        let n = rays::world.pixels as f64;
        let one = hold::on_phone(c, s.wishes, n);
        var sum = 0.0;
        for x in one { sum += x; cost.push(x); }
        counts.push(c); pixels.push(n); rooms.push(if s.room > 0 { s.room } else { 1e9 });
        if i > 5 { sums.push(sum); width += n; fine += h.fine; nodes += c.wishes; edits += c.edits; bounced += c.bounces; worst = max(worst, h.fine); braked += h.brake; if sum > 8.333 { late += 1; } }
        if which == 3 && i % 60 == 40 || i == (seconds * 120) as i64 - 1 { phone::begin(); phone::copy_picture(false, phone::TOLD); phone::end(); phone::save(phone::TOLD, rays::world.room as i64 * 4, str("game", which, "_", rays::world.width, "_", 1000 + i, ".rgba")); }
        i += 1;
    }
    let k = max(sums.len, 1) as f64;
    var text: u8[>..] = [];
    let v = [i / 120.0, numbers::middle(sums), numbers::at_share(sums, 0.99), 100 * late / k, 100 * width / k / rays::world.room, fine / k, worst, more * nodes / k, more * edits / k, more * bounced / k, 100.0 * phone::word(phone::CONTROL, 0) / rays::world.most];
    let t: const u8[:][11] = [": ", " s, ms ", ", slowest of 100 ", ", late % ", "; pixels % ", ", voxel ", ", largest ", "; nodes asked ", ", made again ", ", bounced rays ", ", memory % "];
    text.append(names[which]);
    for x, j in v { text.append(t[j]); numbers::put(text, x, if j == 0 || j == 3 || j == 5 { 1 } else if j < 3 || j == 6 { 2 } else { 0 }); }
    print(text);
    text.clear(); text.append("  brake "); numbers::put(text, h.brake, 2); text.append(", on average "); numbers::put(text, braked / k, 2); text.append(", ms:");
    let parts: const u8[:][7] = [" move ", ", settle ", ", rays ", ", light ", ", make ", ", colour ", ", enlarge "];
    for j in 7 { var all = 0.0; for q in 6..counts.len { all += cost[q * 7 + j]; } text.append(parts[j]); numbers::put(text, all / k, 2); }
    var all = rays::Count { .. }; for c, q in counts { if q > 5 { rays::add(all, c); } }
    let per = 0.01 * width;
    text.append("; of the pixels %:"); numbers::put(text, all.holes / per, 1); text.append(" new,"); numbers::put(text, all.poor / per, 1); text.append(" nearly right,"); numbers::put(text, all.rays / per, 1); text.append(" rays,"); numbers::put(text, all.suns / per, 1); text.append(" to the sun,"); numbers::put(text, all.scouts / per, 1); text.append(" ahead,"); numbers::put(text, all.missing / per, 1); text.append(" missing");
    print(text);
    let m = rays::compared(1, false, 0);         // fast is not enough: pixels that began below the ground once ate their way through the picture, and only a look at it showed that
    print("  its last picture, wrong %: shape ", m.far_shape as f32, " light ", m.far_light as f32, " coarse ", m.later as f32, ", in blotches ", m.blotch as f32, ", in small ones ", m.small as f32, "; far below the ground ", m.below as f32, ", hanging above it ", m.above as f32);
    if 100 * late / k > 3 { print("  WRONG: this would not hold 120"); return 1; }
    if m.below > 0.5 || m.above > 3 { print("  WRONG: points beside the ground"); return 1; }
    if m.blotch > (if which == 3 && seconds > 2.5 { 6 } else { 10 }) || m.far_shape > 7 {      // half a second after the finger was lifted, the carved stone has to be fine
        print("  WRONG: this is not the right picture"); return 1;
    }
    return 0;
}

fn far_out(which: i64) -> i32 {
    rays::lights = true;
    fly::real_sun();
    let sizes: f64[7] = [1.7, 300.0, 1.0e5, 6.0e6, 3.0e9, 3.0e11, 1.0e18];
    fly::start(1.7);
    for size, i in sizes {
        if which == 1 && (i == 1 || i == 2 || i == 6) { continue; }
        go_to_size(size);
        if i == 5 { fly::look(); fly::turn_to(rays::star); }              // look for the sun
        fly::look();
        let nowhere: rays::Pose[>..] = [];
        rays::build_at(nowhere[..], 4, 1);
        for k in 40 {
            fly::look();
            if !phone::begin() { return 1; }
            rays::picture(rays::Share { check: 512, .. }, k == 0, false);
            if !phone::end() { return 1; }
            rays::get_used(rays::world.turn - 1, 0.05);
        }
        if phone::begin() { phone::copy_picture(false, phone::TOLD); phone::end(); phone::save(phone::TOLD, rays::world.room as i64 * 4, str("out", which, "_", i, ".rgba")); }
    }
    var text: u8[>..] = [];
    phone::trouble(text);
    if text.len > 0 { print("WRONG: ", text); return 1; }
    return 0;
}
fn go_to_size(size: f64) {
    while size < fly::way * 0.99 { if !fly::zoom(0.5, 0.5, min(fly::way / size, 1.7)) { break; } }
    while size > fly::way * 1.01 { if !fly::zoom(0.5, 0.5, max(fly::way / size, 0.6)) { break; } }
}

// The memory that forgets: a long way over the ground, or a long zoom, needs far more stone than fits. Nothing may be built anew, and the picture must stay right.
fn forgets(which: i64) -> i32 {
    let way = which % 2;
    fly::start(1.7);
    fly::look();
    if !phone::begin() { return 1; }
    rays::start_tree();
    rays::picture(rays::Share { all: true, .. }, true, false);
    if !phone::end() { return 1; }
    let begin = phone::now();
    var wrong: i32 = 0; var most = 0.0; var asked = 0; var k = 0; var shape = 0.0; var light = 0.0; var coarse = 0.0; var checks = 0.0; var worst = 0.0;
    while k < 640 {
        for i in 40 {
            if way == 0 { let v = fly::ahead - fly::up_here() * rays::dot(fly::ahead, fly::up_here()); fly::go(rays::unit(v) * 0.4); fly::keep_clear(1.5); }          // 48 m/s
            else { fly::zoom(0.5, 0.5, if k / 400 % 2 == 0 { 1.04 } else { 1 / 1.04 }); }
            fly::look();
            if !phone::begin() { return 1; }
            rays::picture(rays::Share { check: 1024, wishes: 2000, .. }, false, false);
            if !phone::end() { return 1; }
            asked += rays::count_of(rays::world.turn - 1).wishes;
            most = max(most, phone::word(phone::CONTROL, 0) as f64 / rays::world.most);
            k += 1;
        }
        let m = rays::compared(1, false, 0);
        shape += m.far_shape; light += m.far_light; coarse += m.later; checks += 1; worst = max(worst, m.other);
        if k % 160 == 0 { print("  picture ", k, ": shape ", m.far_shape as f32, " light ", m.far_light as f32, " coarse ", m.later as f32, " yardstick itself ", m.other as f32, ", full ", floor(100 * phone::word(phone::CONTROL, 0) as f64 / rays::world.most) as i64, " %"); }
    }
    print("the memory that forgets, ", if way == 0 { "over the ground" } else { "zooming in and out" }, ": ", k, " pictures, at ", fly::way, " m, ", phone::word(phone::CONTROL, 16) as i64, " nodes made, room for ", rays::world.most, ", at most ", floor(100 * most) as i64, " % full, now ", floor(100 * phone::word(phone::CONTROL, 0) as f64 / rays::world.most) as i64, " %, blocks moved up to now ", phone::word(phone::CONTROL, 32) as i64, ", full: ", phone::word(phone::CONTROL, 2) as i64);
    print("  on average wrong %: shape ", (shape / checks) as f32, " light ", (light / checks) as f32, " coarse ", (coarse / checks) as f32, " yardstick itself at most ", worst as f32, "; asked for ", asked / k, " nodes a picture");
    if worst > 0.5 { print("  WRONG"); wrong = 1; }
    var text: u8[>..] = [];
    phone::trouble(text);
    if text.len > 0 { print("WRONG: ", text); wrong += 1; }
    if phone::begin() { phone::copy_picture(false, phone::TOLD); phone::end(); phone::save(phone::TOLD, rays::world.room as i64 * 4, str("forgets", way, ".rgba")); }
    return wrong;
}
