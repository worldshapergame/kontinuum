// The endless stone on Android: what the hand does (android/java/KosmosActivity.java) on its way to src/kosmos.goose, and what the words on the screen say on its way back.
#include "gpu.h"
#include "hand.h"
#include <jni.h>
#include <pthread.h>
#include <stdio.h>

static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static double told[7];                                             // the order is that in kosmos.goose
static bool wanted;
static char path[600];
static uint32_t seed;

bool play_wanted(void) {                                           // is the next thing to do the endless stone? Forgets it
    pthread_mutex_lock(&lock);
    bool w = wanted;
    wanted = false;
    pthread_mutex_unlock(&lock);
    return w;
}
uint32_t k_which(Out out) {
    pthread_mutex_lock(&lock);
    out_text(out, path);
    uint32_t s = seed;
    pthread_mutex_unlock(&lock);
    return s;
}
double k_touch(int32_t what) {
    pthread_mutex_lock(&lock);
    double v = hand_now(what);
    pthread_mutex_unlock(&lock);
    return v;
}
int32_t k_drew(Dab *to) {
    pthread_mutex_lock(&lock);
    int32_t is = hand_drew(to);
    pthread_mutex_unlock(&lock);
    return is;
}
void k_tell(int32_t what, double v) { pthread_mutex_lock(&lock); told[what] = v; pthread_mutex_unlock(&lock); }

#define JAVA(kind, name) JNIEXPORT kind JNICALL Java_com_brainiac_kontinuum_KosmosActivity_##name
JAVA(void, want)(JNIEnv *env, jclass c, jstring file, jint number) {
    (void)c;
    const char *p = (*env)->GetStringUTFChars(env, file, NULL);
    pthread_mutex_lock(&lock);
    snprintf(path, sizeof path, "%s", p);
    seed = (uint32_t)number;
    wanted = true;
    dab_many = 0;
    for (int i = 0; i < HAND; i++) if (i != TOOL && i != BRUSH) hand[i] = 0;
    for (int i = 0; i < 7; i++) told[i] = 0;
    pthread_mutex_unlock(&lock);
    (*env)->ReleaseStringUTFChars(env, file, p);
}
JAVA(void, tool)(JNIEnv *env, jclass c, jint tool, jdouble brush) {     // 0: looks, 1: carves, 2: adds. brush: half of its width, of the width of the picture
    (void)env; (void)c;
    pthread_mutex_lock(&lock);
    hand[TOOL] = tool; hand[BRUSH] = brush;
    pthread_mutex_unlock(&lock);
}
JAVA(void, draw)(JNIEnv *env, jclass c, jboolean down, jdouble x, jdouble y) {
    (void)env; (void)c;
    pthread_mutex_lock(&lock);
    hand_draws(down, x, y);
    pthread_mutex_unlock(&lock);
}
JAVA(void, pinch)(JNIEnv *env, jclass c, jdouble by, jdouble x, jdouble y) {
    (void)env; (void)c;
    pthread_mutex_lock(&lock);
    hand[PINCH] += by; hand[PINCH_X] = x; hand[PINCH_Y] = y;
    pthread_mutex_unlock(&lock);
}
JAVA(void, held)(JNIEnv *env, jclass c, jint way) { (void)env; (void)c; pthread_mutex_lock(&lock); hand[HELD] = way; pthread_mutex_unlock(&lock); }
JAVA(void, told)(JNIEnv *env, jclass c, jdoubleArray to) {
    (void)c;
    pthread_mutex_lock(&lock);
    (*env)->SetDoubleArrayRegion(env, to, 0, 7, told);
    pthread_mutex_unlock(&lock);
}
