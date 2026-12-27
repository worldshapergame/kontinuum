// gpu.h for C++.
#pragma once
#include <cstdio>
extern "C" {
#include "gpu.h"
void k_update(int32_t at, int64_t offset, const void *from, int64_t bytes);        // on the list of work: this memory changes here
void k_camera(int32_t i, const void *c);
double k_now(void);
}
