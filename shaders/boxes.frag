#version 450
#extension GL_GOOGLE_include_directive : require
// Stage 0, way 3: the ray of this pixel walks only inside the box. If it finds nothing there, the pixel stays open for the box behind.
#include "walk.glsl"
layout(location = 0) flat in uvec4 box;
layout(location = 0) out uvec2 seen;
layout(depth_less) out float gl_FragDepth;
void main() {
    Camera c = cameras[pc.now];
    vec3 d = look_along(c, gl_FragCoord.xy);
    int shift = int(box.w >> 28) * 2;
    uvec3 eye = uvec3(c.eye.xyz);
    vec3 a = vec3(ivec3(box.xyz - eye)), inv = 1.0 / mix(d, vec3(1e-9), lessThan(abs(d), vec3(1e-9)));
    vec3 b = a + float(4u << shift), one = a * inv, two = b * inv, near = min(one, two), most = max(one, two);
    float from = max(near.x, max(near.y, near.z)), to = min(most.x, min(most.y, most.z));
    if (to <= from) discard;
    // Begin a hair inside, so that rounding cannot put the first place beside the box.
    float t = from + min(0.25 * c.ahead.w * from, 0.5 * (to - from));
    uvec3 p = eye + uvec3(ivec3(floor(d * t)));
    if (any(notEqual(p >> (shift + 2), box.xyz >> (shift + 2)))) discard;
    Found f = walk(eye, d, t, 0.0, c.ahead.w, box.w & 0x0fffffffu, shift, shift + 2);
    if (f.t > 1e29) discard;
    // Was this place outside the last picture? Then something unknown may stand before it, and this pixel looks from zero.
    Camera was = cameras[pc.before];
    vec3 old = d * f.t + vec3(c.eye.xyz - was.eye.xyz);
    vec2 s = abs(vec2(dot(old, was.right.xyz), dot(old, was.up.xyz)));
    if (any(greaterThan(s, dot(old, was.ahead.xyz) * was.ahead.w * 0.5 * vec2(pc.width, pc.height)))) discard;
    seen = uvec2(floatBitsToUint(f.t), f.look);
    gl_FragDepth = min(100.0 / (f.t * dot(d, c.ahead.xyz)), gl_FragCoord.z);
}
