// The stone up close, without waiting for it. The tree only has to be there roughly: cells of some pixels, or much larger ones where nobody has been yet. A ray that meets such a
// cell asks the rule itself where the surface is in there. So the picture is right from the first moment, wherever one goes: nothing has to load, and nothing stands up like a box.
// Long waves are nearly straight across a cell: they are worked out once, where the ray comes in. Only the few that are shorter are asked again at each step of the way.
// Needs walk.glsl and relief.glsl.
struct Near { int w, shift, e; vec3 at; vec4 sum; vec4 table, bend_a, bend_b; };    // at: where the ray came in, seen from the eye; sum: slope and height of the long waves there

Near near_of(int w, vec3 r, int shift) {
    Near n;
    n.w = w; n.shift = shift; n.e = HERE.eyes[w].w; n.at = r;
    int K = clamp(int(ceil(log2(max(length(r) + 2.0 * exp2(float(shift)), 1.0)))) + 10, FIRST_LONG, FIRST_LONG + TABLE - 1), row = (K - FIRST_LONG) * 3;
    n.table = HERE.windows[w].waves[row]; n.bend_a = HERE.windows[w].waves[row + 1]; n.bend_b = HERE.windows[w].waves[row + 2];
    n.sum = vec4(0.0);
    Long p = long_of(w, uvec3(HERE.eyes[w].xyz) + uvec3(ivec3(floor(r))));
    for (int k = min(K - 1, int(HERE.windows[w].body.z)); k >= shift + 4; k--) n.sum += wave(p, k, n.e, uint(HERE.salt.x));
    return n;
}
float soft_wave(Long p, int k, int e, uint salt) {                             // only the height of a wave
    uvec3 c = cube_of(p, k);
    vec3 f = inside_cube(p, k), u = f * f * (3.0 - 2.0 * f);
    uint o = uint(k + e) + salt;
    vec4 v = mix(vec4(chance(c, o), chance(c + uvec3(1, 0, 0), o), chance(c + uvec3(0, 1, 0), o), chance(c + uvec3(1, 1, 0), o)),
                 vec4(chance(c + uvec3(0, 0, 1), o), chance(c + uvec3(1, 0, 1), o), chance(c + uvec3(0, 1, 1), o), chance(c + uvec3(1, 1, 1), o)), u.z);
    vec2 w = mix(v.xz, v.yw, u.x);
    return mix(w.x, w.y, u.y) * height_of(k, e);
}
// How high r is above the surface, in steps of the window. least: shorter waves do not matter here.
float high_at(Near n, vec3 r, int least) {
    vec4 up = HERE.windows[n.w].up;
    float high = n.table.w + (2.0 * dot(up.xyz, r) + dot(r, r) * up.w) / (length(up.xyz + r * up.w) + 1.0);
    float waves = dot(n.table.xyz, r) + 0.5 * dot(n.bend_a.xyz * r, r) + n.bend_a.w * r.x * r.y + n.bend_b.x * r.x * r.z + n.bend_b.y * r.y * r.z + n.sum.w + dot(n.sum.xyz, r - n.at);
    Long p = long_of(n.w, uvec3(HERE.eyes[n.w].xyz) + uvec3(ivec3(floor(r))));
    for (int k = min(n.shift + 3, int(HERE.windows[n.w].body.z)); k >= least; k--) waves += soft_wave(p, k, n.e, uint(HERE.salt.x));
    return high - waves;
}

