// Stage 0 without a phone: starts the tests on a computer, without a window. See src/pc.goose.
#include "gpu.h"
#include <stdio.h>
#include <stdlib.h>
#include "check_pc.h"

void *gpu_window;
char gpu_kept[600];
static int pictures_left;                                           // the kosmos runs for so many pictures, then its window goes away: src/start_pc.goose
bool k_stopped(void) { return pictures_left && --pictures_left == 0 ? (pictures_left = 1) : false; }
void k_test_pictures(int32_t n) { pictures_left = n + 1; }
static double said_at, silent;                                      // the longest time without a sign of life
static char silent_at[200], last_said[200];
void step(const char *what, const char *name) {
    double now = k_now();
    if (said_at && now - said_at > silent) { silent = now - said_at; strcpy(silent_at, last_said); }
    said_at = now;
    snprintf(last_said, sizeof last_said, "%s %s", what, name);
    if (getenv("NOTES")) printf("%.3f %s\n", now, last_said);
    start_at(what, name);
}
void k_note(Bytes what, Bytes name) {
    char a[100], b[100];
    snprintf(a, sizeof a, "%.*s", (int)what.len, (const char *)what.data);
    snprintf(b, sizeof b, "%.*s", (int)name.len, (const char *)name.data);
    step(a, b);
}
double k_test_silent(Out at) { out_text(at, silent_at); double s = silent; silent = said_at = 0; return s; }
void k_test_start(bool kept) { strcpy(start_folder, kept ? "." : ""); if (kept) remove("start.txt"); }
void k_test_failed(void) { if (gpu_stuck() || k_gpu_lost()) start_failed(); }        // what native/phone.c does after a run
double k_test_quiet(void) { return start_quiet(); }
// What the shell of the app gives to src/play.goose: here nobody touches the screen
double k_kosmos_in(int32_t what) { (void)what; return 0; }
int32_t k_kosmos_finger(double *x, double *y) { (void)x; (void)y; return 0; }
static double told_out[12];
void k_kosmos_out(int32_t what, double v) { if (what < 12) told_out[what] = v; }
double k_test_told(int32_t what) { return told_out[what]; }
bool k_kosmos_report_wanted(void) { return pictures_left == 3; }
void k_kosmos_report(Bytes text) { printf("%.*s\n", (int)text.len, (const char *)text.data); }
void k_kosmos_file(Out to) { out_text(to, "start.kosmos"); }
void k_say(Bytes title, Bytes words) { (void)title; (void)words; }
bool k_wish(int32_t kind) { (void)kind; return true; }
double k_ask(int32_t what) { (void)what; return -1; }
void k_about(Out out) { out_text(out, "a computer"); }
void k_hurried(Out out) { out_text(out, "nobody to ask"); }
void hurry_told(double start, double cpu, double gpu) { (void)start; (void)cpu; (void)gpu; }
void hurry_end(void) {}
double k_float(uint32_t w) { float f; memcpy(&f, &w, 4); return f; }
static double pad[6];                                               // the fingers of walk mode, for src/walk_pc.goose
void k_test_window(void) { gpu_window = pad; }                     // not a real one: see k_screen_open
void k_test_pad(int32_t what, double v) { pad[what] = v; }
double k_pad(int32_t what) { double v = pad[what]; if (what >= 4) pad[what] = 0; return v; }
void k_tell_speed(double v) { (void)v; }
int main(int n, char **args) {
    goose_init(n, args);
    if (n > 2 && !strcmp(args[1], "kosmos")) return kosmos_check(atoi(args[2]) < 10000, atoi(args[2]) % 10000, n < 4 ? 1 : atof(args[3]));
    return pc_check(n < 2 || strcmp(args[1], "large"), n < 3 ? -1 : atoi(args[2]), n < 4 ? 1 : atof(args[3]));
}
