// Stage 1: long numbers and the rule of the kosmos, worked out on the processor (native/place.cpp, where everything is explained).
// A spot is a place with thousands of digits. There are 32 of them, and they have numbers here. Vectors between them are usual numbers in units of 2^e half millimetres.
import rays;
namespace far;

extern fn clear(spot: i32) = "k_spot_clear";
extern fn copy_spot(to: i32, from: i32) = "k_spot_copy";
extern fn add(spot: i32, v: const f64[3]&, e: i32) = "k_spot_add";                                  // spot += v * 2^e
extern fn between(to: i32, from: i32, e: i32, v: f64[3]&) = "k_spot_between";                       // the way from one to the other
extern fn round_to(to: i32, from: i32, v: const f64[3]&, e: i32, grid: i32) = "k_spot_round";       // `from` + v * 2^e, to the nearest multiple of 2^grid
extern fn planet(spot: i32) = "k_spot_planet";                                                      // its middle
extern fn sun(spot: i32) = "k_spot_sun";
extern fn take(spot: i32, other: i32) = "k_spot_take";                                              // spot -= other
extern fn join(spot: i32, other: i32) = "k_spot_join";                                              // spot += other
extern fn top(spot: i32, axis: i32, from: i32) -> i32 = "k_spot_top";                               // one of its three numbers without its sign: how many bits it has above bit `from`
extern fn minus(spot: i32, axis: i32) -> bool = "k_spot_minus";
extern fn bits(spot: i32, axis: i32, from: i32) -> u32 = "k_spot_bits";                             // 32 of them
extern fn put_bits(spot: i32, axis: i32, at: i32, w: u32, minus: bool) = "k_spot_put";
extern fn bits_of(v: f64) -> u32 = "k_bits_of";                                                     // of a small number

extern fn set_sun(x: f64, y: f64, z: f64) = "k_rule_sun";                                           // metres from the middle of the planet
extern fn start_number(n: u32) = "k_rule_start";                                                    // of this kosmos: another number, another ground
extern fn anchor(spot: i32, low: i32) = "k_anchor";                                                 // works out everything around this place
extern fn other_anchor() = "k_anchor_other";                                                        // changes to a second anchor and back again: witness.goose
extern fn anchor_strokes() = "k_anchor_strokes";                                                    // only the newest stroke again
extern fn field(spot: i32, n: f64[3]&) -> f64 = "k_field";                                          // so far to the next stone, in units of the anchor. Below 0: inside. n: which way is out
extern fn trace(spot: i32, d: const f64[3]&, pixel: f64, most: f64, skip: i32) -> f64 = "k_trace";     // a ray. Below 0: nothing there. Pieces of strokes from `skip` on do not count
extern fn trace_steps(most: i32) = "k_trace_steps";                                                 // 400 at first. After so many steps a ray gives up
extern fn trace_gave_up() -> f64 = "k_trace_gave_up";                                               // so far it came before nobody knew
extern fn trace_on(from: f64) = "k_trace_on";                                                       // the next ray begins there
extern fn trace_careful(yes: i32) = "k_trace_careful";                                              // 1: when it only came close to the ground, it says so, and does not guess
extern fn hit_lean(n: f64[3]&) = "k_hit_lean";                                                       // and which way is out there
extern fn hit() -> i32 = "k_hit";                                                                   // what it met: 0 the planet, 1 the sun, 2 and more a stroke. -1: it gave up

extern fn forget_strokes() = "k_strokes_forget";
extern fn begin_stroke(kind: i32, size: i32, grid: i32, spot: i32) -> i32 = "k_stroke_begin";       // kind 0: carve, 1: add
extern fn point(x: i32, y: i32, z: i32, replace: bool) = "k_stroke_point";
extern fn take_point() -> i32 = "k_stroke_take";                                                    // takes the newest point away, and the stroke when it was the only one. How many strokes are left
extern fn strokes() -> i32 = "k_strokes";
extern fn stroke(i: i32, what: i32) -> i32 = "k_stroke_about";                                      // 0: kind, 1: size, 2: grid, 3: how many points
extern fn stroke_point(i: i32, k: i32, axis: i32) -> i32 = "k_stroke_point_at";
extern fn stroke_spot(i: i32, spot: i32) = "k_stroke_spot";                                         // where it began
extern fn pieces() -> i32 = "k_pieces";                                                             // straight pieces of all strokes together
extern fn piece(i: i32, spot: i32, low: i32, one: f64[3]&, two: f64[3]&) -> f64 = "k_piece";        // its ends seen from there, and its radius
extern fn piece_kind(i: i32) -> i32 = "k_piece_kind";

extern fn rule_bytes() -> i64 = "k_rule_bytes";
extern fn eye_bytes() -> i64 = "k_eye_bytes";
extern fn send_rule() = "k_rule_send";                                                              // to the graphics chip
extern fn edit(i: i32, one: const f64[3]&, two: const f64[3]&, wide: f64, how: i32) = "k_eye_edit";
extern fn dot(i: i32, x: f64, y: f64, wide: f64, bright: f64) = "k_eye_dot";
extern fn send_eye(slot: i32, spot: i32, low: i32, edits: i32, epoch: i32, pixel: f64) = "k_eye_send";

fn vec(v: const f64[3]&) -> rays::Vec { rays::Vec { v[0], v[1], v[2] } }
fn list(v: rays::Vec) -> f64[3] { [v.x, v.y, v.z] }
fn way(to: i32, from: i32, e: i32) -> rays::Vec { var v: f64[3] = [0; 3]; between(to, from, e, v); return vec(v); }
fn move(spot: i32, v: rays::Vec, e: i32) { let l = list(v); add(spot, l, e); }
