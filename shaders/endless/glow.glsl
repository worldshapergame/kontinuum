// Stage 1: the light that comes from all around is kept in the world, not in the picture: each block of children remembers what light reaches the stone there. So it is
// there again when somebody looks again, and it is found out little by little.
struct Blocks3 { uint a, b, c; };                                               // pages: the smallest block that holds a place and is not narrower than wanted, and the two around it. 0: none
Blocks3 blocks_at(int w, uvec3 p, float wide) {
    Blocks3 r = Blocks3(0u, 0u, 0u);
    int shift = common_with(w, p);
    uint node;
    if (shift >= 30) {
        uvec3 c = p >> 30;
        node = tables.top[uint(w) * 64u + (c.x | c.y << 2 | c.z << 4)];
        if (node == 0u || (node & UNKNOWN) != 0u) return r;
        shift = 28;
    } else node = tables.path[w * 16 + (shift >> 1)];
    for (; shift >= 0; shift -= 2) {
        uvec4 n = nodes[node];
        if (n.z < FIRST_CHILD) break;
        r = Blocks3(n.z >> 3, r.a, r.b);
        uvec3 c = p >> shift & 3u;
        bool high = c.z > 1u;
        uint word = high ? n.y : n.x, bit = c.x | c.y << 2 | (c.z & 1u) << 4;
        if (exp2(float(shift)) <= wide || (word >> bit & 1u) == 0u) break;
        node = child(n, high, bit);
    }
    return r;
}
#ifdef GLOW_ADDS
void add_glow(uint page, vec3 way, float light) {                               // one more ray told how much light comes from there. What is old counts less and less
    if (page == 0u) return;
    uvec2 g = pages[page].zw;
    float count = min(glow_count(g), 180.0);
    vec4 old = glow_of(g);
    float all = mix(old.w, light, 1.0 / (count + 1.0));
    vec3 lean = (old.xyz * old.w * count + way * light) / max((count + 1.0) * all, 1e-9);
    pages[page].zw = pack_glow(lean, all, count + 1.0);
}
#endif
