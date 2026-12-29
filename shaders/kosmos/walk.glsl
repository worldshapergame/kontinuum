// Stage 1: a ray walks through the endless tree. The same steps as in ../walk.glsl, but a place is only the lowest 32 bits of a long number (places.glsl). When the ray has gone
// far, it changes to the next frame, whose units are 65536 times larger. So it reaches a galaxy from a grain with the same small numbers.
#include "../common.glsl"

struct Found { float t; uint look; bool missing; int steps, reads, shift, f; };  // t and the size of the cell, 2^shift, in units of frame f
#define MAX_LEVEL (EYE.levels * 2 - 2)
#define END 536870912.0         // 2^29 units: then the next frame
int spent = 0;                  // the work of this one ray so far: steps through the tree, waves of the ground, strokes
#ifndef SPENT_MOST              // a ray that gets here stops: the way up to `t` is free, and nobody knows what comes then. docs/18
#define SPENT_MOST 1000000
#endif
bool stopped_short = false;

#ifdef ASKS
void ask(uint node, uint is, uint then, uvec3 p, int f, int size, bool urgent) { // this detail is missing: put it on the list, once. The node is 2^size units of frame f wide
    if (nodes[node].z != is || atomicCompSwap(nodes[node].z, is, then) != is) return;
    uint i = urgent ? atomicAdd(control.asked, 1u) : atomicAdd(control.late, 1u);
    if (i < WISH_PART) {
        while (size > 22) { p = up(p, f); f++; size -= 16; }
        i = 2u * (urgent ? i : WISH_PART + i);
        wish[i] = uvec4(p, node); wish[i + 1u] = uvec4(uint(f), uint(size), is, 0u);
    } else { nodes[node].z = is; atomicAdd(control.asked_lost, 1u); }
}
#endif

uint child(uvec4 n, bool high, uint bit) {
    uint below = (1u << bit) - 1u;
    return n.z + (high ? uint(bitCount(n.x) + bitCount(n.y & below)) : uint(bitCount(n.x & below)));
}
uvec4 read_node(uint node) {
    uvec4 n = nodes[node];
#ifdef ASKS
    if (stale_stamp(n.w)) nodes[node].w = stamped(n.w);
#endif
    return n;
}

