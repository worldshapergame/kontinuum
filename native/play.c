// The game on Android: what the fingers do (android/java/PlayActivity.java) on its way to src/play.goose, and what the screen says on its way back.
#include "gpu.h"
#include <jni.h>
#include <pthread.h>
#include <stdlib.h>

enum { PLACES = 1024, TOLD_ROOM = 16, REPORT_ROOM = 24000 };
static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static bool wanted;
static struct {
    double pull[4], pinch[7];                                       // from and to, 0 to 1 of the screen. pinch: the middle, times as large, turned, moved right and down, tilted
    bool pulled, pinched;
    double zoom, fingers, tool, brush, order;                       // how fast the buttons zoom; fingers on the screen; 0 look, 1 carve, 2 add; radius, part of the width; 1 home, 2 a new kosmos
    double places[PLACES][3];                                       // of the finger that draws: x, y, 0 down 1 moves 2 up
    unsigned first, last;
} in;
static double told[TOLD_ROOM];
static char report[REPORT_ROOM];

bool play_wanted(void) {
    pthread_mutex_lock(&lock);
    bool w = wanted;
    wanted = false;
    pthread_mutex_unlock(&lock);
    return w;
}
bool k_pull(double *out) {
    pthread_mutex_lock(&lock);
    bool some = in.pulled;
    memcpy(out, in.pull, sizeof in.pull);
    in.pulled = false;
    pthread_mutex_unlock(&lock);
    return some;
}
bool k_pinch(double *out) {
    pthread_mutex_lock(&lock);
    bool some = in.pinched;
    memcpy(out, in.pinch, sizeof in.pinch);
    in.pinched = false;
    in.pinch[2] = 1;
    in.pinch[3] = in.pinch[4] = in.pinch[5] = in.pinch[6] = 0;
    pthread_mutex_unlock(&lock);
    return some;
}
double k_hand(int32_t what) {                                        // 0: zoom, 1: fingers, 2: tool, 3: brush, 4: order, which is forgotten then
    pthread_mutex_lock(&lock);
    double v = what == 0 ? in.zoom : what == 1 ? in.fingers : what == 2 ? in.tool : what == 3 ? in.brush : in.order;
    if (what == 4) in.order = 0;
    pthread_mutex_unlock(&lock);
    return v;
}
bool k_place(double *out) {                                          // the next place of the finger that draws
    pthread_mutex_lock(&lock);
    bool some = in.first != in.last;
    if (some) memcpy(out, in.places[in.first++ % PLACES], sizeof in.places[0]);
    pthread_mutex_unlock(&lock);
    return some;
}
void k_tell(int32_t what, double v) { pthread_mutex_lock(&lock); if (what >= 0 && what < TOLD_ROOM) told[what] = v; pthread_mutex_unlock(&lock); }
void k_tell_report(Bytes text) {
    pthread_mutex_lock(&lock);
    size_t n = text.len < REPORT_ROOM - 1 ? (size_t)text.len : REPORT_ROOM - 1;
    memcpy(report, text.data, n);
    report[n] = 0;
    pthread_mutex_unlock(&lock);
}

#define JAVA(kind, name) JNIEXPORT kind JNICALL Java_com_brainiac_kontinuum_PlayActivity_##name
JAVA(void, want)(JNIEnv *env, jclass c) {
    (void)env; (void)c;
    pthread_mutex_lock(&lock);
    wanted = true;
    memset(&in, 0, sizeof in);
    memset(told, 0, sizeof told);
    in.pinch[2] = 1;
    in.brush = 0.06;
    pthread_mutex_unlock(&lock);
}
JAVA(void, pull)(JNIEnv *env, jclass c, jdouble x, jdouble y, jdouble x2, jdouble y2) {
    (void)env; (void)c;
    pthread_mutex_lock(&lock);
    if (!in.pulled) { in.pull[0] = in.pull[2] = x; in.pull[1] = in.pull[3] = y; in.pulled = true; }
    in.pull[2] += x2 - x; in.pull[3] += y2 - y;
    pthread_mutex_unlock(&lock);
}
JAVA(void, pinch)(JNIEnv *env, jclass c, jdouble x, jdouble y, jdouble times, jdouble turn, jdouble right, jdouble down, jdouble tilt) {
    (void)env; (void)c;
    pthread_mutex_lock(&lock);
    in.pinch[0] = x; in.pinch[1] = y;
    in.pinch[2] *= times; in.pinch[3] += turn; in.pinch[4] += right; in.pinch[5] += down; in.pinch[6] += tilt;
    in.pinched = true;
    pthread_mutex_unlock(&lock);
}
JAVA(void, set)(JNIEnv *env, jclass c, jdouble zoom, jdouble fingers, jdouble tool, jdouble brush) {
    (void)env; (void)c;
    pthread_mutex_lock(&lock);
    in.zoom = zoom; in.fingers = fingers; in.tool = tool; in.brush = brush;
    pthread_mutex_unlock(&lock);
}
JAVA(void, order)(JNIEnv *env, jclass c, jint what) { (void)env; (void)c; pthread_mutex_lock(&lock); in.order = what; pthread_mutex_unlock(&lock); }
JAVA(void, stroke)(JNIEnv *env, jclass c, jdouble x, jdouble y, jint what) {
    (void)env; (void)c;
    pthread_mutex_lock(&lock);
    if (in.last - in.first < PLACES - 1 || what == 2) {              // the last place always finds room
        if (in.last - in.first == PLACES) in.last--;
        double *p = in.places[in.last++ % PLACES];
        p[0] = x; p[1] = y; p[2] = what;
    }
    pthread_mutex_unlock(&lock);
}
JAVA(void, told)(JNIEnv *env, jclass c, jdoubleArray to) {
    (void)c;
    pthread_mutex_lock(&lock);
    jsize n = (*env)->GetArrayLength(env, to);
    (*env)->SetDoubleArrayRegion(env, to, 0, n < TOLD_ROOM ? n : TOLD_ROOM, told);
    pthread_mutex_unlock(&lock);
}
JAVA(jstring, report)(JNIEnv *env, jclass c) {
    (void)c;
    pthread_mutex_lock(&lock);
    jstring s = (*env)->NewStringUTF(env, report);
    pthread_mutex_unlock(&lock);
    return s;
}
