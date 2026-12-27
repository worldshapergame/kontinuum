// What deep.cpp and kosmos.cpp both know: places without a smallest step, and the strokes of the hand.
#pragma once
#include "deep.h"
#include <stdint.h>

typedef uint64_t Word;
typedef unsigned __int128 Two;

// ── Long numbers ────────────────────────────────────────────────────────────────────────

// Where something is along one axis: word 0 and 1 are whole units, the others follow the point. Never below 0.
struct Axis { Word w[WORDS]; };
struct Place { Axis a[3]; int used; };          // used: words that may be other than 0

// A piece of a stroke: a ball that goes from a to b. u: from a to b, one long. length: in radii. size: log2 of the radius in units, in steps of a quarter. first: its waves are
// shorter than 2^first. joined: it begins where the piece before it ended, in the same stroke.
struct Piece { Place a, b; double u[3], length, size; int first, kind; bool joined; };

enum { PLACES = 80 };
extern Place planet, places[PLACES];            // the middle of the planet, and places for src/deep.goose: 0 to 63 are the cameras
Word bits(const Axis &p, long at);              // the 64 bits that begin at bit `at`; bit 0 is one unit
void go(Axis &p, double v, long e);             // p + v 2^e
int count_used(const Place &p);
Piece *piece_at(int i);                         // NULL: there is none
extern "C" int32_t k_stroke(int32_t kind, double size, int32_t a, int32_t b, int32_t joined);
extern "C" int32_t k_strokes(void);
extern "C" void k_strokes_end(int32_t count);
