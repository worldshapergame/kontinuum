// Kontinuum without a phone: starts the tests on a computer, without a window. See src/pc.goose.
//   check small|large JOB [clock]
//   check kosmos NAME [what the fingers do]...     the game itself, as the phone runs it, only without a window. In the words of `fingers` below
#include "gpu.h"
#include "kosmos.h"
#include <pthread.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/stat.h>
#include "check_pc.h"

void *gpu_window;
char make_files[512] = ".";
static atomic_bool stop_now, shot_now;
static char shot_name[300];
bool k_stopped(void) { return atomic_load(&stop_now); }
void step(const char *what, const char *name) { (void)what; (void)name; }
void hurry_told(double start, double cpu, double gpu) { (void)start; (void)cpu; (void)gpu; }
void hurry_end(void) {}
double k_float(uint32_t w) { float f; memcpy(&f, &w, 4); return f; }
void k_say(Bytes title, Bytes words) { if (title.len + words.len) printf("%.*s: %.*s\n", (int)title.len, (const char *)title.data, (int)words.len, (const char *)words.data); }
void k_keep(Bytes report) { (void)report; }
double k_ask(int32_t what) { (void)what; return -1; }
bool k_wish(int32_t kind) { (void)kind; return false; }
void k_about(Out out) { out_text(out, "a computer\n"); }
const char *pc_shot(void) { return atomic_exchange(&shot_now, false) ? shot_name : NULL; }      // gpu.c saves the enlarged picture under this name

static void *game(void *name) {
    (void)name;
    int how = pc_kosmos();
    if (how != 2) { printf("WRONG: the kosmos ended with %d\n", how); atomic_store(&stop_now, true); }
    return NULL;
}
// A computer without a graphics chip is slower than the phone. So the fingers wait by the clock of the game: 120 pictures are a second
static double game_now(void) { double t[KOSMOS_TELLS]; kosmos_told(t); return t[3]; }
static void game_sleep(double s) { const double end = game_now() + s; while (game_now() < end - 1e-4 && !atomic_load(&stop_now)) k_sleep(0.001); }
static void say(void) {
    double t[KOSMOS_TELLS];
    kosmos_told(t);
    printf("clear 2^%.2f, %.0f pictures a second, speed 2^%.1f, file %.0f bytes, %.0f strokes, %s, end %.0f\n", t[1], t[2], t[0], t[4], t[5], t[6] > 0 ? "in the body" : "away", t[8]);
    printf("   planet at %.3f %.3f %s 2^%.2f away, %.3g of the picture | sun at %.3f %.3f %s 2^%.2f away, %.3g | body at %.3f %.3f %s 2^%.2f away\n", t[12], t[13], t[14] < 0 ? "behind" : "ahead", t[15], t[16],
        t[17], t[18], t[19] < 0 ? "behind" : "ahead", t[20], t[21], t[22], t[23], t[24] < 0 ? "behind" : "ahead", t[25]);
}
// wait S | stick X Y HELD | turn RIGHT UP S | pinch DOUBLINGS X Y S | carve X Y X2 Y2 S | add X Y X2 Y2 S | home | shot NAME | until CLEAR S | say | report
static void fingers(int n, char **args) {
    static int touches;
    for (int i = 0; i < n && !atomic_load(&stop_now); i++) {
        double v[5] = { 0 };
        char what[20] = "", word[200] = "";
        sscanf(args[i], "%19s %lf %lf %lf %lf %lf", what, v, v + 1, v + 2, v + 3, v + 4);
        sscanf(args[i], "%*s %199s", word);
        int steps = (int)(v[!strcmp(what, "turn") ? 2 : !strcmp(what, "pinch") ? 3 : 4] * 100);
        if (!strcmp(what, "wait")) game_sleep(v[0]);
        else if (!strcmp(what, "stick")) kosmos_stick(v[0], v[1], (int)v[2]);
        else if (!strcmp(what, "turn")) for (int k = 0; k < steps; k++) { kosmos_turn(v[0] / steps, v[1] / steps); game_sleep(0.01); }
        else if (!strcmp(what, "pinch")) { for (int k = 0; k < steps; k++) { kosmos_pinch(v[0] / steps, v[1], v[2], true); game_sleep(0.01); } kosmos_pinch(0, 0.5, 0.5, false); }
        else if (!strcmp(what, "carve") || !strcmp(what, "add")) {
            int tool = !strcmp(what, "add") ? 2 : 1;
            touches++;
            for (int k = 0; k <= steps; k++) { double s = steps ? (double)k / steps : 0; kosmos_touch(tool, touches, v[0] + (v[2] - v[0]) * s, v[1] + (v[3] - v[1]) * s); game_sleep(0.01); }
            kosmos_touch(tool, 0, 0, 0);
        }
        else if (!strcmp(what, "home")) kosmos_home();
        else if (!strcmp(what, "shot")) { snprintf(shot_name, sizeof shot_name, "%s", word); atomic_store(&shot_now, true); while (atomic_load(&shot_now) && !atomic_load(&stop_now)) k_sleep(0.01); k_sleep(0.1); }
        else if (!strcmp(what, "until")) { double t[KOSMOS_TELLS], end = game_now() + v[1]; do { game_sleep(0.02); kosmos_told(t); } while (t[3] < end && (v[0] < 11 ? t[1] > v[0] : t[1] < v[0])); }
        else if (!strcmp(what, "say")) say();
        else if (!strcmp(what, "report")) { char *r = kosmos_report(); printf("%s\n", r ? r : "no report"); free(r); }
        else printf("WRONG: nobody knows %s\n", args[i]);
        fflush(stdout);
    }
}
int main(int n, char **args) {
    goose_init(n, args);
    if (n < 3 || strcmp(args[1], "kosmos")) return pc_check(n < 2 || strcmp(args[1], "large"), n < 3 ? -1 : atoi(args[2]), n < 4 ? 1 : atof(args[3]));
    mkdir("kosmos", 0700);
    kosmos_want(args[2]);
    pthread_t thread;
    if (pthread_create(&thread, NULL, game, NULL)) return 1;
    fingers(n - 3, args + 3);
    atomic_store(&stop_now, true);
    pthread_join(thread, NULL);
    say();
    return 0;
}
