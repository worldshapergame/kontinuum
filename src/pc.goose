// The app without a phone: the same tests on a computer, without a window. For tests/run.py; its speed says nothing about a phone.
import std;
import phone;
import rays;
import numbers;
import math;
import hold;
import place;
import kosmos;
import play;

// Gives back how many things were wrong. `only`: 0 to 3 one view, 4 to 7 a pretend phone, 8 to 10 the memory, from 100 on a replay (all below), -1 all views.
// `fine`: the largest voxel, in pixels.
export fn pc_check(software: bool, only: i32, fine: f64) -> i32 {
    var text: u8[>..] = [];
    if !phone::gpu_open() || !rays::open(software) || !rays::find_ground() { phone::trouble(text); print(text); return 1; }
    phone::gpu_about(text);
    print(text);
    print("the ground is ", rays::world.ground / rays::UNIT, " m above the smooth ball");
    var wrong: i32 = 0;
    let all = rays::views();
    if only >= 20 && only < 30 { return scales(only - 20, fine as i64); }
    if only >= 30 && only < 40 { return hands(only - 30); }
    if only == 40 { return played(fine, 0); }
    if only == 44 { return played(1.0 / 6, fine); }
    if only == 46 { return played(0.42, fine); }
    if only == 45 { short = 360; return played(1.0 / 6, fine); }
    if only == 48 { return played(1, fine); }
    if only == 41 { return kept(); }
    if only == 42 { return stands_at(fine as i64); }
    if only == 43 { return comes_back(); }
    if only == 47 { return only_the_eye(fine); }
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
        if i % 60 == 59 { print("  after ", (i + 1) / 30, " s: ", rays::live() * 16 / 1048576, " MB, ", all as i64, " new nodes, voxels ", floor(100 * finest / (i + 1)) / 100, " pixels"); }
    }
    if phone::word(phone::CONTROL, 2) != 0 { print("  WRONG: the memory is full"); return 1; }
    let m = rays::compared(fine, true, 10000);     // as the app does at the end
    print("  its last picture, wrong %: shape ", m.far_shape, " light ", m.far_light, ", not seen yet ", m.guess, "; the check took ", rays::world.rounds, " rounds and ", rays::live() * 16 / 1048576, " MB");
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
    let names: const u8[:][7] = ["looking around", "turning fast", "walking fast", "slow, 0.9 m/s", "jog, 2.5 m/s", "sprint, 8 m/s", "standing still"];
    let place = [rays::moving(way, 0)];
    let made = rays::build_at(place[..], 10000, 1);
    rays::set_size(hold::least_size());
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
    let used = rays::live() * 16.0 / 1048576;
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

