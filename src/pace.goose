// How many pictures a second truly reached the screen, and how many came in time.
import std;
import math;
import phone;
namespace pace;

let IN_TIME = 0.0125;                       // seconds: later than this after the one before, a picture missed its 120th of a second
struct Pace { fps: f64, in_time: f64 }
fn of(times: const f64[:]) -> Pace {
    if times.len < 3 { return Pace { 0, 0 }; }
    var good = 0;
    for i in 1..times.len { if times[i] - times[i - 1] < IN_TIME { good += 1; } }
    return Pace { (times.len - 1) / max(times[times.len - 1] - times[0], 0.000001), 100.0 * good / (times.len - 1) };
}
fn take_shown(shown: f64[>..]&) {
    loop {
        let t = phone::next_shown();
        if t == 0 { break; }
        let s = t * 0.000000001;
        if shown.len == 0 || s > shown[shown.len - 1] { shown.push(s); }
    }
}