#ifndef ROAM
// Stage 0 only knows this much of it: a ray stops at the front of a cell, and that is up to a cell and a half above the ground. Seen flat, the ground itself is many pixels farther.
// As long as the eye only turns, nobody sees that. When it walks, a point at the wrong distance slides over the ground, and up to 0.1.6 this tore the grain of the stone into soft
// spots. So from the place `t` along the ray d, the ray goes on to the ground itself, but at most to `from` or `to`. So the point and its look are the same however large the cell
// was. Gives back the look; t is made right; `off`: how high that is above the ground still, in sizes of two pixels. `way`: how far it may have to go.
#define RAY_TRIES 4
#define FILL_TRIES 2
uint on_ground(int w, vec3 d, inout float t, float from, float to, float way, float two_pixels, int tries, out float off) {
    Near n = near_of(w, floor(d * t), clamp(int(ceil(log2(4.0 * way))) - 4, 0, 27));
    vec4 up = HERE.windows[w].up;
    vec3 lean;
    int least;
    Long at;
    for (int i = 0; i < tries; i++) {
        vec3 r = d * t, whole = floor(r), more = r - whole;
        at = long_of(w, uvec3(HERE.eyes[w].xyz) + uvec3(ivec3(whole)));
        least = clamp(int(ceil(log2(max(two_pixels * t, 1.0)))), 1, 24);
        vec4 sum = vec4(0.0);
        for (int k = min(n.shift + 3, int(HERE.windows[w].body.z)); k >= least; k--) sum += wave(at, k, n.e, uint(HERE.salt.x));
        lean = up.xyz + r * up.w - n.table.xyz - n.sum.xyz - sum.xyz - vec3(n.bend_a.x * r.x + n.bend_a.w * r.y + n.bend_b.x * r.z, n.bend_a.w * r.x + n.bend_a.y * r.y + n.bend_b.y * r.z, n.bend_b.x * r.x + n.bend_b.y * r.y + n.bend_a.z * r.z);
        off = n.table.w + (2.0 * dot(up.xyz, r) + dot(r, r) * up.w) / (length(up.xyz + r * up.w) + 1.0) - sum.w - dot(sum.xyz, more)
            - (dot(n.table.xyz, r) + 0.5 * dot(n.bend_a.xyz * r, r) + n.bend_a.w * r.x * r.y + n.bend_b.x * r.x * r.z + n.bend_b.y * r.y * r.z + n.sum.w + dot(n.sum.xyz, r - n.at));
        if (i < tries - 1) t = clamp(t + off / max(-dot(lean, d), 0.05), from, to);
        else off /= two_pixels * t;
    }
    return pack_look(unit_of(lean), uint(chance(cube_of(at, least + 1), 77u) * 3.45 + 3.5));
}
#else
// The same as fine_look, but from the rule alone.
uint look_closer(Near n, vec3 r, float wide) {
    int least = clamp(int(ceil(log2(max(wide, 1.0)))), 1, 28);
    vec4 up = HERE.windows[n.w].up;
    vec3 lean = n.table.xyz + n.sum.xyz + vec3(n.bend_a.x * r.x + n.bend_a.w * r.y + n.bend_b.x * r.z, n.bend_a.w * r.x + n.bend_a.y * r.y + n.bend_b.y * r.z, n.bend_b.x * r.x + n.bend_b.y * r.y + n.bend_a.z * r.z);
    Long at = long_of(n.w, uvec3(HERE.eyes[n.w].xyz) + uvec3(ivec3(floor(r))));
    Grain g = Grain(0.0, 0.0);
    for (int k = min(max(n.shift + 3, least + 6), int(HERE.windows[n.w].body.z)); k >= least; k--) {
        vec4 one = wave(at, k, n.e, uint(HERE.salt.x));
        if (k <= n.shift + 3) lean += one.xyz;
        grain(g, k, n.e, wide, one.w);
    }
    return pack_look(unit_of(unit_of(up.xyz + r * up.w) - lean), HERE.salt.z == 1 ? SHADE_SUN : grain_of(g, 0.5 * chance(cube_of(at, max(least - 1, 0)), 77u) + 0.5));
}

