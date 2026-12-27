// A kosmos on Android: what the fingers do (android/java/KosmosActivity.java) on its way to src/kosmos.goose, and what the screen shows about it on its way back.
// native/pc.c moves the same fingers without a phone.
#include "gpu.h"
#include "kosmos.h"
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>

enum { X, Y, UP, DOWN, CLOSER, FARTHER, TURN_X, TURN_Y, PINCH, PINCH_X, PINCH_Y, PINCHES, TOUCH, TOUCH_X, TOUCH_Y, HOMES, TOOL, HANDS, TELLS = KOSMOS_TELLS };      // the order of `hands` and `tell_all` in kosmos.goose
static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static double hand[HANDS], tells[TELLS];
static char name[200], *report;
static bool wanted;
static bool felt = true, gone;                                     // has the game seen the newest touch? Did the finger leave before? A quick tap is shorter than a picture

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
    if (what == TOUCH) { felt = true; if (gone) hand[TOUCH] = 0; gone = false; }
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

char *kosmos_report(void) { char *r; pthread_mutex_lock(&lock); r = report ? strdup(report) : NULL; pthread_mutex_unlock(&lock); return r; }     // a copy

// The fingers
#define LOCKED(what) do { pthread_mutex_lock(&lock); what; pthread_mutex_unlock(&lock); } while (0)
void kosmos_want(const char *which) {
    LOCKED(snprintf(name, sizeof name, "%s", which); wanted = true; memset(hand, 0, sizeof hand); felt = true; gone = false; memset(tells, 0, sizeof tells); free(report); report = NULL);
}
void kosmos_stick(double right, double ahead, int held) { LOCKED(hand[X] = right; hand[Y] = ahead; for (int i = 0; i < 4; i++) hand[UP + i] = held >> i & 1); }      // held: 1 up, 2 down, 4 closer, 8 farther
void kosmos_turn(double right, double up) { LOCKED(hand[TURN_X] += right; hand[TURN_Y] += up); }
void kosmos_pinch(double by, double x, double y, bool on) { LOCKED(hand[PINCH] += by; hand[PINCH_X] = x; hand[PINCH_Y] = y; hand[PINCHES] = on); }
void kosmos_touch(int tool, int which, double x, double y) {      // which: the number of the touch, 0: none
    pthread_mutex_lock(&lock);
    if (which) { if (which != hand[TOUCH]) felt = false; gone = false; hand[TOOL] = tool; hand[TOUCH] = which; hand[TOUCH_X] = x; hand[TOUCH_Y] = y; }
    else if (felt) { hand[TOOL] = tool; hand[TOUCH] = 0; }
    else gone = true;
    pthread_mutex_unlock(&lock);
}
void kosmos_home(void) { LOCKED(hand[HOMES] += 1); }
void kosmos_told(double *to) { LOCKED(memcpy(to, tells, sizeof tells)); }

#ifdef __ANDROID__
#include <jni.h>
#define JAVA(kind, what) JNIEXPORT kind JNICALL Java_com_brainiac_kontinuum_KosmosActivity_##what
JAVA(void, want)(JNIEnv *env, jclass c, jstring which) {
    (void)c;
    const char *n = (*env)->GetStringUTFChars(env, which, NULL);
    kosmos_want(n);
    (*env)->ReleaseStringUTFChars(env, which, n);
}
JAVA(void, stick)(JNIEnv *env, jclass c, jdouble right, jdouble ahead, jint held) { (void)env; (void)c; kosmos_stick(right, ahead, held); }
JAVA(void, turn)(JNIEnv *env, jclass c, jdouble right, jdouble up) { (void)env; (void)c; kosmos_turn(right, up); }
JAVA(void, pinch)(JNIEnv *env, jclass c, jdouble by, jdouble x, jdouble y, jboolean on) { (void)env; (void)c; kosmos_pinch(by, x, y, on); }
JAVA(void, touch)(JNIEnv *env, jclass c, jint tool, jint which, jdouble x, jdouble y) { (void)env; (void)c; kosmos_touch(tool, which, x, y); }
JAVA(void, home)(JNIEnv *env, jclass c) { (void)env; (void)c; kosmos_home(); }
JAVA(void, told)(JNIEnv *env, jclass c, jdoubleArray to) {
    (void)c;
    double now[KOSMOS_TELLS];
    kosmos_told(now);
    jsize n = (*env)->GetArrayLength(env, to);
    (*env)->SetDoubleArrayRegion(env, to, 0, n < KOSMOS_TELLS ? n : KOSMOS_TELLS, now);
}
JAVA(jstring, report)(JNIEnv *env, jclass c) {
    (void)c;
    char *r = kosmos_report();
    jstring s = (*env)->NewStringUTF(env, r ? r : "");
    free(r);
    return s;
}
#endif
