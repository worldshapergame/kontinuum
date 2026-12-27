// Places, stones and strokes at every size (native/far.cpp). Goose says where the eye goes and what the hand does; this part keeps the exact numbers for it, and hands
// the graphics chip small ones: everything it gets is measured from the eye.
#pragma once
#ifdef __cplusplus
extern "C" {
#endif
#include "gpu.h"

typedef struct {                       // the same words as `Stand` in src/phone.goose
    double at[3], right[3], up[3], ahead[3];
    double size;                       // of a pixel, one unit deep
    double least;                      // logarithm (2) of the nearest distance that matters, in metres: the eye may touch the ground, but no finer than this
    int32_t width, height;
} Stand;
typedef struct {                       // `Aim`: what comes back when a camera is ready
    double turned[2];                  // so many old pixels the middle of the picture moved
    double height;                     // of the eye above the ground, metres (straight, not along the line to the middle)
    double near;                       // logarithm (2) of the distance to the nearest stone, metres
    double finest;                     // logarithm (2) of the finest unit, metres
    int32_t shift[2];
    int32_t windows, parts;
    int32_t moved;                     // 1: windows moved on, reroot.comp has to run before this picture
    int32_t changed;                   // so many places of the stone changed since the camera before
} Aim;
typedef struct { double far, x, y, z; int32_t hit, deep; } Touch;     // how far along the ray, in metres * 2^deep, and how the ground leans there

void k_world(int32_t planet);                                         // everything as on the first day. 1: with the planet and the sun
void k_stand(int32_t eye, const Stand *s);                            // `at`: metres from the middle of the planet
void k_go(int32_t eye, int32_t from, const Stand *s, int32_t deep);   // `at`: metres * 2^deep from where the eye `from` is
void k_aim(int32_t now, int32_t before, Aim *out);                    // writes the camera `now` and all that belongs to it for the graphics chip
void k_aim_done(void);                                                // the graphics chip did what `moved` and `changed` ask for
void k_new_tree(void);                                                // its memory is empty again: all windows are new
void k_touch(int32_t eye, const double *ray, Touch *out);             // where does this ray meet the stone? ray: any length. The stroke that is being made does not count
void k_up(int32_t eye, double *up);                                   // away from the middle of the planet
double k_apart(int32_t eye, int32_t other, int32_t deep);             // metres * 2^deep between two eyes
void k_remember(int32_t eye, const double *ray, double far, int32_t deep);          // the place that one zoomed to: metres * 2^deep along this ray
void k_home(int32_t eye, Touch *out);                                 // the way back there: x, y, z its direction, and how far
double k_near(int32_t eye);                                           // logarithm (2) of the distance to the nearest stone, metres, for an eye that has no camera yet
void k_free(int32_t eye, double *way);                                // straight away from the ground near that eye
int32_t k_inside(int32_t eye);                                        // 1: that eye is inside of the stone
double k_from_middle(int32_t eye);                                    // logarithm (2) of the distance to the middle of the planet, metres
double k_ground(const double *at, const double *up);                  // how high is the bare ground there? at: a place on the smooth ball, metres from its middle. up: away from it. Metres
int64_t k_place_size(void);                                           // bytes that the buffers of the graphics chip need for all this
int64_t k_parts_size(void);

// the hand
int32_t k_hand_down(int32_t eye, int32_t kind, const double *ray, double size);          // kind 0: add, 1: carve. size: radius of the brush, as part of the distance to the stone
int32_t k_hand_move(int32_t eye, const double *ray);
void k_hand_up(void);
int64_t k_strokes(void);
int64_t k_parts(void);

// the file
bool k_kosmos_open(Bytes path);                                       // reads it, or starts a new one. false: it cannot be read, `trouble` says why
int64_t k_kosmos_save(int32_t eye);                                   // writes it anew, small and safe, with the place and the view of this eye. Its size in bytes, or -1
int64_t k_kosmos_size(void);                                          // of all that lies on the disk for it now
void k_kosmos_aside(Bytes path);                                      // a damaged file gets another name, and stays
bool k_kosmos_view(Stand *out);                                       // the view that was saved: right, up, ahead. false: there is none
bool k_kosmos_return(int32_t eye, const Stand *s);                    // puts an eye where that view was
#ifdef __cplusplus
}
#endif
