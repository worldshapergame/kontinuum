#version 450
#extension GL_GOOGLE_include_directive : require
// Stage 1: the small picture, enlarged to the screen, with a gentle sharpening, as in Stage 0. And the glare of the sun, as an eye sees it.
// reach: how high the picture would be if heights were not multiples of 8. a, b: where the sun is, in pixels of the picture; c: how strong its glare is. fine: how bright it is as a star.
#include "stone.glsl"
layout(location = 0) in vec2 at;
layout(location = 0) out vec4 colour;
layout(binding = 12) uniform sampler2D picture;
void main() {
    vec2 one = 1.0 / vec2(textureSize(picture, 0)), size = vec2(pc.width, pc.height);
    vec2 low_end = one * 0.5, high_end = (size - 0.5) * one, here = size * 0.5 + (at - 0.5) * vec2(size.x, pc.reach), p = here * one;
#define READ(x, y) texture(picture, clamp(p + vec2(x, y) * one, low_end, high_end)).rgb
    vec3 m = READ(0.0, 0.0), a = READ(1.0, 0.0), b = READ(-1.0, 0.0), c = READ(0.0, 1.0), d = READ(0.0, -1.0);
    vec3 low = min(m, min(min(a, b), min(c, d))), high = max(m, max(max(a, b), max(c, d)));
    vec3 v = clamp(m + (4.0 * m - a - b - c - d) * 0.12, low, high);
    if (pc.c + pc.fine > 0.0) {
        vec2 off = here - vec2(pc.a, pc.b);
        float far = dot(off, off), r = far / (pc.reach * pc.reach);
        float glare = pc.c * (0.0016 / (r + 0.0016) * 0.5 + 0.09 / (1.0 + 90.0 * r) - 0.004) + pc.fine * exp(-far * 1.1);
        v += (1.0 - v) * clamp(glare, 0.0, 1.0) * vec3(1.0, 0.96, 0.9);
    }
    colour = vec4(v, 1.0);
}
