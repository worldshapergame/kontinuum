// The kosmos on Android: what the fingers do (android/java/KosmosActivity.java) on its way to src/play.goose, and what stands on the screen on its way back.
// The stick, the arrows and looking around go through native/walk.c, as in walk mode.
#include "gpu.h"
#include <jni.h>
#include <pthread.h>
#include <stdio.h>

void pad_begin(bool walk);
void pad_set(double right, double ahead, bool up, bool down);
void pad_turn(double right, double up);
double pad_speed(void);
extern char make_files[512];
int32_t k_file_open(Bytes path);

static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static bool wanted;
// Two fingers since the last picture. Places are parts of the screen, 0 to 1.
struct Two { double x, y, ratio, dx, dy, on, fresh, left; };       // the order is that of `two` in play.goose. on: they are down. fresh: they have just come down. left: they have just left
static struct Two two, taken;
static double wishes[2], had[2];                                   // home, a new kosmos
// The one finger that carves or adds
struct Touch { int32_t what; double x, y, size, carve; };
enum { MOST = 512 };
static struct Touch touches[MOST], now;
static uint32_t came, went;
static double told[16];

bool play_wanted(void) { pthread_mutex_lock(&lock); bool w = wanted; wanted = false; pthread_mutex_unlock(&lock); return w; }        // is the next thing to do the kosmos? Forgets it
void k_play_take(void) {                                           // once for each picture
    pthread_mutex_lock(&lock);
    taken = two;
    two.ratio = 1; two.dx = two.dy = two.fresh = two.left = 0;
    for (int i = 0; i < 2; i++) { had[i] = wishes[i]; wishes[i] = 0; }
    pthread_mutex_unlock(&lock);
}
double k_play_two(int32_t what) { return ((const double *)&taken)[what]; }
double k_play_wish(int32_t what) { return had[what]; }
int32_t k_play_touch(void) {                                       // the next one: 0 comes down, 1 moves, 2 leaves. -1: no more
    pthread_mutex_lock(&lock);
    now.what = -1;
    if (went != came) now = touches[went++ % MOST];
    pthread_mutex_unlock(&lock);
    return now.what;
}
double k_play_at(int32_t what) { return (&now.x)[what]; }           // x, y, size, 1: it carves
void k_play_tell(int32_t what, double v) { pthread_mutex_lock(&lock); told[what] = v; pthread_mutex_unlock(&lock); }
int32_t k_play_open(void) {                                        // the kosmos of this phone
    char path[600];
    int n = snprintf(path, sizeof path, "%s/my.kosmos", make_files);
    Bytes b = { (uint8_t *)path, n };
    return k_file_open(b);
}
void k_play_put_away(void) {                                       // a new one shall begin: the old one stays beside it, until the next time
    char path[600], away[600];
    snprintf(path, sizeof path, "%s/my.kosmos", make_files);
    snprintf(away, sizeof away, "%s/before.kosmos", make_files);
    rename(path, away);
}
void k_play_cache(void) {
    char path[600];
    int n = snprintf(path, sizeof path, "%s/pipes.bin", make_files);
    void k_gpu_cache(Bytes);
    k_gpu_cache((Bytes){ (uint8_t *)path, n });
}

#define JAVA(kind, name) JNIEXPORT kind JNICALL Java_com_brainiac_kontinuum_KosmosActivity_##name
JAVA(void, want)(JNIEnv *env, jclass c) {
    (void)env; (void)c;
    pad_begin(false);
    pthread_mutex_lock(&lock);
    wanted = true;
    two = (struct Two){ .ratio = 1 };
    came = went = 0;
    for (int i = 0; i < 16; i++) told[i] = 0;
    wishes[0] = wishes[1] = 0;
    pthread_mutex_unlock(&lock);
}
JAVA(void, pad)(JNIEnv *env, jclass c, jdouble right, jdouble ahead, jboolean up, jboolean down) { (void)env; (void)c; pad_set(right, ahead, up, down); }
JAVA(void, turn)(JNIEnv *env, jclass c, jdouble right, jdouble up) { (void)env; (void)c; pad_turn(right, up); }
JAVA(jdouble, speed)(JNIEnv *env, jclass c) { (void)env; (void)c; return pad_speed(); }
JAVA(void, pinch)(JNIEnv *env, jclass c, jint what, jdouble x, jdouble y, jdouble ratio, jdouble dx, jdouble dy) {     // 0: both came down, 1: they moved, 2: one left
    (void)env; (void)c;
    pthread_mutex_lock(&lock);
    if (what == 0) { two.fresh = 1; two.on = 1; }
    if (what == 2) { two.left = 1; two.on = 0; }
    if (what < 2) { two.x = x; two.y = y; two.ratio *= ratio; two.dx += dx; two.dy += dy; }
    pthread_mutex_unlock(&lock);
}
JAVA(void, touch)(JNIEnv *env, jclass c, jint what, jdouble x, jdouble y, jdouble size, jboolean carve) {
    (void)env; (void)c;
    pthread_mutex_lock(&lock);
    if (came - went == MOST) went++;                                // nobody took them for a long time
    touches[came++ % MOST] = (struct Touch){ what, x, y, size, carve ? 1 : 0 };
    pthread_mutex_unlock(&lock);
}
JAVA(void, wish)(JNIEnv *env, jclass c, jint what) { (void)env; (void)c; pthread_mutex_lock(&lock); if (what >= 0 && what < 2) wishes[what] = 1; pthread_mutex_unlock(&lock); }
JAVA(void, told)(JNIEnv *env, jclass c, jdoubleArray to) {
    (void)c;
    pthread_mutex_lock(&lock);
    jsize n = (*env)->GetArrayLength(env, to);
    (*env)->SetDoubleArrayRegion(env, to, 0, n < 16 ? n : 16, told);
    pthread_mutex_unlock(&lock);
}
