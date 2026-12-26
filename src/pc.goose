// Stage 0 without a phone: the same tests on a computer, without a window. For tests/run.py; its speed says nothing about a phone.
import std;
import phone;
import rays;
import numbers;
import math;
import hold;
import fly;

// Gives back how many things were wrong. `only`: 0 to 3 one view, 4 to 7 a pretend phone, 8 to 10 the memory, from 100 on a replay (all below), -1 all views.
// `fine`: the largest voxel, in pixels.
export fn pc_check(software: bool, only: i32, fine: f64) -> i32 {
    var text: u8[>..] = [];
    rays::roomy = only == 42 || only == 43;     // the same as 40 and 41, but nothing has to be forgotten
    if !phone::gpu_open() || !rays::open(software) || !rays::find_ground() { phone::trouble(text); print(text); return 1; }
    phone::gpu_about(text);
    print(text);
    print("the ground is ", rays::world.ground / rays::UNIT, " m above the smooth ball");
    var wrong: i32 = 0;
    let all = rays::views();
    if only >= 20 && only < 40 { return depth(only - 20); }
    if only >= 40 && only < 50 { return forgets(only - 40); }
    if only >= 100 { return replay(only / 100 - 1, (only % 100) / 10.0, fine); }
    if only >= 8 { return fits(only - 8); }
    if only >= 4 { return pretend(only - 4); }
    for v, i in all {
        if only >= 0 && only != i { continue; }
        let made = rays::build(v, 3, 10000);
        print(v.name, ": ", made);
        if made.full { print("  WRONG: the memory for nodes is too small"); wrong += 1; }
        for way in 1..(if software { 3 } else { 2 }) {
            let t = rays::tell(way);
            print("  way ", way, ": ", t);
            if way == 1 && !rays::is_right(t, rays::right(i, software)) { print("  WRONG: this is not the stone. Right is: ", rays::right(i, software)); wrong += 1; }
            if way > 1 && t.wrong > 0.5 { print("  WRONG: not the same picture as from zero"); wrong += 1; }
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

// The zoom without an end: the eye goes down to a size (or out to it), the stone is made there, then somebody zooms on while the pictures are drawn as in the app.
// Is the last moving picture the same as one from zero?
fn depth(which: i64) -> i32 {
    let sizes: f64[10] = [1.7, 0.001, 1.0e-12, 1.0e-30, 1.0e-90, 1.0e-250, 30000.0, 3.0e6, 1.0e9, 1.0e21];
    let size = sizes[which];
    fly::start(1.7);
    while size < fly::way * 0.99 { if !fly::zoom(0.5, 0.5, min(fly::way / size, 1.7)) { break; } }
    while size > fly::way * 1.01 { if !fly::zoom(0.5, 0.5, max(fly::way / size, 0.6)) { break; } }
    fly::look();
    var rounds = 0; var missing = 0;
    let begin = phone::now();
    for r in 3000 {
        if !phone::begin() { return 1; }
        if r == 0 { rays::start_tree(); }
        rays::picture(rays::Share { all: true, .. }, true, false);
        if !phone::end() { return 1; }
        rounds += 1;
        missing = rays::count_of(rays::world.turn - 1).missing;
        if missing <= rays::few() { break; }
        if r % 40 == 39 { print("  round ", r + 1, ": missing ", missing, ", asked for ", rays::count_of(rays::world.turn - 1).wishes, ", nodes ", phone::word(phone::CONTROL, 0) as i64, " full ", phone::word(phone::CONTROL, 2) as i64); }
        if phone::now() - begin > 40 { print("  WRONG: still not finished"); return 1; }
    }
    let eye = rays::world.eye as! i32;
    print("the view is ", size, " m from the stone (", phone::eye_info(eye, 3), "), bands ", phone::eye_info(eye, 0), " to ", phone::eye_info(eye, 1), ": ", rounds, " rounds, ", (phone::now() - begin) as f32, " s, ", phone::word(phone::CONTROL, 16) as i64, " nodes made, ", missing, " missing");
    let first = rays::compared(1, false, 0);
    print("  standing still, wrong %: shape ", first.far_shape, " light ", first.far_light, " yardstick itself ", first.other, " sky ", first.sky);
    var wrong: i32 = 0;
    if first.far_shape > 0.5 || first.other > 0.5 { print("  WRONG"); wrong += 1; }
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
        let four = (4 * hold::FOR_NODES * hold::sparing() * hold::goal * 2829) as i64;
        if !phone::begin() { return 1; }
        rays::picture(rays::Share { wishes: four as! i32, fine: fine, .. }, i == 0, false);
        if !phone::end() { return 1; }
        let c = rays::count_of(rays::world.turn - 1);
        all += min(c.wishes, four); finest += fine;
        for again in 4 { fine = hold::finer(fine, c.wishes, four); }
        if i % 60 == 59 { print("  after ", (i + 1) / 30, " s: ", phone::word(phone::CONTROL, 0) * 16 / 1048576, " MB, ", all as i64, " new nodes, voxels ", floor(100 * finest / (i + 1)) / 100, " pixels"); }
    }
    if phone::word(phone::CONTROL, 2) != 0 { print("  WRONG: the memory is full"); return 1; }
    let m = rays::compared(fine, true, 10000);     // as the app does at the end
    print("  its last picture, wrong %: shape ", m.far_shape, " light ", m.far_light, ", not seen yet ", m.guess, "; the check took ", rays::world.rounds, " rounds and ", phone::word(phone::CONTROL, 0) * 16 / 1048576, " MB");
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
            let one: f64[7] = [1.6 * n * ns, 1.6 * n * ns, (phone::word(w, 1) + phone::word(w, 9)) * 1.2 * ns, phone::word(w, 6) * 100.0 * ns, min(c.wishes, s.wishes) * 380.0 * ns, 0.755 * n * ns, 570000.0 * ns / more];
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
    let names: const u8[:][3] = ["looking around", "turning fast", "walking fast"];
    let place = [rays::moving(way, 0)];
    let made = rays::build_at(place[..], 10000, 1);
    rays::set_size(hold::least_size());
    var h = hold::Hold { .. };
    var cost: f64[>..] = []; var pixels: f64[>..] = []; var counts: rays::Count[>..] = []; var rooms: f64[>..] = [];
    var sums: f64[>..] = [];
    var speed = if clock > 0 { clock } else { 1.0 };
    var share = 0.0; var least = 1.0; var fine = 0.0; var asked = 0.0; var width = 0.0; var late = 0.0; var drawn = 0.0; var scouts = 0.0; var unready = 0.0;
    let many = (seconds * 120) as i64 + 1;
    let ns = 0.000001;                        // to ms
    for i in many {
        if counts.len >= 4 { let n = counts.len - 3; hold::learned(h, cost[n * 7..n * 7 + 7], counts[n], pixels[n], rooms[n]); }
        var s = hold::choose(h);
        rays::go_to(rays::moving(way, i / 120.0));
        rays::forget();
        if !phone::begin() { return 1; }
        rays::picture(s, i == 0, true);
        if !phone::end() { return 1; }
        let c = rays::count_of(rays::world.turn - 1);
        let n = rays::world.pixels as f64;
        let one: f64[7] = [2.0 * n * ns, 3.6 * n * ns, c.rays * 137.0 * ns, 0.03 + (c.suns + c.scouts) * 137.0 * ns, 0.02 + min(c.wishes, s.wishes) * 390.0 * ns, 0.8 * n * ns, 0.68];
        var sum = 0.0;
        for x in one { sum += x / speed; cost.push(x / speed); }
        counts.push(c); pixels.push(n); rooms.push(if s.room > 0 { s.room } else { 1e9 });
        if clock == 0 { let busy = sum / 8.333; if busy < 0.75 { speed = max(speed * 0.98, 0.35); } else if busy > 0.9 { speed = min(speed * 1.08, 1); } }
        if i > 3 { sums.push(sum); share += s.holes / 65536.0; least = min(least, s.holes / 65536.0); fine += h.fine; asked += c.wishes; width += rays::world.width; drawn += 100.0 * c.rays / n; scouts += c.scouts; unready += c.unready; if sum > 8.333 { late += 1; } }
    }
    let k = max(many - 4, 1) as f64;
    phone::begin(); phone::copy_picture(false, phone::TOLD); phone::end();
    phone::save(phone::TOLD, rays::world.room as i64 * 4, str("replay", way, "_", rays::world.width, "_new.rgba"));
    let used = phone::word(phone::CONTROL, 0) * 16.0 / 1048576;
    let last = counts[counts.len - 1];
    let n = rays::world.pixels / 100.0;
    let m = rays::compared(1, true, 10000);
    var text: u8[>..] = [];
    let v = [seconds, clock, speed, numbers::middle(sums), numbers::at_share(sums, 0.99), 100 * late / k, width / k, fine / k, asked / k, used, drawn / k, scouts / k, 100 * unready / max(scouts, 1), 100 * least,
             last.holes / n, last.poor / n, m.far_shape, m.far_light, m.guess, m.later, m.seen, m.seen_light, m.seen_coarse, m.blotch];
    let t: const u8[:][24] = [" ", " s, clock ", " -> ", ": ms ", " slowest ", " late % ", " | width ", " voxel ", " nodes ", " MB ", " rays % ", " ahead ", " unready % ", " holes done, least % ",
                               " | last: holes ", " poor ", " | shape ", " light ", " unseen ", " coarse ", " | SEEN ", " light ", " coarse ", " BLOTCHES "];
    text.append(names[way]);
    for x, j in v { text.append(t[j]); numbers::put(text, x, if j == 0 { 1 } else { 2 }); }
    print(text);
    if phone::begin() { rays::picture(rays::Share { all: false, .. }, true, false); phone::copy_picture(false, phone::TOLD); phone::end(); }
    phone::save(phone::TOLD, rays::world.room as i64 * 4, str("replay", way, "_", rays::world.width, "_right.rgba"));
    return 0;
}
