// The colour of a pixel: grey stone, a sun, and a little light from the ground around. No sky: a bare moon has none.
vec3 colour_of(uint l) {
    if ((l & EMPTY) != 0u) return vec3(0.0);
    vec3 n = direction(l), sun = vec3(pc.a, pc.b, pc.c), up = FR.planet.xyz;
    float stone = 0.45 + float(l >> 22 & 7u) * 0.014, light = (l & LIT) != 0u ? 2.2 * max(dot(n, sun), 0.0) : 0.0;
    vec3 colour = stone * (vec3(1.0, 0.95, 0.88) * light + vec3(0.16, 0.18, 0.22) * (0.6 + 0.4 * dot(n, up)));
    return sqrt(colour / (1.0 + 0.4 * colour));
}
// Stage 1: all light is traced. The sun, and what other stone gives back (light.glsl). Nothing is made up, so a shadow is as dark as it is on the moon.
// sunny: how much of the sun is seen there, if it is not known for this very pixel: 0 to 1. Below 0: it is known.
vec3 colour_with(uint l, uint g, float sunny) {
    if ((l & EMPTY) != 0u) return vec3(0.0);
    if ((g & G_SUN) != 0u) return vec3(1.0, 0.98, 0.94);
    float stone = 0.45 + float(l >> 22 & 7u) * 0.014, light = (sunny >= 0.0 ? sunny : (l & LIT) != 0u ? 1.0 : 0.0) * 2.2 * max(dot(direction(l), vec3(pc.a, pc.b, pc.c)), 0.0), q = float(g & 4095u) / 4095.0;
    vec3 colour = stone * (vec3(1.0, 0.95, 0.88) * light + vec3(0.96, 0.97, 1.0) * q * q * 4.0) * pc.reach;      // reach: how far the eye is open
    return sqrt(colour / (1.0 + 0.4 * colour));
}
