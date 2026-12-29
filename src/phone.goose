// Stage 0: what the thin C layer can do (native/gpu.c, native/phone.c). Every call waits until it is done.
namespace phone;

struct Push {                   // the same words as `Push` in shaders/common.glsl
    now: i32 = 0, before: i32 = 0, width: i32 = 0, height: i32 = 0, at_now: i32 = 0, at_before: i32 = 0, turn: i32 = 0, flags: i32 = 0,
    reach: f32 = 0, a: f32 = 0, b: f32 = 0, c: f32 = 0,
    was_width: i32 = 0, was_height: i32 = 0, shift_x: i32 = 0, shift_y: i32 = 0,
    holes: i32 = 65536, poor: i32 = 65536, check: i32 = 0, check_at: i32 = 0, room: i32 = 0, wishes: i32 = 0, most: i32 = 0, fine: f32 = 1, lead_x: i32 = 0, lead_y: i32 = 0, scouts_x: i32 = 0, scout_at: i32 = 0
}
struct Camera { eye: u32[4], right: f32[4], up: f32[4], ahead: f32[4], move: f32[4][3], back: f32[4][3] }

let NODES: i32 = 0; let SEEN: i32 = 1; let CONTROL: i32 = 2; let WISHES: i32 = 3; let FAR: i32 = 4; let LOOK: i32 = 5; let BLOCKS: i32 = 6;
let LIGHT: i32 = 7; let LARGE: i32 = 8; let LIST: i32 = 9; let TOLD: i32 = 10; let CAMERAS: i32 = 13;

// time, words, life
extern fn now() -> f64 = "k_now";                               // seconds
extern fn sleep(seconds: f64) = "k_sleep";
extern fn say(title: const u8[:], text: const u8[:]) = "k_say"; // what the person reads while it runs
extern fn keep(report: const u8[:]) = "k_keep";                 // the report so far, in case the app crashes
extern fn trouble(out: u8[>..]&) = "k_trouble";                 // what went wrong, and forgets it
extern fn note(what: const u8[:], name: const u8[:]) = "k_note"; // where it is now, in case it stops there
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

// how the start of a kosmos goes (native/start.c). It is remembered for the next one
extern fn start_begin(version: const u8[:]) -> i32 = "k_start_begin";   // which way to go. 0: the usual one, 1: the careful one, because the last start stopped in the middle
extern fn start_well() = "k_start_well";                        // the first pictures are there
extern fn start_left() = "k_start_left";                        // the person left before that
extern fn start_about(out: u8[>..]&) = "k_start_about";

// a fast chip, please (native/hurry.c)
extern fn hurry(on: bool) = "k_hurry";                          // on from the start: after each picture Android hears how long it took, and that this was too long
extern fn hurried(out: u8[>..]&) = "k_hurried";                 // what came of it, in words

// the graphics chip
extern fn gpu_open() -> bool = "k_gpu_open";
extern fn gpu_close() = "k_gpu_close";
extern fn patience(seconds: f64) = "k_patience";                // so long one piece of work may take. After that the chip counts as stuck
extern fn gpu_remember() = "k_gpu_remember";                    // keeps the translated shaders for the next start
extern fn gpu_about(out: u8[>..]&) = "k_gpu_about";
extern fn gpu_lost() -> bool = "k_gpu_lost";                    // the chip stopped and was started anew by Android. It can be opened again
extern fn gpu_software() -> bool = "k_gpu_software";
extern fn gpu_clock() -> bool = "k_gpu_clock";
extern fn buffer(at: i32, bytes: i64, shared: bool) -> bool = "k_buffer";
extern fn word(at: i32, index: i64) -> u32 = "k_word";
extern fn set_word(at: i32, index: i64, w: u32) = "k_set_word";
extern fn camera(index: i32, c: const Camera&) = "k_camera";
extern fn pictures(width: i32, height: i32, last_width: i32, last_height: i32) -> bool = "k_pictures";
extern fn pipe(name: const u8[:]) -> i32 = "k_pipe";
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
