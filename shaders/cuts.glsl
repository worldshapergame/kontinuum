// The strokes of the hand: pieces of carved or added stone, each a line with a round end (docs/01-WORLD.md). Their order counts: what is added last fills what was carved before.
// native/world.cpp writes them. How far outside of a piece a place is, is asked in three ways: far from it, from its middle; close to the surface of a large one, from that surface.
struct Cut { vec4 a; vec3 b; int how; };                  // from, radius; to. how: 1: add. 2, 4: where the eye is when the surface is far: inside, outside. 14 digits: the longest wave
                                                          // on it. 14 digits: all lengths times 2^this
struct Near { vec4 n, axis; float round; int off_2, round_2, id; };                    // the way out, how far outside the eye is; along the piece, 1: beside its middle; how it curves
layout(std430, binding = 14) readonly buffer Cuts { Cut cuts[]; };                      // pieces, then one ball for each 64 of them
layout(std430, binding = 15) readonly buffer Nears { Near nears[]; };                   // 32 for each of 64 eyes
#define BLOCK 64

float cut_scale(int how) { return float((how >> 17 & 16383) - 8192) + CUBE(in_f).cuts.w; }     // logarithm
int first_cut() { return CUBE(in_f).more.x; }

// Is the ball of radius `wide` around x near a piece, or near a block of them?
bool cut_near(int i, vec3 x, float wide) {
    Cut g = cuts[i];
    float e = cut_scale(g.how);
    if (e > 90.0) return true;                            // so large that it may be everywhere
    float s = exp2(e);
    vec3 v = x - CUBE(in_f).cuts.xyz - g.a.xyz * s, b = (g.b - g.a.xyz) * s;
    v -= b * clamp(dot(v, b) / max(dot(b, b), 1e-30), 0.0, 1.0);
    return length(v) < g.a.w * s * 1.04 + wide;
}

// How far outside of a piece the place x (from the eye) is, without its waves up to `top` that are shorter than wave `far`: whoever asks takes those off. n: the way out.
float cut_off(int i, vec3 x, int far, out vec3 n, out int top) {
    Cut g = cuts[first_cut() + i];
    float e = cut_scale(g.how), way = length(x);
    top = min((g.how >> 3 & 16383) - 8192 - cube_unit, longest());
    float size = e + log2(g.a.w);
    if (log2(max(way, 1.0)) < size - 10.0) {              // close to the surface of something large
        Near q;
        int k = pc.now * 32, end = k + CUBE(in_f).other.w;
        for (; k < end; k++) { q = nears[k]; if (q.id == i) break; }
        n = vec3(0.0, 0.0, 1.0);
        top = -1;
        if (k == end) return (g.how & 2) != 0 ? -SKY : SKY;
        top = min((g.how >> 3 & 16383) - 8192 - cube_unit, longest());
        float round = q.round * exp2(float(q.round_2 + 16 * in_f)), out_n = dot(q.n.xyz, x), along_it = q.axis.w * dot(q.axis.xyz, x);
        vec3 beside = x - q.n.xyz * out_n - q.axis.xyz * along_it;
        n = normalize(q.n.xyz + beside * round);
        float off = q.n.w * exp2(float(q.off_2 - 16 * in_f)) + out_n + 0.5 * round * dot(beside, beside);
        off += CUBE(in_f).sizes[clamp(min(far, top + 1), 0, 45)].z;                       // the waves of the eye that whoever asks takes off at x
        if (top + 1 > far) {
            int f = in_f, r = top + 1;
            while (r > 45 && f < CUBE(0).more.z) { r -= 16; f++; }
            vec3 lean = CUBE(in_f).rows[far].xyz - (f < CUBE(0).more.z ? CUBE(f).rows[r].xyz : vec3(0.0));
            off -= dot(lean, x); n = normalize(n - lean);
        }
        return off;
    }
    float s = exp2(e);
    vec3 v = x - CUBE(in_f).cuts.xyz - g.a.xyz * s, b = (g.b - g.a.xyz) * s;
    v -= b * clamp(dot(v, b) / max(dot(b, b), 1e-30), 0.0, 1.0);
    float l = length(v), off = l - g.a.w * s;
    n = l > 0.0 ? v / l : vec3(0.0, 0.0, 1.0);
    if (top + 1 > far) {
        int r = min(top + 1, 45);
        vec3 lean = CUBE(in_f).rows[far].xyz - CUBE(in_f).rows[r].xyz;
        off -= CUBE(in_f).sizes[r].z - CUBE(in_f).sizes[far].z + dot(lean, x);
        n = normalize(n - lean);
    }
    return off;
}

// Everything together: `d` is how far outside of the stone, before this piece. off: how far outside of the piece.
bool cut_changes(int i, inout float d, float off) {
    bool add = (cuts[first_cut() + i].how & 1) != 0;
    if (add ? off < d : -off > d) { d = add ? off : -off; return true; }
    return false;
}