// Stage 1: is it the same planet at every size? From the feet down into the ground without end, and out until nothing is left but a point. At each stop the picture is
// finished and then compared with what the processor works out without any tree. way: 0: down, 1: out. begin: the first stop; there are four, and between two of them things get
// 3325 times larger or smaller.
fn scales(way: i32, begin: i64) -> i32 {
    var wrong: i32 = 0;
    if place::test() != 0 { return 1; }
    rays::world.sun_there = true;
    kosmos::stand();
    let v = &kosmos::view;
    for i in begin * 20 { kosmos::zoom(v, if way != 1 { 1.5 } else { 1 / 1.5 }, 0, -0.2); kosmos::level(v, 0.2); }
    if way > 1 {                              // a furrow and a dam across it, and then down to their walls: far smaller than the hand that made them
        for i in 8 { kosmos::touch(v, 2, -0.35 + 0.1 * i, -0.2, i * 0.1); }
        kosmos::stroke.on = false;
        if way == 3 { for i in 5 { kosmos::touch(v, 1, 0, -0.4 + 0.1 * i, 1 + i * 0.1); } kosmos::stroke.on = false; }
        print("strokes: ", place::count());
    }
    var stop = 0; var again = true;
    let times = if way != 1 { 1.5 } else { 1 / 1.5 };
    for i in 400 {
        if i % 20 == 0 {
            let start = phone::now();
            var rounds = 0;
            if hold::used() > 0.3 { again = true; }
            for round in 160 {
                kosmos::look();
                if !phone::begin() { return 1; }
                if round == 0 && again { rays::start_tree(); again = false; }
                rays::forget();
                rays::picture(rays::Share { .. }, round == 0, true);
                if !phone::end() { return 1; }
                rounds += 1;
                if round > 3 && rays::count_of(rays::world.turn - 1).missing < 9 { break; }
            }
            let off = rays::depths(1);
            var text: u8[>..] = [];
            kosmos::put_length(text, kosmos::in_metres(v.high));
            text.append(str(" high, unit ", v.unit, ": ", rounds, " rounds, ", (phone::now() - start) as i64, " s, stone "));
            numbers::put(text, off[1], 1); text.append(" %, wrong "); numbers::put(text, off[0], 2); text.append(" % by "); numbers::put(text, off[2], 2);
            text.append(str(", missing ", rays::count_of(rays::world.turn - 1).missing, ", nodes ", rays::live(), " of ", phone::word(phone::CONTROL, 0)));
            print(text);
            if off[0] > 1.5 { print("  WRONG"); wrong += 1; rays::depths(0); }
            save_picture(str("scale", way, "_", (begin + stop) / 10, (begin + stop) % 10, ".rgba"));
            stop += 1;
            if stop == 4 { break; }
        }
        kosmos::zoom(v, times, 0, -0.2);
        kosmos::level(v, 0.2);
        if v.high < kosmos::LEAST + 1 || v.high > kosmos::MOST - 0.7 { break; }
    }
    var text: u8[>..] = [];
    phone::trouble(text);
    if text.len > 0 { print("WRONG: ", text); wrong += 1; }
    phone::gpu_close();
    return wrong;
}

// Pictures from here, until nothing is missing. The first one shows the new strokes.
fn rounds_of(most: i64, fresh: bool, again: bool) -> i64 {
    var rounds = 0;
    for round in most {
        kosmos::look();
        if !phone::begin() { return -1; }
        if round == 0 && again { rays::start_tree(); }
        rays::picture(rays::Share { .. }, round == 0 && fresh, false);
        if !phone::end() { return -1; }
        rounds += 1;
        if round > 3 && rays::count_of(rays::world.turn - 1).missing < 9 { break; }
    }
    return rounds;
}
fn save_picture(name: const u8[:]) {
    if phone::begin() { phone::copy_picture(false, phone::TOLD); phone::end(); }
    phone::save(phone::TOLD, rays::world.room as i64 * 4, name);
}
// Carves and adds stone in the picture that is there, then looks if every pixel is as far away as the processor says; then makes the whole tree anew and looks if it is the
// same picture. size: 0: at the feet, 1: 1000 times nearer, 2: 10^12 times nearer, 3: from 10 km, 4: from space.
fn hands(size: i32) -> i32 {
    var wrong: i32 = 0;
    rays::world.sun_there = true;
    kosmos::stand();
    let v = &kosmos::view;
    let ins: i64[5] = [0, 17, 50, 0, 0]; let outs: i64[5] = [0, 0, 0, 22, 34];
    for i in ins[size] { kosmos::zoom(v, 1.5, 0, -0.35); kosmos::level(v, 0.2); }
    for i in outs[size] { kosmos::zoom(v, 1 / 1.5, 0, -0.35); kosmos::level(v, 0.2); }
    var text: u8[>..] = [];
    kosmos::put_length(text, kosmos::in_metres(v.high));
    let y = if size == 4 { -0.6 } else { -0.35 };
    var made = rounds_of(160, true, true);
    var off = rays::depths(1);
    print(text, " high: ", made, " rounds, wrong ", off[0], " %");
    save_picture(str("hands", size, "_0.rgba"));
    let parts: const u8[:][4] = ["a hole", "a ball beside it", "a furrow", "a tower in the furrow"];
    for part in 4 {
        var strokes = 0;
        let before = phone::now();
        for i in (if part < 2 { 4 } else { 14 }) {
            let x = if part == 0 { -0.25 } else if part == 1 { 0.3 } else if part == 2 { -0.7 + 0.1 * i } else { 0.2 };
            let h = if part == 2 { y - 0.25 } else if part == 3 { y - 0.2 } else { y };
            let old = place::count();
            if kosmos::touch(v, if part % 2 == 0 { 2 } else { 1 }, x, h, i * 0.1) {
                rays::strokes_new = place::count() - old; rays::strokes_fresh = min(rays::strokes_fresh + rays::strokes_new, 8);
                strokes += 1;
            }
            rounds_of(3, false, false);
        }
        kosmos::stroke.on = false;
        let calm = rounds_of(12, false, false);
        rays::strokes_fresh = 0;
        made = rounds_of(120, false, false);
        off = rays::depths(1);
        print("  ", parts[part], ": ", strokes, " pieces; then ", calm, " + ", made, " rounds; wrong ", off[0], " % by ", off[2], "; missing ", rays::count_of(rays::world.turn - 1).missing, ", nodes ", rays::live(), ", redone ", phone::word(phone::CONTROL, 63));
        if off[0] > 1.5 { print("  WRONG"); wrong += 1; }
        save_picture(str("hands", size, "_", part + 1, ".rgba"));
    }
    made = rounds_of(160, true, true);
    for i in 3 { made += rounds_of(12, false, false); }
    off = rays::depths(1);
    print("  the whole tree anew: ", made, " rounds, wrong ", off[0], " %, nodes ", rays::live());
    save_picture(str("hands", size, "_5.rgba"));
    if off[0] > 1.5 { print("  WRONG"); wrong += 1; }
    text.clear();
    phone::trouble(text);
    if text.len > 0 { print("WRONG: ", text); wrong += 1; }
    phone::gpu_close();
    return wrong;
}

