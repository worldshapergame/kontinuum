// Walk mode on Android: what the fingers do (android/java/WalkActivity.java) on its way to src/walk.goose, and the speed on its way back.
#include <jni.h>
#include <pthread.h>
#include <stdbool.h>
#include <stdint.h>

static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static double pad[6], speed;                                       // the order is that of `finger` in walk.goose
static bool wanted;

bool walk_wanted(void) {                                           // is the next thing to do a walk, not the check? Forgets it
    pthread_mutex_lock(&lock);
    bool w = wanted;
    wanted = false;
    pthread_mutex_unlock(&lock);
    return w;
}
double k_pad(int32_t what) {
    pthread_mutex_lock(&lock);
    double v = pad[what];
    if (what >= 4) pad[what] = 0;                                   // turned since the last time
    pthread_mutex_unlock(&lock);
    return v;
}
void k_tell_speed(double v) { pthread_mutex_lock(&lock); speed = v; pthread_mutex_unlock(&lock); }

// The kosmos has the same stick and arrows (native/play.c).
void pad_begin(bool walk) {
    pthread_mutex_lock(&lock);
    wanted = walk;
    speed = 0;
    for (int i = 0; i < 6; i++) pad[i] = 0;
    pthread_mutex_unlock(&lock);
}
void pad_set(double right, double ahead, bool up, bool down) {
    pthread_mutex_lock(&lock);
    pad[0] = right; pad[1] = ahead; pad[2] = up ? 1 : 0; pad[3] = down ? 1 : 0;
    pthread_mutex_unlock(&lock);
}
void pad_turn(double right, double up) {
    pthread_mutex_lock(&lock);
    pad[4] += right; pad[5] += up;
    pthread_mutex_unlock(&lock);
}
double pad_speed(void) { pthread_mutex_lock(&lock); double v = speed; pthread_mutex_unlock(&lock); return v; }

#define JAVA(kind, name) JNIEXPORT kind JNICALL Java_com_brainiac_kontinuum_WalkActivity_##name
JAVA(void, want)(JNIEnv *env, jclass c) { (void)env; (void)c; pad_begin(true); }
JAVA(void, pad)(JNIEnv *env, jclass c, jdouble right, jdouble ahead, jboolean up, jboolean down) { (void)env; (void)c; pad_set(right, ahead, up, down); }
JAVA(void, turn)(JNIEnv *env, jclass c, jdouble right, jdouble up) { (void)env; (void)c; pad_turn(right, up); }
JAVA(jdouble, speed)(JNIEnv *env, jclass c) { (void)env; (void)c; return pad_speed(); }
