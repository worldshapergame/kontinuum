// Walk mode without a phone, and the hardest swipes: the real code of walk.goose with a pretend finger, at the prices of the owner's phone. Every sixth picture is held against the exact rule
// of the ground: is there stone where the sky should be? For tests/run.py, kosmos 20 to 46.
import std;
import math;
import phone;
import rays;
import hold;
import far;
import numbers;
import kosmos;
import walk;
import kosmos_pc;
import witness;
namespace walk_pc;

extern fn window() = "k_test_window";                                           // from now on there is a window that nobody sees
extern fn press(what: i32, v: f64) = "k_test_pad";                              // in the order of walk::finger

// x, y: the stick. up, down: the arrows. right, high: how fast the finger turns the head, degrees a second. pitch: where it looks at first. zoom: look mode, so many doublings a second. drop: every so many pictures one is not
// shown in time, and the next one moves twice as far. early: no time to learn the prices first: the finger is there with the first picture. flight: three pictures are on their way at once, as in the app. watch: 5 seconds of that, and witness.goose looks, not this test.
struct Way { name: u8[..44], x: f64 = 0, y: f64 = 0, up: f64 = 0, down: f64 = 0, right: f64 = 0, high: f64 = 0, pitch: f64 = -0.1, zoom: f64 = 0, drop: i64 = 0, early: bool = false, flight: bool = false, watch: bool = false }
fn ways() -> Way[27] {
    [Way { name: "standing still", .. }, Way { name: "walk", y: 0.26, .. }, Way { name: "jog", y: 0.5, .. }, Way { name: "sprint", y: 0.78, .. }, Way { name: "stick at its ring, 1 s", y: 1, .. },
     Way { name: "turning 90", right: 90, .. }, Way { name: "a swipe to the side, 300", right: 300, .. }, Way { name: "a hard swipe, 600", right: 600, .. }, Way { name: "across, 300 and 150", right: 300, high: 150, pitch: -0.5, .. },
     Way { name: "walk and swipe 300", y: 0.26, right: 300, .. }, Way { name: "jog and swipe 300", y: 0.5, right: 300, .. }, Way { name: "sprint and swipe 300", y: 0.78, right: 300, .. },
     Way { name: "sprint, across 300 and 150", y: 0.78, right: 300, high: 150, pitch: -0.5, .. }, Way { name: "climbing", up: 1, pitch: -0.4, .. }, Way { name: "sinking to the ground, sprint", y: 0.78, down: 1, .. },
     Way { name: "a flick, 1200", right: 1200, .. }, Way { name: "a flick, 2400", right: 2400, .. }, Way { name: "a flick across, 1200 and 600", right: 1200, high: 600, pitch: -0.5, .. },
     Way { name: "a swipe with the first picture", right: 300, early: true, .. }, Way { name: "a swipe, pictures lost", right: 300, high: 60, drop: 5, .. }, Way { name: "sprint and flick, pictures lost", y: 0.78, right: 900, drop: 4, .. },
     Way { name: "zooming out and turning", right: 200, zoom: 4, .. }, Way { name: "up from the ground, 300", high: 300, pitch: -0.9, .. },
     Way { name: "three at once: across, 300 and 150", right: 300, high: 150, pitch: -0.5, flight: true, .. }, Way { name: "three at once: sprint and swipe 300", y: 0.78, right: 300, flight: true, .. },
     Way { name: "three at once: stick at its ring and turning", y: 1, right: 90, flight: true, .. },
     Way { name: "as the phone looks at itself: jog and swipe", y: 0.5, right: 300, high: 40, flight: true, watch: true, .. }]
}

