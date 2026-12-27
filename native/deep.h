// Stage 1: the zoom without an end. What the processor works out for each picture and hands to the graphics chip.
//
// A place is three long whole numbers (see Axis in deep.cpp). One unit is 2^-11 m, and behind the point there are thousands of binary places, so there is always something smaller.
// A graphics chip has only numbers of 32 bits. So every picture is worked out in WINDOWS around the eye. Window 0 has the unit 2^e0 (e0 is an even number, chosen so that the
// nearest stone is 2^11 to 2^13 units away), window 1 the unit 2^(e0 + 16), and so on until the whole planet fits into one. Each is a cube of 2^32 of its units with the eye near its middle.
// A ray begins in the smallest window that it needs and goes on in the next one when it leaves it.
#pragma once
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif

enum { CUTS = 8 };
enum { SCENES = 14, SHEETS = 15 };              // where they lie: the numbers of the bindings
enum {
    WORDS = 66,                                 // of 64 bits for one axis: two for whole units, 64 behind the point
    ROOT = 108,                                 // the largest node is 2^ROOT units wide: a thousand million light years
    STONE = 34,                                 // all stone lies in one cube of 2^STONE units
    WINDOWS = 40, WINDOW_STEP = 16,
    LAST_WINDOW = 6,                            // a window with this unit, or a larger one, is the last: the planet fits into it
    FAR_MOST = 640,                             // entries of the table of the long waves
    RAYS_END = 558,                             // rays go on to 2^RAYS_END units of the eye
    LONGEST = 27,                               // the longest wave is 2^27 units: 64 km
    STROKES = 16384                             // so many pieces of strokes can one kosmos have
};

typedef struct {
    uint32_t eye[3]; int32_t e;                 // where the eye is in this window, and its unit: 2^e
    uint32_t lo[3], chain;                      // place in the world = place in the window + base. The lowest 64 bits of the base, in units of 2^e. chain: in window 0, nodes around the eye are made down to cells of 2^chain units
    uint32_t hi[3]; float smaller;              // 2^-(e - e0)
    float planet[4];                            // from the middle of the planet to the eye, one long. w: 1 / how far that is
} Window;
typedef struct {                                // one piece of a stroke: a ball that was moved along a line. Three lengths are so different in size that each has its own power of two: v0, ih, v
    float n[3], v0;                             // from the nearest place of the line to the eye, one long. v0 * 2^e_v0: how far the eye is outside, with the waves of the table; below 0 inside
    float u[3], ih;                             // along the line, one long. ih / 2^e_ih: 1 / how far the eye is from the line
    float along, length, size, v;               // where the eye is along the line and how long the line is, both in radii; log2 of the radius; v * 2^e_v: how far the eye is outside without waves
    float slope[3]; int32_t kind;               // slope of the waves of the table. kind: first wave * 4 + 1 added or 2 carved
    int32_t e_v0, e_ih, e_v, pad;               // all in units of window 0
} Sheet;
// Where the tree begins, as seen from the eye. All levels are log2 of units of window 0. Down to 2^-600 units it begins with the node that holds all stone. Deeper, no ray gets out of the 64 cells of
// 2^(558 to 630) units around the eye: then the tree begins with those. When the zoom goes on, 64 smaller cells of the same tree take over, or larger ones that get the old ones as their children.
typedef struct {
    int32_t up, node;                           // the 64 cells are 2^up units wide, and the first one is this node. node 0: the tree begins with the node that holds all stone
    int32_t from, anew;                         // from: this window still holds the same cells as in the picture before, and so do all larger ones. -1: none does. anew: nothing is made below the beginning yet
    int32_t save, to;                           // the cells of 2^save units around the eye are copied to 64 nodes from `to` on: the next beginning. 0: no
    int32_t link, link_node;                    // the cells of 2^link units around the eye are the old beginning, from node `link_node` on. 0: no
} Root;
typedef struct {
    int32_t e0, windows, far_top, strokes;      // far_top: the first entry of the table that holds no wave at all
    int32_t cuts, top_cell, top_level, sheets;  // cuts: pieces of strokes that changed for this picture. top_cell: which of the 64 cells of the last window holds all stone; those cells are 2^top_level units wide. sheets: where the strokes begin
    float sun_to[4];                            // from the planet to the sun, one long. w: nothing of the planet, also no stroke, is farther from its middle than this, compared with the eye
    float sun[4];                               // from the eye to the sun, one long. w: how large it looks (sine of its radius)
    float sun_far, planet_wide;                 // log2 of how far the sun is from the eye. How large the smooth planet looks (sine of its radius; above 1: the eye is below the smooth ball)
    float sun_block, solid;                     // solid: a look that passes the middle of the planet closer than this, compared with how far the eye is, meets stone for sure. 0: nobody knows. sun_block: log2 of how far the last thing is that stands between the eye and the sun. -1: nothing does
    uint32_t cut_lo[3]; int32_t cut_window;     // a box around all that changed
    uint32_t cut_hi[3]; int32_t cut_levels;     // so many levels of the tree have to be made anew at once
    Root root[2];                               // for each of the two trees
    Sheet cut[CUTS];                             // what changed, a little larger
    Window window[WINDOWS];
    float far[FAR_MOST][8];                     // entry K: all waves of 2^K units (of window 0) and longer together, at the eye: slope x y z, and how high the eye is above them / 2^K;
                                                // then the same for the colour: its change x y z in 2^K units, and its value
    float waves[FAR_MOST];                      // entry K: all waves shorter than 2^K units together, at the eye / 2^K
} Scene;

#ifdef __cplusplus
}
#endif