// As play::arrive, but with the time that the owner's phone would need.
fn arrived(anew: bool) -> bool {
    var ms = 0.0; var rounds = 0;
    while true {
        kosmos::look();
        if !phone::begin() { return false; }
        rays::first_look(rounds, anew);
        if !phone::end() { return false; }
        let c = rays::count_of(rays::world.turn - 1);
        for x in hold::on_phone(c, 1e9, rays::world.pixels) { ms += x; }
        rounds += 1;
        if play::ready(rounds, ms / 1000, c.missing) { break; }
    }
    for i in rays::LAST_LOOKS {
        kosmos::look();
        if !phone::begin() { return false; }
        rays::last_look();
        if !phone::end() { return false; }
        for x in hold::on_phone(rays::count_of(rays::world.turn - 1), 1e9, rays::world.pixels) { ms += x; }
    }
    print("  a new place: ", rounds, " rounds, ", ms, " ms, nodes ", rays::live(), ", missing ", rays::count_of(rays::world.turn - 1).missing, ", ", rays::count_of(rays::world.turn - 1));
    play::jumped = false;
    return true;
}
// The ten minutes of play::by_itself, and every picture costs what it would cost on the owner's phone. minutes: how many of them. One line for every ten seconds.
// start: it begins with this second of the first minute, and then tells more: a line for each half second, a picture for each second.
var short: i64 = 1200;                      // pictures for one line
fn played(minutes: f64, start: f64) -> i32 {
    let close = minutes < 0.5; var wrongs = 0.0;
    var wrong: i32 = 0;
    rays::world.sun_there = true;
    kosmos::stand(); play::begin_again();
    rays::set_size(hold::least_size());
    var h = hold::Hold { .. };
    var cost: f64[>..] = []; var pixels: f64[>..] = []; var counts: rays::Count[>..] = []; var rooms: f64[>..] = [];
    var all_late = 0.0; var all = 0.0; var tapped = false; var waits = 0.0;
    for i in (start * 120) as i64 { play::by_itself(i / 120.0, tapped); play::act(1.0 / 120, i / 120.0 + 1); }      // up to there without pictures: the same strokes, the same place
    rays::strokes_new = 0; rays::strokes_fresh = 0; play::jumped = false;
    if !arrived(true) { return 1; }
    let parts = (minutes * 6 + 0.5) as i64;
    for part in parts {
        var sums: f64[>..] = []; var width = 0.0; var fine = 0.0; var asked = 0.0; var late = 0.0; var glows = 0.0; var holes = 0.0; var redone = 0.0; var each: f64[7] = [0; 7];
        let from = phone::now(); var nearest = 1000.0; var farthest = 0.0;
        for i in short {
            let now = start + part * 10.0 + i / 120.0;
            if counts.len >= 4 { let n = counts.len - 3; hold::learned(h, cost[n * 7..n * 7 + 7], counts[n], pixels[n], rooms[n]); }
            let s = hold::choose(h);
            play::by_itself(now, tapped);
            play::follow(s);
            play::act(1.0 / 120, now + 1);
            play::keep_stone();
            if play::jumped { if !arrived(false) { return 1; } }
            kosmos::look();
            if !phone::begin() { return 1; }
            rays::picture(s, false, false);
            if !phone::end() { return 1; }
            let c = rays::count_of(rays::world.turn - 1);
            let n = rays::world.pixels as f64;
            var sum = 0.0;
            for x, j in hold::on_phone(c, s.wishes, n) { sum += x; cost.push(x); each[j] += x; }
            counts.push(c); pixels.push(n); rooms.push(if s.room > 0 { s.room } else { 1e9 });
            rays::open_up(c, 1.0 / 120);
            sums.push(sum); width += rays::world.width; fine += h.fine; asked += c.wishes; glows += c.glows; redone += c.redone; holes += 100 * c.holes / n; if sum > 8.333 { late += 1; }
            if close && sum > 8.333 { print("   late ", now, " s: ", sum, " ms, parts ", hold::on_phone(c, s.wishes, n), ", room ", s.room, ", fine ", s.fine, ", ray ", h.ray * 1000000, ", learned from ", if counts.len > 4 { counts[counts.len - 4] } else { c }, " now ", c); }
            if close && i % 60 == 59 { print("    ", now, " s: voxel ", h.fine, ", new % ", 100 * h.holes, ", poor % ", 100 * h.poor, ", asked ", h.asked, ", for nodes ", h.for_nodes, ", limit ", hold::limit(h), ", missing ", h.missing, ", ray ", h.ray * 1000000, ", ms ", sum, ", late ", late, ", redone ", c.redone, ", thick ", c.thicks, ", pace ", play::pace, ", high ", kosmos::in_metres(kosmos::view.high)); if i % 60 == 59 { let d = rays::depths(1); wrongs += d[0] / 20; } if i % 120 == 119 { save_picture(str("near", now as i64 / 10, now as i64 % 10, ".rgba")); } }
            nearest = min(nearest, kosmos::view.high); farthest = max(farthest, kosmos::view.high);
        }
        let off = rays::depths(1);
        if part < 12 && !close { save_picture(str("played", part / 10, part % 10, ".rgba")); }
        var text: u8[>..] = [];
        text.append(str(part / 6 + 1, ":", part % 6, "0  ")); kosmos::put_length(text, kosmos::in_metres(nearest)); text.append(" to "); kosmos::put_length(text, kosmos::in_metres(farthest)); text.append(" high: late ");
        let n = short as f64;
        let v = [100 * late / n, numbers::middle(sums), numbers::at_share(sums, 0.99), width / n, fine / n, asked / n, holes / n, glows / n, 100 * hold::used(), off[0], rays::world.open_eye, (phone::now() - from) * 1000 / n];
        let w: const u8[:][12] = ["", " %, ms ", " slowest ", ", width ", ", voxel ", ", nodes ", ", new % ", ", light rays ", ", memory % ", ", wrong % ", ", eye ", ", here ms "];
        for x, j in v { text.append(w[j]); numbers::put(text, x, if j == 1 || j == 2 || j == 4 || j == 9 { 2 } else { 1 }); }
        text.append(str(", pieces ", place::count(), ", parts"));
        for x in each { text.push(' '); numbers::put(text, x / n, 1); }
        text.append(", nodes changed by strokes "); numbers::put(text, redone / n, 1);
        if close { text.append(str(", wrong on average ", wrongs)); }
        print(text);
        all_late += late; all += n;
    }
    print("in time ", 100 - 100 * all_late / all, " % of ", all as i64, " pictures; ", place::count(), " pieces");
    if all_late > 0.03 * all { print("  WRONG: this would not hold 120"); wrong += 1; }
    var text: u8[>..] = [];
    phone::trouble(text);
    if text.len > 0 { print("WRONG: ", text); wrong += 1; }
    return wrong;
}
// The same ten minutes without pictures, in seconds instead of an hour: the eye must never get into the stone, and never stay behind.
fn only_the_eye(minutes: f64) -> i32 {
    rays::world.sun_there = true;
    kosmos::stand(); play::begin_again();
    var tapped = false; var inside: i64 = 0; var nearest = 1000.0; var farthest = 0.0;
    let v = &kosmos::view;
    let from = phone::now();
    let ticks = (minutes * 7200) as i64;
    for i in ticks {
        let now = i / 120.0;
        let before = v.high;
        play::by_itself(now, tapped);
        play::act(1.0 / 120, now + 1);
        play::jumped = false;
        nearest = min(nearest, v.high); farthest = max(farthest, v.high);
        let h = place::high(v.at, max(v.unit - 2, 12), v.unit);
        if h < 1 { inside += 1; if inside < 20 { print("  WRONG: in the stone at ", now, " s: ", h, " units of 2^", v.unit, ", high 2^", v.high, ", before 2^", before, ", hover ", kosmos::hover, ", pieces ", place::count()); } }
        if i % 1200 == 1199 {
            var text: u8[>..] = [];
            text.append(str((now / 60) as i64, ":", ((now % 60) / 10) as i64, "0  ")); kosmos::put_length(text, kosmos::in_metres(nearest)); text.append(" to "); kosmos::put_length(text, kosmos::in_metres(farthest));
            text.append(str(" high, pieces ", place::count(), ", in the stone ", inside, ", each picture ", (phone::now() - from) * 1e6 / (i + 1), " microseconds"));
            print(text);
            nearest = 1000; farthest = 0;
        }
    }
    play::path = str("eye.kosmos");
    play::save();
    print("  the file: ", play::size, " bytes, ", play::size as f64 / place::count(), " for each piece");
    place::written();
    for spot in 2 {                             // the numbers of all strokes for the graphics chip: at home, and close to the last stroke
        if spot == 0 { kosmos::view = kosmos::body; } else if kosmos::stroke.radius > 0 { v.at = kosmos::beside(kosmos::stroke.at, kosmos::out_of(v), kosmos::stroke.radius + 0.5); v.unit = max((kosmos::stroke.radius - 12) as i64 as! i32, 12); }
        let start = phone::now();
        for i in 200 { kosmos::look(); }
        print("  the strokes for one picture: ", (phone::now() - start) * 1000 / 200, " ms");
    }
    if play::size > 10000 { print("  WRONG: that is not a few KB"); return 1; }
    if place::count() < 60 * minutes { print("  WRONG: the hand did not reach the stone"); return 1; }
    return if inside > 0 { 1 } else { 0 };
}
// The file: what is written comes back bit by bit, a new kosmos is tiny, a damaged file is noticed.
fn kept() -> i32 {
    if place::test_file() != 0 { print("  WRONG: the kosmos file"); return 1; }
    return 0;
}