// What this picture would take on the owner's phone, in ms.
fn prices(c: rays::Count, s: rays::Share, n: f64, turn: i32, ns: f64, clock: f64) -> f64[7] {
    let jobs = phone::word(phone::TOLD, 512 + (turn & 7) * 16 + 14) as f64; let again = phone::word(phone::TOLD, 512 + (turn & 7) * 16 + 15) as f64;
    let out: f64[7] = [2.0 * n * ns, 3.6 * n * ns + again * 390 * ns, (c.rays * (137.0 + hold::RAY_NS) + hold::fill_ns(c, s)) * ns, 0.03 + (1.37 * c.suns + c.scouts + 2 * jobs) * 137.0 * ns + 0.4 * n * ns, 0.02 + min(c.wishes, s.wishes) * 390.0 * ns, 0.9 * n * ns, 0.68 / clock];
    return out;
}
fn test(kind: i64, clock: f64) -> i32 {
    far::trace_steps(6000);
    let list = ways(); let way = list[kind];
    if way.flight && !phone::screen_open() { var why: u8[>..] = []; phone::trouble(why); print("WRONG: ", why); return 1; }
    for i: i32 in 0..6 { press(i, 0); }
    walk::begin();
    kosmos::turn_head(0, way.pitch + 0.1);
    var h = hold::Hold { .. };
    rays::set_size(hold::usual_size());
    if way.early { kosmos::first_view(0.0001); } else { kosmos::forget_all = true; kosmos_pc::settle_down(100); rays::set_size(hold::usual_size()); }
    let ns = 0.000001 * 569344.0 / rays::world.room / clock;
    var cost: f64[>..] = []; var pixels: f64[>..] = []; var rooms: f64[>..] = []; var sums: f64[>..] = []; var shares: rays::Share[>..] = [];
    var all = kosmos_pc::Mixed { .. }; var worst = 0.0; var worst_top = 0.0; var late = 0.0; var width = 0.0; var gone = 0.0; var least = 1e9;
    let warm = if way.early { 0 } else { 40 }; let many = warm + (if way.watch { 600 } else { 108 });
    let rad = PI / 180 / 120;
    for i in many {
        if way.flight {
            if !phone::frame() { print("WRONG: no picture"); return 1; }
            witness::think(true);
            if i >= 3 { let c = rays::count_of(rays::world.turn - 3); for x in prices(c, shares[i - 3], pixels[i - 3], rays::world.turn - 3, ns, clock) { cost.push(x); } }
        }
        if i >= 4 { let n = i - 3; kosmos::learned(h, cost[n * 7..n * 7 + 7], rays::world.turn - 3, pixels[n], rooms[n]); }
        let k = i - warm;
        let on = k >= 0 && k % 36 < 24;      // the finger: 0.2 s on the way, 0.1 s back to where it began
        let steps = if way.drop > 0 && k % way.drop == way.drop - 1 { 2 } else { 1 };
        press(0, if k >= 0 { way.x } else { 0 }); press(1, if k >= 0 { way.y } else { 0 }); press(2, if k >= 0 { way.up } else { 0 }); press(3, if k >= 0 { way.down } else { 0 });
        press(4, if k < 0 { 0.0029 } else if on { way.right * rad * steps } else { 0 }); press(5, if on { way.high * rad * steps * (if k % 144 < 72 { 1 } else { -1 }) } else { 0 });
        let was = walk::zenith;
        if way.zoom != 0 { kosmos::turn_head(walk::finger(4), walk::finger(5)); if k >= 0 { kosmos::zoom(0.5, 0.5, way.zoom / 120); } kosmos::keep_out(); } else { walk::move(steps / 120.0); }
        gone += kosmos::length(walk::zenith - was) * walk::radius / rays::UNIT;
        let s = kosmos::plan(h);
        if way.flight { kosmos::aim(); kosmos::picture(s, false); witness::look(true, hold::coming, 0); if !walk::show() { print("WRONG: not shown"); return 1; } } else { kosmos_pc::one(s, false); }
        least = min(least, kosmos::you.near * kosmos::two(kosmos::you.low));
        let n = rays::world.pixels as f64;
        var sum = 0.0;
        if !way.flight { for x in prices(rays::count_of(rays::world.turn - 1), s, n, rays::world.turn - 1, ns, clock) { sum += x; cost.push(x); } }
        else if i >= 3 { for x in cost[i * 7 - 21..i * 7 - 14] { sum += x; } }
        shares.push(s);
        pixels.push(n); rooms.push(if s.room > 0 { s.room } else { 1e9 });
        if k < 0 { continue; }
        sums.push(sum); width += rays::world.width; if sum > 8.333 { late += 1; }
        if !way.watch && k % 6 == 5 || way.early && k < 6 {
            if way.flight { phone::idle(); witness::forget(); }
            let m = kosmos_pc::mixed_up(4);
            let bad = 100 * (m.stone + m.sky) / m.many;
            if kosmos_pc::debug { print("    picture ", k, ": stone in the sky ", 100 * m.stone / m.many, " %, sky in the stone ", 100 * m.sky / m.many, " %, ms ", sum, " ", rays::count_of(rays::world.turn - 1), " width ", rays::world.width, " share ", s, " coming ", hold::coming); if bad > 0.15 { print(kosmos_pc::map); } }
            worst = max(worst, bad); worst_top = max(worst_top, 100 * (m.top_stone + m.top_sky) / max(m.top, 1));
            all.many += m.many; all.stone += m.stone; all.sky += m.sky; all.top += m.top; all.top_stone += m.top_stone; all.top_sky += m.top_sky; all.empty += m.empty;
            if k == 17 || k == 53 || k == 95 { kosmos_pc::save(str("walk", kind, "_", k, "_w", rays::world.width)); }
        }
    }
    let n = max(all.many, 1) / 100; let t = max(all.top, 1) / 100; let g = max(sums.len, 1) as f64;
    var text: u8[>..] = [];
    let v = [clock, all.stone / n, all.sky / n, worst, all.top_stone / t, all.top_sky / t, worst_top, all.empty / n, numbers::middle(sums), numbers::at_share(sums, 0.99), 100 * late / g, width / g * 512 / rays::world.most_width, gone / g * 120, least / rays::UNIT, walk::height];
    let names: const u8[:][15] = [": clock ", " stone in the sky % ", " sky in the stone % ", " worst % ", " | top eighth: stone in the sky % ", " sky in the stone % ", " worst % ", " | sky in all % ", " ms ", " slowest ", " late % ", " width ", " | m/s ", " nearest m ", " height m "];
    text.append(way.name);
    for x, j in v { text.append(names[j]); numbers::put(text, x, 2); }
    print(text);
    text.clear();
    if way.watch {
        witness::tell(text); print(text); text.clear();
        for s in witness::seen { if s.stone + s.sky > 0.004 * s.places { print("WRONG: it says that the picture is not right"); return 1; } }
        if witness::seen[2].pictures + witness::seen[3].pictures < 4 { print("WRONG: it did not look"); return 1; }
    }
    phone::trouble(text);
    if text.len > 0 { print("WRONG: ", text); return 1; }
    return if (all.stone + all.sky) / n > 0.4 || worst > 2 || least < 0.9 * walk::CLEAR * rays::UNIT { 1 } else { 0 };
}
