// Stage 0 without a phone: the same tests on a computer, without a window. For tests/run.py; its speed says nothing about a phone.
import std;
import phone;
import rays;
import numbers;
import math;
import hold;
import vec;
import deep;
import kosmos;
import person;

// Gives back how many things were wrong. `only`: 0 to 3 one view, 4 to 7 a pretend phone, 8 to 10 the memory, from 100 on a replay (all below), -1 all views.
// `fine`: the largest voxel, in pixels.
export fn pc_check(software: bool, only: i32, fine: f64) -> i32 {
    var text: u8[>..] = [];
    if !phone::gpu_open() || !rays::open(software, false) || !rays::find_ground() { phone::trouble(text); print(text); return 1; }
    phone::gpu_about(text);
    print(text);
    print("the ground is ", rays::world.ground / rays::UNIT, " m above the smooth ball");
    var wrong: i32 = 0;
    let all = rays::views();
    if only == 40000 { return person::again(software); }
    if only > 40000 { return person::crowd(only - 40000); }
    if only >= 30000 { return person::felt(only - 30000); }
    if only >= 22000 { return person::endure(only - 22000, 2); }
    if only >= 21000 { return person::endure(only - 21000, 0); }
    if only >= 20000 { return person::endure(only - 20000, 1); }
    if only >= 6000 { return person::deepest(only - 6000); }
    if only >= 5000 { return person::zoomed(only - 5000); }
    if only >= 4000 { return person::session(); }
    if only >= 3000 { return outward(); }
    if only >= 2000 { return hand(only - 2000); }
    if only >= 1000 { return dive(only - 1000); }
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

// A made-up phone, to see if the picture rate would hold: how long each part would take there, from what the owner's phone measured (on_phone in hold.goose).
// 0: as measured. 1: everything twice as slow. 2: the chip lowers its clock when it has little to do. 3: it gets hot in the middle and slows down to 60 %.
fn pretend(kind: i32) -> i32 {
    let names: const u8[:][4] = ["as measured", "twice as slow", "clock goes up and down", "gets hot"];
    let v = rays::views();
    let made = rays::build(v[3], 1, 10000);
    print("pretend phone, ", names[kind], ": ", made.nodes, " nodes");
    var h = hold::Hold { .. };
    var cost: f64[>..] = []; var pixels: f64[>..] = []; var counts: rays::Count[>..] = []; var rooms: f64[>..] = [];
    var clock = 1.0;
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
            let slower = (if kind == 1 { 2.0 } else { 1.0 }) / clock * (if kind == 3 && counts.len > 300 { 1 / 0.6 } else { 1.0 });
            var one = hold::on_phone(c, s.wishes, n);
            for j in 7 { one[j] *= slower; }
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
    let names: const u8[:][7] = ["looking around", "turning fast", "walking fast", "slow, 0.9 m/s", "jog, 2.5 m/s", "sprint, 8 m/s", "standing still"];
    let place = [rays::moving(way, 0)];
    let made = rays::build_at(place[..], 10000, 1);
    rays::set_size(hold::first_size());
    var h = hold::Hold { .. };
    var cost: f64[>..] = []; var pixels: f64[>..] = []; var counts: rays::Count[>..] = []; var rooms: f64[>..] = [];
    var sums: f64[>..] = [];
    var speed = if clock > 0 { clock } else { 1.0 };
    var halves = 0; var share = 0.0; var least = 1.0; var fine = 0.0; var asked = 0.0; var width = 0.0; var late = 0.0; var drawn = 0.0; var scouts = 0.0; var unready = 0.0;
    let many = (seconds * 120) as i64 + 1;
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
        let one = hold::on_phone(c, s.wishes, n);
        var sum = 0.0;
        for x in one { sum += x / speed; cost.push(x / speed); }
        counts.push(c); pixels.push(n); rooms.push(if s.room > 0 { s.room } else { 1e9 });
        if clock == 0 { let busy = sum / 8.333; if busy < 0.75 { speed = max(speed * 0.98, 0.35); } else if busy > 0.9 { speed = min(speed * 1.08, 1); } }
        if s.half { halves += 1; }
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
             last.holes / n, last.poor / n, m.far_shape, m.far_light, m.guess, m.later, m.seen, m.seen_light, m.seen_coarse, m.blotch, phone::word(phone::TOLD, 31) * 16 / n, phone::word(phone::TOLD, 32) / n, phone::word(phone::TOLD, 33) / n, last.cracks / n, last.fills / n, last.checks / n, last.suns / n, last.lent / n, last.rays / n, 100.0 * halves / k, 100 * h.missing];
    let t: const u8[:][35] = [" ", " s, clock ", " -> ", ": ms ", " slowest ", " late % ", " | width ", " voxel ", " nodes ", " MB ", " rays % ", " ahead ", " unready % ", " holes done, least % ",
                               " | last: holes ", " poor ", " | shape ", " light ", " unseen ", " coarse ", " | SEEN ", " light ", " coarse ", " BLOTCHES ", " SMALL ", " | off: waiting ", " others ", " cracks ", " filled ", " checks ", " | light rays ", " borrowed ", " rays ", " half % ", " missing % "];
    text.append(names[way]);
    for x, j in v { text.append(t[j]); numbers::put(text, x, if j == 0 { 1 } else { 2 }); }
    print(text);
    if phone::begin() { rays::picture(rays::Share { all: false, .. }, true, false); phone::copy_picture(false, phone::TOLD); phone::end(); }
    phone::save(phone::TOLD, rays::world.room as i64 * 4, str("replay", way, "_", rays::world.width, "_right.rgba"));
    return 0;
}

