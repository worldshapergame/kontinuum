#version 450
#extension GL_GOOGLE_include_directive : require
// Stage 0, way 3: one box for each node on the list. The graphics chip finds which pixels it covers.
#include "common.glsl"
layout(location = 0) flat out uvec4 box;
void main() {
    box = boxes[gl_InstanceIndex];
    Camera c = cameras[pc.now];
    int i = 1 << gl_VertexIndex;                                                // a cube as one strip of 14 corners
    vec3 corner = vec3((0x287a & i) != 0, (0x02af & i) != 0, (0x31e3 & i) != 0);
    vec3 p = vec3(ivec3(box.xyz - uvec3(c.eye.xyz))) + corner * float(4u << ((box.w >> 28) * 2u));
    float z = dot(p, c.ahead.xyz);
    vec2 s = vec2(dot(p, c.right.xyz), -dot(p, c.up.xyz)) / (vec2(pc.width, pc.height) * 0.5 * c.ahead.w);
    gl_Position = vec4(s, 100.0, z);                                            // depth = 100 / z: near is large
}
