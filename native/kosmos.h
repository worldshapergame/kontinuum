// The kosmos: where things are, exactly (native/kosmos.cpp). What native/file.cpp and native/kosmos.cpp share, and what the shell calls.
#pragma once
#include "big.h"
#include "gpu_c.h"
#include <vector>

struct Vec { double x, y, z; };
static inline Vec operator+(Vec a, Vec b) { return { a.x + b.x, a.y + b.y, a.z + b.z }; }
static inline Vec operator-(Vec a, Vec b) { return { a.x - b.x, a.y - b.y, a.z - b.z }; }
static inline Vec operator*(Vec a, double s) { return { a.x * s, a.y * s, a.z * s }; }
static inline double dot(Vec a, Vec b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
static inline Vec cross(Vec a, Vec b) { return { a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x }; }
static inline double length(Vec a) { double m = std::fmax(std::fabs(a.x), std::fmax(std::fabs(a.y), std::fabs(a.z))); if (!(m > 0)) return 0; a = a * (1 / m); return m * std::sqrt(dot(a, a)); }
static inline Vec unit(Vec a) { double l = length(a); return l > 0 ? a * (1 / l) : Vec{ 0, 0, 1 }; }

struct Place { Big at[3]; };
static inline Vec from_to(const Place &a, const Place &b) { return { to_double(b.at[0] - a.at[0]), to_double(b.at[1] - a.at[1]), to_double(b.at[2] - a.at[2]) }; }
static inline Place operator+(const Place &p, Vec v) { return { { p.at[0] + from_double(v.x), p.at[1] + from_double(v.y), p.at[2] + from_double(v.z) } }; }

// One stroke of the brush, as the file keeps it: a line of points. The size is 2^(size/8) units, and the points lie on a grid of an eighth to a sixteenth of it.
struct Stroke {
    bool carve;
    int size;
    std::vector<Place> points;                                     // always on the grid
};
static inline int grid_of(int size) { return size / 8 - 4 > 0 ? size / 8 - 4 : 0; }      // 2^this units

struct Kosmos {
    uint32_t rule = 1;                                             // the version of the rule that makes the stone. Old ones stay in the game
    Place eye, body;                                               // where the view is, and where one stands
    Vec eye_ahead, eye_up, body_ahead, body_up;
    double scale = 1;                                              // of the view: 1 is that of a person
    std::vector<Stroke> strokes;
};
std::vector<uint8_t> pack(const Kosmos &k);                        // native/file.cpp
bool unpack(const uint8_t *data, size_t n, Kosmos &to);
std::vector<uint8_t> pack_stroke(const Stroke &s, const Place &before);
bool unpack_stroke(const uint8_t *data, size_t n, const Place &before, Stroke &to);
Place start_of_strokes();                                          // what the first stroke counts from
