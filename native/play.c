// The kosmos: what the fingers do, on its way to src/kosmos.goose, and the numbers and the report on their way back. On Android the fingers come from
// android/java/KosmosActivity.java, in a test on a computer from src/person.goose.
#include "gpu.h"
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>

enum { TOUCHES = 18, HANDS = 64, TOLD = 8 };
enum { TURN_X = 4, TURN_Y = 5, GRAB = 7, X0 = 9, SCALE = 13 };      // places in Touch of kosmos.goose
static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static double touch[TOUCHES], hands[HANDS][3], told[TOLD];
static int hand_first, hand_count;
static bool wanted;
static char file[600], *report;

void k_touched(double *out) {
    pthread_mutex_lock(&lock);
    memcpy(out, touch, sizeof touch);
    touch[TURN_X] = touch[TURN_Y] = 0; touch[SCALE] = 1;            // since the last time
    pthread_mutex_unlock(&lock);
}
bool k_hand(double *out) {
    pthread_mutex_lock(&lock);
    bool some = hand_count > 0;
    if (some) { memcpy(out, hands[hand_first], sizeof hands[0]); hand_first = (hand_first + 1) % HANDS; hand_count--; }
    pthread_mutex_unlock(&lock);
    return some;
}
void k_play_tell(int32_t what, double v) { pthread_mutex_lock(&lock); if (what >= 0 && what < TOLD) told[what] = v; pthread_mutex_unlock(&lock); }
void k_play_file(Out out) { pthread_mutex_lock(&lock); out_text(out, file); pthread_mutex_unlock(&lock); }
void k_play_report(Bytes text) {
    pthread_mutex_lock(&lock);
    free(report);
    report = malloc((size_t)text.len + 1);
    if (report) { memcpy(report, text.data, (size_t)text.len); report[text.len] = 0; }
    pthread_mutex_unlock(&lock);
}

// ── What the fingers do ─────────────────────────────────────────────────────────────────

void k_play_begin(Bytes path) {                                     // nothing is touched
    pthread_mutex_lock(&lock);
    snprintf(file, sizeof file, "%.*s", (int)path.len, (const char *)path.data);
    memset(touch, 0, sizeof touch); memset(told, 0, sizeof told);
    touch[SCALE] = 1;
    hand_first = hand_count = 0;
    wanted = true;
    pthread_mutex_unlock(&lock);
}
void k_play_set(int32_t what, double v) {                           // a place in Touch. Turning and scaling add up until the next picture
    pthread_mutex_lock(&lock);
    if (what == TURN_X || what == TURN_Y) touch[what] += v; else if (what == SCALE) touch[what] *= v; else if (what >= 0 && what < TOUCHES) touch[what] = v;
    pthread_mutex_unlock(&lock);
}
void k_play_hand(double what, double x, double y) {
    pthread_mutex_lock(&lock);
    int last = (hand_first + hand_count - 1 + HANDS) % HANDS;
    if (hand_count >= 3 && what == 1 && hands[last][0] == 1) { hands[last][1] = x; hands[last][2] = y; }       // the pictures come slower than the finger: only where it is now counts
    else if (hand_count < HANDS) { int i = (hand_first + hand_count++) % HANDS; hands[i][0] = what; hands[i][1] = x; hands[i][2] = y; }
    pthread_mutex_unlock(&lock);
}
bool kosmos_wanted(void) {                                          // is the next thing to do a kosmos? Forgets it
    pthread_mutex_lock(&lock);
    bool w = wanted;
    wanted = false;
    pthread_mutex_unlock(&lock);
    return w;
}

#ifdef __ANDROID__
#include <jni.h>
#define JAVA(kind, name) JNIEXPORT kind JNICALL Java_com_brainiac_kontinuum_KosmosActivity_##name
JAVA(void, want)(JNIEnv *env, jclass c, jstring path) {
    (void)c;
    const char *p = (*env)->GetStringUTFChars(env, path, NULL);
    k_play_begin((Bytes){ (uint8_t *)p, (int64_t)strlen(p) });
    (*env)->ReleaseStringUTFChars(env, path, p);
}
JAVA(void, set)(JNIEnv *env, jclass c, jint what, jdouble v) { (void)env; (void)c; k_play_set(what, v); }
// All of a hold at once, so that no picture sees one half of it.
JAVA(void, hold)(JNIEnv *env, jclass c, jdouble count, jboolean held, jdouble x0, jdouble y0, jdouble x1, jdouble y1, jdouble scale) {
    (void)env; (void)c;
    pthread_mutex_lock(&lock);
    touch[GRAB] = count; touch[GRAB + 1] = held ? 1 : 0;
    touch[X0] = x0; touch[X0 + 1] = y0; touch[X0 + 2] = x1; touch[X0 + 3] = y1;
    touch[SCALE] *= scale;
    pthread_mutex_unlock(&lock);
}
JAVA(void, hand)(JNIEnv *env, jclass c, jdouble what, jdouble x, jdouble y) { (void)env; (void)c; k_play_hand(what, x, y); }
JAVA(void, told)(JNIEnv *env, jclass c, jdoubleArray out) {
    (void)c;
    double now[TOLD];
    pthread_mutex_lock(&lock);
    memcpy(now, told, sizeof now);
    pthread_mutex_unlock(&lock);
    (*env)->SetDoubleArrayRegion(env, out, 0, TOLD, now);
}
JAVA(jstring, report)(JNIEnv *env, jclass c) {
    (void)c;
    pthread_mutex_lock(&lock);
    jstring s = (*env)->NewStringUTF(env, report ? report : "");
    pthread_mutex_unlock(&lock);
    return s;
}
#endif
