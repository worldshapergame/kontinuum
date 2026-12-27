// What the fingers do on Android, on its way to Goose, and some words on their way back: walk mode (android/java/WalkActivity.java, src/walk.goose) and the endless stone
// (KosmosActivity.java, src/play.goose).
#include "gpu.h"
#include <stdio.h>
#include <jni.h>
#include <pthread.h>
#include <stdbool.h>
#include <stdint.h>

static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
enum { FINGERS = 18 };
static double pad[FINGERS], speed;                                 // the order is that of `finger` in walk.goose and play.goose
static char told[3][6000];
static int wanted;

int walk_wanted(void) {                                            // what is the next thing to do? 0: the check, 1: a walk, 2: the endless stone. Forgets it
    pthread_mutex_lock(&lock);
    int w = wanted;
    wanted = 0;
    pthread_mutex_unlock(&lock);
    return w;
}
double k_pad(int32_t what) {
    pthread_mutex_lock(&lock);
    double v = pad[what];
    if (what >= 4 && what <= 6 || what == 13 || what == 14 || what == 16) pad[what] = 0;         // turned or zoomed since the last time; what was tapped
    pthread_mutex_unlock(&lock);
    return v;
}
void k_tell_speed(double v) { pthread_mutex_lock(&lock); speed = v; pthread_mutex_unlock(&lock); }

void k_tell_text(int32_t which, Bytes text) {
    pthread_mutex_lock(&lock);
    snprintf(told[which], sizeof *told, "%.*s", (int)text.len, (const char *)text.data);
    pthread_mutex_unlock(&lock);
}
extern char make_files[512];
void k_folder(Out out) { out_text(out, make_files); }

static void begin_as(int kind) {
    pthread_mutex_lock(&lock);
    wanted = kind;
    speed = 0;
    for (int i = 0; i < FINGERS; i++) pad[i] = 0;
    told[0][0] = told[1][0] = 0;
    pthread_mutex_unlock(&lock);
}
#define JAVA(kind, name) JNIEXPORT kind JNICALL Java_com_brainiac_kontinuum_WalkActivity_##name
JAVA(void, want)(JNIEnv *env, jclass c) { (void)env; (void)c; begin_as(1); }
JAVA(void, pad)(JNIEnv *env, jclass c, jdouble right, jdouble ahead, jboolean up, jboolean down) {
    (void)env; (void)c;
    pthread_mutex_lock(&lock);
    pad[0] = right; pad[1] = ahead; pad[2] = up ? 1 : 0; pad[3] = down ? 1 : 0;
    pthread_mutex_unlock(&lock);
}
JAVA(void, turn)(JNIEnv *env, jclass c, jdouble right, jdouble up) {
    (void)env; (void)c;
    pthread_mutex_lock(&lock);
    pad[4] += right; pad[5] += up;
    pthread_mutex_unlock(&lock);
}
JAVA(jdouble, speed)(JNIEnv *env, jclass c) { (void)env; (void)c; pthread_mutex_lock(&lock); double v = speed; pthread_mutex_unlock(&lock); return v; }
#undef JAVA
#define JAVA(kind, name) JNIEXPORT kind JNICALL Java_com_brainiac_kontinuum_KosmosActivity_##name
JAVA(void, want)(JNIEnv *env, jclass c) { (void)env; (void)c; begin_as(2); }
JAVA(void, set)(JNIEnv *env, jclass c, jint what, jdouble v) {
    (void)env; (void)c;
    if (what < 0 || what >= FINGERS) return;
    pthread_mutex_lock(&lock); pad[what] = v; pthread_mutex_unlock(&lock);
}
JAVA(void, add)(JNIEnv *env, jclass c, jint what, jdouble v) {
    (void)env; (void)c;
    if (what < 0 || what >= FINGERS) return;
    pthread_mutex_lock(&lock); pad[what] += v; pthread_mutex_unlock(&lock);
}
JAVA(jstring, told)(JNIEnv *env, jclass c, jint which) {
    (void)c;
    if (which < 0 || which > 2) return NULL;
    pthread_mutex_lock(&lock);
    jstring s = (*env)->NewStringUTF(env, told[which]);
    pthread_mutex_unlock(&lock);
    return s;
}
