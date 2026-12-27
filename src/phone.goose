// What the thin C layer can do (native/gpu.c, native/phone.c), and the exact numbers (native/far.cpp). Every call waits until it is done.
namespace phone;

struct Push {                   // the same words as `Push` in shaders/common.glsl
    now: i32 = 0, before: i32 = 0, width: i32 = 0, height: i32 = 0, at_now: i32 = 0, at_before: i32 = 0, turn: i32 = 0, flags: i32 = 0,
    reach: f32 = 0, a: f32 = 0, b: f32 = 0, c: f32 = 0,
    was_width: i32 = 0, was_height: i32 = 0, shift_x: i32 = 0, shift_y: i32 = 0,
    holes: i32 = 65536, poor: i32 = 65536, check: i32 = 0, check_at: i32 = 0, room: i32 = 0, wishes: i32 = 0, most: i32 = 0, fine: f32 = 1, lead_x: i32 = 0, lead_y: i32 = 0, scouts_x: i32 = 0, scout_at: i32 = 0
}

let NODES: i32 = 0; let SEEN: i32 = 1; let CONTROL: i32 = 2; let WISHES: i32 = 3; let FAR: i32 = 4; let LOOK: i32 = 5; let BLOCKS: i32 = 6;
let PLACES: i32 = 7;
let LARGE: i32 = 8; let LIST: i32 = 9; let TOLD: i32 = 10; let CAMERAS: i32 = 13; let PARTS: i32 = 14; let GLOW: i32 = 15; let SPARE: i32 = 16;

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
extern fn pictures(width: i32, height: i32, last_width: i32, last_height: i32) -> bool = "k_pictures";
extern fn pipe(name: const u8[:]) -> i32 = "k_pipe";
extern fn pipes(names: const u8[:]) = "k_pipes";         // gets several ready side by side, so that `pipe` finds them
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

// exact places (native/far.cpp): the eye may be anywhere between a grain and a galaxy
struct Stand { at: f64[3], right: f64[3], up: f64[3], ahead: f64[3], size: f64, least: f64, width: i32, height: i32 }       // the same words as in native/far.h, where they are explained
struct Aim { turned: f64[2], height: f64, near: f64, finest: f64, shift: i32[2], windows: i32, parts: i32, moved: i32, changed: i32 }
struct Touch { far: f64, x: f64, y: f64, z: f64, hit: i32, deep: i32 }
extern fn world(sun: i32) = "k_world";
extern fn stand(eye: i32, s: const Stand&) = "k_stand";
extern fn go(eye: i32, from: i32, s: const Stand&, deep: i32) = "k_go";
extern fn aim(now: i32, before: i32, out: Aim&) = "k_aim";
extern fn aim_done() = "k_aim_done";
extern fn new_tree() = "k_new_tree";
extern fn touch(eye: i32, ray: const f64[3]&, out: Touch&) = "k_touch";
extern fn up_at(eye: i32, up: f64[3]&) = "k_up";
extern fn apart(eye: i32, other: i32, deep: i32) -> f64 = "k_apart";
extern fn remember(eye: i32, ray: const f64[3]&, far: f64, deep: i32) = "k_remember";
extern fn home(eye: i32, out: Touch&) = "k_home";
extern fn near(eye: i32) -> f64 = "k_near";
extern fn free_way(eye: i32, way: f64[3]&) = "k_free";
extern fn inside(eye: i32) -> i32 = "k_inside";
extern fn from_middle(eye: i32) -> f64 = "k_from_middle";
extern fn ground_at(at: const f64[3]&, up: const f64[3]&) -> f64 = "k_ground";
extern fn place_size() -> i64 = "k_place_size";
extern fn parts_size() -> i64 = "k_parts_size";
extern fn hand_down(eye: i32, kind: i32, ray: const f64[3]&, size: f64) -> i32 = "k_hand_down";
extern fn hand_move(eye: i32, ray: const f64[3]&) -> i32 = "k_hand_move";
extern fn hand_up() = "k_hand_up";
extern fn strokes() -> i64 = "k_strokes";
extern fn parts() -> i64 = "k_parts";
extern fn kosmos_open(path: const u8[:]) -> bool = "k_kosmos_open";
extern fn kosmos_save(eye: i32) -> i64 = "k_kosmos_save";
extern fn kosmos_size() -> i64 = "k_kosmos_size";
extern fn kosmos_aside(path: const u8[:]) = "k_kosmos_aside";
extern fn kosmos_view(out: Stand&) -> bool = "k_kosmos_view";
extern fn kosmos_return(eye: i32, s: const Stand&) -> bool = "k_kosmos_return";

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
