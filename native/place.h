// Stage 1: places as long numbers, and the rule of the world worked out on the processor (native/place.cpp). Goose sees them through src/far.goose.
//
// A length is a whole number of units (one unit is 2^-11 m, about half a millimetre) with 8 words of 64 bits before the point and 64 behind it. So the largest place is
// about 10^150 m away and the smallest step is about 10^-1237 m. It is one number here (BELOW): a mod can make it longer.
// The graphics chip never sees these numbers. It gets places relative to the eye, 32 bits at a time: frame f counts in 2^(low + 16 f) units.
#pragma once
#include <stdbool.h>
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif

enum { SPOTS = 32, RINGS = 4, FRAMES = 280, WAVES = 4200, STROKES_MOST = 65536 };

// What the shaders read about the eye of one picture (binding 14) …
typedef struct { int32_t low, frames, levels, rule; float pixel; int32_t longest, edits, epoch; uint32_t seed, spare[3]; float sun[4]; float dots[2][4]; float edit[4][8]; uint32_t eye[FRAMES][4]; } EyePlace;
// … and about the rule around the anchor (binding 15): see shaders/kosmos/rule.glsl
typedef struct { float n[3], z, axis[3], u, lo, hi, round, spare; int32_t ez, el, er, info; } Surface;
typedef struct { float middle[3]; int32_t e; float half[3]; int32_t adds; } Group;
enum { GROUPS_MOST = STROKES_MOST / 8 + STROKES_MOST / 64 + STROKES_MOST / 512 + STROKES_MOST / 4096 + 4 };
typedef struct { int32_t low, waves, strokes, tops; int32_t level[4][4]; uint32_t at[FRAMES][4]; float wave[WAVES][4]; Surface bodies[2]; Group groups[GROUPS_MOST]; Surface strokes_at[STROKES_MOST]; } RulePlace;

#ifdef __cplusplus
}
#endif
