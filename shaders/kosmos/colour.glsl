// Stage 1: the colour of stone: the sun on it, and the light from the stone and the stars around it.
#include "light.glsl"
vec3 screen(vec3 c) { c *= world.light.x; return sqrt(c / (1.0 + 0.4 * c)); }
vec3 colour_with(uint l, vec3 around) {
    float stone = 0.45 + float(l >> 22 & 7u) * 0.014, light = (l & LIT) != 0u ? SUN * max(dot(direction(l), world.sun.xyz), 0.0) : 0.0;
    return stone * (vec3(1.0, 0.95, 0.88) * light + around);
}
// For comparing pictures: with the even light around of Stage 0
vec3 colour_of(uint l) {
    if ((l & EMPTY) != 0u) return vec3(0.0);
    vec3 c = colour_with(l, vec3(0.16, 0.18, 0.22) * (0.6 + 0.4 * dot(direction(l), world.up.xyz)));
    return sqrt(c / (1.0 + 0.4 * c));
}
