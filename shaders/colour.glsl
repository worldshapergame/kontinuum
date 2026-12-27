// Stage 0: colour of a pixel: grey stone, a sun, and a little light from the ground around. No sky: a bare moon has none.
// How much of the sun reaches a place that is z units of the picture away, over all that lies farther than two bands from there (far.comp). Somebody deep in a small place may sit in the
// soft edge of the shadow of a far hill, and that edge is far wider than all that he sees.
float far_sun(float z) {
    int first = cameras[pc.now].info.x;
    float t = z * cameras[pc.now].right.w;
    int band = first + 2;
    while (t >= 268435456.0 && band < BANDS) { t *= 1.0 / 65536.0; band++; }
    return band > cameras[pc.now].info.y ? 1.0 : uintBitsToFloat(tops[band * 96 + 84]);
}
vec3 colour_of(uint l, uint where) {
    if ((l & EMPTY) != 0u) return vec3(0.0);
    vec3 n = direction(l), sun = vec3(pc.a, pc.b, pc.c), up = normalize(cameras[pc.now].ball.xyz);
    float stone = 0.45 + float(l >> 22 & 7u) * 0.014, light = (l & LIT) != 0u ? 2.2 * far_sun(deep_of(where)) * max(dot(n, sun), 0.0) : 0.0;
    vec3 colour = stone * (vec3(1.0, 0.95, 0.88) * light + vec3(0.16, 0.18, 0.22) * (0.6 + 0.4 * dot(n, up)));
    return sqrt(colour / (1.0 + 0.4 * colour));
}
