#version 450
#extension GL_GOOGLE_include_directive : require
// Stage 0: the small picture, enlarged to the screen, with a gentle sharpening. Five reads for each pixel, as a simple upscaler needs.
// The picture may fill only the upper left part of its memory (pc.width, pc.height). reach: how high it would be if heights were not multiples of 8.
#include "common.glsl"
layout(location = 0) in vec2 at;
layout(location = 0) out vec4 colour;
layout(binding = 12) uniform sampler2D picture;
void main() {
    vec2 one = 1.0 / vec2(textureSize(picture, 0)), size = vec2(pc.width, pc.height);
    vec2 low_end = one * 0.5, high_end = (size - 0.5) * one, p = (size * 0.5 + (at - 0.5) * vec2(size.x, pc.reach)) * one;
#define READ(x, y) texture(picture, clamp(p + vec2(x, y) * one, low_end, high_end)).rgb
    vec3 m = READ(0.0, 0.0), a = READ(1.0, 0.0), b = READ(-1.0, 0.0), c = READ(0.0, 1.0), d = READ(0.0, -1.0);
    vec3 low = min(m, min(min(a, b), min(c, d))), high = max(m, max(max(a, b), max(c, d)));
    colour = vec4(clamp(m + (4.0 * m - a - b - c - d) * 0.12, low, high), 1.0);
}
