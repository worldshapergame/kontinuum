// Stage 1: the light that bounces. It lives in the world and not in the picture (docs/02-LIGHT.md): the ground is covered with patches, each about 12 pixels wide on the screen, and each one
// remembers how much light reaches it, and from which side. When you turn around, it is still there. A patch is found by its place and size, so there is no list of them.
#ifndef LIGHT_W
#define LIGHT_W readonly
#endif
#define PATCHES 65536u
#define TILES 9216              // of 8 x 8 pixels, for the largest picture
layout(std430, binding = 7) LIGHT_W buffer Light {
    uvec4 patches[PATCHES];     // x: which one. y: how much light (17 bits, a logarithm), how many rays it knows (6 bits), when it was last used (7 bits). z: from which side
    uint jobs[TILES];           // pixels whose patch gets a new ray
    uvec4 tiles[2 * TILES];     // for the picture: how much light, from which side, how deep the place is that it counts for. One half is this picture, the other one is the picture before
};
#define TILES_NOW (pc.turn & 1) * TILES
#define TILES_BEFORE (~pc.turn & 1) * TILES
#define PATCH_SIZE 12.0
#define STARS 0.012             // a little light from everywhere: without it, the night would be truly black

// all light together, and where it comes from. How much reaches a surface that looks to n: the two simplest terms of a sum that is endless
float reaches(vec4 l, vec3 n) { return max(l.x * 0.25 + 0.5 * dot(l.yzw, n), 0.05 * l.x); }

uint pack_side(vec4 l) { uvec3 q = uvec3(clamp(l.yzw / max(l.x, 1e-9), -1.0, 1.0) * 511.0 + 511.5); return q.x | q.y << 10 | q.z << 20; }
vec3 side_of(uint w) { return (vec3(w & 1023u, w >> 10 & 1023u, w >> 20 & 1023u) - 511.0) / 511.0; }
uint pack_much(float v) { return uint(clamp((log2(max(v, 1e-9)) + 24.0) * 4096.0, 0.0, 131071.0)); }
float much_of(uint w) { return exp2(float(w & 131071u) / 4096.0 - 24.0); }
#define USED uint(pc.turn >> 6 & 127)

// The size of a patch at this distance: 2^level units of frame 0.
int patch_level(float far_off) { return int(clamp(floor(log2(max(PATCH_SIZE * EYE.pixel * far_off, 1.0))), 1.0, 130.0)); }
// The corner of the grid of patches below a place (units of frame 0, seen from the eye), and how far inside it is. f, k: a grid of 2^k units of frame f.
uvec3 patch_corner(vec3 at, int level, out vec3 inside) {
    int f = 0, k = level;
    while (k > 14) { at *= 1.0 / 65536.0; k -= 16; f++; }
    if (k < 1) { f--; k += 16; at *= 65536.0; }
    vec3 down = floor(at);
    uvec3 p = EYE.at[f].xyz + uvec3(ivec3(down));
    inside = (vec3(p & ((1u << k) - 1u)) + (at - down)) * exp2(-float(k));
    return p >> k & 0xffffu;
}
uvec2 patch_key(uvec3 c, int level) {                                            // where it is in the list, and by what it is known there
    c &= 0xffffu;
    uint a = mixed(c + uint(level + EYE.low) * 7919u);
    return uvec2(a & (PATCHES - 4u), (mixed(c.zxy * 31u + uint(level + EYE.low) * 104729u) & 0x3fffffffu) | 0x40000000u);
}
// What a patch knows. w of the result: how many rays. Below 0: nobody knows it.
vec4 patch_light(uvec3 c, int level, out float many) {
    uvec2 key = patch_key(c, level);
    for (uint i = 0u; i < 4u; i++) {
        uvec4 e = patches[key.x + i];
        if (e.x == key.y) { many = float(e.y >> 17 & 63u); float v = much_of(e.y); return vec4(v, side_of(e.z) * v); }
    }
    many = 0.0;
    return vec4(0.0);
}
// The light at a place, between its patches. where nothing is known yet: from patches that are four times as large.
vec4 light_at(vec3 at, int level, out float many) {
    vec3 q;
    uvec3 c = patch_corner(at, level, q);
    // four corners of the cube around it are enough: those on the way that goes first along the longest side
    uvec3 one = q.x >= q.y && q.x >= q.z ? uvec3(1, 0, 0) : q.y >= q.z ? uvec3(0, 1, 0) : uvec3(0, 0, 1), last = q.x < q.y && q.x < q.z ? uvec3(1, 0, 0) : q.y < q.z ? uvec3(0, 1, 0) : uvec3(0, 0, 1);
    if (one == last) last = one.yzx;
    float a = dot(q, vec3(one)), z = dot(q, vec3(last)), m = q.x + q.y + q.z - a - z;
    vec4 sum = vec4(0.0);
    float all = 0.0, n;
    many = 0.0;
    vec4 weight = vec4(1.0 - a, a - m, m - z, z) + 0.02;
    for (int i = 0; i < 4; i++) {
        vec4 l = patch_light(i == 0 ? c : i == 1 ? c + one : i == 2 ? c + 1u - last : c + 1u, level, n);
        float w = weight[i] * min(n, 16.0);
        sum += l * w; all += w; many += n * weight[i];
    }
    return all > 0.0 ? sum / all : vec4(-1.0, 0.0, 0.0, 0.0);
}
