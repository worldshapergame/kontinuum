// Stage 1: places with endlessly many digits, bands of sizes, and the strokes of the hand (native/deep.h, native/deep.cpp).
import rays;
namespace deep;

let BANDS: i32 = 7; let PIECES: i32 = 8;                                       // its buffers
let EYE: i32 = 0; let BODY: i32 = 1; let PIVOT: i32 = 2; let HAND: i32 = 3; let PLANET: i32 = 4; let SUN: i32 = 5;       // marks
let ADD: i32 = 0; let CARVE: i32 = 1;
let UNIT = 2048.0;                          // units of Stage 0 in one metre

extern fn begin_again() = "k_begin_again";
extern fn eye_put(x: f64, y: f64, z: f64) = "k_eye_put";
extern fn eye_go(x: f64, y: f64, z: f64, e: i32) = "k_eye_go";
extern fn eye_toward(what: i32, share: f64) = "k_eye_toward";
extern fn eye_up(clear: f64, e: i32) = "k_eye_up";
extern fn mark(what: i32, ago: i32, x: f64, y: f64, z: f64, e: i32) = "k_mark";
extern fn log_far(what: i32) -> f64 = "k_log_far";
extern fn aim(camera: i32) -> i32 = "k_aim";
extern fn first_band() -> i32 = "k_first_band";
extern fn prepared() -> i32 = "k_prepared";
extern fn hand_here() -> bool = "k_hand_here";
extern fn works() -> i32 = "k_works";
extern fn log_clear() -> f64 = "k_log_clear";
extern fn log_inside() -> f64 = "k_log_inside";
extern fn forget_trees() = "k_forget_trees";
extern fn digits() -> i32 = "k_digits";
extern fn stroke(op: i32, size: i32) = "k_stroke";
extern fn stroke_on() -> bool = "k_stroke_on";
extern fn strokes() -> i32 = "k_strokes";
extern fn points() -> i32 = "k_points";
extern fn to_mark(what: i32) -> rays::Vec = "k_to_mark";
extern fn moved() -> rays::Vec = "k_moved";
extern fn up() -> rays::Vec = "k_up";
extern fn away() -> rays::Vec = "k_away";
