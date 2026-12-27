// Stage 1: the ground itself, asked along a ray. A ray stops at the front of a cell, and that is up to a cell and a half before the true ground. Seen flat, those are many
// pixels. While the eye only turns, nobody sees that. When it walks, a point at the wrong distance slides over the ground, and neighbours of different age slide differently:
// soft spots. Stage 0 had them until 0.1.8 (docs/11). So the ray goes on to where the rule says the ground is. That is the same place however large the cell was.
// Needs stone.glsl and rule.glsl.
#define RAY_TRIES 3
#define FILL_TRIES 2

// Is this the ground, or has the hand been near? What it made has waves of its own, and there the point stays at the front of its cell.
bool plain_ground(int w, vec3 at, float cell) {
    if (HERE.windows[w].base != 0u || HERE.scale.y - 16 * w < 1) return false;
    uint clusters = HERE.windows[w].count, from = HERE.windows[w].first;
    for (uint k = from; k < from + clusters; k++) {
        vec4 q = HERE.groups[k];
        if ((k - from & 7u) == 0u && q.w < 1e29 && distance(q.xyz, at) > q.w + 4.0 * cell) { k += 7u; continue; }      // none of the next eight sixteens
        q = HERE.clusters[k];
        if (q.w < 1e29 && distance(q.xyz, at) > q.w + 4.0 * cell) continue;
        for (uint e = k * 16u; e < k * 16u + 16u; e++) {
            uint info = HERE.prims[e].info;
            if (info == 0u) break;
            if ((info & 2u) != 0u) continue;                                    // the sun
            vec3 m = HERE.prims[e].n, l = HERE.prims[e].along, r = at;
            float curve = HERE.prims[e].curve, per = HERE.prims[e].per, here = HERE.prims[e].a, h = dot(m + r * curve, l) * per;
            if (h >= 1.0) { here = HERE.prims[e].b; m -= l; }
            else if (h > 0.0) { here = HERE.prims[e].side; m -= l * dot(m, l) * per; r -= l * dot(r, l) * per; }
            float change = dot(m, r) + dot(r, r) * curve * 0.5;
            if (abs(here + ((info & 4u) != 0u ? -change : change)) * curve < 0.25 + 4.0 * cell * curve) return false;
        }
    }
    return true;
}
// The waves from 2^top units down to 2^low, at a place seen from the eye. xyz: slope, w: height in units. What is hardly larger than a pixel fades away, as in look.glsl.
vec4 waves_of(int w, vec3 at, int top, int low, float finest) {
    uvec3 eye = HERE.windows[w].eye, p = go_from(eye, at + HERE.windows[w].part);
    vec4 sum = vec4(0.0);
    for (int i = top; i >= low; i--) {
        float length_of = exp2(float(i)), size = length_of / finest;
        if (size < 1.0) break;
        int j = HERE.scale.y - 16 * w - i;
        bool wave = (LONGEST - j & 1) == 0;
        float much = clamp(wave ? size * 0.5 - 0.5 : size * 0.25 - 0.75, 0.0, 1.0), even;
        if (much == 0.0) continue;
        uvec3 cell; vec3 f;
        in_grid(j, i, eye, p, at, cell, f);
        vec4 v = wave_in(cell, f, j, even);
        sum += vec4(v.xyz, v.w * length_of) * much;
    }
    return sum;
}
// From the place t on the ray d (length 1) to the ground, but not nearer than `from` or farther than `to`. way: how far that is, mostly; waves sixteen times as long are straight there and
// are asked only once. finest: how wide two pixels are on the ground. Is the ground there? Then t and the way out n are right, and off says how many pixels are left. If not, t stays, n is
// the way out there, and off says how high above the ground that is, in pixels.
bool on_ground(int w, vec3 d, inout float t, float from, float to, float way, float pixel, float finest, int tries, out vec3 n, out float off) {
    int longest = HERE.scale.y - 16 * w, top = min(int(ceil(log2(max(t, 1.0)))) + 10, longest), some = clamp(int(ceil(log2(way))) + 4, 1, top + 1), j = longest - top;
    float curve = HERE.windows[w].curve, was = t, rest = HERE.waves[j].rest * exp2(float(top));
    vec3 first = d * t, far_lean = HERE.waves[j].lean, n_was = vec3(0.0);
    float off_was = 0.0;
    vec4 long_ones = waves_of(w, first, top, some, finest);
    for (int k = 0;; k++) {
        vec3 at = d * t;
        if (k > 0 && distance(at, first) > 0.5 * way) { first = at; long_ones = waves_of(w, first, top, some, finest); }      // seen very flat, it went too far for that
        vec4 sum = waves_of(w, at, some - 1, 1, finest);
        vec3 x = HERE.ground.xyz + at * curve;
        float steep = length(x);
        float s = HERE.windows[w].ground + dot(HERE.ground.xyz - far_lean, at) + dot(at, at) * curve * 0.5 - (long_ones.w + dot(long_ones.xyz, at - first) + sum.w - rest);
        n = x / steep - far_lean - long_ones.xyz - sum.xyz;
        float slope = length(n);
        s *= 2.0 / ((1.0 + steep) * slope);
        n /= slope;
        off = s / pixel;
        if (k == 0) { n_was = n; off_was = off; }
        if (k == tries - 1) break;
        t = clamp(t + s / max(-dot(n, d), 0.05), from, to);
    }
    if (abs(off) < 1.0 && dot(n, d) < 0.0) return true;
    t = was; n = n_was; off = off_was;
    return false;
}