// A hand carves and adds, the person leaves, begins another kosmos and comes back to the first one, all with the app's own code. Each time the stone has to be right: with the
// strokes, without them, and with them again.
fn comes_back() -> i32 {
    rays::world.sun_there = true;
    rays::set_size(rays::world.most_width);
    var bad: i32 = 0;
    let steps = ["a new kosmos", "carved and added", "another kosmos", "the first one again", "back to the body"];
    play::path = str("there.kosmos");
    kosmos::stand(); play::begin_again();
    for step, i in steps {
        if i == 1 {
            for j in 24 {
                let kind: i32 = if j < 12 { 2 } else { 1 };
                let old = place::count();
                kosmos::touch(kosmos::view, kind, -0.6 + (j % 12) * 0.1, if j < 12 { -0.35 } else { -0.75 }, j * 0.03);
                if j == 11 { kosmos::stroke.on = false; }
                rays::strokes_new = place::count() - old; rays::strokes_fresh = min(rays::strokes_fresh + rays::strokes_new, 8);      // one after the other, as a hand does it
                kosmos::look();
                if !phone::begin() { return 1; }
                rays::picture(rays::Share { .. }, false, false);
                if !phone::end() { return 1; }
            }
            print("  ", place::count(), " pieces");
            play::save();
            if place::count() < 4 { bad += 1; }
        }
        if i == 2 { play::path = str("other.kosmos"); play::new_kosmos(); }
        if i == 3 { play::save(); play::path = str("there.kosmos"); if !play::find() { bad += 1; } play::begin_again(); play::other = true; }
        if i == 4 { kosmos::view = kosmos::body; play::jumped = true; }
        if play::jumped && !play::arrive() { return 1; }
        for k in 40 {
            kosmos::look();
            if !phone::begin() { return 1; }
            rays::picture(rays::Share { .. }, false, false);
            if !phone::end() { return 1; }
        }
        let off = rays::depths(1);
        print("  ", step, ": wrong ", off[0], " % by ", off[2], ", stone ", off[1], " %, ", place::count(), " pieces, file ", play::size, " bytes");
        if off[0] > 1 { bad += 1; print("  WRONG STONE"); }
        save_picture(str("back", i, "_", rays::world.width, "x", rays::world.height, ".rgba"));
    }
    return bad;
}

