// The colour of a pixel: grey stone, a sun, and a little light from the ground around. No sky: a bare planet has none.
vec3 colour_of(uint l) {
    if ((l & EMPTY) != 0u) return vec3(0.0);
    vec3 n = direction(l), sun = vec3(pc.a, pc.b, pc.c), up = CUBE(0).up.xyz;
    float stone = 0.45 + float(l >> 22 & 7u) * 0.014, light = (l & LIT) != 0u ? 2.2 * max(dot(n, sun), 0.0) : 0.0;
    vec3 colour = stone * (vec3(1.0, 0.95, 0.88) * light + vec3(0.16, 0.18, 0.22) * (0.6 + 0.4 * dot(n, up)));
    return sqrt(colour / (1.0 + 0.4 * colour));
}
// The same with the light that comes from the stone around it, and only a breath of light from the stars.
vec3 stone_in(uint l, vec3 n, float bounced) {
    float stone = 0.45 + float(l >> 22 & 7u) * 0.014, light = (l & LIT) != 0u ? max(dot(n, vec3(pc.a, pc.b, pc.c)), 0.0) : 0.0;
    vec3 colour = stone * (vec3(1.0, 0.95, 0.88) * (2.2 * light + bounced) + vec3(0.016, 0.018, 0.022));
    return sqrt(colour / (1.0 + 0.4 * colour));
}
