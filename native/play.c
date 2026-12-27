// The kosmos on Android: what the fingers do (android/java/KosmosActivity.java) on its way to src/kosmos.goose, and what the shell shows on its way back.
// Both sides only leave something here and take something away. Nobody waits for the other.
#include "gpu.h"
#include <android/log.h>
#include <jni.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>

extern char make_files[512];
enum { PADS = 16, TELLS = 24, EVENTS = 256 };
static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static double pad[PADS], tells[TELLS];                             // the orders are those in src/kosmos.goose
static struct { int what; double x, y; } events[EVENTS];           // what the hand did: 0 down, 1 moved, 2 up
static int first, count;
static bool wanted;
static char *report;

bool kosmos_wanted(void) {                                         // is the next thing to do the kosmos? Forgets it
    pthread_mutex_lock(&lock);
    bool w = wanted;
    wanted = false;
    pthread_mutex_unlock(&lock);
    return w;
}
double k_play(int32_t what) {
    pthread_mutex_lock(&lock);
    double v = pad[what];
    if (what >= 8) pad[what] = 0;                                   // what was added up since the last time
    pthread_mutex_unlock(&lock);
    return v;
}
int32_t k_hand_event(double *at) {                                  // the next thing that the hand did, or -1
    pthread_mutex_lock(&lock);
    int what = -1;
    if (count) {
        what = events[first].what; at[0] = events[first].x; at[1] = events[first].y;
        first = (first + 1) % EVENTS; count--;
    }
    pthread_mutex_unlock(&lock);
    return what;
}
void k_tell(int32_t what, double v) { pthread_mutex_lock(&lock); tells[what] = v; pthread_mutex_unlock(&lock); }
void k_tell_report(Bytes text) {
    pthread_mutex_lock(&lock);
    free(report);
    report = malloc((size_t)text.len + 1);
    if (report) { memcpy(report, text.data, (size_t)text.len); report[text.len] = 0; }
    pthread_mutex_unlock(&lock);
    for (int64_t i = 0, from = 0; i <= text.len; i++) if (i == text.len || text.data[i] == '\n') {       // for tests/phone.py: only a cable can read this
        __android_log_print(ANDROID_LOG_INFO, "kontinuum", "report| %.*s", (int)(i - from), (const char *)text.data + from);
        from = i + 1;
    }
}
void k_kosmos_path(Out out) { out_text(out, make_files); out_text(out, "/first.kosmos"); }

#define JAVA(kind, name) JNIEXPORT kind JNICALL Java_com_brainiac_kontinuum_KosmosActivity_##name
JAVA(void, want)(JNIEnv *env, jclass c) {
    (void)env; (void)c;
    pthread_mutex_lock(&lock);
    wanted = true;
    count = 0;
    memset(pad, 0, sizeof pad);
    memset(tells, 0, sizeof tells);
    pthread_mutex_unlock(&lock);
}
JAVA(void, pad)(JNIEnv *env, jclass c, jint what, jdouble v, jboolean more) {     // more: comes on top of what is there
    (void)env; (void)c;
    if (what < 0 || what >= PADS) return;
    pthread_mutex_lock(&lock);
    pad[what] = more ? pad[what] + v : v;
    pthread_mutex_unlock(&lock);
}
JAVA(void, hand)(JNIEnv *env, jclass c, jint what, jdouble x, jdouble y) {
    (void)env; (void)c;
    pthread_mutex_lock(&lock);
    int last = (first + count - 1 + EVENTS) % EVENTS;
    if (what == 1 && count && events[last].what == 1 && count > EVENTS / 2) { events[last].x = x; events[last].y = y; }       // too many wait already: the newest place counts
    else if (count < EVENTS) {
        int at = (first + count++) % EVENTS;
        events[at].what = what; events[at].x = x; events[at].y = y;
    } else if (what == 2) events[last].what = 2;                    // the end of a stroke is never lost
    pthread_mutex_unlock(&lock);
}
JAVA(void, told)(JNIEnv *env, jclass c, jdoubleArray to) {
    (void)c;
    pthread_mutex_lock(&lock);
    jsize n = (*env)->GetArrayLength(env, to);
    (*env)->SetDoubleArrayRegion(env, to, 0, n < TELLS ? n : TELLS, tells);
    pthread_mutex_unlock(&lock);
}
JAVA(jstring, report)(JNIEnv *env, jclass c) {
    (void)c;
    pthread_mutex_lock(&lock);
    jstring s = (*env)->NewStringUTF(env, report ? report : "");
    pthread_mutex_unlock(&lock);
    return s;
}
