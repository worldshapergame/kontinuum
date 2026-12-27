// Stage 0 without a phone: starts the tests on a computer, without a window. See src/pc.goose.
#include "gpu.h"
#include <stdio.h>
#include <stdlib.h>
#include "check_pc.h"

void *gpu_window;
bool k_stopped(void) { return false; }
void step(const char *what, const char *name) { (void)what; (void)name; }
void hurry_told(double start, double cpu, double gpu) { (void)start; (void)cpu; (void)gpu; }
void hurry_end(void) {}
double k_float(uint32_t w) { float f; memcpy(&f, &w, 4); return f; }
int main(int n, char **args) {
    if (getenv("KEEP_SHADERS")) snprintf(gpu_files, sizeof gpu_files, "%s", getenv("KEEP_SHADERS"));       // a folder: to try what the phone does
    goose_init(n, args);
    if (n > 2 && !strcmp(args[1], "endless")) return pc_endless(atoi(args[2]), n < 4 ? 0 : atof(args[3]), n < 5 ? 0 : atof(args[4]));
    return pc_check(n < 2 || strcmp(args[1], "large"), n < 3 ? -1 : atoi(args[2]), n < 4 ? 1 : atof(args[3]));
}
