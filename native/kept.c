// Translating the shaders takes the driver seconds on a phone. So what it made is kept in a file: only the first start after an installation has to wait for it.
// While the file is in use it has another name. If the driver does not survive it, the next start does not find it and begins anew.
#include "gpu.h"
#include <stdio.h>
#include <stdlib.h>

char gpu_files[512];                                               // the folder. Empty: nothing is kept
typedef struct { char what[8]; Driver who; uint32_t length, sum; } Kept;
static uint32_t sum_of(const uint8_t *p, size_t n) { uint32_t h = 2166136261u; for (size_t i = 0; i < n; i++) h = (h ^ p[i]) * 16777619u; return h; }
static Kept head_of(const Driver *who, const uint8_t *data, size_t n) { return (Kept){ "KSHADE1", *who, (uint32_t)n, sum_of(data, n) }; }
static char path[560], used[560];
static bool names(void) {
    snprintf(path, sizeof path, "%s/shaders.bin", gpu_files); snprintf(used, sizeof used, "%s/shaders.used", gpu_files);
    return gpu_files[0] != 0;
}

uint8_t *kept_open(const Driver *who, size_t *n) {                 // for free(). NULL: there is nothing that this very driver made
    *n = 0;
    FILE *f = names() && !rename(path, used) ? fopen(used, "rb") : NULL;
    if (!f) return NULL;
    uint8_t *data = NULL;
    Kept k;
    if (fread(&k, sizeof k, 1, f) == 1 && k.length && k.length < 64u << 20 && (data = malloc(k.length)) && fread(data, 1, k.length, f) == k.length) {
        const Kept right = head_of(who, data, k.length);
        if (!memcmp(&k, &right, sizeof k)) *n = k.length;
    }
    fclose(f);
    if (*n) return data;
    free(data);
    return NULL;
}
void kept_save(const Driver *who, const uint8_t *data, size_t n) {
    FILE *f = names() ? fopen(used, "wb") : NULL;
    if (!f) return;
    const Kept k = head_of(who, data, n);
    const bool fine = fwrite(&k, sizeof k, 1, f) == 1 && fwrite(data, 1, n, f) == n;
    if (!fclose(f) && fine) rename(used, path); else remove(used);
}
void kept_survived(void) { if (names()) rename(used, path); }      // the driver did: the file may be used again