// The zoom: goes down to the ground, always to the same point of the picture, and compares pictures on the way. steps: factors of 2.
fn dive(steps: i64) -> i32 {
    var wrong: i32 = 0;
    let w = &rays::world;
    let at = w.up * (rays::RADIUS + 3000000.0);
    deep::local(64, at.x, at.y, at.z);
    var right = w.side; var forward = rays::unit(w.ahead - w.up * 0.7);
    var h = 0; var by = rays::Vec { 0, 0, 0 }; var e_was: i32 = 0;
    var text: u8[>..] = [];
    for i in steps + 1 {
        rays::go_free(64, right, forward);
        if !phone::begin() { return 1; }
        let t0 = phone::now();
        rays::picture(rays::Share { check: 1024, .. }, i == 0, false);
        if !phone::end() { return 1; }
        // As fast as a finger does it: a factor of 2 in 8 pictures.
        if i > 0 { for go in 7 { deep::go(64, by, e_was); if !phone::begin() { return 1; } rays::go_free(64, right, forward); rays::picture(rays::Share { check: 1024, .. }, false, false); if !phone::end() { return 1; } } }
        if i % (max(steps / 8, 1)) == 0 {
            for go in 16 { if !phone::begin() { return 1; } rays::go_free(64, right, forward); rays::picture(rays::Share { check: 4096, .. }, false, false); if !phone::end() { return 1; } }
            phone::begin(); phone::copy_picture(false, phone::TOLD); phone::end();
            phone::save(phone::TOLD, w.room as i64 * 4, str("dive", h, ".rgba"));
            h += 1;
            kosmos::g.right = right; kosmos::g.ahead = forward; kosmos::g.up = rays::cross(right, forward);
            let t = person::against_the_rule("", -1, 3);
            print("  against the rule: off ", t.off, " %, dark ", t.dark, " %, light ", t.light, " %, in the shade ", t.shade, " %");
            let m = rays::compared(1, false, 0);
            print("after ", i, " halvings: unit 2^", rays::eyes[w.eye].e, ", near ", deep::near(false), "; wrong %: shape ", m.shape, " light ", m.light, " | ", m.far_shape, " ", m.far_light, " guess ", m.guess, " sky ", m.sky, " later ", m.later, "; a person sees ", m.seen, ", blotches ", m.blotch, "; yardstick ", m.other, "; nodes ", phone::word(phone::CONTROL, 0), ", trees ", w.switched + 1);
            if m.far_shape > 2 || m.far_light > 5 || m.guess > 0.5 { print("  WRONG"); wrong += 1; }
        }
        var n = rays::Vec { 0, 0, 0 };
        let far = deep::cast(forward, w.size, -1, n);
        if far < 0 { print("  WRONG: nothing to zoom to"); return wrong + 1; }
        by = forward * (far * 0.0625); e_was = rays::eyes[w.eye].e;
        deep::go(64, by, e_was);
    }
    phone::trouble(text);
    if text.len > 0 { print("WRONG: ", text); wrong += 1; }
    phone::gpu_close();
    return wrong;
}

