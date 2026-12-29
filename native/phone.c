// Stage 0 on Android: the thread that does the work, and what it exchanges with the shell (android/java/CheckActivity.java).
// Java asks a few times a second; nothing here ever calls Java.
#include "gpu.h"
#include "check.h"
#include <android/log.h>
#include <android/native_window.h>
#include <android/native_window_jni.h>
#include <dlfcn.h>
#include <fcntl.h>
#include <jni.h>
#include <pthread.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/mman.h>
#include <sys/system_properties.h>
#include <unistd.h>

void *gpu_window;
char gpu_kept[600];
extern char make_programs[512], make_files[512];

static atomic_bool stop_now;
static pthread_t thread;
static bool started;
static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;            // guards the texts and numbers below
static char title[200], words[1000];
static char *report;
static int state;                                                  // 0: nothing yet, 1: running, 2: finished, 3: something did not work, 4: the person left
static double numbers[16];
static int wanted;                                                 // which wish the shell should fulfil
static bool hangs(void) { return start_quiet() > (k_gpu_software() ? 60 : 12); }      // so many seconds without a sign of life in a start

void k_sleep(double seconds);
bool walk_wanted(void);                                           // native/walk.c
bool kosmos_wanted(void);                                         // native/kosmos.c
bool k_stopped(void) { return atomic_load(&stop_now); }
double k_float(uint32_t w) { float f; memcpy(&f, &w, 4); return f; }
double k_ask(int32_t what) {
    pthread_mutex_lock(&lock);
    double v = what >= 0 && what < 16 ? numbers[what] : -1;
    pthread_mutex_unlock(&lock);
    return v;
}
void k_say(Bytes t, Bytes w) {
    pthread_mutex_lock(&lock);
    snprintf(title, sizeof title, "%.*s", (int)t.len, (const char *)t.data);
    snprintf(words, sizeof words, "%.*s", (int)w.len, (const char *)w.data);
    pthread_mutex_unlock(&lock);
    step("test", title);
}
void k_about(Out out) {
    static const char *const names[][2] = { { "", "ro.product.manufacturer" }, { " ", "ro.product.model" }, { ", Android ", "ro.build.version.release" }, { ", chip ", "ro.soc.model" },
                                            { ", system ", "ro.build.version.incremental" } };
    for (size_t i = 0; i < sizeof names / sizeof *names; i++) {
        char v[PROP_VALUE_MAX] = "";
        __system_property_get(names[i][1], v);
        out_text(out, names[i][0]);
        out_text(out, v[0] ? v : "?");
    }
    char line[100];
    snprintf(line, sizeof line, "\nbattery %.0f %%, battery saver %s\n", k_ask(3), k_ask(4) > 0 ? "ON" : "off");
    out_text(out, line);
}

// The window says how often a second it wants to change. The shell does the second half on its own thread: it chooses the screen's fastest mode.
bool k_wish(int32_t kind) {
    typedef int32_t (*SetRate)(ANativeWindow *, float, int8_t);
    static SetRate set;
    if (!set) { void *f = dlsym(RTLD_DEFAULT, "ANativeWindow_setFrameRate"); memcpy(&set, &f, sizeof f); }      // since Android 11
    pthread_mutex_lock(&lock);
    wanted = kind;
    pthread_mutex_unlock(&lock);
    return set && gpu_window && set(gpu_window, kind ? 120.0f : 0.0f, 0) == 0;
}

// A small file in memory that outlives a crash: what the app was doing, and the report as far as it got. The shell reads it at the next start.
enum { NOTE = 32768, REPORT_AT = 256 };
static char *notes;
static void open_notes(void) {
    if (notes) return;
    char path[600];
    snprintf(path, sizeof path, "%s/last.txt", make_files);
    int f = open(path, O_RDWR | O_CREAT, 0600);
    if (f < 0) return;
    if (!ftruncate(f, NOTE)) {
        void *m = mmap(NULL, NOTE, PROT_READ | PROT_WRITE, MAP_SHARED, f, 0);
        if (m != MAP_FAILED) notes = m;
    }
    close(f);
}
void step(const char *what, const char *name) {
    if (notes) snprintf(notes, REPORT_AT, "%s %s", what, name);
    __android_log_print(ANDROID_LOG_INFO, "kontinuum", "%s %s", what, name);
    start_at(what, name);
    char stop[PROP_VALUE_MAX] = "";                                 // a test, for a computer that holds the phone: `setprop debug.kontinuum.stop` and the name of a step. There the usual way hangs
    if (!start_way() && __system_property_get("debug.kontinuum.stop", stop) > 0 && !strcmp(stop, what)) for (;;) k_sleep(1);
}
void k_note(Bytes what, Bytes name) {                               // the same for Goose
    char a[100], b[100];
    snprintf(a, sizeof a, "%.*s", (int)what.len, (const char *)what.data);
    snprintf(b, sizeof b, "%.*s", (int)name.len, (const char *)name.data);
    step(a, b);
}
void k_keep(Bytes text) {
    if (!notes) return;
    size_t n = text.len < NOTE - REPORT_AT - 1 ? (size_t)text.len : NOTE - REPORT_AT - 1;
    memcpy(notes + REPORT_AT, text.data, n);
    notes[REPORT_AT + n] = 0;
}

