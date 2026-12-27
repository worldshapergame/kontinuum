// What the hand does in the endless stone, from the screen (play.c) or from a test (pc.c), until src/kosmos.goose asks for it.
#pragma once
#include <stdbool.h>
#include <stdint.h>

enum { TOOL, BRUSH, PINCH, PINCH_X, PINCH_Y, HELD, HAND };          // the same as in kosmos.goose
static double hand[HAND];
static double hand_now(int32_t what) {
    double v = hand[what];
    if (what == PINCH) hand[PINCH] = 0;                             // since the last time
    return v;
}

// A finger with a tool. All that it did waits here in its order. So nothing is lost when a picture takes long, and two strokes never become one.
typedef struct { double tool, brush, x, y; } Dab;
enum { NOTHING, HERE, GONE, WAITING = 256 };
static struct { int32_t is; Dab dab; } dabs[WAITING];
static int dab_first, dab_many;
static void hand_draws(bool down, double x, double y) {
    if (dab_many == WAITING) {                                      // for two seconds nobody asked. Points may get lost, but not that the finger went away
        if (down) return;
        dab_many--;
    }
    int at = (dab_first + dab_many++) % WAITING;
    dabs[at].is = down ? HERE : GONE;
    dabs[at].dab = (Dab){ hand[TOOL], hand[BRUSH], x, y };
}
static int32_t hand_drew(Dab *to) {
    if (!dab_many) return NOTHING;
    *to = dabs[dab_first].dab;
    int32_t is = dabs[dab_first].is;
    dab_first = (dab_first + 1) % WAITING;
    dab_many--;
    return is;
}
