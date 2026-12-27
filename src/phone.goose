// What the layer below Goose can do (native/gpu.c, native/phone.c, native/deep.cpp, native/kosmos.cpp). Every call waits until it is done.
namespace phone;

struct Push {                   // the same words as `Push` in shaders/common.glsl
    now: i32 = 0, before: i32 = 0, width: i32 = 0, height: i32 = 0, at_now: i32 = 0, at_before: i32 = 0, turn: i32 = 0, flags: i32 = 0,
    reach: f32 = 0, a: f32 = 0, b: f32 = 0, c: f32 = 0,
    was_width: i32 = 0, was_height: i32 = 0, shift_x: i32 = 0, shift_y: i32 = 0,
    holes: i32 = 65536, poor: i32 = 65536, check: i32 = 0, check_at: i32 = 0, room: i32 = 0, wishes: i32 = 0, most: i32 = 0, fine: f32 = 1, lead_x: i32 = 0, lead_y: i32 = 0, scouts_x: i32 = 0, scout_at: i32 = 0
}
// Everything around the eye for one picture (native/deep.cpp). The eye itself has a thousand digits; Goose only sees how it moved, in steps: one step is 2^unit units, and a unit is
// the 2,048th part of a metre.
struct Share { epoch: i32 = 0, keep: i32 = 30, sweep_from: i32 = 0, sweep: i32 = 0, exposure: f64 = 1, starlight: f64 = 0, brightness: f64 = 0, tiles: f64 = 0 }        // what the chip should know, too: `memory` and `light` in shaders/common.glsl
struct Where {
    gone: f64[3], scale: f64,               // the eye before, seen from the eye now, in steps. A step was so many of the steps now
    up: f64[3], clear: f64, high: f64,      // away from the middle of the nearer ball. How far the nearest stone is, about, and how high the eye is over the smooth ball
    sun: f64[3], pixels: f64[2],            // from the moon to the sun. How large the moon and the sun look, in pixels
    away: f64[3], lights: f64[2],           // to the other ball. The light of the nearer and of the other ball in one pixel, if they are smaller than that; else 0
    unit: i32, near: i32, windows: i32, dirty: i32, strokes: i32, large: i32       // near: 0 the moon, 1 the sun. dirty: new pieces of strokes that the tree has to learn now
}
struct Camera { eye: u32[4], right: f32[4], up: f32[4], ahead: f32[4], move: f32[4][3], back: f32[4][3] }

let NODES: i32 = 0; let SEEN: i32 = 1; let CONTROL: i32 = 2; let WISHES: i32 = 3; let FAR: i32 = 4; let LOOK: i32 = 5; let BLOCKS: i32 = 6;
let HERE: i32 = 7; let LARGE: i32 = 8; let LIST: i32 = 9; let TOLD: i32 = 10; let CAMERAS: i32 = 13; let STROKES: i32 = 14; let POINTS: i32 = 15; let HEAP: i32 = 16; let TILES: i32 = 17;

// time, words, life
extern fn now() -> f64 = "k_now";                               // seconds
extern fn sleep(seconds: f64) = "k_sleep";
extern fn say(title: const u8[:], text: const u8[:]) = "k_say"; // what the person reads while it runs
extern fn keep(report: const u8[:]) = "k_keep";                 // the report so far, in case the app crashes
extern fn trouble(out: u8[>..]&) = "k_trouble";                 // what went wrong, and forgets it
extern fn stopped() -> bool = "k_stopped";                      // the window is gone: leave at once
extern fn about(out: u8[>..]&) = "k_about";                     // the phone and its system, some lines
extern fn ask(what: i32) -> f64 = "k_ask";                      // one number about the phone, below 0: it does not say
let ASK_HZ: i32 = 0;            // how often a second the system says the screen changes
let ASK_WARMTH: i32 = 1;        // 1.0: the phone begins to slow down
let ASK_SLOWED: i32 = 2;        // 0: not slowed down, 1 and more: how much
let ASK_BATTERY: i32 = 3;       // per cent
let ASK_SAVING: i32 = 4;        // 1: battery saver is on
let ASK_BEATS: i32 = 5;         // how often a second the system wakes the app
let ASK_BEST: i32 = 6;          // the highest speed the screen offers
extern fn wish(kind: i32) -> bool = "k_wish";                   // 0: none, 1: 120 for the window, 2: also choose the screen's fastest way

