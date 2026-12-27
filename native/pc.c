// The app without a phone: starts the tests on a computer, without a window. See src/pc.goose.
#include "gpu.h"
#include <stdio.h>
#include <stdlib.h>
#include "check_pc.h"

void *gpu_window;
bool k_stopped(void) { return false; }
void step(const char *what, const char *name) { (void)what; (void)name; }
void hurry_told(double start, double cpu, double gpu) { (void)start; (void)cpu; (void)gpu; }
void hurry_end(void) {}
double k_pad(int32_t what) { (void)what; return 0; }                    // no fingers here
void k_tell_speed(double v) { (void)v; }
void k_tell_text(int32_t which, Bytes text) { (void)which; (void)text; }
void k_folder(Out out) { out_text(out, "."); }
double k_ask(int32_t what) { (void)what; return -1; }
void k_about(Out out) { out_text(out, "a computer"); }
double k_float(uint32_t w) { float f; memcpy(&f, &w, 4); return f; }
int main(int n, char **args) {
    goose_init(n, args);
    gpu_patience = 300000000000ull;                                     // a chip made of software on a busy computer is slow, not broken
    int wrong = pc_check(n < 2 || strcmp(args[1], "large"), n < 3 ? -1 : atoi(args[2]), n < 4 ? 1 : atof(args[3]));
    if (trouble_text[0]) printf("STOPPED: %s\n", trouble_text);
    return wrong;
}
