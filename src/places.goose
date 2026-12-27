// Places in the kosmos, and the strokes of the hand (native/world.cpp). A place has as many digits as it needs, so there is no largest and no smallest one. Places have numbers here:
// 0 to 63 are the eyes of pictures (rays.goose), 64 to 95 are free. Each has a unit of its own: 2^unit times 2^-11 m. All ways are told in the unit of the place.
namespace places;

let FREE: i32 = 64;

extern fn on_ball(i: i32, up: const f64[3]&, high: f64) = "k_place_on_ball";        // over the smooth ball, in units of 2^0
extern fn from_middle(i: i32, v: const f64[3]&) = "k_place_from_middle";            // of the planet, whole units of 2^0
extern fn to_ground(i: i32, up: const f64[3]&) -> f64 = "k_place_to_ground";        // goes along this line to the ground, without strokes. Gives back how far that was
extern fn copy(to: i32, from: i32) = "k_place_copy";
extern fn move(i: i32, v: const f64[3]&) = "k_place_move";
extern fn unit(i: i32) -> i32 = "k_place_unit";
extern fn set_unit(i: i32, unit: i32) = "k_place_set_unit";
extern fn between(from: i32, to: i32, out: f64[3]&) = "k_place_between";
extern fn planet(i: i32, out: f64[6]&) = "k_place_planet";                          // 0 to 2: away from the planet. 3: how far from its middle, 4: above its smooth ball, 5: above the ground without strokes
extern fn over(i: i32, wide: f64) -> f64 = "k_place_over";                          // height over a ground that has only waves longer than this
extern fn above(i: i32, away: f64[3]&) -> f64 = "k_place_above";                    // of everything, with strokes. below 0: inside of the stone. away: the way out
extern fn sun(i: i32, out: f64[4]&) = "k_place_sun";                                // 0 to 2: towards the sun. 3: how far its surface is
extern fn table(eye: i32) = "k_place_table";                                        // tells the graphics chip about this eye

extern fn pieces() -> i64 = "k_pieces";
extern fn room() -> bool = "k_piece_room";
extern fn add(from: i32, to: i32, size: i32, more: bool, starts: bool) = "k_piece_add";     // one more piece of a stroke. more: adds stone. starts: a new stroke. Its radius is 2^(size / 4) units of 2^0
extern fn clear() = "k_pieces_clear";
extern fn fresh(from: i64) = "k_pieces_fresh";                                      // pieces from here on are new for the next picture
extern fn radius(size: i32, unit: i32) -> f64 = "k_radius";