// places, the rule and the strokes (native/deep.cpp)
extern fn here_bytes() -> i64 = "k_here_bytes";
extern fn stroke_bytes() -> i64 = "k_stroke_bytes";
extern fn point_bytes() -> i64 = "k_point_bytes";
extern fn deep_opened() = "k_deep_opened";
extern fn deep_new(seed: u32, free: bool, x: f64, y: f64, z: f64) = "k_deep_new";      // a new kosmos, with the sun in that direction. free: false: the still moon of Stage 0
extern fn eye_set(x: f64, y: f64, z: f64) = "k_eye_set";        // units, from the middle of the moon
extern fn eye_move(x: f64, y: f64, z: f64) = "k_eye_move";      // steps
extern fn here(slot: i32, pixel: f64, share: const Share&, out: Where&) = "k_here";
extern fn height(x: f64, y: f64, z: f64) -> f64 = "k_height";   // of a place above the stone, in steps, seen from the eye
extern fn ray(x: f64, y: f64, z: f64, from: f64, most: f64, pixel: f64, without_stroke: bool) -> f64 = "k_ray";       // how far the stone is in this direction. Below 0: nothing
extern fn stroke_begin(adds: bool, radius: f64) = "k_stroke_begin";
extern fn stroke_to(x: f64, y: f64, z: f64) -> bool = "k_stroke_to";
extern fn stroke_end() = "k_stroke_end";
extern fn waiting() -> i32 = "k_waiting";                       // new pieces that no picture knows yet

// the kosmos file (native/kosmos.cpp)
extern fn kosmos_open(path: const u8[:]) -> i32 = "k_kosmos_open";
extern fn kosmos_look() = "k_kosmos_look";                      // writes down only where one is
extern fn kosmos_save() = "k_kosmos_save";                      // everything
extern fn kosmos_leave() = "k_kosmos_leave";                    // waits until all is written
extern fn kosmos_wait() = "k_kosmos_wait";                      // waits until all is written
extern fn kosmos_seed() -> u32 = "k_kosmos_seed";
extern fn strokes() -> i32 = "k_strokes";                       // how many there are
extern fn remove(path: const u8[:]) = "k_remove";              // deletes a file
extern fn kosmos_bytes() -> i64 = "k_kosmos_bytes";
struct Look { right: f64[3], up: f64[3], ahead: f64[3] }
extern fn look_keep(v: const Look&, size: f64) = "k_look_keep"; // how the eye looks, and how large the hand is: 1 is that of a person
extern fn look_kept(v: Look&) -> f64 = "k_look_kept";

// a fast chip, please (native/hurry.c)
extern fn hurry(on: bool) = "k_hurry";                          // on from the start: after each picture Android hears how long it took, and that this was too long
extern fn hurried(out: u8[>..]&) = "k_hurried";                 // what came of it, in words

// the graphics chip
extern fn gpu_open() -> bool = "k_gpu_open";
extern fn gpu_close() = "k_gpu_close";
extern fn gpu_about(out: u8[>..]&) = "k_gpu_about";
extern fn gpu_software() -> bool = "k_gpu_software";
extern fn gpu_clock() -> bool = "k_gpu_clock";
extern fn buffer(at: i32, bytes: i64, shared: bool) -> bool = "k_buffer";
extern fn word(at: i32, index: i64) -> u32 = "k_word";
extern fn set_word(at: i32, index: i64, w: u32) = "k_set_word";
extern fn camera(index: i32, c: const Camera&) = "k_camera";
extern fn pictures(width: i32, height: i32, last_width: i32, last_height: i32) -> bool = "k_pictures";
extern fn pipe(name: const u8[:]) -> i32 = "k_pipe";
extern fn pipes(names: const u8[:]) -> bool = "k_pipes";         // compiles many shaders at the same time. A space between the names
extern fn made_pipe(name: const u8[:]) -> i32 = "k_made_pipe";   // one of them, or -1
extern fn shaders_known() -> bool = "k_shaders_known";           // the driver found what it compiled at an earlier start
extern fn shaders_keep() = "k_shaders_keep";                     // writes that down for the next start
extern fn begin() -> bool = "k_begin";
extern fn stamp() = "k_stamp";
extern fn run(pipe: i32, push: const Push&, x: i32, y: i32) = "k_run";
extern fn run_counted(pipe: i32, push: const Push&, buffer: i32, offset: i64) = "k_run_counted";
extern fn then() = "k_then";
extern fn fill(buffer: i32, value: u32, words: i64) = "k_fill";     // 0 words: all of it
extern fn open_picture() = "k_open_picture";
extern fn draw_last(push: const Push&) = "k_draw_last";
extern fn end() -> bool = "k_end";
extern fn ms(index: i32) -> f64 = "k_ms";
extern fn copy_picture(last: bool, to: i32) = "k_copy_picture";
extern fn save(from: i32, bytes: i64, path: const u8[:]) = "k_save";

// the screen
extern fn screen_open() -> bool = "k_screen_open";
extern fn screen_width() -> i32 = "k_screen_width";
extern fn screen_height() -> i32 = "k_screen_height";
extern fn screen_clock() -> bool = "k_screen_clock";
extern fn screen_says() -> f64 = "k_screen_says";
extern fn frame() -> bool = "k_frame";
extern fn show(pattern: bool, push: const Push&) -> bool = "k_show";
extern fn next_shown() -> i64 = "k_next_shown";
extern fn forget_shown() = "k_forget_shown";     // from here on, next_shown tells only about pictures that are still to come
extern fn idle() = "k_idle";

// code that the app makes itself (native/make.c)
extern fn translate(goose: const u8[:]) -> bool = "k_translate";
extern fn build_here() -> bool = "k_build_here";
extern fn build_file() -> bool = "k_build_file";
extern fn call_made(n: i64) -> i64 = "k_call_made";
