// libmaker.so: see make.h. Goose's own runtime for programs in memory, and TinyCC, both from the pinned Goose. The way to use them is Agon's.
#include "make.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "jit_runtime.c"
#include "libtcc.h"

static struct { char *text; size_t room, length; } notes;
static void note(void *to, const char *text) {
    (void)to;
    int n = snprintf(notes.text + notes.length, notes.room - notes.length, "%s\n", text);
    if (n > 0) notes.length = notes.length + (size_t)n < notes.room ? notes.length + (size_t)n : notes.room - 1;
}
static TCCState *fresh(char *said, size_t room) {
    notes.text = said; notes.room = room; notes.length = 0;
    said[0] = 0;
    TCCState *s = tcc_new();
    if (!s) return NULL;
    tcc_set_error_func(s, NULL, note);
    tcc_set_lib_path(s, "");
    tcc_set_options(s, "-nostdinc -nostdlib -Wl,-nostdlib");
    return s;
}

// What TinyCC calls for whole numbers of 64 bits without a sign on x86-64.
static double from_u64(uint64_t a) { return (double)a; }
static float from_u64_f(uint64_t a) { return (float)a; }
static uint64_t to_u64(double a) { return (uint64_t)a; }
static uint64_t to_u64_f(float a) { return (uint64_t)a; }

static TCCState *running;
static bool build(const char *c, char *said, size_t room) {
    TCCState *s = fresh(said, room);
    if (!s) return false;
    bool fine = tcc_set_output_type(s, TCC_OUTPUT_MEMORY) >= 0;
    for (const GooseJitSymbol *a = goose_jit_symbols(); a->name; a++) tcc_add_symbol(s, a->name, a->address);
    tcc_add_symbol(s, "__floatundidf", (const void *)from_u64);
    tcc_add_symbol(s, "__floatundisf", (const void *)from_u64_f);
    tcc_add_symbol(s, "__fixunsdfdi", (const void *)to_u64);
    tcc_add_symbol(s, "__fixunssfdi", (const void *)to_u64_f);
    fine = fine && tcc_compile_string(s, c) >= 0 && tcc_relocate(s) >= 0;
    void (*init)(int, char **) = NULL;
    if (fine) { void *f = tcc_get_symbol(s, "goose_init"); memcpy(&init, &f, sizeof f); }
    if (!init) { if (fine) note(NULL, "it has no goose_init"); tcc_delete(s); return false; }
    static char name[] = "made", *args[] = { name, NULL };
    init(1, args);
    running = s;                                                  // it stays until the app ends
    return true;
}
static void *find(const char *name) { return running ? tcc_get_symbol(running, name) : NULL; }

static bool build_file(const char *c, const char *path, char *said, size_t room) {
    TCCState *s = fresh(said, room);
    if (!s) return false;
    bool fine = tcc_set_output_type(s, TCC_OUTPUT_DLL) >= 0 && tcc_compile_string(s, c) >= 0 && tcc_output_file(s, path) >= 0;
    tcc_delete(s);
    return fine;
}

__attribute__((visibility("default"))) const Maker *kontinuum_maker(void) {
    static const Maker maker = { build, find, build_file };
    return &maker;
}
