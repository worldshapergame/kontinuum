// A ray walks through the tree. It stops at the first full cell that is not larger than a pixel there.
// Places are whole numbers, so nothing shakes; only distances from the eye are fractions.
#include "common.glsl"
#define WALKS

// t: how far, in units of window w. missing: there will be finer detail soon. shift: the full cell is 2^shift wide in that window. marks: of its node (N_*)
struct Found { float t; uint look; bool missing; int steps, reads, shift, w; uint marks, node; };
#define NOTHING Found(SKY, 0u, false, 0, 0, 0, 0, 0u, 0u)

#ifdef ASKS
void ask(uint node, uint is, uint then, uvec3 p, int w, int size, bool urgent, uint marks) {      // this detail is missing: put it on the list, once. The node is 2^size units of window w wide
    if (nodes[node].z != is || atomicCompSwap(nodes[node].z, is, then) != is) return;
    uint i = urgent ? atomicAdd(control.asked, 1u) : atomicAdd(control.late, 1u);
    if (i < WISH_PART) wish[urgent ? i : WISH_PART + i] = uvec4(p.x & ~3u | ((marks & N_STROKES) != 0u ? 1u : 0u), p.yz, pack_node(node, w, size));
    else { nodes[node].z = is; atomicAdd(control.asked_lost, 1u); }
}
#define SEEN_NOW(node, n) if ((n.w >> 25) != EPOCH) nodes[node].w = n.w & N_KEEP | EPOCH << 25;       // so that sweep.comp does not forget it
#else
#define SEEN_NOW(node, n)
#endif

// Which child of a node belongs to cell (word, bit)?
uint child(uvec4 n, bool high, uint bit) {
    uint below = (1u << bit) - 1u;
    return n.z + (high ? uint(bitCount(n.x) + bitCount(n.y & below)) : uint(bitCount(n.x & below)));
}

// Where a ray begins: `off` units of window v from the eye. Here: the same place in window w.
struct Origin { uvec3 at; vec3 under, over; };
Origin origin_in(int v, ivec3 off, int w) {
    if (v == 0 && off == ivec3(0)) return Origin(FR.window[w].eye.xyz, FR.window[w].under.xyz, FR.window[w].over.xyz);
    Origin o = Origin(FR.window[v].eye.xyz + uvec3(off), vec3(0.0), vec3(1.0));
    for (int i = v; i < w; i++) {
        uvec3 rest = o.at & 0xffffu;
        o.under = (vec3(rest) + o.under) / 65536.0;
        o.over = (vec3(0xffffu - rest) + o.over) / 65536.0;
        off = off + ivec3(FR.window[i].eye.xyz & 0xffffu) >> 16;
        o.at = FR.window[i + 1].eye.xyz + uvec3(off);
    }
    return o;
}
// The level of the node that holds the two places (counted from the origin in window w).
int common_level(int v, ivec3 off, int w, ivec3 a, ivec3 b) {
    for (; w < 15; w++) {
        uvec3 at = origin_in(v, off, w).at, other = at + uvec3(a) ^ at + uvec3(b);
        int h = findMSB(other.x | other.y | other.z);
        if (h < 31) return w * 16 + (h & ~1);                                   // below 0: the same place
        ivec3 rest = ivec3(at & 0xffffu);
        a = a + rest >> 16; b = b + rest >> 16;
    }
    return 16 * w + 14;
}
// The node that holds both the eye of the camera and the place `off` units of window w from it. Everything above it needs no reading.
int common_with(int w, ivec3 off) { return max(common_level(0, ivec3(0), w, ivec3(0), off), int(control.path_low)); }

