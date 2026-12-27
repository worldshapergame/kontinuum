// Keeps kosmos files. A new file is written completely, and only then it takes the place of the old one. So a crash or an empty battery cannot destroy a kosmos.
// A thread of its own does it: a phone may need longer for that than for a picture.
#include "deep.h"
#include <errno.h>
#include <fcntl.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

extern char make_files[512];                                        // the folder of the app
static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t wake = PTHREAD_COND_INITIALIZER;
static uint8_t *waiting; static int64_t waiting_len; static char waiting_name[200];
static bool works, started;
static int64_t written; static int32_t times; static bool failed;

static void path_of(char *to, size_t n, const char *name, const char *end) { snprintf(to, n, "%s/kosmos/%s%s", make_files, name, end); }
static bool write_all(const char *name, const uint8_t *data, int64_t len) {
    char now[800], next[800], folder[800];
    path_of(folder, sizeof folder, "", ""); mkdir(folder, 0700);
    path_of(now, sizeof now, name, ".kosmos"); path_of(next, sizeof next, name, ".next");
    int f = open(next, O_WRONLY | O_CREAT | O_TRUNC, 0600);
    if (f < 0) return false;
    bool good = true;
    for (int64_t at = 0; good && at < len;) { ssize_t n = write(f, data + at, (size_t)(len - at)); if (n > 0) at += n; else if (errno != EINTR) good = false; }
    good = good && fsync(f) == 0;
    good = close(f) == 0 && good && rename(next, now) == 0;
    if (!good) { unlink(next); return false; }
    f = open(folder, O_RDONLY);                                       // the new name, too, has to reach the disk
    if (f >= 0) { fsync(f); close(f); }
    return true;
}
static void *writer(void *nothing) {
    (void)nothing;
    pthread_mutex_lock(&lock);
    for (;;) {
        while (!waiting) pthread_cond_wait(&wake, &lock);
        uint8_t *data = waiting; int64_t len = waiting_len; char name[200];
        memcpy(name, waiting_name, sizeof name);
        waiting = NULL; works = true;
        pthread_mutex_unlock(&lock);
        bool good = write_all(name, data, len);
        free(data);
        pthread_mutex_lock(&lock);
        works = false; failed = !good;
        if (good) { written = len; times++; }
        pthread_cond_broadcast(&wake);
    }
    return NULL;
}
// Keeps the kosmos as it is now. Comes back at once. wait: only when it is on the disk.
bool k_kosmos_keep(Bytes name, bool wait) {
    int64_t len = 0;
    uint8_t *data = k_pack(&len);
    pthread_mutex_lock(&lock);
    if (!started) { pthread_t t; started = pthread_create(&t, NULL, writer, NULL) == 0; if (started) pthread_detach(t); }
    if (started) {
        free(waiting);                                                // older than this one, and nobody wrote it yet
        waiting = data; waiting_len = len;
        snprintf(waiting_name, sizeof waiting_name, "%.*s", (int)name.len, (const char *)name.data);
        pthread_cond_broadcast(&wake);
        while (wait && (waiting || works)) pthread_cond_wait(&wake, &lock);
    } else { char n[200]; snprintf(n, sizeof n, "%.*s", (int)name.len, (const char *)name.data); failed = !write_all(n, data, len); free(data); if (!failed) { written = len; times++; } }
    bool good = !failed;
    pthread_mutex_unlock(&lock);
    return good;
}
int64_t k_kosmos_bytes(void) { pthread_mutex_lock(&lock); int64_t n = written; pthread_mutex_unlock(&lock); return n; }        // of the last one that was kept
bool k_kosmos_failed(void) { pthread_mutex_lock(&lock); bool b = failed; pthread_mutex_unlock(&lock); return b; }
// 0: here it is. 1: it is broken, and is kept beside the new one, as .broken. 2: a newer version made it, nobody touches it. 3: there is none, so it is a new kosmos.
// 4: it is there, but it cannot be read now. Nobody may write over it.
int32_t k_kosmos_open(Bytes name) {
    char n[200], path[800];
    snprintf(n, sizeof n, "%.*s", (int)name.len, (const char *)name.data);
    path_of(path, sizeof path, n, ".kosmos");
    pthread_mutex_lock(&lock);
    written = 0; failed = false;
    pthread_mutex_unlock(&lock);
    FILE *f = fopen(path, "rb");
    if (!f) { int why = errno; k_unpack(NULL, 0); return why == ENOENT ? 3 : 4; }
    uint8_t *data = NULL;
    int64_t len = 0, room = 0;
    for (;;) {
        if (len == room) { room = room ? room * 2 : 65536; data = realloc(data, (size_t)room); }
        size_t got = fread(data + len, 1, (size_t)(room - len), f);
        if (!got) break;
        len += (int64_t)got;
    }
    fclose(f);
    int32_t how = k_unpack(data, len);
    free(data);
    if (how == 1) { char broken[800]; path_of(broken, sizeof broken, n, ".broken"); rename(path, broken); }
    pthread_mutex_lock(&lock);
    written = len;
    pthread_mutex_unlock(&lock);
    return how;
}
