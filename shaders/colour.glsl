// Colour of a pixel in the check and in walk mode: grey stone, a sun, and a little light from the ground around. No sky: a bare moon has none.
vec3 colour_of(uint l) {
    if ((l & EMPTY) != 0u) return vec3(0.0);
    vec3 n = direction(l), sun = vec3(pc.a, pc.b, pc.c), up = HERE.windows[0].up.xyz;
    float stone = 0.45 + float(l >> 22 & 7u) * 0.014, light = (l & LIT) != 0u ? 2.2 * max(dot(n, sun), 0.0) : 0.0;
    vec3 colour = stone * (vec3(1.0, 0.95, 0.88) * light + vec3(0.16, 0.18, 0.22) * (0.6 + 0.4 * dot(n, up)));
    return sqrt(colour / (1.0 + 0.4 * colour));
}
