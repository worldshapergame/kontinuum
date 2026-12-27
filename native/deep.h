// Places, the rule of the stone and the strokes of the hand, on the processor (native/deep.cpp), and the kosmos file (native/kosmos.cpp).
// The graphics chip works out the same rule (shaders/relief.glsl, make.comp), but only knows places seen from the eye. What those begin with is made here for each picture.
#pragma once
#include "big.h"
#include <vector>

enum { WINDOWS = 64, STEP = 16, TABLE = 24, FIRST_LONG = 18, ROOT_SIZE = 50 };   // as in shaders/common.glsl
enum { DIRTY = 8, BIGS = 8, RUN = 16, MOST_RUNS = 32768, MOST_POINTS = 524288, COPIES = 4 };

struct Point { int32_t at[3]; };                                   // in steps of 2^grid units from the beginning of its stroke
// What one drag of the hand did: a ball of radius 2^(size/4) units went along these points. Everything is whole numbers, so the file holds exactly what one sees.
struct Stroke {
    bool adds;
    int size;                                                      // radius: 2^(size / 4) units
    int grid() const { return (size >> 2) - 3; }                   // an eighth of the brush, or a little less
    double radius(int e) const { static const double part[4] = { 1, 0x1.306fe0a31b715p+0, 0x1.6a09e667f3bcdp+0, 0x1.ae89f995ad3adp+0 }; return ldexp(part[size & 3], (size >> 2) - e); }
    Big start[3];
    std::vector<Point> points;                                     // the first one is 0, 0, 0
};
struct Look { double right[3], up[3], ahead[3]; };
struct Kosmos {                                                    // all that a file holds
    uint32_t seed;
    Big eye[3];
    int unit;                                                      // one step of the eye is 2^unit units
    double size;                                                   // how large the hand is, 1 is that of a person
    Look look;
    std::vector<Stroke> strokes;
};
extern Kosmos kosmos;

std::vector<uint8_t> packed(const Kosmos &k);
bool unpacked(const uint8_t *data, size_t n, Kosmos &k);
void remember(const Stroke &s);                                    // writes a finished stroke into the journal
void all_new();                                                    // the strokes were changed from outside: work everything out again
