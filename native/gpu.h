// The thin C layer of Stage 0: Vulkan. Goose says what to do (src/), these functions only do it.
// Goose sees them through src/phone.goose. All of them are called from one thread, and they wait until the work is done.
#pragma once
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>

typedef struct { uint8_t *data; int64_t len; } Bytes;                 // a slice of Goose
typedef struct { uint8_t *base; int64_t len; } OutHead;                // a growable list of Goose: the layout belongs to the pinned Goose v2026.6
typedef struct { uint8_t *top; } OutStack;
typedef struct { OutHead *head; OutStack *stack; } Out;
static inline void out_bytes(Out out, const void *bytes, int64_t n) {
    if (n <= 0) return;
    memcpy(out.stack->top, bytes, (size_t)n);
    out.stack->top += n;
    out.head->len += n;
}
static inline void out_text(Out out, const char *text) { out_bytes(out, text, (int64_t)strlen(text)); }

// Everything that is written on a line of the report when something does not work.
void trouble(const char *how, ...) __attribute__((format(printf, 1, 2)));
extern char trouble_text[2048];

uint8_t *gpu_memory(int32_t at);                                    // a buffer that the processor sees, too

// What the starter gives: the window of the phone, or nothing when it runs without one.
extern void *gpu_window;
extern char gpu_files[512];                                         // a folder to keep translated shaders in, or nothing
typedef struct { uint32_t vendor, chip, driver; uint8_t id[16]; } Driver;
uint8_t *kept_open(const Driver *who, size_t *n);                   // native/kept.c: what this driver made of the shaders last time
void kept_save(const Driver *who, const uint8_t *data, size_t n);
void kept_survived(void);
bool k_stopped(void);
void hurry_told(double start, double cpu, double gpu);              // native/hurry.c: after each picture that was shown, seconds
void hurry_end(void);
void step(const char *what, const char *name);                      // written down, so that a crash can say where it was
