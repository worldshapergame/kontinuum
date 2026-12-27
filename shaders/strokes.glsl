// Stone that a hand added or carved away. Each piece of a stroke is a line with a thickness, and its surface has the small waves of the stone.
// native/place.cpp keeps a table of all places in the tree where there are strokes (Entry in place.h), and tells for each picture how each piece lies as seen from the eye.
#define HANDS 12                        // so many pieces count at one place, at most. native/place.cpp sorts out the others (thin_out)
#define PIECES_AT ((uint(pc.now) & 3u) * 8192u)
struct Hands { int many; uint piece[HANDS]; uvec2 below; bool here; };          // below: which of the 64 cells hold strokes that are smaller than such a cell. here: the table knows this very place

uint entry_of(uvec3 c, uint level) {                                            // where its words begin; 0xffffffff: nowhere
    uint h = c.x * 0x8da6b343u ^ c.y * 0xd8163841u ^ c.z * 0xcb1ab31fu ^ level * 0x9e3779b9u;
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 13;
    uint found = 0xffffffffu;
    bool on = true;
    for (uint i = 0u; i < 32u; i++) if (on) {
        uint e = (h + i & uint(FR.more.z)) * 8u, l = strokes[e + 3u];
        if (l == level && strokes[e] == c.x && strokes[e + 1u] == c.y && strokes[e + 2u] == c.z) found = e;
        on = l != 0u && found == 0xffffffffu;
    }
    return found;
}
// The strokes near the place `off` units of window w beside the eye: those of the smallest place in the table around the node there, which is 2^size units wide.
Hands hands_at(int w, ivec3 off, int size) {
    Hands h;
    h.many = 0; h.below = uvec2(0u); h.here = false;
    int start = FR.how.x + 16 * w + size >> 1;
    uint e = 0xffffffffu;
    for (int l = start; l <= 92 && e == 0xffffffffu; l++) {
        if ((FR.levels[l >> 5] >> uint(l & 31) & 1u) != 0u) {
            int level = 2 * l - FR.how.x;
            for (int up = 0; up < 6; up++) if (w < 15 && level - 16 * w > 24) { off = off + ivec3(FR.window[w].rule.xyz & 0xffffu) >> 16; w++; }
            e = entry_of(cell_of(spot(w, off, vec3(0.0)), level - 16 * w), uint(l + 1));
            if (e != 0xffffffffu && l == start) { h.below = uvec2(strokes[e + 6u], strokes[e + 7u]); h.here = true; }
        }
    }
    if (e != 0xffffffffu) {
        uint first = strokes[e + 4u], count = strokes[e + 5u], skip = count > uint(HANDS) ? count - uint(HANDS) : 0u;
        h.many = int(count - skip);
        first += skip + uint(FR.more.z + 1) * 8u;
        for (int i = 0; i < HANDS; i++) h.piece[i] = i < h.many ? PIECES_AT + strokes[first + uint(i)] : 0u;
    }
    return h;
}
// How far x is above the surface of a piece, and in which direction from it. The surface has the waves from below 2^rough units down to 2^first, those that are straight from the
// eye to x; the caller takes away the shorter ones. How high the eye is above such a surface has to be known better than 7 digits can tell when one stands close to a large
// stroke: the processor worked it out for those (FR.close).
float above_piece(uint i, int w, int rough, int first, vec3 x, out vec3 n) {
    vec4 axis = pieces[i].axis, more = pieces[i].more, eye = pieces[i].to_eye;
    float s = exp2(clamp(float(16 * w - pieces[i].how.z), -100.0, 100.0));
    vec3 y = x * s;
    y -= axis.xyz * clamp(dot(axis.xyz, y) + more.z, -more.x, axis.w - more.x);
    float high = eye.w / s, far = farther(eye.xyz, more.y, y, n) / s;
    if (rough > first) {
        int at = clamp(16 * w + first, 0, 191);
        vec4 a = FR.waves[clamp(16 * w + rough, 0, 191)], b = FR.waves[at];
        if (more.w > 0.5) high = FR.close[int(more.w) - 1][at >> 2][at & 3] * exp2(float(first));
        else high += b.w * exp2(float(first)) - a.w * exp2(float(min(rough, 100)));
        far -= dot(b.xyz - a.xyz, x);
        n -= b.xyz - a.xyz;
    }
    return high + far;
}
// The same as on_ground, where there are strokes. All waves are asked every time.
uint on_hands(Hands h, int w, vec3 d, inout float t, float from, float to, float two_pixels, int tries, out float off) {
    int far_ones = to_ask(w, 2.0 * t), least = 1;
    vec4 known = FR.waves[clamp(16 * w + far_ones, 0, 191)];
    known.w *= exp2(float(far_ones));
    vec3 n = vec3(0.0);
    float part;
    vec4 begin[HANDS];
    Spot s;
    for (int i = 0; i < tries; i++) {
        vec3 at = d * t, whole = floor(at);
        s = spot(w, ivec3(whole), at - whole);
        least = waves_from(two_pixels * t, part);
        vec4 sum = vec4(known.xyz, dot(known.xyz, at));
        int rough[HANDS];
        for (int j = 0; j < h.many; j++) {
            rough[j] = max(min(pieces[h.piece[j]].how.x - 16 * w, longest_in(w) + 1), least);
            begin[j] = rough[j] >= far_ones ? sum : vec4(0.0);
        }
        for (int k = far_ones - 1; k >= least; k--) {
            sum += wave(s, w, k) * (k == least ? part : 1.0);
            for (int j = 0; j < h.many; j++) if (rough[j] == k) begin[j] = sum;
        }
        off = farther(FR.planet.xyz, FR.window[w].bends.x, at, n) + known.w - sum.w;
        n -= sum.xyz;
        for (int j = 0; j < h.many; j++) {
            vec3 m;
            float g = above_piece(h.piece[j], w, rough[j], far_ones, at, m) - (sum.w - begin[j].w);
            m -= sum.xyz - begin[j].xyz;
            if (pieces[h.piece[j]].how.y == 2) { if (-g > off) { off = -g; n = -m; } }
            else if (g < off) { off = g; n = m; }
        }
        if (i < tries - 1) t = clamp(t + off / max(-dot(n, d), 0.15), from, to);
        else off /= two_pixels * t;
    }
    return pack_look(normalize(n), shade_of(s, least, part));
}
