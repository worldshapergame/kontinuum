// Stage 0 without a phone: starts the tests on a computer, without a window. See src/pc.goose.
#include "gpu.h"
#include "hand.h"
#include <stdio.h>
#include <stdlib.h>
#include "check_pc.h"

void *gpu_window;
bool k_stopped(void) { return false; }
void step(const char *what, const char *name) { (void)what; (void)name; }
void hurry_told(double start, double cpu, double gpu) { (void)start; (void)cpu; (void)gpu; }
void hurry_end(void) {}
double k_float(uint32_t w) { float f; memcpy(&f, &w, 4); return f; }
// The fingers, moved by src/pc.goose.
static double pad[6];
double k_pad(int32_t what) { double v = pad[what]; if (what >= 4) pad[what] = 0; return v; }
double k_touch(int32_t what) { return hand_now(what); }
int32_t k_drew(Dab *to) { return hand_drew(to); }
void k_set_pad(int32_t what, double v) { pad[what] = v; }
void k_set_touch(int32_t what, double v) { hand[what] = v; }
void k_draws(bool down, double x, double y) { hand_draws(down, x, y); }
void k_tell_speed(double v) { (void)v; }
void k_tell(int32_t what, double v) { (void)what; (void)v; }
uint32_t k_which(Out out) { (void)out; return 0; }
bool k_wish(int32_t kind) { (void)kind; return false; }
int main(int n, char **args) {
    goose_init(n, args);
    if (n > 2 && !strncmp(args[1], "journey", 7)) return pc_journey(args[1][7] == 0 ? 1 : args[1][8] == 'l' ? 2 : 0, atoi(args[2]), n < 4 ? 10 : atof(args[3]));
    return pc_check(n < 2 || strcmp(args[1], "large"), n < 3 ? -1 : atoi(args[2]), n < 4 ? 1 : atof(args[3]));
}
