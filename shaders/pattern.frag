#version 450
#extension GL_GOOGLE_include_directive : require
// Stage 0: the moving pattern. The upper bar moves in every picture. The lower one only 60 times a second. At a true 120 the upper one looks
// smoother and sharper; at 60 both look the same. pc.a, pc.b: where they are, 0 to 1. pc.c: width of the screen / height.
#include "common.glsl"
layout(location = 0) in vec2 at;
layout(location = 0) out vec4 colour;
float bar(vec2 p, float x, float y) {                                           // a bright bar with a dark comb in it
    vec2 q = vec2(p.x - x, p.y - y);
    if (abs(q.y) > 0.07 || abs(q.x) > 0.075) return 0.0;
    return fract(q.x * 40.0) < 0.5 ? 1.0 : 0.35;
}
void main() {
    vec3 c = vec3(0.03, 0.035, 0.05);
    c += vec3(0.35, 0.9, 1.0) * bar(at, pc.a, 0.42);
    c += vec3(1.0, 0.65, 0.3) * bar(at, pc.b, 0.62);
    if (abs(at.y - 0.52) < 0.0008) c += 0.12;
    colour = vec4(c, 1.0);
}
