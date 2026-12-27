// Stage 1: places without a smallest step, and what the graphics chip gets to know about them (native/deep.cpp). A place lies in one of 80 slots: 0 to 63 belong to the cameras.
import vec;
namespace deep;

extern fn sizes(what: i32) -> i64 = "k_deep_sizes";                                  // bytes of a scene, of a piece of a stroke, and so many pieces there can be
extern fn start(to_sun: const rays::Vec&, far: f64, wide: f64) = "k_deep_start";           // far, wide: units
extern fn sun(to_sun: const rays::Vec&) = "k_deep_sun";
extern fn local(place: i32, x: f64, y: f64, z: f64) = "k_place_local";               // seen from the middle of the planet, in units
extern fn same(to: i32, from: i32) = "k_place_same";
extern fn go(place: i32, by: const rays::Vec&, e: i32) = "k_place_go";                     // in units of 2^e
extern fn apart(a: i32, b: i32, e: i32, out: rays::Vec&) = "k_place_apart";                // a - b
extern fn from_middle(place: i32, of_sun: bool, e: i32, out: rays::Vec&) = "k_place_from_middle";
extern fn look(place: i32) -> i32 = "k_look";                                       // works out everything for an eye there, and says which unit fits: 2^e
extern fn look_fixed(place: i32, e: i32) -> i32 = "k_look_fixed";
extern fn scene(camera: i32) = "k_scene";                                          // hands the newest look to the graphics chip
extern fn near(of_sun: bool) -> f64 = "k_near";                                     // how far the eye is from the stone or from the sun, in units of 2^e. Below 0: inside
extern fn upright(size: f64, out: rays::Vec&) = "k_upright";                         // which way is up for an eye that is 2^size units away from the stone
extern fn high() -> f64 = "k_high";                                                // units above the smooth ball
extern fn cast(d: const rays::Vec&, pixel: f64, strokes: i32, out: rays::Vec&) -> f64 = "k_cast"; // how far the first surface is, in units of 2^e, below 0: none. out: the way out of the stone there
extern fn lit(from: const rays::Vec&, far: f64, size: f64) -> bool = "k_lit";            // does the sun reach this place, so far from the eye? For tests
extern fn ground(x: f64, y: f64, z: f64, up_x: f64, up_y: f64, up_z: f64) -> f64 = "k_ground";
extern fn pixel(size: f64) = "k_pixel";                                            // how wide one is, one unit away
extern fn stroke(kind: i32, size: f64, a: i32, b: i32, joined: bool) -> i32 = "k_stroke";         // the hand: a ball moved from place a to place b. kind: 1 adds stone, 2 takes it away. size: log2 of its radius in units. joined: it goes on where the last one ended. Gives back its number, -1: no room
extern fn stroke_to(i: i32, b: i32) = "k_stroke_to";                               // its end goes somewhere else
extern fn strokes() -> i32 = "k_strokes";
extern fn strokes_end(count: i32) = "k_strokes_end";                               // forgets all after the first `count`. The tree has to begin anew then
extern fn cut_levels(camera: i32) -> i32 = "k_cut_levels";                         // so many levels of the tree have to be made anew for this picture, 0: nothing changed
extern fn root(camera: i32, tree: i32, how: i32) -> i32 = "k_root";                    // says where a tree begins in this picture. how: 1: it is empty, 2: its memory is nearly full. 1: it has to begin anew
extern fn rooted(tree: i32) = "k_rooted";                                          // chain.comp did that
extern fn cuts_done() = "k_cuts_done";
extern fn snap(place: i32, e: i32) = "k_place_snap";                              // to the nearest multiple of 2^e units
extern fn keep_out(place: i32, least: f64, e: i32) -> f64 = "k_keep_out";          // not into the stone: moves the place until the stone is at least so far away, in units of 2^e. Gives back how far it is
extern fn unit() -> i32 = "k_unit";                                                // that of the newest look
