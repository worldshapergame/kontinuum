// Stage 1: places with 256 bits (native/place.cpp). One step is 2^-161 m, far below the size of an atom, and all of them together are larger than everything one can see.
// The bit b stands for 2^(b - STEP) metres. Whatever needs only some digits is a fraction: a Vec in units of 2^bit steps.
namespace place;

let STEP = 161.0;
let UNIT0: i32 = 150;           // the unit of Stage 0, 2^-11 m
let PIECES: i64 = 8192;
let INDEX_BYTES: i64 = 262144 * 32 + 2097152 * 4;      // ENTRIES and LISTED in native/place.h

struct Place { v: u64[4][3] = [[0; 4]; 3] }
struct Vec3 { v: f64[3] = [0; 3] }

fn same(a: const Place&, b: const Place&) -> bool { for i in 3 { for j in 4 { if a.v[i][j] != b.v[i][j] { return false; } } } return true; }
extern fn middle(out: Place&, sun: i32) = "place_middle";                              // of the planet; of the sun
extern fn go(p: Place&, by: const Vec3&, bit: f64) = "place_move";
extern fn from(out: Vec3&, a: const Place&, b: const Place&, bit: f64) = "place_from";  // a - b
extern fn high(p: const Place&, finest: i32, bit: f64) -> f64 = "place_high";           // above the true ground, with all strokes and all waves of more than 2^finest steps
extern fn smooth(p: const Place&, bit: f64, sun: i32) -> f64 = "place_smooth";          // above the smooth ball
extern fn out_of(out: Vec3&, p: const Place&, finest: i32) = "place_out";               // the direction out of the ground
extern fn see(eye: const Place&, unit: i32, way: const Vec3&, pixel: f64, start: f64) -> f64 = "place_see";      // how far one sees that way: the logarithm of steps. 1e9: the sky
extern fn patient(steps: i32) = "place_patient";      // for tests: `see` may take so many steps

extern fn add(kind: i32, radius_bit: f64, a: const Place&, b: const Place&) -> i32 = "piece_add";      // 1: stone is added, 2: carved away. Below 0: it does not fit
extern fn clear() = "pieces_clear";
extern fn count() -> i32 = "pieces_count";
extern fn piece(i: i32, radius_bit: f64&, a: Place&, b: Place&) -> i32 = "piece_at";
extern fn all_new() = "index_all";      // a new graphics chip knows nothing: tell it all strokes again
extern fn test() -> i32 = "place_test";

// the file of a kosmos (native/kosmos.cpp)
struct Look { at: Place = Place { .. }, right: f64[3] = [1, 0, 0], ahead: f64[3] = [0, 0, 1], unit: i32 = 150, spare: i32 = 0 }     // where an eye is and where it looks
extern fn save(path: const u8[:], looks: const Look&, many: i32) -> i64 = "k_kosmos_save";     // its size. Another thread writes it to the memory of the phone
extern fn load(path: const u8[:], looks: Look&, many: i32) -> i64 = "k_kosmos_load";           // its size. 0: there is none; below 0: it cannot be read
extern fn aside(path: const u8[:]) = "k_kosmos_aside";                                         // keeps the file under another name, so that a new kosmos can begin
extern fn written() -> bool = "k_kosmos_wait";                                                 // waits until the last one is written. False: that did not work
extern fn start(number: u32) = "place_start";                                                  // the start number: other numbers make other hills. 0: the stone of Stage 0
extern fn started() -> u32 = "place_started";
extern fn test_file() -> i32 = "kosmos_test";

extern fn eye(camera: i32, at: const Place&, unit: i32, sun: i32, newest: i32, fresh: i32) = "k_eye";      // for one picture. sun: 1: it is a ball that one can go to
extern fn index() = "k_index";          // between `begin` and `end`
