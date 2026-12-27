// Stage 0 without a phone: starts the tests on a computer, without a window. See src/pc.goose.
#include "gpu.h"
#include <stdio.h>
#include <stdlib.h>
#include "check_pc.h"

void *gpu_window;
char gpu_kept[600];
bool k_stopped(void) { return false; }
void step(const char *what, const char *name) { (void)what; (void)name; }
void hurry_told(double start, double cpu, double gpu) { (void)start; (void)cpu; (void)gpu; }
void hurry_end(void) {}
double k_float(uint32_t w) { float f; memcpy(&f, &w, 4); return f; }
int main(int n, char **args) {
    goose_init(n, args);
    if (n > 2 && !strcmp(args[1], "kosmos")) return kosmos_check(atoi(args[2]) < 10000, atoi(args[2]) % 10000, n < 4 ? 1 : atof(args[3]));
    return pc_check(n < 2 || strcmp(args[1], "large"), n < 3 ? -1 : atoi(args[2]), n < 4 ? 1 : atof(args[3]));
}
