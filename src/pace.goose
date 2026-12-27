// How fast the stick moves the eye, for walk mode (src/walk.goose) and for a kosmos (src/kosmos.goose). The owner chose this curve in 0.1.5 to 0.1.7.
import std;
import math;
namespace pace;

let SLOWEST = 0.3;                          // m/s, with the stick just off its middle
let AT_RING = 30.0;                         // m/s, with the stick at its ring. Each step outward multiplies the speed: gently at first, a little more close to the ring
let FARTHEST = 1000.0;                      // m/s: beyond the ring the speed begins higher and higher, but never above this, however far the finger is. So one second later it is 2 km/s at most
let GENTLE = 4.2; let LATE = 10.0;          // the logarithm of the speed grows by GENTLE from the middle to the ring, and the rest comes with this power of the distance
let RING = 0.97;                            // from here on the speed also doubles every second
let CLIMB = 3.0;                            // m/s, up and down at first
let CLIMB_TWICE = 0.7;                      // seconds until that is doubled

// How much faster than SLOWEST, as a logarithm, with the finger `out` rings from the middle.
fn growth(out: f64) -> f64 {
    let all = log(AT_RING / SLOWEST);
    return if out < 1 { GENTLE * out + (all - GENTLE) * pow(out, LATE) } else { all + log(FARTHEST / AT_RING) * (1 - 1 / out) };
}
