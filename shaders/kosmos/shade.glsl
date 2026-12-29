// Stage 1: what shade.comp does more than in Stage 0: bounced light between the four tiles around a pixel, and suns and planets that are too small for the tree.
vec3 kosmos_colour(ivec2 pixel) {
    uvec2 s = seen[pc.at_now + place(pixel)];
    ivec2 size = ivec2(pc.width, pc.height) >> 3;
    vec3 colour = vec3(0.0);
    if ((s.y & EMPTY) == 0u) {
        vec2 q = (vec2(pixel) - 3.0) * 0.125, inside = fract(q);
        ivec2 t = ivec2(floor(q));
        float mine = doublings(float(s.x >> 14)), all = 0.0;
        vec4 sum = vec4(0.0);
        for (int k = 0; k < 4; k++) {
            ivec2 p = clamp(t + ivec2(k & 1, k >> 1), ivec2(0), size - 1);
            uvec4 e = tiles[TILES_NOW + p.y * size.x + p.x];
            if (e.w == 0u) continue;
            vec2 w = mix(1.0 - inside, inside, vec2(k & 1, k >> 1));
            float much = uintBitsToFloat(e.x), weight = (w.x * w.y + 0.001) / (0.02 + abs(doublings(float(e.z >> 14)) - mine));      // a tile that sees something far behind does not count
            sum += vec4(much, side_of(e.y) * much) * weight; all += weight;
        }
        if (all > 0.0) bounced = sum / all;
        colour = colour_of(s.y);
    }
    // 0: the sun, 1: the planet. x, y: the pixel. z: how many pixels its half width is. w: how bright. 0: it is behind the eye
    for (int k = 0; k < 2; k++) {
        vec4 dot_of = EYE.dots[k];
        if (dot_of.w <= 0.0) continue;
        float d = distance(vec2(pixel) + 0.5, dot_of.xy);
        bool open_sky = (s.y & EMPTY) != 0u;
        if (dot_of.z < 0.8 && open_sky) colour += vec3(1.0, 0.98, 0.93) * dot_of.w * clamp(1.6 - d, 0.0, 1.0);        // smaller than a pixel: it stays one, the eye gets used to the dark
        if (dot_of.w > 1.5 && open_sky) colour = vec3(1.0, 0.98, 0.93) * clamp(dot_of.z + 0.5 - d, 0.0, 1.0);        // walk mode: this sun is not in the tree (kosmos::light_from)
        if (k == 0) {                                                            // a little glare around the sun, if nothing is before it
            ivec2 at = ivec2(dot_of.xy);
            bool free = all(greaterThanEqual(at, ivec2(0))) && at.x < pc.width && at.y < pc.height;
            if (free) { uint l = seen[pc.at_now + place(at)].y; free = (l & EMPTY) != 0u || (l >> 22 & 7u) == SUN; }
            if (free) colour += vec3(1.0, 0.94, 0.82) * 0.22 * exp(-max(d - dot_of.z, 0.0) / (3.0 + 1.5 * min(dot_of.z, 12.0)));
        } else if (dot_of.z < 3.0) colour += vec3(0.25, 0.4, 0.55) * clamp(1.2 - abs(d - 0.022 * float(pc.width) - 3.0), 0.0, 1.0);          // a thin ring says where the planet is
    }
    return colour;
}
