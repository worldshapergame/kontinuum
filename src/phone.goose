// Stage 0: what the thin C layer can do (native/gpu.c, native/phone.c). Every call waits until it is done.
namespace phone;

struct Push {                   // the same words as `Push` in shaders/common.glsl
    now: i32 = 0, before: i32 = 0, width: i32 = 0, height: i32 = 0, at_now: i32 = 0, at_before: i32 = 0, turn: i32 = 0, flags: i32 = 0,
    reach: f32 = 0, a: f32 = 0, b: f32 = 0, c: f32 = 0,
    was_width: i32 = 0, was_height: i32 = 0, shift_x: i32 = 0, shift_y: i32 = 0,
    holes: i32 = 65536, poor: i32 = 65536, check: i32 = 0, check_at: i32 = 0, room: i32 = 0, wishes: i32 = 0, most: i32 = 0, fine: f32 = 1, lead_x: i32 = 0, lead_y: i32 = 0, scouts_x: i32 = 0, scout_at: i32 = 0
}
struct Camera { right: f32[4], up: f32[4], ahead: f32[4], move: f32[4][3], back: f32[4][3], info: i32[4], ball: f32[4], star: f32[4], more: f32[4], edit: f32[4] }

let NODES: i32 = 0; let SEEN: i32 = 1; let CONTROL: i32 = 2; let WISHES: i32 = 3; let FAR: i32 = 4; let LOOK: i32 = 5; let BLOCKS: i32 = 6;
let DEEP: i32 = 7; let SHAPES: i32 = 14; let TOPS: i32 = 15; let OWNER: i32 = 16; let GLOW: i32 = 17; let WARM: i32 = 18;
let LARGE: i32 = 8; let LIST: i32 = 9; let TOLD: i32 = 10; let CAMERAS: i32 = 13;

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
extern fn pipes_together() = "k_pipes_together"; extern fn pipes_ready() -> bool = "k_pipes_ready";      // between these two, `pipe` only writes down what is wanted. Then all are made at the same time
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

// the places without an end, and the land there (native/deep.cpp). Metres, except where it says units: 2^-11 m
extern fn deep_open() -> bool = "k_deep_open";
extern fn eye_units(x: f64, y: f64, z: f64) = "k_eye_units";        // puts the eye somewhere, from the middle of the moon
extern fn eye_move(x: f64, y: f64, z: f64) = "k_eye_move";
extern fn eye_from_middle(axis: i32) -> f64 = "k_eye_from_middle";
extern fn eye_to_sun(axis: i32) -> f64 = "k_eye_to_sun";
extern fn eye_put(slot: i32) = "k_eye_put";                         // tells the chip about it, as this camera
extern fn eye_info(slot: i32, what: i32) -> f64 = "k_eye_info";     // 0: first band, 1: last band, 2: scale, 3: metres to the stone, 4 to 6: from the middle of the moon, in radii, 7 to 9: from that of the sun, 10: strokes, 11: first of them, 12: height above the land, 13: the unit of the picture in units of the first band
extern fn eye_gone(now: i32, before: i32, axis: i32) -> f64 = "k_eye_gone";       // from one camera back to another, in units of its picture. axis 3: the units of the other one in units of this one
extern fn ground(x: f64, y: f64, z: f64, ux: f64, uy: f64, uz: f64, guess: f64, about: f64) -> f64 = "k_ground";     // units: how far the ground is on this line
extern fn pick(x: f64, y: f64, z: f64, pixel: f64) -> f64 = "k_pick";            // metres to the stone in this direction, below 0: there is none
extern fn strokes() -> i32 = "k_strokes";
extern fn strokes_until(n: i32) = "k_strokes_until";                             // `pick` knows only the first n, below 0: all
extern fn strokes_full() -> bool = "k_strokes_full";
extern fn strokes_clear() = "k_strokes_clear";
extern fn stroke(sign: i32, bit: i32, size: i32, from: const i32[3]&, to: const i32[3]&) -> bool = "k_stroke";      // a ball of (8 + size) / 8 * 2^bit steps goes from one place to another; both counted from the mark in 2^(bit - 3) steps
extern fn strokes_sum() -> u32 = "k_strokes_sum";                                // one number for all of them, to compare
extern fn stroke_back() = "k_stroke_back";                                       // takes the last one away
extern fn mark_by(axis: i32, bit: i32, n: i32) = "k_mark_by";
extern fn mark_middle() = "k_mark_middle";                                       // the mark is a place that is kept: where the last stroke began
extern fn mark_way(axis: i32, x: f64, bit: i32, out: u8[>..]&) = "k_mark_out";    // from the mark to a place x metres from the eye, in steps of 2^bit, as few bytes as possible
extern fn mark_go(axis: i32, bit: i32, from: const u8[:]) = "k_mark_in";
extern fn eye_save(out: u8[>..]&) = "k_eye_out";
extern fn eye_load(from: const u8[:]) -> bool = "k_eye_in";
extern fn mark_to(axis: i32, x: f64, bit: i32) -> f64 = "k_mark_to";
extern fn bit_of(metres: f64) -> f64 = "k_bit_of";
extern fn changed(from: i32, what: i32) -> f64 = "k_changed";
extern fn changed_put(from: i32) -> i32 = "k_changed_put";
extern fn meets() -> bool = "k_meets"; extern fn all_met() = "k_all_met";       // strokes that only now are large enough to be seen
extern fn land_here() -> f64 = "k_land_here";                                    // how high the eye is above the stone, now
extern fn land(x: f64, y: f64, z: f64, fine: f64) -> f64 = "k_land";             // of a place that is x, y, z metres from the eye: how high it is above the stone. fine: the shortest wave that counts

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
