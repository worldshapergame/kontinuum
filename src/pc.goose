// Stage 0 without a phone: the same tests on a computer, without a window. For tests/run.py; its speed says nothing about a phone.
import std;
import phone;
import rays;
import numbers;
import math;
import hold;
import places;
import kosmos;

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
    if only >= 20 && only < 40 { return in_kosmos(only - 20, fine); }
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
        if i % 60 == 59 { print("  after ", (i + 1) / 30, " s: ", rays::in_use() * 16 / 1048576, " MB, ", all as i64, " new nodes, voxels ", floor(100 * finest / (i + 1)) / 100, " pixels"); }
    }
    if phone::word(phone::CONTROL, 2) != 0 { print("  WRONG: the memory is full"); return 1; }
    let m = rays::compared(fine, true, 10000);     // as the app does at the end
    print("  its last picture, wrong %: shape ", m.far_shape, " light ", m.far_light, ", not seen yet ", m.guess, "; the check took ", rays::world.rounds, " rounds and ", rays::in_use() * 16 / 1048576, " MB");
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
    let used = rays::in_use() * 16.0 / 1048576;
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

// ── Stage 1 ─────────────────────────────────────────────────────────────────────────────

fn save_picture(name: const u8[:]) {
    if !phone::begin() { return; }
    phone::copy_picture(false, phone::TOLD); phone::end();
    phone::save(phone::TOLD, rays::world.room as i64 * 4, name);
}
// The newest picture against the right one.
// rests: nothing moves any more, so now the picture has to be right for a person who looks at it. While it moves, the numbers are only told.
fn how_right(what: const u8[:], rests: bool) -> i32 {
    let m = rays::compared(1, false, 0);
    var text: u8[>..] = [];
    let v = [m.far_shape, m.far_light, m.guess, m.sky, m.seen, m.seen_light, m.seen_coarse, m.blotch, m.small, m.later, m.other];
    let t: const u8[:][11] = [": wrong %: shape ", " light ", " unseen ", "; sky ", "; a person would see ", " of that light ", " coarse ", "; blotches ", " small ", "; waiting ", " yardstick "];
    text.append(what);
    for x, j in v { text.append(t[j]); numbers::put(text, x, 2); }
    print(text);
    // Far below the size of an atom the picture is made of rays that graze stone from trillions of times farther away. There the last grains at the edges need longer.
    let most = if rays::world.kosmos && kosmos::view() < -30 { 2.5 } else { 1.0 };
    if rests && (m.seen > most || m.guess > 0.5) { print("  WRONG PICTURE"); return 1; }
    return 0;
}
let SLOW_HANDS = 3.0;                                               // ms: when the processor needs longer for the hands, the picture is late, too. The phone's processor is about 2.8 times slower
extern fn worked() -> f64 = "k_worked";                        // seconds that the processor has worked for this thread
// `many` pictures with the same hands, each with the work that a phone has time for.
root struct Played { moves: f64[>..], ms: f64[>..], h: hold::Hold, cost: f64[>..], pixels: f64[>..], rooms: f64[>..], counts: rays::Count[>..], lost: i64, least: f64, most: f64 = 0 }       // most: MB of stone in memory at once
fn play(p: Played&, h: const kosmos::Hands&, many: i64) {
    for i in many {
        let k = p.counts.len;
        if k >= 4 { let n = k - 3; hold::learned(p.h, p.cost[n * 7..n * 7 + 7], p.counts[n], p.pixels[n], p.rooms[n]); }
        let s = hold::choose(p.h);
        let from = worked();
        kosmos::move(h, 1.0 / 120);
        kosmos::draw(h);
        let took = 1000 * (worked() - from);
        p.moves.push(took);
        p.most = max(p.most, rays::in_use() * 16.0 / 1048576);
        if !phone::begin() { return; }
        kosmos::next_picture(h, s, k == 0, false);
        if !phone::end() { return; }
        let c = rays::count_of(rays::world.turn - 1);
        let one = hold::on_phone(c, s.wishes, rays::world.pixels);
        var sum = 0.0;
        for x in one { sum += x; p.cost.push(x); }
        p.ms.push(sum); p.counts.push(c); p.pixels.push(rays::world.pixels); p.rooms.push(if s.room > 0 { s.room } else { 1e9 });
    }
}
fn in_time(p: const Played&) -> i32 {
    var good = 0.0; for x, i in p.ms { if x < 8.333 && p.moves[i] < SLOW_HANDS { good += 1; } }
    var text: u8[>..] = [];
    let first = p.counts.len - p.ms.len;    // the late ones: what took so long?
    var shown = 0;
    for x, i in p.ms { if x > 8.333 && shown < 12 { shown += 1;
        let at = (first + i) * 7; let c = p.counts[first + i]; let q = p.pixels[first + i] / 100.0;
        var line: u8[>..] = "  late ";
        let w = [i as f64, x, p.cost[at] + p.cost[at + 1] + p.cost[at + 5], p.cost[at + 2], p.cost[at + 3], p.cost[at + 4], p.pixels[first + i], c.rays / q, c.suns / q, c.scouts / q, c.fills / q, c.holes / q, c.poor / q, c.cracks / q, c.load / q, p.rooms[first + i] / q];
        let u: const u8[:][16] = ["", ": ms ", ", pixels ", " rays ", " light ", " nodes ", "; of ", ", %: rays ", " suns ", " scouts ", " fills ", " holes ", " poor ", " cracks ", " load ", " room "];
        for y, j in w { line.append(u[j]); numbers::put(line, y, if j == 0 || j == 6 { 0 } else { 2 }); }
        print(line); } }
    let v = [100 * good / max(p.ms.len, 1), numbers::middle(p.ms), numbers::at_share(p.ms, 0.99), numbers::at_share(p.ms, 1), numbers::middle(p.moves), numbers::at_share(p.moves, 0.99)];
    let t: const u8[:][6] = ["in time %: ", ", ms ", ", slowest of 100: ", ", of all: ", "; the processor for the hands: ms ", ", slowest of 100: "];
    for x, j in v { text.append(t[j]); numbers::put(text, x, 2); }
    print(text);
    if 100 * good / max(p.ms.len, 1) < 97 { print("TOO SLOW"); return 1; }
    return 0;
}