#ifndef PLAIN_RELIEF
#define MOST_CUTS 12
// Like on_ground, where strokes went through the stone.
uint on_cuts(vec3 d, inout float t, float from, float to, float way, float two_pixels, int tries, out float off) {
    vec4 up = CUBE(in_f).up;
    uvec3 eye = CUBE(in_f).eye.xyz, p;
    vec3 first = d * t, whole = floor(first), n;
    int some[MOST_CUTS], many = 0, all = CUBE(in_f).more.y;
    float wide = way * 0.5 + 2.0 * two_pixels * t, thin = 0.25 * two_pixels * t;
    for (int b = 0; b * BLOCK < all; b++) {
        if (!cut_near(first_cut() + CUBE(in_f).other.x + b, first, wide)) continue;
        for (int i = b * BLOCK; i < min(all, (b + 1) * BLOCK); i++) if (cut_near(first_cut() + i, first, wide)) {
            Cut g = cuts[first_cut() + i];
            if (g.a.w * exp2(min(cut_scale(g.how), 100.0)) < thin) continue;
            some[many % MOST_CUTS] = i; many++;                                          // when there are too many, the last ones count
        }
    }
    int begin = max(many - MOST_CUTS, 0), far = first_far(to);
    vec4 row = CUBE(in_f).rows[far];
    for (int go = 0; go < tries; go++) {
        vec3 at = d * t;
        whole = floor(at);
        p = eye + uvec3(ivec3(whole));
        float size = log2(max(two_pixels * t, 1.0));
        int least = clamp(int(ceil(size)), 1, 40);
        vec4 waves[24];                                                                 // [k - least]: waves up to k together
        vec4 sum = vec4(0.0);
        for (int k = least; k < min(far, least + 24); k++) { sum += wave(p, at - whole, k) * (k == least ? clamp(float(least) - size, 0.0, 1.0) : 1.0); waves[k - least] = sum; }
        n = normalize(up.xyz + at * up.w) - row.xyz - sum.xyz;
        off = rise(at, up) + row.w - dot(row.xyz, at) - sum.w;
        for (int j = begin; j < many; j++) {
            int i = some[j % MOST_CUTS], top;
            vec3 m;
            float o = cut_off(i, at, far, m, top);
            int k = min(top, min(far, least + 24) - 1);
            if (k >= least) { o -= waves[k - least].w; m -= waves[k - least].xyz; }
            if (cut_changes(i, off, o)) n = (cuts[first_cut() + i].how & 1) != 0 ? m : -m;
        }
        if (go < tries - 1) t = clamp(t + off / clamp(-dot(n, d), 0.25, 1.0), from, to);
        else off /= two_pixels * t;
    }
    return pack_look(normalize(n), shade_at(p, two_pixels * t));
}
// Is any piece so near to this place?
bool touches_cuts(vec3 x, float wide) {
    int all = CUBE(in_f).more.y;
    for (int b = 0; b * BLOCK < all; b++) {
        if (!cut_near(first_cut() + CUBE(in_f).other.x + b, x, wide)) continue;
        for (int i = b * BLOCK; i < min(all, (b + 1) * BLOCK); i++) if (cut_near(first_cut() + i, x, wide)) return true;
    }
    return false;
}
#ifdef GOES_WALKING
// What a ray found, but the true ground there and its look.
uint true_look(inout Found f, vec3 d, float two_pixels) {
    go_into(f.cube);
    float cell = float(1u << f.shift), off;
    if (cell < 4.0 * two_pixels * f.t) {
        if ((f.look & CUT) != 0u) return on_cuts(d, f.t, f.t - 2.0 * cell, f.t + 24.0 * cell, 4.0 * cell, two_pixels, RAY_TRIES + 1, off);
        return on_ground(d, f.t, f.t - 2.0 * cell, f.t + 24.0 * cell, 24.0 * cell, two_pixels, RAY_TRIES, off);
    }
    return fine_look(CUBE(f.cube).eye.xyz + uvec3(ivec3(floor(d * f.t))), d * f.t, f.look, f.shift, two_pixels * f.t);      // still very coarse: the true ground is too far away to be found from here
}
#endif
#endif
// How far a ray from the eye goes before it can meet one of the strokes that this picture sees for the first time: a logarithm.
float before_fresh_cuts(vec3 d, float slack) {
    float deep = 1200.0;
    int f = CUBE(0).more.z - 1;
    go_into(0);
    for (int j = CUBE(0).other.y; j < CUBE(0).other.z; j++) {
        Cut g = cuts[first_cut() + j];
        float e = cut_scale(g.how);
        if (e > 90.0) return 0.0;
        float s = exp2(e);
        vec3 v = CUBE(0).cuts.xyz + g.a.xyz * s, b = (g.b - g.a.xyz) * s;
        v += b * clamp(-dot(v, b) / max(dot(b, b), 1e-30), 0.0, 1.0);           // its nearest point
        deep = min(deep, log2(max((length(v) - g.a.w * s * 1.04) * (0.99 - slack), 1.0)));
    }
    return deep;
}