// One stop of a zoom, to look at: so many steps of 1.5 down (or up, below 0), and what the phone would show there after 0.25 s, 1 s and 3 s.
fn stands_at(steps: i64) -> i32 {
    rays::world.sun_there = true;
    kosmos::stand(); play::begin_again();
    let v = &kosmos::view;
    let down = steps > 0;
    for i in (if down { steps } else { -steps }) { kosmos::zoom(v, if down { 1.5 } else { 1 / 1.5 }, 0, -0.3); if !down { kosmos::lean(v, -0.4, 10); } kosmos::level(v, 0.2); }
    var h = hold::Hold { .. };
    var cost: f64[>..] = []; var pixels: f64[>..] = []; var counts: rays::Count[>..] = []; var rooms: f64[>..] = [];
    rays::set_size(rays::world.most_width);
    if !arrived(true) { return 1; }
    let long = if rays::world.room > 100000 { 180 } else { 360 };
    var late = 0; var slowest = 0.0;
    for i in long {
        if i == 1 || i == long / 3 || i == long - 1 { save_picture(str("at", steps, "_", if i == 1 { 0 } else if i < long - 1 { 1 } else { 2 }, "_", rays::world.width, "x", rays::world.height, ".rgba")); }
        if counts.len >= 4 { let n = counts.len - 3; hold::learned(h, cost[n * 7..n * 7 + 7], counts[n], pixels[n], rooms[n]); }
        let s = hold::choose(h);
        kosmos::look();
        if !phone::begin() { return 1; }
        rays::picture(s, false, false);
        if !phone::end() { return 1; }
        let c = rays::count_of(rays::world.turn - 1); let n = rays::world.pixels as f64;
        var sum = 0.0;
        for x in hold::on_phone(c, s.wishes, n) { sum += x; cost.push(x); }
        counts.push(c); pixels.push(n); rooms.push(if s.room > 0 { s.room } else { 1e9 });
        rays::open_up(c, 1.0 / 120);
        if sum > 8.333 { late += 1; }
        slowest = max(slowest, sum);
    }
    let off = rays::depths(1);
    var text: u8[>..] = [];
    kosmos::put_length(text, kosmos::in_metres(v.high));
    print(text, " high: wrong ", off[0], " % by ", off[2], ", stone ", off[1], " %, late ", late, " of ", long, ", slowest ", slowest, " ms, voxel ", h.fine, ", width ", rays::world.width, ", nodes ", rays::live(), ", eye ", rays::world.open_eye);
    return if off[0] > 2 { 1 } else { 0 };
}
