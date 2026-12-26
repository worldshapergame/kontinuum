// Stage 1: writes the kosmos file (src/kept.goose says what is in it). A picture must never wait for the storage of the phone, so a thread of its own does it. It writes a new file completely,
// makes sure that it is truly stored, and only then puts it in the place of the old one. A crash or an empty battery in the middle leaves the old one as it was.
#include "gpu.h"
#include <fcntl.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>

static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t change = PTHREAD_COND_INITIALIZER;
static struct { char path[700]; uint8_t *data; int64_t len; } next;           // what waits. Newer data takes its place
static bool started, busy;
static long written, failed;

static bool store(const char *path, const uint8_t *data, int64_t len) {
    char fresh[720];
    snprintf(fresh, sizeof fresh, "%s.new", path);
    int f = open(fresh, O_WRONLY | O_CREAT | O_TRUNC, 0600);
    if (f < 0) return false;
    bool good = true;
    for (int64_t at = 0; good && at < len;) { ssize_t n = write(f, data + at, (size_t)(len - at)); if (n <= 0) good = false; else at += n; }
    good = good && fsync(f) == 0;
    good = close(f) == 0 && good;
    return good && rename(fresh, path) == 0;
}
static void *life(void *nothing) {
    (void)nothing;
    pthread_mutex_lock(&lock);
    for (;;) {
        while (!next.data) pthread_cond_wait(&change, &lock);
        char path[700];
        snprintf(path, sizeof path, "%s", next.path);
        uint8_t *data = next.data;
        int64_t len = next.len;
        next.data = NULL;
        busy = true;
        pthread_mutex_unlock(&lock);
        bool good = store(path, data, len);
        free(data);
        pthread_mutex_lock(&lock);
        busy = false;
        if (good) written++; else failed++;
        pthread_cond_broadcast(&change);
    }
    return NULL;
}
// Hands a file over and comes back at once.
void k_file_write(Bytes path, Bytes data) {
    uint8_t *copy = malloc((size_t)data.len + 1);
    if (!copy) return;
    memcpy(copy, data.data, (size_t)data.len);
    pthread_mutex_lock(&lock);
    free(next.data);
    snprintf(next.path, sizeof next.path, "%.*s", (int)path.len, (const char *)path.data);
    next.data = copy;
    next.len = data.len;
    if (!started) { pthread_t t; started = pthread_create(&t, NULL, life, NULL) == 0; if (started) pthread_detach(t); }
    pthread_cond_broadcast(&change);
    pthread_mutex_unlock(&lock);
}
// Until all of it is stored. false: that did not work, now or before.
bool k_file_wait(void) {
    pthread_mutex_lock(&lock);
    while (started && (busy || next.data)) pthread_cond_wait(&change, &lock);
    bool good = failed == 0;
    failed = 0;
    pthread_mutex_unlock(&lock);
    return good;
}
int64_t k_file_size(Bytes path) {                                              // below 0: there is none
    char name[700];
    snprintf(name, sizeof name, "%.*s", (int)path.len, (const char *)path.data);
    int f = open(name, O_RDONLY);
    if (f < 0) return -1;
    int64_t n = (int64_t)lseek(f, 0, SEEK_END);
    close(f);
    return n;
}
void k_file_read(Bytes path, Out out) {
    char name[700];
    snprintf(name, sizeof name, "%.*s", (int)path.len, (const char *)path.data);
    int f = open(name, O_RDONLY);
    if (f < 0) return;
    uint8_t part[4096];
    for (ssize_t n; (n = read(f, part, sizeof part)) > 0;) out_bytes(out, part, n);
    close(f);
}
void k_file_away(Bytes path, Bytes to) {                                       // gives a file another name
    char a[700], b[700];
    snprintf(a, sizeof a, "%.*s", (int)path.len, (const char *)path.data);
    snprintf(b, sizeof b, "%.*s", (int)to.len, (const char *)to.data);
    if (rename(a, b)) failed++;
}
