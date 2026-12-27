// The colour of what a pixel sees: grey stone and a sun. No sky: a bare planet has none.
vec3 colour_of(uint l) {
    if ((l & EMPTY) != 0u) return vec3(0.0);
    vec3 n = direction(l), sun = HERE.sun_to.xyz, up = WINDOW(HERE.windows - 1).planet.xyz;
    float stone = 0.32 + float(l >> 20 & 15u) * 0.02, light = (l & LIT) != 0u ? 2.2 * max(dot(n, sun), 0.0) : 0.0;
    vec3 colour = stone * (vec3(1.0, 0.95, 0.88) * light + vec3(0.16, 0.18, 0.22) * (0.6 + 0.4 * dot(n, up)));
    return sqrt(colour / (1.0 + 0.4 * colour));
}