// The ray begins `off` units of window v from the eye and goes along d. It walks from t on, in window w. A cell is small enough when it is <= size0 + size1 * t.
// known: it begins in the node around the eye of the camera whose cells have this level. end: where to stop, as a logarithm in units of window 0.
// GOES_ON: where detail is missing, the ray asks for it and then goes on, a few cells further. Behind a coarse hill stands the next coarse one, and else they
// would be asked for one after the other. For rays that only look ahead.
Found walk(int v, ivec3 off, int w, vec3 d, float t, float size0, float size1, int known, float end_log) {
#ifdef GOES_ON
    Found first = NOTHING;
    bool early = (pc.flags & 64) != 0;                                          // a new place, before anyone sees it: ask for more along the ray at once
    int more = early ? 16 : 6;
    float most = SKY;
#define STOP(what) { if (!first.missing) { first = what; most = t + (early ? 64.0 : 8.0) * float(low); } if (--more == 0 || t > most) { first.steps = steps; first.reads = reads; return first; } }
#else
#define STOP(what) return what;
#endif
    uint above[32];                                                             // the way down from `known`, round and round
    int lowest = 1000;
    d = mix(d, vec3(1e-9), lessThan(abs(d), vec3(1e-9)));
    vec3 inv = abs(1.0 / d);
    bvec3 plus = greaterThan(d, vec3(0.0));
    Origin o = origin_in(v, off, w);
    vec3 rest = mix(o.under, o.over, plus);
    float end = in_window(end_log, w);
    uvec3 p = o.at + uvec3(ivec3(floor(d * t + o.under)));
    int shift = known - 16 * w, want = shift > 28 ? w + 1 : w;                   // want: the window to change to
    uint node = control.path[known >> 1];
    uvec4 n = nodes[node];
    int steps = 0, reads = 1;
    bool away = false;
    for (int guard = 0; guard < 2048; guard++) {
        if (want != w) {                                                        // rare: the ray is too far away for this window, or so near that the finer one is needed
            ivec3 at = ivec3(p - o.at);
            if (want > w) {
                at = at + ivec3(o.at & 0xffffu) >> 16;
                o = origin_in(v, off, want);
                t /= 65536.0; size0 /= 65536.0; shift -= 16;
            } else {
                o = origin_in(v, off, want);
                t *= 65536.0; size0 *= 65536.0; shift += 16;
                ivec3 low_end = (at << 16) - ivec3(o.at & 0xffffu);
                at = clamp(ivec3(floor(d * t + o.under)), low_end, low_end + 0xffff);
            }
            p = o.at + uvec3(at);
            w = want;
            rest = mix(o.under, o.over, plus);
            end = in_window(end_log, w);
            if (shift > 28) { want = w + 1; continue; }
        }
        uvec3 c = p >> shift & 3u;
        bool high = c.z > 1u;
        uint word = high ? n.y : n.x, bit = c.x | c.y << 2 | (c.z & 1u) << 4;
        uint low = (1u << shift) - 1u;                                          // the bits inside this cell
        if ((word >> bit & 1u) != 0u) {
            bool enough = float(low) < size0 + size1 * t;
#ifdef GOES_ON
            if (enough && first.missing) { first.steps = steps; first.reads = reads; return first; }
#endif
            if (enough) return Found(t, n.w & N_LOOK, false, steps, reads, shift, w, n.w, node);
            bool passed = false;
            if (n.z < FIRST_CHILD) {
#ifdef ASKS
                if (n.z == LAST) ask(node, LAST, SPLIT, p, w, shift + 2, float(low) > 8.0 * (size0 + size1 * t), n.w);
#endif
                STOP(Found(t, n.w & N_LOOK, true, steps, reads, shift, w, n.w, node))
                passed = true;
            }
            if (!passed) {
            uint next = child(n, high, bit);
            uvec4 m = nodes[next];
            reads++;
            if (m.z < LAST) {
#ifdef ASKS
                ask(next, NEW, ASKED, p, w, shift, float(low) > 8.0 * (size0 + size1 * t), n.w);
#endif
                STOP(Found(t, n.w & N_LOOK, true, steps, reads, shift, w, n.w, node))
                passed = true;
            }
            if (!passed) {
            above[16 * w + shift >> 1 & 31] = node;
            lowest = min(lowest, 16 * w + shift);
            SEEN_NOW(next, m)
            node = next; n = m; shift -= 2;
            if (shift < 14 && w > v && t < 8192.0) want = w - 1;
            continue;
            }
            }
        }
        // Empty. The larger the empty cell around us, the longer the step.
        if ((n.x | n.y) == 0u) low = (4u << shift) - 1u;
        else if ((word >> ((c.x & 2u) | (c.y & 2u) << 2) & 0x00330033u) == 0u) low = (2u << shift) - 1u;
        ivec3 from = ivec3((p & ~uvec3(low)) - o.at), to = ivec3((p | uvec3(low)) - o.at);
        vec3 wall = (mix(vec3(-from), vec3(to), plus) + rest) * inv;
        float then = min(wall.x, min(wall.y, wall.z));
        if (then > end) { away = true; break; }
        if (then > 1.0e9) { if (shift < 16) break; want = w + 1; continue; }     // these numbers would become too large: on in the next window
        t = then;
        ivec3 q = clamp(ivec3(floor(d * t + o.under)), from, to);
        bvec3 through = lessThanEqual(wall, vec3(t));
        q = mix(q, mix(from - 1, to + 1, plus), through);
        steps++;
        uvec3 now = o.at + uvec3(q), other = p ^ now;
        int h = findMSB(other.x | other.y | other.z);
        if (h >= shift + 2) {                                                   // out of this node: up to the one that holds both places
            int level = h < 31 ? 16 * w + (h & ~1) : common_level(v, off, w, ivec3(p - o.at), q);
            if (level >= known) { known = level; node = control.path[level >> 1]; }
            else if (level - lowest >= 64) { level = known; node = control.path[level >> 1]; }       // `above` has forgotten it: down again from the top
            else node = above[level >> 1 & 31];
            shift = level - 16 * w;
            if (shift > 28) want = w + 1;
            n = nodes[node];
            reads++;
        }
        p = now;
    }
#ifdef GOES_ON
    if (first.missing) { first.steps = steps; first.reads = reads; return first; }
#endif
    // A ray that skims over ridge after ridge and still has not left after so many steps sees stone. Up to 0.1.3 it saw the sky: thin black slits below the horizon.
    if (!away) return Found(t, n.w & N_LOOK, false, steps, reads, shift, w, n.w, node);
    return Found(SKY, 0u, false, steps, reads, 0, 0, 0u, 0u);
}

