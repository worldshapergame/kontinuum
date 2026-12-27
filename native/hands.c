// Kosmos mode on Android: what the fingers do (android/java/KosmosActivity.java) on its way to src/kosmos.goose, and what the screen should say on its way back.
#include "gpu.h"
#include <android/log.h>
#include <jni.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>

enum { RIGHT, AHEAD, RISE, TURN_X, TURN_Y, PINCH, X, Y, GROW, ROUND_X, ROUND_Y, TOOL, BRUSH, DOWN, AT_X, AT_Y, TOUCH, HOME, HANDS };     // the order of `hands` in kosmos.goose
enum { SAYS = 16, TAP = 7 };
static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static double hand[HANDS] = { [GROW] = 1 }, says[SAYS];
static int held;                                                   // for so many pictures the finger that draws is down
static bool wanted;
static char path[600];
static char *report;

bool kosmos_wanted(void) {                                         // is the next thing to do a kosmos? Forgets it
    pthread_mutex_lock(&lock);
    bool w = wanted;
    wanted = false;
    pthread_mutex_unlock(&lock);
    return w;
}
void k_hands(double *out) {
    pthread_mutex_lock(&lock);
    memcpy(out, hand, sizeof hand);
    // The picture tells only three pictures later what is under the finger. So a short tap stays down a little longer, or it would do nothing.
    if (hand[TOUCH] > 0 && held < TAP) { held++; out[DOWN] = 1; }
    hand[TURN_X] = hand[TURN_Y] = hand[ROUND_X] = hand[ROUND_Y] = hand[HOME] = 0;
    hand[GROW] = 1;
    pthread_mutex_unlock(&lock);
}
void k_kosmos_tell(int32_t what, double v) { pthread_mutex_lock(&lock); says[what & (SAYS - 1)] = v; pthread_mutex_unlock(&lock); }
void k_kosmos_where(Out out) { pthread_mutex_lock(&lock); out_text(out, path); pthread_mutex_unlock(&lock); }
void k_kosmos_report(Bytes text) {
    pthread_mutex_lock(&lock);
    free(report);
    report = malloc((size_t)text.len + 1);
    if (report) { memcpy(report, text.data, (size_t)text.len); report[text.len] = 0; __android_log_print(ANDROID_LOG_INFO, "kontinuum", "%s", report); }
    pthread_mutex_unlock(&lock);
}

#define JAVA(kind, name) JNIEXPORT kind JNICALL Java_com_brainiac_kontinuum_KosmosActivity_##name
JAVA(void, want)(JNIEnv *env, jclass c, jstring file) {
    (void)c;
    const char *p = (*env)->GetStringUTFChars(env, file, NULL);
    pthread_mutex_lock(&lock);
    snprintf(path, sizeof path, "%s", p);
    wanted = true;
    memset(hand, 0, sizeof hand);
    memset(says, 0, sizeof says);
    hand[GROW] = 1;
    held = TAP;
    pthread_mutex_unlock(&lock);
    (*env)->ReleaseStringUTFChars(env, file, p);
}
JAVA(void, pad)(JNIEnv *env, jclass c, jdouble right, jdouble ahead, jdouble rise) {
    (void)env; (void)c;
    pthread_mutex_lock(&lock);
    hand[RIGHT] = right; hand[AHEAD] = ahead; hand[RISE] = rise;
    pthread_mutex_unlock(&lock);
}
JAVA(void, turn)(JNIEnv *env, jclass c, jdouble right, jdouble up) {
    (void)env; (void)c;
    pthread_mutex_lock(&lock);
    hand[TURN_X] += right; hand[TURN_Y] += up;
    pthread_mutex_unlock(&lock);
}
JAVA(void, pinch)(JNIEnv *env, jclass c, jboolean down, jdouble x, jdouble y, jdouble grow, jdouble right, jdouble up) {      // x, y: where the two fingers came down
    (void)env; (void)c;
    pthread_mutex_lock(&lock);
    hand[PINCH] = down ? 1 : 0; hand[X] = x; hand[Y] = y;
    hand[GROW] *= grow; hand[ROUND_X] += right; hand[ROUND_Y] += up;
    pthread_mutex_unlock(&lock);
}
JAVA(void, tool)(JNIEnv *env, jclass c, jint which, jdouble brush) {
    (void)env; (void)c;
    pthread_mutex_lock(&lock);
    hand[TOOL] = which; hand[BRUSH] = brush;
    pthread_mutex_unlock(&lock);
}
JAVA(void, stroke)(JNIEnv *env, jclass c, jint touch, jboolean down, jdouble x, jdouble y) {       // touch: a new number each time a finger comes down
    (void)env; (void)c;
    pthread_mutex_lock(&lock);
    if (hand[TOUCH] != touch) { hand[TOUCH] = touch; held = 0; }
    hand[DOWN] = down ? 1 : 0; hand[AT_X] = x; hand[AT_Y] = y;
    pthread_mutex_unlock(&lock);
}
JAVA(void, home)(JNIEnv *env, jclass c) { (void)env; (void)c; pthread_mutex_lock(&lock); hand[HOME] = 1; pthread_mutex_unlock(&lock); }
JAVA(jdouble, says)(JNIEnv *env, jclass c, jint what) { (void)env; (void)c; pthread_mutex_lock(&lock); double v = says[what & (SAYS - 1)]; pthread_mutex_unlock(&lock); return v; }
JAVA(jstring, report)(JNIEnv *env, jclass c) {
    (void)c;
    pthread_mutex_lock(&lock);
    jstring s = (*env)->NewStringUTF(env, report ? report : "");
    pthread_mutex_unlock(&lock);
    return s;
}
