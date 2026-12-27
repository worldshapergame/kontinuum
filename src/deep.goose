// Stage 1: what the processor works out with very long numbers (native/deep.cpp), and the file (native/kosmos.cpp).
import rays;
namespace deep;

// Places have names: numbers of 1024 bits do not fit into a variable here.
let EYE: i32 = 0; let BODY: i32 = 1; let FOCUS: i32 = 2; let HAND: i32 = 3;

extern fn look(index: i32, slot: i32, right: const rays::Vec&, up: const rays::Vec&, ahead: const rays::Vec&, size: f64) -> f64 = "k_deep_look";     // puts the eye of a picture where EYE is; gives back how near the nearest stone may be, metres
extern fn number(what: i32, index: i32) -> f64 = "k_deep_number";
let FINEST: i32 = 0; let WINDOWS: i32 = 1; let UNIT: i32 = 2; let FIELD: i32 = 4; let OUT: i32 = 5; let HEIGHT: i32 = 8; let UP: i32 = 9; let SUN_NEAR: i32 = 12; let SUN: i32 = 13;
let WAVES: i32 = 16; let STEPS: i32 = 18; let SUN_FAR: i32 = 19; let FAR: i32 = 20;           // OUT, UP and SUN are three numbers each

extern fn go(which: i32, by: const rays::Vec&) = "k_place_go";                         // metres
extern fn copy(to: i32, from: i32) = "k_place_copy";
extern fn eye_of(to: i32, index: i32) = "k_place_eye";
extern fn between(a: i32, b: i32, out: rays::Vec&) = "k_place_between";                // a - b, metres
extern fn moved(from: i32, to: i32, out: rays::Vec&) = "k_eye_moved";                  // between the eyes of two pictures, in the unit of the second
extern fn on_ground(which: i32, high: f64) = "k_place_on_ground";
extern fn up(which: i32, out: rays::Vec&) = "k_place_up";
extern fn far(which: i32) -> f64 = "k_place_far";                                     // from the middle of the planet, metres
extern fn start(which: i32) = "k_place_start";
extern fn field(which: i32, lean: rays::Vec&) -> f64 = "k_field";
extern fn field_from_eye(by: const rays::Vec&, near: f64) -> f64 = "k_field_from_eye";
extern fn ray(way: const rays::Vec&, guess: f64, without_last: bool, which: i32, out: rays::Vec&) -> f64 = "k_ray";
extern fn world_bytes() -> i32 = "k_world_bytes";
extern fn exposure(e: f64) = "k_exposure";
extern fn pick(x: i32, y: i32) = "k_pick";

extern fn stroke_begin(carve: bool, which: i32, radius: f64) = "k_stroke_begin";
extern fn stroke_go(which: i32) -> i32 = "k_stroke_go";
extern fn stroke_radius() -> f64 = "k_stroke_radius";
extern fn new(seed: u32) = "k_kosmos_new";
extern fn load() -> i32 = "k_kosmos_load";
extern fn aside() = "k_kosmos_aside";
extern fn save(wait: bool) -> i32 = "k_kosmos_save";
extern fn view(i: i32) -> f64 = "k_kosmos_view";
extern fn set_view(i: i32, v: f64) = "k_kosmos_set_view";
extern fn about(what: i32) -> f64 = "k_kosmos_number";
let BYTES: i32 = 0; let STROKES: i32 = 1; let POINTS: i32 = 2; let SEED: i32 = 3; let FAILED: i32 = 4;

fn three(what: i32) -> rays::Vec { rays::Vec { number(what, 0), number(what + 1, 0), number(what + 2, 0) } }
