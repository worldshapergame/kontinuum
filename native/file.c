// Small files, for the kosmos. A file is always written completely under another name first and then takes the place of the old one, so a crash cannot destroy it.
// That happens on a thread of its own: a phone may need many milliseconds to write, and a picture has only eight.
#include "gpu.h"
#include <fcntl.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>

const char *file_folder = ".";                                      // the starter sets it
static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t wake = PTHREAD_COND_INITIALIZER;
static struct { char name[64]; uint8_t *data; size_t len; } next;     // what has to be written. Something newer takes its place
static bool started, busy, failed;

static bool write_all(const char *name, const uint8_t *data, size_t len) {
    char to[700], part[710];
    snprintf(to, sizeof to, "%s/%s", file_folder, name);
    snprintf(part, sizeof part, "%s.part", to);
    int f = open(part, O_WRONLY | O_CREAT | O_TRUNC, 0600);
    if (f < 0) return false;
    size_t done = 0;
    while (done < len) {
        ssize_t n = write(f, data + done, len - done);
        if (n <= 0) break;
        done += (size_t)n;
    }
    bool fine = done == len && fsync(f) == 0;
    fine = close(f) == 0 && fine;
    if (fine) fine = rename(part, to) == 0;
    if (!fine) unlink(part);
    return fine;
}
static void *writer(void *nothing) {
    pthread_mutex_lock(&lock);
    for (;;) {
        while (!next.data) pthread_cond_wait(&wake, &lock);
        uint8_t *data = next.data;
        size_t len = next.len;
        char name[64];
        memcpy(name, next.name, sizeof name);
        next.data = NULL;
        busy = true;
        pthread_mutex_unlock(&lock);
        bool fine = write_all(name, data, len);
        free(data);
        pthread_mutex_lock(&lock);
        busy = false;
        failed = !fine;
        pthread_cond_broadcast(&wake);
    }
    return nothing;
}
void k_file_write(Bytes name, Bytes what) {                         // comes back at once
    uint8_t *copy = malloc((size_t)what.len + 1);
    if (!copy) return;
    memcpy(copy, what.data, (size_t)what.len);
    pthread_mutex_lock(&lock);
    free(next.data);
    next.data = copy;
    next.len = (size_t)what.len;
    snprintf(next.name, sizeof next.name, "%.*s", (int)name.len, (const char *)name.data);
    if (!started) {
        pthread_t t;
        started = pthread_create(&t, NULL, writer, NULL) == 0;
        if (started) pthread_detach(t);
    }
    pthread_cond_broadcast(&wake);
    pthread_mutex_unlock(&lock);
}
bool k_file_done(void) {                                            // waits until everything is written. False: it did not work
    pthread_mutex_lock(&lock);
    while (started && (next.data || busy)) pthread_cond_wait(&wake, &lock);
    bool fine = started && !failed;
    pthread_mutex_unlock(&lock);
    return fine;
}
bool k_file_read(Bytes name, Out out) {
    char from[700];
    snprintf(from, sizeof from, "%s/%.*s", file_folder, (int)name.len, (const char *)name.data);
    FILE *f = fopen(from, "rb");
    if (!f) return false;
    uint8_t part[4096];
    size_t n;
    while ((n = fread(part, 1, sizeof part, f)) > 0) out_bytes(out, part, (int64_t)n);
    fclose(f);
    return true;
}
void k_file_aside(Bytes name) {                                     // a file that cannot be read is kept under another name, never thrown away
    char from[700], to[710];
    snprintf(from, sizeof from, "%s/%.*s", file_folder, (int)name.len, (const char *)name.data);
    snprintf(to, sizeof to, "%s.unread", from);
    rename(from, to);
}