// start, f, d: the ray begins at this place of frame f. t: units of frame f that are known to be empty. A cell is small enough when it is <= size0 + size1 * t.
// top: a ray that leaves a node with cells of this level is out. last: in this frame it ends, and its t says so with 2e30.
Found walk(uvec3 start, int f, vec3 d, float t, float size0, float size1, int top, int last) {
#ifdef GOES_ON
    Found first = Found(SKY, 0u, false, 0, 0, 0, 0);
#ifndef AHEAD
#define AHEAD 6                 // so many missing cells it asks for, and so many cells it goes on behind the first one
#define AS_FAR 8.0
#endif
    int more = AHEAD;
    float most = SKY;
#define STOP(what) { if (!first.missing) { first = what; most = t + AS_FAR * width; } if (--more == 0 || t > most) { first.steps = steps; first.reads = reads; return first; } }
#else
#define STOP(what) return what;
#endif
    d = mix(d, vec3(1e-9), lessThan(abs(d), vec3(1e-9)));
    vec3 inv = abs(1.0 / d);
    bvec3 plus = greaterThan(d, vec3(0.0));
    int frames = EYE.frames, level = EYE.levels * 2 - 2;
    if (level < 0) return Found(SKY, 0u, false, 0, 0, 0, f);
    uvec3 p = start + uvec3(ivec3(floor(d * t)));
    int known = clamp(level_of(p, EYE.at[f].xyz, f), int(state.path_low), level);    // from here up, the nodes around the ray are those around the eye
    level = known;
    uint above[16];                                                             // the last nodes on the way down, each with a mark that says of which level it is
    for (int i = 0; i < 16; i++) above[i] = 0u;
    uint node = state.path[level >> 1];
    uvec4 n = read_node(node);
    int steps = 0, reads = 1;
    bool away = false;
    if (n.z < LAST) return Found(max(t, 1.0), 0u, true, 0, 1, 0, f);            // the tree is new: even its first node is still being made
    for (int guard = 0; guard < 3072 && spent < SPENT_MOST; guard++) {
        spent++;
        int shift = level - 16 * f, s = shift;
        uvec3 c = p;
        if (s > 28) { int g = f; for (int go = 0; go < FRAMES && s > 28; go++) { c = up(c, g); g++; s -= 16; } }
        c = c >> s & 3u;
        bool high = c.z > 1u;
        uint word = high ? n.y : n.x, bit = c.x | c.y << 2 | (c.z & 1u) << 4;
        uint low = shift > 31 ? 0xffffffffu : (1u << shift) - 1u;               // the bits inside this cell
        float width = shift > 31 ? 4294967296.0 : float(low);
        if ((word >> bit & 1u) != 0u) {
            float fine = size0 + size1 * t;
            bool enough = width < fine;
#ifdef GOES_ON
            if (enough && first.missing) { first.steps = steps; first.reads = reads; return first; }
#endif
            if (enough) return Found(t, n.w, false, steps, reads, shift, f);
            bool passed = false;
            if (n.z < FIRST_CHILD) {
#ifdef ASKS
                if (n.z == LAST) ask(node, LAST, SPLIT, p, f, shift + 2, width > 8.0 * fine);
#endif
                STOP(Found(t, n.w, true, steps, reads, shift, f))
                passed = true;
            }
            if (!passed) {
                uint next = child(n, high, bit);
                uvec4 m = read_node(next);
                reads++;
                if (m.z < LAST) {
#ifdef ASKS
                    ask(next, NEW, ASKED, p, f, shift, width > 8.0 * fine);
#endif
                    STOP(Found(t, n.w, true, steps, reads, shift, f))
                    passed = true;
                }
                if (!passed) {
                    above[level >> 1 & 15] = node | uint(level >> 5) << 23;
                    node = next; n = m; level -= 2;
                    continue;
                }
            }
        }
        // Empty. The larger the empty cell around us, the longer the step.
        if ((n.x | n.y) == 0u) low = shift > 29 ? 0xffffffffu : (4u << shift) - 1u;
        else if ((word >> ((c.x & 2u) | (c.y & 2u) << 2) & 0x00330033u) == 0u) low = shift > 30 ? 0xffffffffu : (2u << shift) - 1u;
        uvec3 from = p & ~uvec3(low), to = p | uvec3(low);
        vec3 wall = mix(vec3(start - from), vec3(to - start) + 1.0, plus) * inv;
        float next_t = min(wall.x, min(wall.y, wall.z));
        int out_to = level;                                                     // the level of the node where the ray goes on
        if (next_t > END) {                                                     // the next frame. The ray has not moved, only its numbers got shorter
            if (f == last) return Found(2e30, 0u, false, steps, reads, 0, f);
            if (f + 3 > frames) { away = true; break; }
            start = up(start, f); p = up(p, f); f++;
            t *= 1.0 / 65536.0; size0 *= 1.0 / 65536.0;
#ifdef GOES_ON
            most *= 1.0 / 65536.0;
#endif
            if (level >= 16 * f) continue;
            out_to = 16 * f;
        } else {
            t = next_t;
            uvec3 q = clamp(start + uvec3(ivec3(floor(d * t))), from, to);
            bvec3 through = lessThanEqual(wall, vec3(t));
            q = mix(q, mix(from - 1u, to + 1u, plus), through);
            steps++;
            int h = highest(p, q);
            h = h < 30 ? 16 * f + max(h, 0) : level_of(p, q, f);
            p = q;
            if (h < level + 2) continue;
            out_to = h & ~1;                                                    // out of this node: up to the one that holds both places
        }
        if (out_to > top) { away = true; break; }
        level = out_to;
        uint a = above[level >> 1 & 15];
        if (level >= known) { known = level; node = state.path[level >> 1]; }
        else if (a >> 23 == uint(level >> 5) && (a & 0x7fffffu) != 0u) node = a & 0x7fffffu;
        else { level = known; node = state.path[level >> 1]; }                  // too far up for the short list: down again from the eye's own nodes
        n = read_node(node);
        reads++;
    }
#ifdef GOES_ON
    if (first.missing) { first.steps = steps; first.reads = reads; return first; }
#endif
    if (!away) { stopped_short = true; return Found(t, n.w, false, steps, reads, max(level - 16 * f, 0), f); }
    return Found(SKY, 0u, false, steps, reads, 0, f);
}

// A ray from the eye. t: units of frame 0 that are known to be empty.
Found walk_from_eye(vec3 d, float t, float size1) {
    int f = 0;
    for (int go = 0; go < 8 && t > END; go++) { t *= 1.0 / 65536.0; f++; }
    return walk(EYE.at[f].xyz, f, d, t, 0.0, size1, MAX_LEVEL, 1000);
}
float whole_way(Found f) { return f.t > 1e29 ? SKY : min(f.t * exp2(16.0 * float(min(f.f, 7))), FARTHEST); }       // in units of frame 0

// A ray to the sun, from `at` (units of frame 0, seen from the eye) and a little off the ground. The planet is alone: a ray that leaves its cube of 2^32 half millimetres is free.
// Deep down it is a long way up to the sky, through all sizes. But all rays that begin near the eye share it: beyond frame 0 one ray for the whole picture is enough (beyond.comp).
#define SUN_LEVEL min(30 - EYE.low, MAX_LEVEL)
Found walk_to_sun(vec3 at, vec3 n, vec3 sun, float size, float wide, float above, float start) {      // start: units of frame 0 that are known to be empty
    int f = 0, last = widest(at) < 2097152.0 ? 0 : 1000;
    for (int go = 0; go < 8 && max(max(widest(at), size), start) > END; go++) { at *= 1.0 / 65536.0; size *= 1.0 / 65536.0; start *= 1.0 / 65536.0; f++; }
    uvec3 from = EYE.at[f].xyz + uvec3(ivec3(floor(at + n * (above * size + 3.0))));
    Found r = walk(from, f, sun, start, 4.0 * size, wide, SUN_LEVEL, last);
    if (r.t > 1.5e30) { r.t = state.sun_beyond == 1u ? SKY : END; r.missing = state.sun_beyond == 0u; }
    return r;
}
