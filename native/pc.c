// Stage 0 without a phone: starts the tests on a computer, without a window. See src/pc.goose.
#include "gpu.h"
#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#include "check_pc.h"

void *gpu_window;
bool k_stopped(void) { return false; }
void step(const char *what, const char *name) { (void)what; (void)name; }
void hurry_told(double start, double cpu, double gpu) { (void)start; (void)cpu; (void)gpu; }
void hurry_end(void) {}
// How long this thread has worked, in seconds. Not how long it had to wait because the computer did something else: with other programs beside the tests that says nothing about the game.
double k_worked(void) { struct timespec t; clock_gettime(CLOCK_THREAD_CPUTIME_ID, &t); return (double)t.tv_sec + (double)t.tv_nsec * 1e-9; }
double k_float(uint32_t w) { float f; memcpy(&f, &w, 4); return f; }
int main(int n, char **args) {
    goose_init(n, args);
    return pc_check(n < 2 || strcmp(args[1], "large"), n < 3 ? -1 : atoi(args[2]), n < 4 ? 1 : atof(args[3]));
}