fn tell_kosmos(p: const Played&, k: i64) {
    let c = p.counts[p.counts.len - 1];
    var text: u8[>..] = [];
    let v = [kosmos::view(), places::unit(kosmos::EYE), kosmos::near, rays::in_use() / 1024.0, rays::world.width, p.h.fine, c.rays, c.holes, c.poor, c.wishes, c.missing, hold::limit(p.h), numbers::middle(p.ms[max(p.ms.len - 60, 0)..])];
    let t: const u8[:][13] = [": view 2^", " m, unit ", ", near ", ", memory k ", "; width ", " voxel ", " rays ", " holes ", " poor ", " nodes ", " missing ", " allowed ", " ms "];
    text.append(str(k));
    for x, j in v { text.append(t[j]); numbers::put(text, x, if j == 0 || j == 5 || j == 12 { 1 } else { 0 }); }
    print(text);
}
fn in_kosmos(what: i32, much: f64) -> i32 {
    var wrong: i32 = 0;
    print("a new kosmos: ", kosmos::open("test.kosmos"));
    rays::set_size(rays::world.most_width);
    kosmos::plant();
    var p = Played { [], [], hold::Hold { .. }, [], [], [], [], 0, 0 };
    let still = kosmos::Hands { .. };
    p.play(still, 120);
    print("standing: unit ", places::unit(kosmos::EYE), " near ", kosmos::near, " size ", kosmos::size, " view 2^", kosmos::view(), " m");
    save_picture("kosmos_start.rgba");
    if what < 4 {                           // 0: zooms in, as far as asked for. 1: out. 2, 3: the same, more slowly
        p.play(still, 180);
        wrong += how_right("standing", true);
        let fast = if what < 2 { 1.03 } else { 1.02 };
        let grow = if what % 2 == 0 { fast } else { 1 / fast };
        p.ms.clear();
        var k = 0;
        while (if what % 2 == 0 { kosmos::view() > -much } else { kosmos::view() < much }) && k < 9000 {
            let hands = kosmos::Hands { pinch: true, x: 0.5, y: 0.7, grow: grow, .. };
            p.play(hands, 60);
            k += 60;
            if k % 240 == 0 { tell_kosmos(p, k); save_picture(str("kosmos", what, "_", k, ".rgba")); how_right("     ", false); }
        }
        p.play(still, 60);
        tell_kosmos(p, k); save_picture(str("kosmos", what, "_end.rgba"));
        how_right("0.5 s later", false);
        p.play(still, 120); how_right("1.5 s later", false);
        p.play(still, 180); wrong += how_right("3 s later", true);
        save_picture(str("kosmos", what, "_end.rgba"));
        if phone::begin() { rays::picture(rays::Share { all: false, .. }, true, false); phone::copy_picture(false, phone::TOLD); phone::end(); }
        phone::save(phone::TOLD, rays::world.room as i64 * 4, str("kosmos", what, "_right.rgba"));
        wrong += in_time(p);
    }
    if what == 6 {                          // pictures on the way, at rest: one for each four doublings. much: from here on, in doublings of a metre, below 0: smaller
        kosmos::fly_to(much); kosmos::plant();
        p.play(still, 300);
        for i in 6 {
            tell_kosmos(p, i); how_right("   1.25 s later", false);
            p.play(still, 210); wrong += how_right("   3 s later", true); save_picture(str("way_", i, ".rgba"));
            let hands = kosmos::Hands { pinch: true, x: 0.5, y: 0.65, grow: if much > 0 { 1 / 1.03 } else { 1.03 }, .. };
            for z in 94 {
                let was = places::unit(kosmos::EYE); p.play(hands, 1);
                if abs(places::unit(kosmos::EYE) - was) > 4 { print("  LEAPS in picture ", z, " from ", was, " to ", places::unit(kosmos::EYE)); wrong += 1; }
            }
            p.play(still, 150);
        }
    }
    if what == 5 {                          // how fast does it become sharp from nothing? much: at this size, in doublings of a metre
        if much != 0 { kosmos::fly_to(much); }
        kosmos::plant();
        for i in 7 { tell_kosmos(p, p.ms.len); let c = p.counts[p.counts.len - 1]; print("     suns ", c.suns, " load ", c.load, " bounces ", c.bounces, " fills ", c.fills, " room ", p.rooms[p.rooms.len - 1]); save_picture(str("begin_", i, ".rgba")); p.play(still, 60); }
        wrong += how_right("after 3.5 s", true);
        if phone::begin() { rays::picture(rays::Share { all: false, .. }, true, false); phone::copy_picture(false, phone::TOLD); phone::end(); }
        phone::save(phone::TOLD, rays::world.room as i64 * 4, "begin_right.rgba");
    }
    if what == 7 {                          // `much` minutes of play: looking, walking, zooming in and out, carving and adding, again and again. Does it hold, and does the memory stay small?
        let all: i64 = floor(much) as i64;
        var best = 100.0;
        for minute in all {
            p.ms.clear(); p.moves.clear(); p.most = 0;
            let grow = 1.008 + 0.003 * (minute % 8);
            for i: i64 in 0..7200 {
                let t = i / 120.0;
                var h = kosmos::Hands { .. };
                if t < 8 || (t > 52 && t < 56.5) { h.turn_x = 0.012 * sin(t * 1.3); h.turn_y = 0.002 * cos(t * 0.9); }
                else if t < 20 || (t > 35 && t < 43) { h.ahead = if t < 14 { 0.5 } else { 1.0 }; h.right = 0.3 * sin(t); h.turn_x = 0.004 * sin(t * 0.7); }
                else if t < 28 { h.pinch = true; h.x = 0.5; h.y = 0.7; h.grow = grow; }
                else if t > 29 && t < 34.5 && t - floor(t) < 0.9 { h.tool = if t < 32 { 1 } else { 2 }; h.down = true; h.brush = 0.05; h.touch = (minute * 100 + floor(t) as i64) as! i32; h.at_x = 0.2 + 0.6 * (t - floor(t)); h.at_y = 0.55 + 0.05 * (floor(t) - 28) + 0.03 * sin(t * 9); }
                else if t > 43 && t < 51 { h.pinch = true; h.x = 0.5; h.y = 0.7; h.grow = 1 / grow; }
                h.home = i == 6840;     // back to one's own size, as with the button 1:1
                p.play(h, 1);
                // the lists would grow for ever
                if p.counts.len > 20000 { let n = p.ms.len; let from = p.counts.len - n;
                    for j in n { p.counts[j] = p.counts[from + j]; p.pixels[j] = p.pixels[from + j]; p.rooms[j] = p.rooms[from + j]; for l in 7 { p.cost[j * 7 + l] = p.cost[(from + j) * 7 + l]; } }
                    p.counts.resize(n); p.pixels.resize(n); p.rooms.resize(n); p.cost.resize(n * 7); }
            }
            var good = 0.0; for x, i in p.ms { if x < 8.333 && p.moves[i] < SLOW_HANDS { good += 1; } }
            let share = 100 * good / p.ms.len; best = min(best, share);
            var text: u8[>..] = "minute "; text.append(str(minute + 1));
            let v = [share, numbers::middle(p.ms), numbers::at_share(p.ms, 0.99), numbers::at_share(p.moves, 0.99), rays::in_use() * 16.0 / 1048576, places::pieces(), places::size(), kosmos::view(), p.h.fine, p.most, rays::world.most * 16.0 / 1048576];
            let u: const u8[:][11] = [": in time % ", ", ms ", ", slowest of 100: ", ", the hands: ", "; memory MB ", "; pieces ", ", file bytes ", "; view 2^", " m, voxel ", "; most memory in use MB ", " of "];
            for x, j in v { text.append(u[j]); numbers::put(text, x, if j == 5 || j == 6 { 0 } else { 2 }); }
            print(text);
            var late: i64[60] = [0; 60]; for x, i in p.ms { if x > 8.333 || p.moves[i] >= SLOW_HANDS { late[min(i / 120, 59)] += 1; } }
            var where: u8[>..] = "      late in second"; for n, i in late { if n > 0 { where.append(str(" ", i, ": ", n)); } } print(where);
            how_right("     ", false); save_picture(str("minute_", minute + 1, ".rgba"));
        }
        p.play(still, 240); wrong += how_right("2 s later", true); save_picture("minutes.rgba");
        if best < 95 { print("TOO SLOW"); wrong += 1; }
        places::saved();
        print("the file has ", places::size(), " bytes");
    }
    if what == 4 {                          // carves and adds with a finger that draws, then looks if the picture is right
        p.play(still, 180);
        let tools: i32[4] = [1, 2, 1, 1]; let brushes = [0.08, 0.06, 0.03, 0.15];
        let from = [0.2, 0.55, 0.15, 0.6]; let to = [0.8, 0.55, 0.9, 0.6]; let high = [0.55, 0.45, 0.8, 0.7]; let low = [0.6, 0.85, 0.7, 0.7];
        for t in 4 {
            p.ms.clear();
            let many = if t == 3 { 6 } else { 90 };
            for i in many {
                let x = i / (many - 1.0);
                let hands = kosmos::Hands { tool: tools[t], brush: brushes[t], down: true, at_x: from[t] + (to[t] - from[t]) * x, at_y: high[t] + (low[t] - high[t]) * x, touch: t as! i32 + 1, .. };
                p.play(hands, 1);
            }
            let now = str("stroke ", t + 1, ": ", places::pieces(), " pieces; "); print(now); wrong += in_time(p);
            save_picture(str("strokes_", t, ".rgba"));
            how_right("as the finger goes up", false);
            p.play(still, 60);
            tell_kosmos(p, t);
            wrong += how_right("0.5 s later", true);
            save_picture(str("strokes_", t, "_later.rgba"));
        }
        p.play(still, 240); save_picture("rest_0.rgba"); p.play(still, 1); save_picture("rest_1.rgba"); p.play(still, 60); save_picture("rest_2.rgba"); p.play(still, 480); save_picture("rest_3.rgba");
        if phone::begin() { rays::picture(rays::Share { all: false, .. }, true, false); phone::copy_picture(false, phone::TOLD); phone::end(); }
        phone::save(phone::TOLD, rays::world.room as i64 * 4, str("strokes_right.rgba"));
        places::saved();
        print("the file has ", places::size(), " bytes");
    }
    var text: u8[>..] = [];
    phone::trouble(text);
    if text.len > 0 { print("WRONG: ", text); wrong += 1; }
    phone::gpu_close();
    return wrong;
}
