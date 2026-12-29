// How far did the start of a kosmos come? A small file remembers it, also when the app is closed in the middle or crashes. When a start stopped, the next one goes the careful way: with the shaders of 0.2.2,
// which ran on the phone of the owner (src/kosmos.goose). docs/17-THE-START.md
#include "gpu.h"
#include <fcntl.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/mman.h>
#include <unistd.h>

enum { SIZE = 1024 };
char start_folder[512];                                             // where the file is. Empty: it is not kept
static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static char *kept;                                                  // the file itself, as memory: what is written here stays when the app is killed
static struct { char version[24], how, place[128], before[128]; int way, stops; double quiet; } now;
static double noted_at;                                             // when it last said where it is
static bool starting;

// how: b it has begun, w it went well, l the person left. place: where it is. before: where the last one stopped. quiet: so many seconds it has been at this place
static void put(void) { if (kept) snprintf(kept, SIZE, "%s\n%c %d %d %.1f\n%s\n%s\n", now.version[0] ? now.version : "?", now.how, now.way, now.stops, now.quiet, now.place[0] ? now.place : "-", now.before[0] ? now.before : "-"); }
static bool in_shader(const char *place) { return !strncmp(place, "shader ", 7); }

// The start begins. Gives back the way to go: 0 the usual one, 1 the careful one.
int32_t k_start_begin(Bytes version) {
    char this_one[24];
    snprintf(this_one, sizeof this_one, "%.*s", (int)version.len, (const char *)version.data);
    pthread_mutex_lock(&lock);
    if (!kept && start_folder[0]) {
        char path[600];
        snprintf(path, sizeof path, "%s/start.txt", start_folder);
        int f = open(path, O_RDWR | O_CREAT, 0600);
        if (f >= 0) {
            void *m = ftruncate(f, SIZE) ? MAP_FAILED : mmap(NULL, SIZE, PROT_READ | PROT_WRITE, MAP_SHARED, f, 0);
            if (m != MAP_FAILED) kept = m;
            close(f);
        }
    }
    memset(&now, 0, sizeof now);
    if (kept) {
        kept[SIZE - 1] = 0;
        if (sscanf(kept, "%23[^\n]\n%c %d %d %lf\n%127[^\n]\n%127[^\n]", now.version, &now.how, &now.way, &now.stops, &now.quiet, now.place, now.before) < 6 || strcmp(now.version, this_one)) memset(&now, 0, sizeof now);
        if (!strcmp(now.before, "-")) now.before[0] = 0;
    }
    if (now.how == 'b') {
        // It never came to its first picture. Did it hang, or did the person only close the app early? When it had been silent for seconds, it hung. If not, it counts when it happens twice.
        bool hung = now.quiet >= (in_shader(now.place) ? 60 : 3);
        now.stops += hung ? 2 : 1;
        if (now.stops >= 2) now.way = 1;
        snprintf(now.before, sizeof now.before, "%s", now.place);
    } else now.stops = 0;
    snprintf(now.version, sizeof now.version, "%s", this_one);
    now.how = 'b'; now.quiet = 0; now.place[0] = 0;
    noted_at = k_now(); starting = true;
    put();
    int way = now.way;
    pthread_mutex_unlock(&lock);
    return way;
}
void start_at(const char *what, const char *name) {                 // `step` tells it
    if (!strcmp(what, "test")) return;                              // only a title for the person
    pthread_mutex_lock(&lock);
    if (starting || now.how == 'w') { snprintf(now.place, sizeof now.place, "%s %s", what, name); noted_at = k_now(); now.quiet = 0; put(); }
    pthread_mutex_unlock(&lock);
}
static void over(char how) {
    pthread_mutex_lock(&lock);
    if (starting) { starting = false; now.how = how; if (how == 'w') now.stops = 0; put(); }
    pthread_mutex_unlock(&lock);
}
void k_start_well(void) { over('w'); }                              // the first pictures are there
void k_start_left(void) { over('l'); }
void start_failed(void) {                                           // the chip hangs, now or later while the person plays
    pthread_mutex_lock(&lock);
    starting = false; now.how = 'b'; now.quiet = 99;
    size_t n = strlen(now.place), m = strcspn(trouble_text, "\n");         // and what the driver said about it: up to 0.2.6 the next start did not know that (docs/19)
    if (m && n + 4 < sizeof now.place) snprintf(now.place + n, sizeof now.place - n, " (%.*s)", (int)m, trouble_text);
    put();
    pthread_mutex_unlock(&lock);
}
// So many seconds a start has been silent. 0: none is going on. The shell asks a few times a second, and the file remembers it.
double start_quiet(void) {
    pthread_mutex_lock(&lock);
    double q = 0;
    if (starting) {
        q = k_now() - noted_at;
        if (q > now.quiet + 0.5) { now.quiet = q; put(); }
        if (in_shader(now.place)) q *= 0.1;                          // the driver may take long for a shader
    }
    pthread_mutex_unlock(&lock);
    return q;
}
int start_stops(void) { pthread_mutex_lock(&lock); int n = now.stops; pthread_mutex_unlock(&lock); return n; }
int start_way(void) { pthread_mutex_lock(&lock); int n = now.way; pthread_mutex_unlock(&lock); return n; }
void start_place(char *to, size_t n) { pthread_mutex_lock(&lock); snprintf(to, n, "%s", now.place); pthread_mutex_unlock(&lock); }
void k_start_about(Out out) {                                       // for the report
    char line[400];
    pthread_mutex_lock(&lock);
    snprintf(line, sizeof line, "start: %s way", now.way ? "the careful" : "the usual");
    if (now.before[0]) { size_t n = strlen(line); snprintf(line + n, sizeof line - n, ", because an earlier start stopped at: %s", now.before); }
    pthread_mutex_unlock(&lock);
    out_text(out, line);
}
