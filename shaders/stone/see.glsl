// Stage 1: what a pixel sees, once its ray has met a cell. d: along the ray, len: how long the ray is for one unit of depth, size: how large a pixel looks.
// deep: in doublings, along the view. sure: false if it met nothing only because stone was missing.
uvec2 see(Found f, vec3 d, float len, float size, out float deep, out bool sure) {
    deep = 0.0;
    sure = found(f) || !f.missing;
    if (!found(f)) return uvec2(0u, EMPTY);
    float cell = float(1u << f.cell), off, t = f.t;
    int b = band_at(f.band);
    bool by_hand = (nodes[f.node].w & BY_HAND) != 0u;
    uint op, look;
    if (cell < 8.0 * size * t) look = on_ground(b, d, t, t - 2.0 * cell, t + 24.0 * cell, 24.0 * cell, 2.0 * size, RAY_TRIES, by_hand, off, op);
    else look = look_at(b, d * t, 2.0 * size * t, by_hand, 8.0 * cell, op);     // still very coarse: the true ground is too far away to be found from here
    deep = to_doublings(t / len, f.band);
    if (op == OP_GLOW) {
        if (!f.missing) return uvec2(0u, HOT);
        sure = false;                                                           // the sun is somewhere in this large cell. Once this said "sun", and white dots stayed all over the sky
        return uvec2(0u, EMPTY);
    }
    return uvec2(pack_where(deep, vec2(0.5)), look | (f.missing ? POOR : 0u));
}
