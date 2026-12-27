// Stage 1: places with 256 bits, and the rule of the stone worked out exactly around the eye (native/place.cpp).
// Goose sees these functions through src/place.goose. The graphics chip only gets what `frame_data` writes: everything as seen from the eye.
#pragma once
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif

typedef struct { uint64_t v[3][4]; } Place;                          // x, y, z: whole steps of 2^-161 m, the lowest word first. The planet lies in the middle of everything
typedef struct { double v[3]; } Vec3;

enum { STEP = 161, UNIT0 = 150 };                                    // the bit b of a place stands for 2^(b - STEP) metres. UNIT0: the unit of Stage 0, half a millimetre
enum { WINDOWS = 20, TABLE = 192, FRESH = 8, FRAMES = 64, PIECE_RINGS = 4, PIECES = 8192, CLOSE = 16 };      // the same numbers are in shaders/common.glsl. The last 4 windows only hold digits

// What the shaders know about the eye of one picture (`Frame` in shaders/common.glsl). All distances are in units of window 0, or as it says.
typedef struct {
    uint32_t eye[4], rule[4];                                        // the lowest 32 bits of the eye in units of this window (each has 2^16 of those of the one before); the same from the corner of the planet's cube
    float under[4], over[4];                                         // what the whole units leave: from the unit's lower wall to the eye, from the eye to its upper wall
    float bend, sun_bend, sun_high, spare;                           // 1 / distance to the middle of the planet, of the sun; height above the sun
} Window;
typedef struct {
    int32_t unit, windows, longest, flat;                            // the bit that is one unit of window 0; the longest wave is 2^longest units; from 2^flat on they are flatter
    int32_t seed, pieces, index_mask, fresh_count;                   // seed: number of the wave of one unit
    uint32_t levels[4];                                              // on which levels of the tree the index holds strokes
    float planet[4], sun[4];                                         // direction from the middle of the ball to the eye, and the distance in its radii
    float reach, sun_reach, radius_bit, sun_bit;                     // the stone ends at so many radii; the radius is 2^radius_bit units
    float light[4];                                                  // the sun, seen from the planet; w: 1: the sun is there to be seen
    float fresh[FRESH][2][4];                                        // changes of the last moment, seen from the eye: one end and the radius, the other end. In units of 2^fresh_bit
    int32_t fresh_bit, cut_level, cut_id, cut_small;                 // cut_id: so many of them enter the tree now; cut_level: 1: stone may come where there was none; cut_small: children of this level are made anew
    uint32_t cut[2][8][4];                                           // the box around them: two corners, 32 bits at a time, the lowest first
    uint32_t place[8][4];                                            // the whole eye, in the same way
    Window window[WINDOWS];
    float waves[TABLE][4];                                           // [k]: slope of all waves of 2^k units and longer, and how high the eye is above the ground that these alone make, in units of 2^k
    float close[CLOSE][TABLE];                                       // the same height for the strokes whose surface is very near (`spare` of a piece)
} Frame;
typedef struct {                                                     // a piece of a stroke, seen from the eye, in units of 2^bit of those of window 0 (`Piece` in shaders/common.glsl)
    float to_eye[3], high;                                           // direction from the nearest point of its axis to the eye; how high the eye is above its smooth surface
    float axis[3], length;
    float along, bend, over, spare;                                  // where on the axis the nearest point is; 1 / distance to it; how far the eye is beyond that end of the axis; spare: 1 and more: its row in `close`
    int32_t rough, kind, bit, id;                                    // its surface has all waves shorter than 2^rough units; 1: stone is added, 2: carved away
} PieceSeen;

void place_middle(Place *out, int sun);                               // of the planet, or of the sun
void place_move(Place *p, const Vec3 *by, double bit);                // by: in units of 2^bit steps
void place_from(Vec3 *out, const Place *a, const Place *b, double bit);      // a - b, in such units
double place_high(const Place *p, int finest, double bit);            // how high above the true ground with its strokes and all waves of more than 2^finest steps. In units of 2^bit steps
double place_smooth(const Place *p, double bit, int sun);             // how high above the smooth ball
void place_out(Vec3 *out, const Place *p, int finest);                // the direction out of the ground there
void frame_data(Frame *f, const Place *eye, int unit, int sun);        // sun: 1: it is a ball that one can go to
void pieces_seen(PieceSeen *out, Frame *f, const Place *eye, int ring);
double place_see(const Place *eye, int unit, const Vec3 *way, double pixel, double start);    // how far one sees that way, in steps as a logarithm to the base 2. 1e9: the sky. pixel: its size, seen from the eye

// strokes
int piece_add(int kind, double radius_bit, const Place *a, const Place *b);       // its number, or -1. radius: 2^radius_bit steps
void pieces_clear(void);
int pieces_count(void);
int piece_at(int i, double *radius_bit, Place *a, Place *b);          // gives back its kind
int piece_grid(double radius_bit);                                   // its points are whole steps of 2^that
void place_start(uint32_t number);                                   // the start number of the kosmos: other numbers make other hills
uint32_t place_started(void);
void frame_cut(Frame *f, const Place *eye, int newest, int fresh);    // the strokes from number `newest` on enter the tree in this picture

// The index: which strokes are near a cell of the tree? A table of `Entry` and lists of numbers, the same words here and on the graphics chip.
typedef struct { uint32_t x, y, z, level, first, count, below_lo, below_hi; } Entry;    // level: 1 + the cells are 4^level steps large. below: which of its 64 cells hold smaller strokes
enum { ENTRIES = 1 << 18, LISTED = 1 << 21, PROBES = 32 };
int index_changes(uint32_t *first_word, const uint32_t **words, uint32_t *count);   // one more part of the index that changed: 1. Nothing left: 0. At most 16,000 words
void index_all(void);                                                // all of it counts as changed

// The file of a kosmos (native/kosmos.cpp).
typedef struct { Place at; double right[3], ahead[3]; int32_t unit, spare; } Look;      // where an eye is and where it looks
int64_t kosmos_pack(uint8_t *out, int64_t most, const Look *looks, int many);        // its size; 0: it did not fit
int kosmos_unpack(const uint8_t *in, int64_t size, Look *looks, int many);           // 1: done. 0: it is damaged. -1: from a newer version
int kosmos_test(void);
int place_test(void);                                                // how many things count wrong. For tests/run.py
#ifdef __cplusplus
}
#endif
