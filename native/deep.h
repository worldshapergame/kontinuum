// The endless world (docs/01-WORLD.md): places with as many digits as a zoom needs, the rule of the ground asked with all of them, and the strokes of the hand.
// The graphics chip never sees these numbers. It gets everything relative to the eye, in bands of sizes: each band is a window of 2^24 units, and its unit is 256 times
// as large as that of the band before. native/deep.cpp works out what the shaders need for each band (shaders/stone/bands.glsl has the same structs).
#pragma once
#include <stdbool.h>
#include <stdint.h>
#include "gpu.h"
#ifdef __cplusplus
extern "C" {
#endif

enum {
    BANDS = 128,                    // so many can be on the way at once: 1024 doublings from the nearest thing to the farthest. A power of two
    WINDOW = 24,                    // a window is 2^24 units wide, the 64 cells of its root 2^22
    LEAN_FROM = 23, LEANS = 8,      // `lean` is there for waves up to 2^23 ... 2^30 units
    FIRST_UNIT = -3,                // band 0 has units of 2^-3 units of Stage 0, which are 2^-11 m
    LONGEST = 27, FLAT_FROM = 22,   // the longest wave of the ground is 2^27 units of Stage 0 (64 km), and waves from 2^22 on are flatter
    GROUP = 8,                      // so many pieces of strokes lie behind one ball that holds them
    PIECES = 262144                 // so many pieces and balls the chip can hold
};
typedef struct {                    // 512 bytes
    int32_t eye[4];                 // where the eye is in the window, whole units. [3]: which band this is
    float part[4];                  // the rest of its place. [3]: how much the height above the smooth ball counts
    uint32_t low[4], high[4];       // where the window is in the world, 64 bits for each axis. low[3]: a wave of 2^k units here is wave k + low[3]. high[3]: BASE_*
    float up[4];                    // from the middle of the planet to the eye. [3]: 1 / how far that is
    int32_t work[4];                // how many cells of the root the window moved since the last picture, [3]: WORK_*
    uint32_t hand[4];               // the strokes that matter here: where they begin, how many pieces, how many of them the last picture had. [3]: not used
    float ball[4];                  // of the planet: where its middle is from the eye (not when it is very far away), [3]: its radius
    float lean[LEANS][4];           // of the ground at the eye, only of waves longer than 2^(23 + i): its slope, and how high the eye is above it
    float size[32];                 // height of a wave of 2^k units
    float left[32];                 // all waves shorter than that together, at most
} Band;
enum { BASE_GROUND = 0, BASE_EMPTY = 1, BASE_SOLID = 2 };           // what a window is made of before any stroke
enum { WORK_NONE = 0, WORK_NEW = 1, WORK_MOVED = 2, WORK_HAND = 3 };
typedef struct { float a[4], b[4], c[4]; } Piece;                    // one straight piece of a stroke, from the middle of the window: see `piece_more` in shaders/stone/bands.glsl
enum { OP_ADD = 0, OP_CARVE = 1, OP_GLOW = 2 };

typedef struct { double x, y, z; } Vec3;

// The eye. Everything in units of Stage 0 times 2^e
void k_begin_again(void);                                           // an empty kosmos: the bare planet and its sun, and the eye in the middle of the planet
void k_eye_put(double x, double y, double z);                       // from the middle of the planet
void k_eye_go(double x, double y, double z, int32_t e);             // moves it by v x 2^e
void k_eye_toward(int32_t what, double share);                      // goes this share of the way to a mark. 1: all of it. Below 0: away from it
void k_eye_up(double clear, int32_t e);                             // straight up or down, until it is about this far above the ground (without strokes)
double k_eye_keep(double low, double high);                          // straight away from the stone or toward it, until it is between 2^low and 2^high units away: strokes count, too. How far it is then
void k_eye_round(double x, double y, double z, double far, int32_t e);      // over the ball of the planet, into a direction that lies flat here
void k_mark(int32_t what, int32_t ago, double x, double y, double z, int32_t e);     // remembers a place, seen from where the eye was `ago` pictures before. See MARK_*
enum { MARK_EYE = 0, MARK_BODY = 1, MARK_PIVOT = 2, MARK_HAND = 3, MARK_PLANET = 4, MARK_SUN = 5, MARK_GROUND = 6, MARK_AHEAD = 7 };
Vec3 k_to_mark(int32_t what);                                       // unit vector from the eye to it
double k_log_far(int32_t what);                                     // log2 of how far it is from the eye, in units of Stage 0. -1e9: it is there

int32_t k_aim(int32_t camera);                                      // works out the bands of a picture and puts them into the buffer, part `camera` % 4: how many. 0: it did not work
int32_t k_first_band(void);
bool k_hand_here(void);                                             // new pieces of strokes are in the picture that was aimed last
int32_t k_works(void);                                              // how many of its windows are new, moved, or have new pieces
int32_t k_prepared(void);                                           // 1: a finer band than the first is there, too, because the eye comes close to needing it
double k_log_clear(void);                                           // log2 of how far the eye is from the stone, in units of Stage 0. Inside the stone: -1e9
double k_log_inside(void);                                          // how deep it is inside the stone. Outside: -1e9
Vec3 k_moved(void);                                                 // how far the eye came since the last picture, in units of the first band
Vec3 k_up(void);
Vec3 k_away(void);                                                  // unit vector away from the nearest stone
void k_forget_trees(void);                                          // every band begins with a new root in the next picture
int32_t k_digits(void);                                             // how many binary digits after the point a place has now

// The hand
void k_stroke(int32_t op, int32_t size);                            // begins a stroke at MARK_HAND. Its radius is 2^(size / 4)
bool k_stroke_on(void);                                             // goes on to MARK_HAND: is that a new point?
double k_stroke_off(int32_t what);                                  // how far a mark is from the middle line of the newest stroke, in its radii: about 1 on its surface
int32_t k_strokes(void);
int32_t k_points(void);

// Keeping (native/keep.inc, native/files.c)
void k_view_put(int32_t i, double v);                               // 16 numbers of the view, kept as floats
double k_view_get(int32_t i);
uint8_t *k_pack(int64_t *len);                                      // everything the hand did, the body and the eye, as a kosmos file. free() it
int32_t k_unpack(const uint8_t *from, int64_t len);                 // 0: it is here, 1: broken, 2: from a newer version. Then the kosmos is a new one
bool k_kosmos_keep(Bytes name, bool wait);
int32_t k_kosmos_open(Bytes name);
int64_t k_kosmos_bytes(void);
bool k_kosmos_failed(void);
#ifdef __cplusplus
}
#endif
