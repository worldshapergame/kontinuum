// The bounced light at a pixel, soft between the four nearest tiles that are as deep as it is.
vec3 warm_here(ivec2 pixel, float z, vec3 n) {
    ivec2 many = ivec2(pc.width, pc.height) >> 3;
    vec2 p = (vec2(pixel) + 0.5) / 8.0 - 0.5;
    ivec2 corner = ivec2(floor(p));
    vec2 f = p - vec2(corner);
    float deep = log2(max(z, 1.0)), all = 0.0;
    vec3 sum = vec3(0.0);
    for (int k = 0; k < 4; k++) {
        ivec2 q = clamp(corner + ivec2(k & 1, k >> 1), ivec2(0), many - 1);
        Tile t = tile_from(warm[(pc.at_now >> 6) + q.y * many.x + q.x]);
        if (t.count < 0.5) continue;
        float w = (((k & 1) == 1 ? f.x : 1.0 - f.x) * (k > 1 ? f.y : 1.0 - f.y) + 0.002) * (exp2(-24.0 * abs(t.deep - deep)) + 0.0001);
        sum += w * tinted(tile_light(t, n), t.tint);
        all += w;
    }
    return all > 0.0 ? sum / all : vec3(0.0);
}