// The hand: zooms in so many halvings, then carves and adds while the picture goes on. The picture and the tree must be the same as with a tree that is made anew.
fn hand(halvings: i64) -> i32 {
    var wrong: i32 = 0;
    let w = &rays::world;
    let at = w.up * (rays::RADIUS + 3000000.0);
    deep::local(64, at.x, at.y, at.z);
    let right = w.side; let forward = rays::unit(w.ahead * 0.9 - w.up * 0.9); let up = rays::cross(right, forward);
    let usual = rays::Share { check: 1024, .. };
    var n = rays::Vec { 0, 0, 0 };
    for i in halvings + 1 {
        rays::go_free(64, right, forward);
        if !phone::begin() { return 1; }
        rays::picture(usual, i == 0, false);
        if !phone::end() { return 1; }
        let far = deep::cast(forward, w.size, -1, n);
        if far < 0 { print("  WRONG: nothing to zoom to"); return 1; }
        let half = forward * (far * 0.5);
        deep::go(64, half, rays::eyes[w.eye].e);
    }
    for go in 60 { if !person::one_more(64, right, forward, usual) { return 1; } }
    var names = 0;
    let kinds: i32[3] = [2, 1, 2];
    for kind in kinds {
        // From the left to the right over the middle of the picture, 12 pictures long. The ball is as large as a tenth of the way to the stone.
        let e = rays::eyes[w.eye].e;
        var stroke: i32 = -1;
        var most_stale: i64 = 0; var most_cut: i64 = 0; var none_before = deep::strokes();
        for k in 12 {
            let d = rays::unit(forward + right * ((k as f64 - 6) * 0.03) + up * ((names as f64 - 1) * 0.12));
            let far = deep::cast(d, w.size, none_before, n);
            if far < 0 { print("  WRONG: the hand finds no stone"); return 1; }
            let to = d * far;
            deep::same(65, 64); deep::go(65, to, rays::eyes[w.eye].e);
            if k % 4 == 0 { if stroke >= 0 { deep::same(66, 67); } else { deep::same(66, 65); } stroke = deep::stroke(kind, log2(far * 0.1) + rays::eyes[w.eye].e, 66, 65, false); } else { deep::stroke_to(stroke, 65); }
            deep::same(67, 65);
            if !person::one_more(64, right, forward, usual) { return 1; }
            let c = rays::count_of(w.turn - 1);
            most_stale = max(most_stale, c.stale); most_cut = max(most_cut, c.recut);
            if k == 11 { print("  the last picture of it: ", c); }
        }
        person::shot(str("hand", names, "a.rgba"));
        let soon = rays::compared(1, false, 0);
        for go in 20 { if !person::one_more(64, right, forward, usual) { return 1; } }
        person::shot(str("hand", names, "b.rgba"));
        let m = rays::compared(1, false, 0);
        print((if kind == 1 { "added" } else { "carved" }), " at 2^", e, ": most pixels ", most_stale, ", most nodes ", most_cut, "; at once: shape ", soon.shape, " light ", soon.light, " | ", soon.far_shape, " ", soon.far_light, " guess ", soon.guess,
              "; later: shape ", m.shape, " light ", m.light, " | ", m.far_shape, " ", m.far_light, " guess ", m.guess, " sky ", m.sky, " yardstick ", m.other, "; exposure ", w.exposure, "; nodes ", phone::word(phone::CONTROL, 0));
        if m.far_shape > 1 || m.far_light > 3 || m.guess > 0.5 { print("  WRONG: not the same as from zero"); wrong += 1; }
        names += 1;
    }
    // And now with a tree that has never seen how it was before.
    let m = rays::compared(1, true, 100);
    print("against a new tree: shape ", m.shape, " light ", m.light, " | ", m.far_shape, " ", m.far_light, " guess ", m.guess, " unsure ", w.unsure);
    for go in 20 { if !person::one_more(64, right, forward, usual) { return 1; } }
    person::shot("hand_new.rgba");
    if m.far_shape > 1 || m.far_light > 3 || w.unsure { print("  WRONG: the tree after the hand is not the same as a new one"); wrong += 1; }
    var text: u8[>..] = [];
    phone::trouble(text);
    if text.len > 0 { print("WRONG: ", text); wrong += 1; }
    phone::gpu_close();
    return wrong;
}

