// Stage 1 on Android: what the fingers do (android/java/StoneActivity.java) on its way to src/stone.goose, and numbers and words on their way back.
#include "gpu.h"
#include <jni.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>

enum { HANDS = 16, NUMBERS = 16 };
static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static double hands[HANDS], told[NUMBERS];                         // the order of both is in src/stone.goose
// The finger on its way to the pictures. A picture can come late, and by then the finger may be gone: the end of a stroke would be lost. So each beginning and each end waits here
// until a picture has seen it. Only what lies between them is skipped.
static struct { double x, y; int hand; } waiting[8];
static int many_waiting;
static void finger(double x, double y, int hand) {
    const int n = many_waiting, before = n > 1 ? waiting[n - 2].hand : (int)hands[9];
    const bool goes_on = n > 0 && waiting[n - 1].hand == hand && (hand == 0 || before == hand);
    if (!goes_on && n < 8) many_waiting++;
    waiting[many_waiting - 1].x = x; waiting[many_waiting - 1].y = y; waiting[many_waiting - 1].hand = hand;
}
static bool wanted;
static char *report;
extern char kosmos_path[512], make_files[512];

bool stone_wanted(void) {                                          // is the next thing to do the stone? Forgets it
    pthread_mutex_lock(&lock);
    bool w = wanted;
    wanted = false;
    if (w) snprintf(kosmos_path, sizeof kosmos_path, "%.490s/first.kosmos", make_files);
    pthread_mutex_unlock(&lock);
    return w;
}
double k_hand(int32_t what) {                                      // 4 to 6 are sums since the last time, 12 and 13 happen once
    pthread_mutex_lock(&lock);
    if (what == 7 && many_waiting) {                               // the first of the three that a picture asks for
        hands[7] = waiting[0].x; hands[8] = waiting[0].y; hands[9] = waiting[0].hand;
        memmove(waiting, waiting + 1, sizeof waiting[0] * (size_t)--many_waiting);
    }
    double v = what >= 0 && what < HANDS ? hands[what] : 0;
    if ((what >= 4 && what <= 6) || what == 12 || what == 13) hands[what] = 0;
    pthread_mutex_unlock(&lock);
    return v;
}
void k_tell_number(int32_t what, double v) { pthread_mutex_lock(&lock); if (what >= 0 && what < NUMBERS) told[what] = v; pthread_mutex_unlock(&lock); }
void k_tell_report(Bytes text) {
    pthread_mutex_lock(&lock);
    free(report);
    report = malloc((size_t)text.len + 1);
    if (report) { memcpy(report, text.data, (size_t)text.len); report[text.len] = 0; }
    pthread_mutex_unlock(&lock);
}

#define JAVA(kind, name) JNIEXPORT kind JNICALL Java_com_brainiac_kontinuum_StoneActivity_##name
JAVA(void, want)(JNIEnv *env, jclass c) {
    (void)env; (void)c;
    pthread_mutex_lock(&lock);
    wanted = true;
    for (int i = 0; i < HANDS; i++) hands[i] = 0;
    many_waiting = 0;
    pthread_mutex_unlock(&lock);
}
JAVA(void, set)(JNIEnv *env, jclass c, jint what, jdouble v) {
    (void)env; (void)c;
    pthread_mutex_lock(&lock);
    if (what == 9) { const int n = many_waiting; finger(n ? waiting[n - 1].x : hands[7], n ? waiting[n - 1].y : hands[8], (int)v); }      // the finger is gone: here the stroke ends
    else if (what >= 0 && what < HANDS) hands[what] = v;
    pthread_mutex_unlock(&lock);
}
JAVA(void, add)(JNIEnv *env, jclass c, jint what, jdouble v) { (void)env; (void)c; pthread_mutex_lock(&lock); if (what >= 0 && what < HANDS) hands[what] += v; pthread_mutex_unlock(&lock); }
JAVA(void, point)(JNIEnv *env, jclass c, jdouble x, jdouble y, jint hand) {       // together, so that a hand never works where the finger was before
    (void)env; (void)c;
    pthread_mutex_lock(&lock);
    finger(x, y, hand);
    pthread_mutex_unlock(&lock);
}
JAVA(void, told)(JNIEnv *env, jclass c, jdoubleArray to) {
    (void)c;
    double now[NUMBERS];
    pthread_mutex_lock(&lock);
    memcpy(now, told, sizeof now);
    pthread_mutex_unlock(&lock);
    jsize n = (*env)->GetArrayLength(env, to);
    (*env)->SetDoubleArrayRegion(env, to, 0, n < NUMBERS ? n : NUMBERS, now);
}
JAVA(jstring, report)(JNIEnv *env, jclass c) {
    (void)c;
    pthread_mutex_lock(&lock);
    jstring s = (*env)->NewStringUTF(env, report ? report : "");
    pthread_mutex_unlock(&lock);
    return s;
}
