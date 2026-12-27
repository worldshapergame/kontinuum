// Stage 1: places with endlessly many digits, bands of sizes, and the strokes of the hand (native/deep.h, native/deep.cpp).
import rays;
namespace deep;

let BANDS: i32 = 7; let PIECES: i32 = 8;                                       // its buffers
let EYE: i32 = 0; let BODY: i32 = 1; let PIVOT: i32 = 2; let HAND: i32 = 3; let PLANET: i32 = 4; let SUN: i32 = 5; let GROUND: i32 = 6; let AHEAD: i32 = 7;       // marks
let ADD: i32 = 0; let CARVE: i32 = 1;
let UNIT = 2048.0;                          // units of Stage 0 in one metre

extern fn begin_again() = "k_begin_again";
extern fn eye_put(x: f64, y: f64, z: f64) = "k_eye_put";
extern fn eye_go(x: f64, y: f64, z: f64, e: i32) = "k_eye_go";
extern fn eye_toward(what: i32, share: f64) = "k_eye_toward";
extern fn eye_up(clear: f64, e: i32) = "k_eye_up";
extern fn eye_keep(low: f64, high: f64) -> f64 = "k_eye_keep";
extern fn eye_round(x: f64, y: f64, z: f64, far: f64, e: i32) = "k_eye_round";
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
extern fn stroke_off(what: i32) -> f64 = "k_stroke_off";
extern fn strokes() -> i32 = "k_strokes";
extern fn points() -> i32 = "k_points";
extern fn to_mark(what: i32) -> rays::Vec = "k_to_mark";
extern fn moved() -> rays::Vec = "k_moved";
extern fn up() -> rays::Vec = "k_up";
extern fn away() -> rays::Vec = "k_away";

// keeping it: native/keep.inc, native/files.c
extern fn view_put(i: i32, v: f64) = "k_view_put";                              // 16 numbers of the view that are kept, too
extern fn view_get(i: i32) -> f64 = "k_view_get";
extern fn kosmos_keep(name: const u8[:], wait: bool) -> bool = "k_kosmos_keep";
extern fn kosmos_open(name: const u8[:]) -> i32 = "k_kosmos_open";               // 0: it is here, 1: broken, 2: from a newer version, 3: there was none, 4: it is there, but cannot be read now. Only after 0 it is not a new one
extern fn kosmos_bytes() -> i64 = "k_kosmos_bytes";
extern fn kosmos_failed() -> bool = "k_kosmos_failed";