static void *work(void *nothing) {
    (void)nothing;
    static bool ready;
    static char name[] = "kontinuum", *args[] = { name, NULL };
    if (!ready) goose_init(1, args);
    ready = true;
    open_notes();
    if (notes) memset(notes, 0, NOTE);
    step("getting", "ready");
    char lose[PROP_VALUE_MAX] = "";                                 // a test, as in `step`: `setprop debug.kontinuum.lost` and after how many pictures the graphics chip says that it was started anew
    k_test_lost(__system_property_get("debug.kontinuum.lost", lose) > 0 ? atoi(lose) : 0, 0);
    int how = kosmos_wanted() ? be_in_kosmos() : walk_wanted() ? walk_about() : check();
    if (how == 1 && (gpu_stuck() || k_gpu_lost())) start_failed();
    if (notes) memset(notes, 0, NOTE);
    gs_i64 n = 0;
    const uint8_t *text = check_report(&n);
    pthread_mutex_lock(&lock);
    free(report);
    report = malloc((size_t)n + 1);
    if (report) { memcpy(report, text, (size_t)n); report[n] = 0; }
    state = how == 0 ? 2 : how == 1 ? 3 : 4;
    pthread_mutex_unlock(&lock);
    __android_log_print(ANDROID_LOG_INFO, "kontinuum", "finished with %d", how);
    return NULL;
}

// Goose lives in the thread that started it, so there is one for the whole life of the app: it waits for the next check.
static pthread_cond_t wake = PTHREAD_COND_INITIALIZER;
static int asked, done;
static void *life(void *nothing) {
    for (;;) {
        pthread_mutex_lock(&lock);
        while (asked == done) pthread_cond_wait(&wake, &lock);
        pthread_mutex_unlock(&lock);
        work(nothing);
        pthread_mutex_lock(&lock);
        if (gpu_window) ANativeWindow_release(gpu_window);
        gpu_window = NULL;
        done = asked;
        pthread_cond_broadcast(&wake);
        pthread_mutex_unlock(&lock);
    }
}

#define JAVA(kind, name) JNIEXPORT kind JNICALL Java_com_brainiac_kontinuum_CheckActivity_##name

JAVA(void, begin)(JNIEnv *env, jclass c, jobject surface, jstring programs, jstring files) {
    (void)c;
    const char *p = (*env)->GetStringUTFChars(env, programs, NULL), *f = (*env)->GetStringUTFChars(env, files, NULL);
    snprintf(make_programs, sizeof make_programs, "%s", p);
    snprintf(make_files, sizeof make_files, "%s", f);
    snprintf(gpu_kept, sizeof gpu_kept, "%s/shaders.bin", f);
    snprintf(start_folder, sizeof start_folder, "%s", f);
    (*env)->ReleaseStringUTFChars(env, programs, p);
    (*env)->ReleaseStringUTFChars(env, files, f);
    pthread_mutex_lock(&lock);
    if (asked == done) {
        gpu_window = ANativeWindow_fromSurface(env, surface);
        atomic_store(&stop_now, false);
        state = 1;
        wanted = 0;
        title[0] = words[0] = 0;
        asked++;
        if (!started) {
            pthread_attr_t how;
            pthread_attr_init(&how);
            pthread_attr_setstacksize(&how, (size_t)8 << 20);
            started = pthread_create(&thread, &how, life, NULL) == 0;
            pthread_attr_destroy(&how);
        }
        pthread_cond_broadcast(&wake);
    }
    pthread_mutex_unlock(&lock);
}
// The window goes away: Android waits until nobody draws into it any more.
JAVA(void, stop)(JNIEnv *env, jclass c) {
    (void)env; (void)c;
    atomic_store(&stop_now, true);
    pthread_mutex_lock(&lock);
    while (started && asked != done) {
        struct timespec until;
        clock_gettime(CLOCK_REALTIME, &until);
        until.tv_sec++;
        pthread_cond_timedwait(&wake, &lock, &until);
        if (hangs()) break;                     // a start that hangs never comes back: do not hang, too
    }
    pthread_mutex_unlock(&lock);
}
// The start of a kosmos or of walk mode, for the shell. 0: all is well. 1: it hangs. 2: it hangs, and the careful way was tried already.
JAVA(jint, hangs)(JNIEnv *env, jclass c) {
    (void)env; (void)c;
    pthread_mutex_lock(&lock);
    bool ended = state == 3, busy = started && asked != done;
    pthread_mutex_unlock(&lock);
    if (!(ended && (gpu_stuck() || k_gpu_lost())) && !(busy && hangs())) return 0;
    return start_way() ? 2 : 1;
}
JAVA(jboolean, busy)(JNIEnv *env, jclass c) { (void)env; (void)c; pthread_mutex_lock(&lock); bool b = started && asked != done; pthread_mutex_unlock(&lock); return b; }
JAVA(jstring, place)(JNIEnv *env, jclass c) { (void)c; char at[200]; start_place(at, sizeof at); return (*env)->NewStringUTF(env, at); }
JAVA(jint, state)(JNIEnv *env, jclass c) { (void)env; (void)c; pthread_mutex_lock(&lock); int s = state; pthread_mutex_unlock(&lock); return s; }
JAVA(jint, wanted)(JNIEnv *env, jclass c) { (void)env; (void)c; pthread_mutex_lock(&lock); int w = wanted; pthread_mutex_unlock(&lock); return w; }
JAVA(jstring, text)(JNIEnv *env, jclass c, jint which) {             // 0: title, 1: words, 2: report
    (void)c;
    pthread_mutex_lock(&lock);
    jstring s = (*env)->NewStringUTF(env, which == 0 ? title : which == 1 ? words : report ? report : "");
    pthread_mutex_unlock(&lock);
    return s;
}
JAVA(void, numbers)(JNIEnv *env, jclass c, jdoubleArray from) {      // what only Java can find out, in the order of phone.goose
    (void)c;
    pthread_mutex_lock(&lock);
    jsize n = (*env)->GetArrayLength(env, from);
    (*env)->GetDoubleArrayRegion(env, from, 0, n < 16 ? n : 16, numbers);
    pthread_mutex_unlock(&lock);
}