// The other way: out into space, up to a distance where a galaxy would be small. Then a look at the sun.
fn outward() -> i32 {
    var wrong: i32 = 0;
    let w = &rays::world;
    let far: f64[12] = [30, 3000, 300000, 3000000, 30000000, 3e8, 6e9, 1.5e11, 1.5e13, 9.46e15, 9.46e20, 9.46e24];      // metres above the ground
    let right = w.side;
    var h = 0;
    for metres, i in far {
        let out = rays::unit(w.up + w.sun * 0.8);
        let at = out * (rays::RADIUS + (metres + 1500) * rays::UNIT);
        deep::local(64, at.x, at.y, at.z);
        let down = rays::unit(out * -1.0 + (if metres < 1000 { w.ahead * 1.2 } else { w.ahead * 0.0 }));
        let r = rays::unit(rays::cross(down, w.ahead + w.up * 0.01));
        if !phone::begin() { return 1; }
        rays::go_free(64, r, down);
        rays::picture(rays::Share { check: 1024, .. }, i == 0, false);
        if !phone::end() { return 1; }
        for go in 40 { if !person::one_more(64, r, down, rays::Share { check: 1024, .. }) { return 1; } }
        person::shot(str("out", h, ".rgba"));
        h += 1;
        let m = rays::compared(1, false, 0);
        print(metres, " m up: unit 2^", rays::eyes[w.eye].e, "; wrong %: shape ", m.shape, " light ", m.light, " | ", m.far_shape, " ", m.far_light, " guess ", m.guess, " sky ", m.sky, "; yardstick ", m.other, "; exposure ", w.exposure);
        if m.far_shape > 2 || m.far_light > 5 || m.guess > 0.5 { print("  WRONG"); wrong += 1; }
    }
    // The sun, from the ground, from ten times as near as the planet, and from far away.
    for part, i in [0.0, 0.9, 0.99] {
        let from = if i == 0 { w.up * (rays::RADIUS + 1500 * rays::UNIT) } else { w.sun * (rays::SUN_FAR * part) };
        deep::local(64, from.x, from.y, from.z);
        let ahead = rays::unit(w.sun + w.up * 0.05); let r = rays::unit(rays::cross(ahead, w.up)); 
        for go in 30 { if !person::one_more(64, r, ahead, rays::Share { check: 1024, .. }) { return 1; } }
        person::shot(str("sun", i, ".rgba"));
    }
    var text: u8[>..] = [];
    phone::trouble(text);
    if text.len > 0 { print("WRONG: ", text); wrong += 1; }
    phone::gpu_close();
    return wrong;
}
