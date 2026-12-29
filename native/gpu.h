// The thin C layer of Stage 0: Vulkan. Goose says what to do (src/), these functions only do it.
// Goose sees them through src/phone.goose. All of them are called from one thread, and they wait until the work is done.
#pragma once
#include <stdbool.h>
#include <stdint.h>
#include <string.h>
#ifdef __cplusplus
extern "C" {
#endif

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

// What the starter gives: the window of the phone, or nothing when it runs without one.
extern void *gpu_window;
bool k_stopped(void);
void hurry_told(double start, double cpu, double gpu);              // native/hurry.c: after each picture that was shown, seconds
void hurry_end(void);
extern char gpu_kept[600];                                          // a file for translated shaders. Empty: none
void k_file_write(Bytes path, Bytes data);                         // native/keep.c
void step(const char *what, const char *name);                      // written down, so that a crash can say where it was
extern char start_folder[512];                                      // native/start.c: how far a start came
void start_at(const char *what, const char *name);
double start_quiet(void);
int start_stops(void), start_way(void);
void start_failed(void);
void start_place(char *to, size_t n);
double k_now(void);
bool k_gpu_software(void);
bool k_gpu_lost(void);                                              // the chip was started anew: it can be opened again
void k_test_lost(int32_t after, int32_t again);
bool gpu_stuck(void);                                               // the chip did not come back from its work: only a new start of the app helps
void k_write(int32_t at, int64_t offset, Bytes from);               // into a shared memory of the graphics chip
#ifdef __cplusplus
}
#endif
