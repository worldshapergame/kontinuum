// A kosmos on Android: what the fingers do (android/java/KosmosActivity.java) on its way to src/kosmos.goose, and what the screen shows about it on its way back.
#include "gpu.h"
#include <jni.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>

enum { X, Y, UP, DOWN, CLOSER, FARTHER, TURN_X, TURN_Y, PINCH, PINCH_X, PINCH_Y, PINCHES, TOUCH, TOUCH_X, TOUCH_Y, HOMES, TOOL, HANDS, TELLS = 32 };      // the order of `hands` and `tell_all` in kosmos.goose
static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static double hand[HANDS], tells[TELLS];
static char name[200], *report;
static bool wanted;

bool kosmos_wanted(void) {                                         // is the next thing to do a kosmos? Forgets it
    pthread_mutex_lock(&lock);
    bool w = wanted;
    wanted = false;
    pthread_mutex_unlock(&lock);
    return w;
}
double k_hand(int32_t what) {
    pthread_mutex_lock(&lock);
    double v = hand[what];
    if (what >= TURN_X && what <= PINCH) hand[what] = 0;            // since the last picture
    pthread_mutex_unlock(&lock);
    return v;
}
void k_hands_begin(void) {
    pthread_mutex_lock(&lock);
    hand[TURN_X] = hand[TURN_Y] = hand[PINCH] = hand[HOMES] = 0;
    pthread_mutex_unlock(&lock);
}
void k_tell(int32_t what, double v) { pthread_mutex_lock(&lock); if (what >= 0 && what < TELLS) tells[what] = v; pthread_mutex_unlock(&lock); }
void k_tell_report(Bytes text) {
    char *t = malloc((size_t)text.len + 1);
    if (!t) return;
    memcpy(t, text.data, (size_t)text.len);
    t[text.len] = 0;
    pthread_mutex_lock(&lock);
    char *old = report;
    report = t;
    pthread_mutex_unlock(&lock);
    free(old);
}
void k_kosmos_name(Out out) { pthread_mutex_lock(&lock); out_text(out, name); pthread_mutex_unlock(&lock); }

#define JAVA(kind, what) JNIEXPORT kind JNICALL Java_com_brainiac_kontinuum_KosmosActivity_##what
JAVA(void, want)(JNIEnv *env, jclass c, jstring which) {
    (void)c;
    const char *n = (*env)->GetStringUTFChars(env, which, NULL);
    pthread_mutex_lock(&lock);
    snprintf(name, sizeof name, "%s", n);
    wanted = true;
    memset(hand, 0, sizeof hand);
    memset(tells, 0, sizeof tells);
    free(report);
    report = NULL;
    pthread_mutex_unlock(&lock);
    (*env)->ReleaseStringUTFChars(env, which, n);
}
JAVA(void, stick)(JNIEnv *env, jclass c, jdouble right, jdouble ahead, jint held) {      // held: 1 up, 2 down, 4 closer, 8 farther
    (void)env; (void)c;
    pthread_mutex_lock(&lock);
    hand[X] = right; hand[Y] = ahead;
    for (int i = 0; i < 4; i++) hand[UP + i] = held >> i & 1;
    pthread_mutex_unlock(&lock);
}
JAVA(void, turn)(JNIEnv *env, jclass c, jdouble right, jdouble up) {
    (void)env; (void)c;
    pthread_mutex_lock(&lock);
    hand[TURN_X] += right; hand[TURN_Y] += up;
    pthread_mutex_unlock(&lock);
}
JAVA(void, pinch)(JNIEnv *env, jclass c, jdouble by, jdouble x, jdouble y, jboolean on) {
    (void)env; (void)c;
    pthread_mutex_lock(&lock);
    hand[PINCH] += by; hand[PINCH_X] = x; hand[PINCH_Y] = y; hand[PINCHES] = on ? 1 : 0;
    pthread_mutex_unlock(&lock);
}
JAVA(void, touch)(JNIEnv *env, jclass c, jint tool, jint which, jdouble x, jdouble y) {   // which: the number of the touch, 0: none
    (void)env; (void)c;
    pthread_mutex_lock(&lock);
    hand[TOOL] = tool; hand[TOUCH] = which; hand[TOUCH_X] = x; hand[TOUCH_Y] = y;
    pthread_mutex_unlock(&lock);
}
JAVA(void, home)(JNIEnv *env, jclass c) { (void)env; (void)c; pthread_mutex_lock(&lock); hand[HOMES] += 1; pthread_mutex_unlock(&lock); }
JAVA(void, told)(JNIEnv *env, jclass c, jdoubleArray to) {
    (void)c;
    double now[TELLS];
    pthread_mutex_lock(&lock);
    memcpy(now, tells, sizeof now);
    pthread_mutex_unlock(&lock);
    jsize n = (*env)->GetArrayLength(env, to);
    (*env)->SetDoubleArrayRegion(env, to, 0, n < TELLS ? n : TELLS, now);
}
JAVA(jstring, report)(JNIEnv *env, jclass c) {
    (void)c;
    pthread_mutex_lock(&lock);
    jstring s = (*env)->NewStringUTF(env, report ? report : "");
    pthread_mutex_unlock(&lock);
    return s;
}
