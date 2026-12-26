// Stage 0: colour of a pixel: grey stone, a sun, and a little light from the ground around. No sky: a bare moon has none.
#ifdef KOSMOS
#include "kosmos/light.glsl"
vec4 bounced = vec4(0.8, 0.0, 0.0, 0.0);         // what reaches this pixel
#endif
vec3 colour_of(uint l) {
    if ((l & EMPTY) != 0u) return vec3(0.0);
#ifdef KOSMOS
    // Light of the sun and light that has bounced, on grey stone. Stone that was cut or added is a little lighter and warmer, so that you see what your hand did.
    uint kind = l >> 22 & 7u;
    if (kind == SUN) return vec3(1.0, 0.98, 0.93);
    vec3 m = direction(l);
    float own = kind >= WORKED ? 0.50 + float(kind - WORKED) * 0.02 : 0.45 + float(kind) * 0.018, direct = (l & LIT) != 0u ? 2.2 * max(dot(m, vec3(pc.a, pc.b, pc.c)), 0.0) : 0.0;
    vec3 all = own * (kind >= WORKED ? vec3(1.03, 1.0, 0.95) : vec3(1.0)) * vec3(1.0, 0.95, 0.88) * (direct + reaches(bounced, m)) * uintBitsToFloat(state.light.w);
    return sqrt(all / (1.0 + 0.4 * all));
#else
    vec3 n = direction(l), sun = vec3(pc.a, pc.b, pc.c), up = normalize(vec3(cameras[pc.now].eye.xyz - ivec3(0x80000000)));
    float stone = 0.45 + float(l >> 22 & 7u) * 0.014, light = (l & LIT) != 0u ? 2.2 * max(dot(n, sun), 0.0) : 0.0;
    vec3 colour = stone * (vec3(1.0, 0.95, 0.88) * light + vec3(0.16, 0.18, 0.22) * (0.6 + 0.4 * dot(n, up)));
    return sqrt(colour / (1.0 + 0.4 * colour));
#endif
}
