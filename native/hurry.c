// Asks Android for a fast graphics chip (docs/04). In 0.1.2 the chip ran at about half its speed, because each picture seemed to be done early enough.
// Android has a function for games: the app says how long a picture should take, and after each one how long it really took. If it took longer, the phone runs faster.
// It is there since Android 13, with a time for the graphics chip since 15. Whether a phone obeys is its own business: the check measures it (`listens` in src/check.goose).
#include "gpu.h"
#include <dlfcn.h>
#include <stdatomic.h>
#include <stddef.h>
#include <stdio.h>
#include <unistd.h>

enum { SHOULD_TAKE = 6000000, TOO_LONG = 7600000 };                // nanoseconds. A picture is filled with work up to 7 ms, so 6 always asks for a little more speed
static struct {
    bool looked;
    void *(*manager)(void);
    void *(*create)(void *, const int32_t *, size_t, int64_t);
    int (*told)(void *, int64_t);
    void (*close)(void *);
    void *(*work)(void);                                           // the four parts of a picture's time, since Android 15
    void (*work_start)(void *, int64_t), (*work_all)(void *, int64_t), (*work_cpu)(void *, int64_t), (*work_gpu)(void *, int64_t);
    int (*told_work)(void *, void *);
    int (*more)(void *, bool, bool, const char *);                 // more work is coming, since Android 16
    void *session, *time;
    bool failed;
    long reports, refused, warned;
    double warned_at;
} h;
static atomic_bool off;

static void look(void) {
    h.looked = true;
    void *lib = dlopen("libandroid.so", RTLD_NOW | RTLD_LOCAL);
    if (!lib) return;
#define FIND(to, name) do { void *f = dlsym(lib, name); memcpy(&h.to, &f, sizeof f); } while (0)
    FIND(manager, "APerformanceHint_getManager"); FIND(create, "APerformanceHint_createSession"); FIND(told, "APerformanceHint_reportActualWorkDuration");
    FIND(close, "APerformanceHint_closeSession"); FIND(told_work, "APerformanceHint_reportActualWorkDuration2"); FIND(work, "AWorkDuration_create");
    FIND(work_start, "AWorkDuration_setWorkPeriodStartTimestampNanos"); FIND(work_all, "AWorkDuration_setActualTotalDurationNanos");
    FIND(work_cpu, "AWorkDuration_setActualCpuDurationNanos"); FIND(work_gpu, "AWorkDuration_setActualGpuDurationNanos");
    FIND(more, "APerformanceHint_notifyWorkloadIncrease");
}

void hurry_end(void) {
    if (h.session) h.close(h.session);
    h.session = NULL;
}
// After each finished picture: when its work began, and how long the processor and the graphics chip took. Always called from the thread that makes the pictures.
void hurry_told(double start, double cpu, double gpu) {
    if (!h.looked) look();
    if (atomic_load(&off)) { hurry_end(); return; }
    if (h.failed || !h.manager || !h.create || !h.told || !h.close || gpu <= 0) return;
    if (!h.session) {
        void *manager = h.manager();
        int32_t me = gettid();
        if (manager) h.session = h.create(manager, &me, 1, SHOULD_TAKE);
        if (!h.session) { h.failed = true; return; }
        if (!h.time && h.told_work && h.work && h.work_start && h.work_all && h.work_cpu && h.work_gpu) h.time = h.work();
    }
    int64_t c = (int64_t)(cpu * 1e9), g = (int64_t)(gpu * 1e9);
    if (c < 1) c = 1;
    int wrong;
    if (h.time) {
        h.work_start(h.time, (int64_t)(start * 1e9)); h.work_all(h.time, c + g); h.work_cpu(h.time, c); h.work_gpu(h.time, g);
        wrong = h.told_work(h.session, h.time);
    } else wrong = h.told(h.session, c + g);
    h.reports++;
    h.refused += wrong != 0;
    if (h.more && g > TOO_LONG && start - h.warned_at > 0.25) { h.more(h.session, false, true, "a picture took too long"); h.warned_at = start; h.warned++; }
}

void k_hurry(bool on) { atomic_store(&off, !on); }                  // from the next picture on
void k_hurried(Out out) {                                          // for the report
    char line[200];
    if (!h.manager || !h.create) snprintf(line, sizeof line, "this Android has no function for it");
    else if (h.failed) snprintf(line, sizeof line, "Android said no");
    else snprintf(line, sizeof line, "%s; %ld times told, %ld refused, %ld times warned", h.time ? "with the time of the graphics chip" : "without the time of the graphics chip", h.reports, h.refused, h.warned);
    out_text(out, line);
}
