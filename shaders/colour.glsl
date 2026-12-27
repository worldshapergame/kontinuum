// Colour of a pixel: grey stone in the light of a sun and in the light that comes from the stone around, seen by an eye that opens in the dark. No sky: a bare planet has none.
const vec3 SUNLIGHT = vec3(1.0, 0.95, 0.88);
vec3 on_screen(vec3 light) {                                                     // light: 1 is a white wall in the sun
    light *= 2.2 * max(control.exposure, 1.0);                                   // 0: not known yet
    return sqrt(light / (1.0 + 0.4 * light));
}
// How much of the sun is here, 0 to 1. Until a pixel knows its light, it shows what the pixels around it know. Up to then it was black, and after opening a kosmos half of the ground was full
// of black dots for a second. from: where this picture begins in `seen`.
float sun_at(uvec2 s, int from, ivec2 pixel) {
    float own = (s.x & LIT) != 0u ? 1.0 : 0.0;
    if ((s.y & (EMPTY | UNLIT)) != UNLIT) return own;
    float known = 0.0, lit = 0.0;
    for (int k = 0; k < 16 && (k != 8 || known < 2.0); k++) {                    // the eight beside it, and if they do not know, eight farther out
        int a = k & 7;
        ivec2 p = pixel + (k < 8 ? 1 : 3) * ivec2(a < 3 ? -1 : a < 5 ? 0 : 1, a == 0 || a == 3 || a == 5 ? -1 : a == 1 || a == 6 ? 0 : 1);
        if (any(lessThan(p, ivec2(0))) || p.x >= pc.width || p.y >= pc.height) continue;
        uvec2 w = seen[from + place(p)];
        if ((w.y & (EMPTY | UNLIT | GUESS)) != 0u) continue;
        known += 1.0;
        lit += (w.x & LIT) != 0u ? 1.0 : 0.0;
    }
    return known > 0.0 ? lit / known : own;
}
vec3 colour_of(uvec2 s, float lit) {
    if ((s.y & EMPTY) != 0u) return vec3(0.0);
    if ((s.y >> GLOW_AT & 63u) == SUN_ITSELF) return vec3(1.0, 0.98, 0.92);
    float sun = lit * max(dot(side_of(s.y), vec3(pc.a, pc.b, pc.c)), 0.0);
    float glow = glow_of(s.y) + star_shape(side_of(s.y));
    return on_screen(stone_of(s.y) * (sun + glow) * mix(vec3(0.82, 0.93, 1.1), SUNLIGHT, clamp((sun + glow) * 60.0, 0.0, 1.0)));      // the light of the stars is a little blue
}
float light_of(uvec2 s, float lit) {                                                        // as above, before the eye and without colour
    if ((s.y & EMPTY) != 0u || (s.y >> GLOW_AT & 63u) == SUN_ITSELF) return 0.0;
    return stone_of(s.y) * (lit * max(dot(side_of(s.y), vec3(pc.a, pc.b, pc.c)), 0.0) + glow_of(s.y) + star_shape(side_of(s.y)));
}
