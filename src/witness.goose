// Is there stone in the picture where the sky should be? On your phone itself, while you play. No test on a computer can say what another graphics chip does.
// Once in a while the chip hands over what some hundred pixels of one picture see. The processor asks the exact rule about them, a few with each picture, so no picture is late because of it.
// "Copy report" in the kosmos has the numbers (play.goose).
import std;
import math;
import phone;
import rays;
import far;
import kosmos;
import numbers;
namespace witness;

let FROM: i32 = 12;                         // the spot where the eye was
let STEP: i32 = 24;                         // every 24th pixel in both directions
let LONGEST = 0.0004;                       // seconds of one picture
struct Seen { pictures: f64 = 0, places: f64 = 0, stone: f64 = 0, sky: f64 = 0, worst: f64 = 0 }
let NAMES: const u8[:][4] = ["your kosmos, quiet", "your kosmos, turning fast", "walk mode, quiet", "walk mode, turning fast"];
var seen: Seen[4];
var now: Seen; var kind: i64 = 0;           // the picture that it is busy with
var eye: kosmos::Eye;
var wait: i32 = 60; var next: i32 = 0; var many: i32 = 0;       // pictures until the next step; which place, of so many

fn forget() { many = 0; wait = 60; }        // the stone has changed since: what the chip handed over does not count
// 1: this place is sky. 0: stone. 2: too far to say in a short time
fn sky_at(x: f64, y: f64) -> i32 {
    let d = far::list(rays::unit(eye.ahead + eye.right * ((x - eye.width / 2.0) * eye.size) - eye.up * ((y - eye.height / 2.0) * eye.size)));
    if far::trace(FROM, d, eye.size, 1e30, 2147483647) >= 0 { return 0; }
    return if far::hit() == -1 { 2 } else { 1 };
}
// Right after kosmos::picture. coming: how much of it was new.
fn look(walking: bool, coming: f64) {
    if many > 0 { return; }
    wait -= 1;
    if wait > 0 { return; }
    let w = &rays::world;
    eye = kosmos::eyes[w.eye]; far::copy_spot(FROM, kosmos::DRAWN);
    var p = rays::push(w.eye, w.eye);
    p.at_now = w.places[1 - w.slot]; p.lead_x = STEP;
    phone::run(kosmos::pipes.peek, p, (w.width / STEP + 8) / 8, (w.height / STEP + 8) / 8);
    kind = (if walking { 2 } else { 0 }) + (if coming > 0.03 { 1 } else { 0 });
    now = Seen { .. }; next = 0; many = (w.width / STEP) * (w.height / STEP); wait = 4;
}
// With each picture, after phone::frame.
fn think() {
    if many == 0 { return; }
    if wait > 0 { wait -= 1; return; }      // the chip is not there yet
    let across = eye.width / STEP; let row = (eye.width + STEP - 1) / STEP;
    let begun = phone::now();
    far::trace_steps(800);
    while next < many && phone::now() - begun < LONGEST {
        let x = next % across; let y = next / across;
        let empty = (phone::word(phone::TOLD, 1024 + 2 * (y * row + x) + 1) >> 30 & 1) != 0;
        let px = x * STEP + STEP / 2 + 0.5; let py = y * STEP + STEP / 2 + 0.5;
        next += 1;
        let here = sky_at(px, py); let seen_here = if empty { 1 } else { 0 };
        if here == 2 { continue; }
        now.places += 1;
        if here == seen_here { continue; }
        var beside = false;                 // a picture may be off by a pixel at an edge
        for k in 4 { let that = sky_at(px + (if k == 0 { 1 } else if k == 1 { -1 } else { 0 }), py + (if k == 2 { 1 } else if k == 3 { -1 } else { 0 })); if that != 1 - seen_here { beside = true; break; } }
        if beside { continue; }
        if empty { now.sky += 1; } else { now.stone += 1; }
    }
    far::trace_steps(400);
    if next < many { return; }
    let s = &seen[kind];
    s.pictures += 1; s.places += now.places; s.stone += now.stone; s.sky += now.sky; s.worst = max(s.worst, 100 * now.stone / max(now.places, 1));
    many = 0; wait = 30;
}
fn tell(out: u8[>..]&) {
    out.append("\nSTONE IN THE SKY, looked at on this phone while you played, per cent of the picture:\n");
    for s, i in seen {
        if s.pictures == 0 { continue; }
        out.append(str(NAMES[i], ": ")); numbers::put(out, 100 * s.stone / s.places, 2); out.append(" %, worst picture "); numbers::put(out, s.worst, 2); out.append(" %. Sky in the stone "); numbers::put(out, 100 * s.sky / s.places, 2);
        out.append(str(" %. ", s.pictures as i64, " pictures, ", s.places as i64, " places\n"));
    }
}
