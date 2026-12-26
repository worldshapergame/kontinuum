// The part of Stage 0 that turns C into machine code on the phone. It is a library of its own, because the TinyCC in it has another licence
// (LGPL-2.1, see THIRD_PARTY.md): whoever wants to can put a changed one in its place.
#pragma once
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
typedef struct {
    // Builds the C of a Goose program in memory and starts it. What goes wrong is written into `said`.
    bool (*build)(const char *c, char *said, size_t room);
    void *(*find)(const char *name);
    // Builds plain C into a library file.
    bool (*build_file)(const char *c, const char *path, char *said, size_t room);
} Maker;
typedef const Maker *(*GetMaker)(void);          // symbol: kontinuum_maker
