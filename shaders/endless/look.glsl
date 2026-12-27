// Stage 1: what the look of a node leaves out. How much does the way out of the stone turn from the middle of its node to the place p of a pixel, on the planet itself or on
// what the hand made? The place lies on the ball or cylinder whose own direction fits best. at: from the eye, n: the look of the node, whose cells are 2^shift wide.
vec3 bend(int w, vec3 at, uvec3 p, vec3 n, int shift) {
    if (shift > 28) return vec3(0.0);
    uint size = 4u << shift;
    vec3 off = vec3(p & size - 1u) - 0.5 * float(size), best = off * HERE.windows[w].curve;
    uint clusters = HERE.windows[w].count, from = HERE.windows[w].first;
    float score = 0.6;
    for (uint k = from; k < from + clusters; k++) {
        vec4 q = HERE.groups[k];
        if ((k - from & 7u) == 0u && q.w < 1e29 && distance(q.xyz, at) > q.w + float(size)) { k += 7u; continue; }      // none of the next eight sixteens
        q = HERE.clusters[k];
        if (q.w < 1e29 && distance(q.xyz, at) > q.w + float(size)) continue;
        for (uint e = k * 16u; e < k * 16u + 16u; e++) {
            uint info = HERE.prims[e].info;
            if (info == 0u) break;
            if ((info & 2u) != 0u) continue;
            vec3 m = HERE.prims[e].n, l = HERE.prims[e].along, r = at, turn = off;
            float curve = HERE.prims[e].curve, per = HERE.prims[e].per, here = HERE.prims[e].a, h = dot(m + r * curve, l) * per;
            if (h >= 1.0) { here = HERE.prims[e].b; m -= l; }
            else if (h > 0.0) { here = HERE.prims[e].side; m -= l * dot(m, l) * per; r -= l * dot(r, l) * per; turn -= l * dot(off, l) * per; }
            bool carve = (info & 4u) != 0u;
            vec3 x = m + r * curve;
            float change = dot(m, r) + dot(r, r) * curve * 0.5, fits = dot(x, n) / max(length(x), 0.001) * (carve ? -1.0 : 1.0);
            if (abs(here + (carve ? -change : change)) * curve < 0.25 + float(size) * curve && fits > score) { score = fits; best = turn * (carve ? -curve : curve); }
        }
    }
    return best;
}
// The direction of the stone in one pixel. A node knows only the waves that are long for it (64 of its cells and more, no craters); here come the shorter ones. What is
// hardly larger than a pixel fades away: half a stone in one pixel would only be a speck that flickers.
// at: from the eye, in units of window w. finest: how wide two pixels are there.
uint fine_look(int w, vec3 at, uint look, int shift, float finest) {
    if (is_sun(look)) return look;
    uvec3 eye = HERE.windows[w].eye, p = go_from(eye, at + HERE.windows[w].part);
    vec3 lean = vec3(0.0), n = direction(look);
    finest *= inversesqrt(clamp(-dot(n, at) / length(at), 0.1, 1.0));            // seen from the side, a pixel covers more of the ground
    for (int i = shift + 9; i > shift - 6; i--) {
        int j = HERE.scale.y - 16 * w - i;
        if (exp2(float(i)) < finest || i < 0) break;
        if (j < 0 || i == shift + 6 || i == shift + 8) continue;
        uvec3 cell; vec3 f; float even;
        in_grid(j, i, eye, p, at, cell, f);
        float size = exp2(float(i)) / finest;                                    // a wave is half hills, half valleys. A crater or a boulder takes a third of its cell
        lean += wave_in(cell, f, j, even).xyz * clamp((LONGEST - j & 1) == 0 ? size * 0.5 - 0.5 : size * 0.25 - 0.75, 0.0, 1.0);
    }
    n = normalize(n * 1.1 + bend(w, at, p, n, shift) - lean);
    // At an edge a ray may touch a cell whose stone faces away from the eye. Nobody can see that side, and it made black dots there. So it is seen exactly from the side.
    vec3 d = normalize(at);
    float away = dot(n, d) + 0.03;
    if (away > 0.0) n = normalize(n - d * away);
    return pack_look(n, look >> 20 & 31u);
}
// A ray of light from a point: a little off the stone, so that it does not meet the cell it starts from. It may stop at cells of 4 pixels, and far away at larger ones.
Found from_stone(int w, vec3 at, vec3 n, vec3 way, float pixel, float wide, bool marks) {
    vec3 v = at + n * (11.0 * pixel + 3.0) + HERE.windows[w].part;
    uvec3 eye = HERE.windows[w].eye, o = go_from(eye, v);
    return walk(w, o, vec3(0.5), way, 0.0, 4.0 * pixel, wide, marks);
}