uint asked_waves = 0u, asked_too_often = 0u;                                    // for TELL
bool asked_rule = false; Near asked_near;                                       // was it the rule that said where the stone is? What it knew then
// Like `walk`. from: where the ray begins, seen from the eye, in steps of window w. A pixel is size0 + size1 * t wide.
// most: so many steps with the rule. A ray that needs more skims over the ground. Then it counts as met when it is nearer than two pixels, and else as passed, but `missing` says that this is not sure.
Found walk_closer(int w, vec3 from, vec3 d, float t, float size0, float size1, int last, int most) {
    Found f = NOTHING;
    Near n;
    n.w = -1;
    float falls_by = 1.0;                                                       // so fast the ray comes nearer to the ground, by the long waves
    int steps = 0, reads = 0, w0 = w, left = most;
    d = mix(d, vec3(1e-9), lessThan(abs(d), vec3(1e-9)));
    for (;;) {
        float s = exp2(-16.0 * float(w - w0));
        vec3 begin = from * s;
        uvec3 eye = uvec3(HERE.eyes[w].xyz) + uvec3(ivec3(floor(begin)));
        f = walk(w, eye, d, t, size0 * s, size1, last);
        steps += f.steps; reads += f.reads;
        f.steps = steps; f.reads = reads;
        if (f.t > 1e29) return f;
        if (f.w != w) { w = f.w; s = exp2(-16.0 * float(w - w0)); begin = from * s; eye = uvec3(HERE.eyes[w].xyz) + uvec3(ivec3(floor(begin))); }
        float c = exp2(float(f.shift)), size = size0 * s + size1 * f.t;
        if (c <= 1.01 * size || (f.look >> 22 & 7u) != (HERE.salt.z == 1 ? SHADE_SUN : 0u)) return f;       // small enough, or the hand was here: then only the tree knows
        // Where does the ray leave this cell?
        uint low = (1u << f.shift) - 1u;
        uvec3 p = eye + uvec3(ivec3(floor(d * (f.t + 0.01 * size)))), a = p & ~uvec3(low), b = p | uvec3(low);
        vec3 wall = mix(vec3(eye - a), vec3(b - eye) + 1.0, greaterThan(d, vec3(0.0))) * abs(1.0 / d);
        float out_there = max(min(wall.x, min(wall.y, wall.z)), f.t + 0.05 * size);
        float high = min(0.5 * c, 0.25 * length(begin + d * f.t) + abs(HERE.windows[w].waves[0].w));     // a guess, for the first look. Too large a one would cost digits
        // It goes on from here with the rule alone, as far as the ground is away. Where no cell so large can touch the ground, the tree is quicker again.
        for (t = f.t; ; left--) {
            size = size0 * s + size1 * t;
            vec3 r = begin + d * t;
            if (n.w != w || distance(r, n.at) > 1.5 * exp2(float(n.shift))) {
                n = near_of(w, r, clamp(int(ceil(log2(max(3.0 * high, 4.0 * size)))), 0, 27));
                falls_by = max(dot(n.table.xyz + n.sum.xyz - HERE.windows[w].up.xyz, d), 0.0);
#ifdef TELL
                asked_waves += uint(max(min(int(ceil(log2(max(length(r), 1.0)))) + 9, int(HERE.windows[w].body.z)) - n.shift - 3, 0));
#endif
            }
            int least = max(int(floor(log2(size))) + 2, 1);
            high = high_at(n, r, least);
#ifdef TELL
            asked_waves += uint(max(n.shift + 4 - least, 0));
#endif
            if (left <= 0 && high > 2.0 * size) {
#ifdef TELL
                asked_too_often++;
#endif
                return Found(SKY, w, 0u, true, steps, reads, 0);
            }
            if (high < 0.6 * size || left <= 0) {
                asked_near = n; asked_rule = true;
#ifdef TELL
                if (left <= 0) asked_too_often++;
#endif
                f.t = t; f.missing = false;
                return f;
            }
            t += max(high / (falls_by + 0.45), 0.4 * size);                      // the shorter waves may be steeper by so much
            if (t > 2.0e9 || t > out_there && high > 1.2 * c) break;
        }
        t = max(t, out_there + 0.02 * size);
        if (t > 2.0e9) {                                                       // the next window
            if (w >= last) return Found(SKY, w, 0u, false, steps, reads, 0);
            w++; t *= 1.0 / 65536.0;
        }
    }
}
#endif
