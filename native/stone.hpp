// Stage 1: what native/deep.cpp (the rule, the eye) and native/kosmos.cpp (strokes, the file) know about each other.
#pragma once
#include "deep.hpp"
#ifdef __cplusplus
extern "C" {
#endif
#include "gpu.h"
#ifdef __cplusplus
}
#endif

template <class T> struct List {                                   // a growing list, without a library
    T *data = nullptr;
    int len = 0, room = 0;
    T &operator[](int i) { return data[i]; }
    const T &operator[](int i) const { return data[i]; }
    void push(const T &v) {
        if (len == room) { room = room ? room * 2 : 64; data = (T *)__builtin_realloc(data, sizeof(T) * (size_t)room); }
        data[len++] = v;
    }
    void clear() { len = 0; }
};

// Points of strokes lie on a grid of an eighth to a fifteenth of the brush: 2^grid steps. radius: 8 to 15 of them.
struct Point { int32_t stroke; Place at; };                        // at: from the middle of the planet, whole steps of its grid
struct Stroke { int32_t grid; uint8_t radius; bool carve; int32_t first, count; };
extern List<Stroke> strokes;
extern List<Point> points;
extern uint32_t seed;

enum { EYE = 0, BODY = 1, FOCUS = 2, HAND = 3, NAMED = 4 };
extern Place named[NAMED];                                         // from the corner of the home cube
Place middle_of_planet();
void places_changed();
void set_touch(const Place &a, const Place &b, double radius, bool carve);       // both: from the corner of the home cube
