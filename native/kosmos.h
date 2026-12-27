// What the fingers do in a kosmos, for whoever has fingers: Java on the phone, native/pc.c in the tests. Any thread may call these.
#pragma once
#include <stdbool.h>
enum { KOSMOS_TELLS = 32 };
void kosmos_want(const char *name);                                // the next thing to do is this kosmos
bool kosmos_wanted(void);
void kosmos_stick(double right, double ahead, int held);           // held: 1 up, 2 down, 4 closer, 8 farther
void kosmos_turn(double right, double up);
void kosmos_pinch(double by, double x, double y, bool on);         // by: doublings since the last call. x, y: where, as shares of the screen
void kosmos_touch(int tool, int which, double x, double y);        // which: the number of the touch, 0: none
void kosmos_home(void);
void kosmos_told(double *to);                                      // KOSMOS_TELLS numbers, see tell_all in src/kosmos.goose
char *kosmos_report(void);                                         // a copy, or NULL
