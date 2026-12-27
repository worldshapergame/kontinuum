// The kosmos on Android: what the fingers do (android/java/KosmosActivity.java) on its way to src/play.goose, and some numbers and the report on their way back.
#include "gpu.h"
#include <jni.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>

enum { IN = 14, OUT = 12, QUEUE = 512 };
static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static double in[IN], out[OUT];                                    // the order is that of `asked` and `tell` in play.goose
static struct { int what; double x, y; } queue[QUEUE];             // the finger on the stone. Every place it was at counts, also between two pictures
static unsigned put, got;
static bool wanted, report_wanted;
static char file[600], *report;

bool kosmos_wanted(void) { pthread_mutex_lock(&lock); bool w = wanted; wanted = false; pthread_mutex_unlock(&lock); return w; }
// 0, 1: the stick, right and forward. 2, 3: + and - are held. 4, 5: turned since the last time. 6: pinched since the last time, a logarithm. 7, 8: between the two fingers. 9, 10: how far
// they moved together, as parts of the height of the screen. 11: two fingers are on the screen. 12: carve or add. 13: strokes to take back
double k_kosmos_in(int32_t what) {
    pthread_mutex_lock(&lock);
    double v = in[what];
    if ((what >= 4 && what <= 6) || what == 9 || what == 10 || what == 13) in[what] = 0;
    pthread_mutex_unlock(&lock);
    return v;
}
int32_t k_kosmos_finger(double *x, double *y) {                    // the next thing the finger did: 1 down, 2 moved, 3 up, 4 it was no stroke after all. 0: nothing more
    pthread_mutex_lock(&lock);
    int what = 0;
    if (got != put) { what = queue[got % QUEUE].what; *x = queue[got % QUEUE].x; *y = queue[got % QUEUE].y; got++; }
    pthread_mutex_unlock(&lock);
    return what;
}
void k_kosmos_out(int32_t what, double v) { pthread_mutex_lock(&lock); out[what] = v; pthread_mutex_unlock(&lock); }
bool k_kosmos_report_wanted(void) { pthread_mutex_lock(&lock); bool w = report_wanted; report_wanted = false; pthread_mutex_unlock(&lock); return w; }
void k_kosmos_report(Bytes text) {
    pthread_mutex_lock(&lock);
    free(report);
    report = malloc((size_t)text.len + 1);
    if (report) { memcpy(report, text.data, (size_t)text.len); report[text.len] = 0; }
    pthread_mutex_unlock(&lock);
}
void k_kosmos_file(Out to) { pthread_mutex_lock(&lock); out_text(to, file); pthread_mutex_unlock(&lock); }

#define JAVA(kind, name) JNIEXPORT kind JNICALL Java_com_brainiac_kontinuum_KosmosActivity_##name
JAVA(void, want)(JNIEnv *env, jclass c, jstring path) {
    (void)c;
    const char *p = (*env)->GetStringUTFChars(env, path, NULL);
    pthread_mutex_lock(&lock);
    wanted = true;
    snprintf(file, sizeof file, "%s", p);
    for (int i = 0; i < IN; i++) if (i != 12) in[i] = 0;
    for (int i = 0; i < OUT; i++) out[i] = 0;
    got = put;
    report_wanted = false;
    free(report);
    report = NULL;
    pthread_mutex_unlock(&lock);
    (*env)->ReleaseStringUTFChars(env, path, p);
}
JAVA(void, set)(JNIEnv *env, jclass c, jint what, jdouble v) { (void)env; (void)c; pthread_mutex_lock(&lock); in[what] = v; pthread_mutex_unlock(&lock); }
JAVA(void, add)(JNIEnv *env, jclass c, jint what, jdouble v) { (void)env; (void)c; pthread_mutex_lock(&lock); in[what] += v; pthread_mutex_unlock(&lock); }
JAVA(void, finger)(JNIEnv *env, jclass c, jint what, jdouble x, jdouble y) {
    (void)env; (void)c;
    pthread_mutex_lock(&lock);
    if (put - got < QUEUE || what != 2) {                          // when nobody reads for long, places on the way are left out, but never a beginning or an end
        if (put - got >= QUEUE) got++;
        queue[put % QUEUE].what = what; queue[put % QUEUE].x = x; queue[put % QUEUE].y = y;
        put++;
    }
    pthread_mutex_unlock(&lock);
}
JAVA(void, numbers)(JNIEnv *env, jclass c, jdoubleArray to) { (void)c; pthread_mutex_lock(&lock); (*env)->SetDoubleArrayRegion(env, to, 0, OUT, out); pthread_mutex_unlock(&lock); }
JAVA(void, askReport)(JNIEnv *env, jclass c) { (void)env; (void)c; pthread_mutex_lock(&lock); report_wanted = true; free(report); report = NULL; pthread_mutex_unlock(&lock); }
JAVA(jstring, report)(JNIEnv *env, jclass c) { (void)c; pthread_mutex_lock(&lock); jstring s = (*env)->NewStringUTF(env, report ? report : ""); pthread_mutex_unlock(&lock); return s; }
