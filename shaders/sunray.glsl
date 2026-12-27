// A ray from a place on the stone to the sun. d, deep: where it is, seen from the eye, 2^deep * d. n: which way the stone looks there. pixel: how wide one is, one step deep.
Found to_the_sun(vec3 d, float deep, vec3 n, float pixel) {
    int w = window_at(deep + log2(length(d)));
    vec3 at = d * steps_in(deep, w);
    float size = pixel * length(at);
    // 4 pixels off the ground, so that the ray does not meet the cell it starts from. Its cells may be 4 pixels large.
    // The sun is a disc half a degree wide: far away, larger cells are fine enough.
#ifdef ROAM
    Found f = walk_closer(w, at + n * (8.0 * size + 3.0), vec3(pc.a, pc.b, pc.c), 0.0, 4.0 * size, max(4.0 * pixel, 0.0093), w > HERE.count.y ? HERE.count.z : HERE.count.y, (pc.flags & 16) != 0 ? 160 : 24);
#else
    Found f = walk(w, uvec3(HERE.eyes[w].xyz) + uvec3(ivec3(floor(at + n * (11.0 * size + 3.0)))), vec3(pc.a, pc.b, pc.c), 0.0, 4.0 * size, max(4.0 * pixel, 0.0093), w > HERE.count.y ? HERE.count.z : HERE.count.y);
#endif
    if (f.t < 1e29 && (f.look >> 22 & 7u) == 7u) f.t = SKY;                     // it has arrived: this is the sun itself
    return f;
}
