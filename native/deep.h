// native/deep.cpp and the memory it fills for the chip (binding 7 and 14). The numbers are also in shaders/deep.glsl.
#pragma once
#include "gpu.h"
#ifdef __cplusplus
extern "C" {
#endif
void k_write(int32_t at, int64_t offset, Bytes from);
#ifdef __cplusplus
}
#endif
enum {
    DEEP = 7, SHAPES_AT = 14,
    DEEP_STILL = 4096,                                              // bytes: before it, the height of each wave. From here on 1024 nodes that never change
    DEEP_AT = 20480,                                                // from here on one slot for each camera:
    DEEP_CHANGED = 64 * 64 + 912 * 16 + 8 * 384,                    // 64 bands of 64 bytes, 912 waves of 16, the nodes around the eye in 8 bands of 384, and the cube that has changed
    DEEP_SLOT = DEEP_CHANGED + 256,
    DEEP_ALL = DEEP_AT + 64 * DEEP_SLOT,                             // the same number is in src/rays.goose
};