// Where a ray enters and leaves a ball: in its radii. ball: direction from its middle to the eye and how far that is; wide: its radius with everything on it. x > y: not at all.
vec2 through_ball(vec4 ball, float wide, vec3 d) {
    vec3 beside = cross(ball.xyz, d);
    float b = dot(ball.xyz, d) * ball.w, c = (ball.w - wide) * (ball.w + wide), half2 = wide * wide - ball.w * ball.w * dot(beside, beside);
    if (half2 < 0.0 || c > 0.0 && b > 0.0) return vec2(1.0, -1.0);
    float last = sqrt(half2) - b;
    return vec2(c > 0.0 ? c / last : 0.0, last);
}
// A ray from the eye. from_log: up to there nobody is in the way. size: how large a cell may be, for each unit of distance.
// There is a planet and a sun, and between them nothing at all. A ray that meets neither of them does not walk.
Found look_out(vec3 d, float from_log, float size) {
    vec4 ball = FR.planet;
    Found far_dot = NOTHING;
    float first = 1e9, last = -1e9;
    for (int i = 0; i < 2; i++) {
        if (i == 1) { if (FR.light.w == 0.0) break; ball = FR.sun; }
        float bit = i == 0 ? FR.reach.z : FR.reach.w, wide = i == 0 ? FR.reach.x : FR.reach.y;
        if (ball.w * size > 0.7) {                                              // smaller than a pixel: a dot, as long as one wants to go away
            vec3 beside = cross(ball.xyz, d);
            if (dot(ball.xyz, d) < 0.0 && dot(beside, beside) < 0.5 * size * size) {
                float l = log2(ball.w) + bit;
                int w = window_for(l);
                if (far_dot.t > 1e29 || i == 1) far_dot = Found(in_window(l, w), pack_look(ball.xyz, 0u), false, 0, 0, 0, w, i == 1 ? N_SUN : 0u, 0u);
            }
            continue;
        }
        vec2 t = through_ball(ball, wide + 0.7 * size * ball.w, d);
        if (t.x > t.y) continue;
        first = min(first, t.x > 0.0 ? log2(t.x) + bit - 0.001 : -100.0); last = max(last, log2(t.y) + bit + 0.001);
    }
    from_log = max(from_log, first);
    if (first > 1e8 || from_log > last) return far_dot;
    int w = window_for(from_log);
    float t = in_window(from_log, w);
    Found f = walk(0, ivec3(0), w, d, t, 0.0, size, common_with(w, ivec3(floor(d * t))), last);
    if (f.t > 1e29) { far_dot.steps = f.steps; far_dot.reads = f.reads; return far_dot; }
    return f;
}
// How far it is, as a logarithm, from a place x units of window w beside the eye until the stone of the planet ends.
float planet_ends(int w, vec3 x, vec3 d) {
    vec3 from = FR.planet.xyz * FR.planet.w + x * exp2(clamp(16.0 * float(w) - FR.reach.z, -100.0, 100.0));
    float r = length(from);
    vec2 t = through_ball(vec4(from / r, r), max(FR.reach.x, r), d);
    return log2(max(t.y, 1e-6)) + FR.reach.z + 0.001;
}
