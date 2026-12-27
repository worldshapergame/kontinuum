// A ray walks through the tree. It stops at the first full cell that is not larger than a pixel there.
// Places are whole numbers, so nothing shakes; only distances from the eye are fractions. Where a window ends, the ray goes on in the next one, with steps 65,536 times as large.
#include "common.glsl"

struct Found { float t; int w; uint look; bool missing; int steps, reads, shift; };       // t: how far, in steps of window w. missing: there will be finer detail soon. shift: the full cell is 2^shift wide
const Found NOTHING = Found(SKY, 0, 0u, false, 0, 0, 0);

#ifdef ASKS
void ask(uint node, uint is, uint then, uvec3 p, int size, int w, bool urgent) {        // this detail is missing: put it on the list, once. The node is 2^size steps wide
    if (nodes[node].z != is) return;
    if (node < FREE) { node = control.origin[node]; if (node == 0u) return; }           // a copy
    if (nodes[node].z != is || atomicCompSwap(nodes[node].z, is, then) != is) return;
    uint i = urgent ? atomicAdd(control.asked, 1u) : atomicAdd(control.late, 1u);
    if (i < WISH_PART) wish[urgent ? i : WISH_PART + i] = pack_wish(node, p, size, w);
    else { nodes[node].z = is; atomicAdd(control.asked_lost, 1u); }
}
#endif

// Which child of a node belongs to cell (word, bit)?
uint child(uvec4 n, bool high, uint bit) {
    uint below = (1u << bit) - 1u;
    return n.z + (high ? uint(bitCount(n.x) + bitCount(n.y & below)) : uint(bitCount(n.x & below)));
}

// The node that holds both the eye of the camera and the place p. Everything above it needs no reading.
int common_with(int w, uvec3 p) {
    uvec3 other = uvec3(HERE.eyes[w].xyz) ^ p;
    return max(findMSB(other.x | other.y | other.z) & ~1, int(control.path_low[w]));
}

// How far does a ray have to go at most? Down to the last window with stone in it, or not at all when it passes both balls. wide: how far away from it rays go that it stands for.
int last_for(vec3 d, float wide) {
    int last = -1;
    for (int k = 0; k < 2; k++) {
        float s = HERE.ball[k].w;
        if (s < 0.0) continue;
        vec3 off = cross(d, HERE.ball[k].xyz);
        float most = s > 1.0 ? 2.0 : sqrt(s) + wide;
        if (s > 1.0 || dot(off, off) < most * most && dot(d, HERE.ball[k].xyz) > 0.0) last = max(last, k == 0 ? HERE.count.y : HERE.count.z);
    }
    return last;
}

// eye, d: the ray, in window w. t: where it starts, so many steps from there. A cell is small enough when it is <= size0 + size1 * t. last: the ray ends with this window.
// GOES_ON: where detail is missing, the ray asks for it and then goes on, a few cells further. Behind a coarse hill stands the next coarse one, and else they
// would be asked for one after the other. For rays that only look ahead.
Found walk(int w, uvec3 eye, vec3 d, float t, float size0, float size1, int last) {
    if (w > last) return NOTHING;
#ifdef GOES_ON
    Found first = NOTHING;
    int more = 6;
    float most = SKY;
#define STOP(what) { if (!first.missing) { first = what; most = t + 8.0 * float(low); } if (--more == 0 || t > most) { first.steps = steps; first.reads = reads; return first; } }
#else
#define STOP(what) return what;
#endif
    uint above[16];
    d = mix(d, vec3(1e-9), lessThan(abs(d), vec3(1e-9)));
    vec3 inv = abs(1.0 / d);
    bvec3 plus = greaterThan(d, vec3(0.0));
    vec3 edge = mix(vec3(eye), vec3(~eye), plus) * inv;                         // where the window ends
    float end = min(2.0e9, 0.999 * min(edge.x, min(edge.y, edge.z)));
    if (t > end) return NOTHING;
    uvec3 p = eye + uvec3(ivec3(floor(d * t)));
    int shift = common_with(w, p), known = shift;                               // from here up, the nodes around the ray are those around the eye
    uint node = control.path[w * 16 + (shift >> 1)];
    uvec4 n = nodes[node];
    int steps = 0, reads = 1;
    bool away = false;
#ifdef ASKS
    uint now = uint(HERE.memory.x);
#endif
    for (int guard = 0; guard < 2048; guard++) {
        uvec3 c = p >> shift & 3u;
        bool high = c.z > 1u;
        uint word = high ? n.y : n.x, bit = c.x | c.y << 2 | (c.z & 1u) << 4;
        uint low = (1u << shift) - 1u;                                          // the bits inside this cell
        if ((word >> bit & 1u) != 0u) {
            float wide = size0 + size1 * t;
#ifdef ROAM
            bool by_rule = (n.w & 0x1c00000u) == 0u;
            float wished = wide * (by_rule ? pc.fine : 1.0);                    // what the tree should know. The rule knows the rest (closer.glsl), but not what the hand did
            float soon = wide * (by_rule ? 8.0 * pc.fine : 2.0);                // larger cells come first. What the hand did may look coarse until then: so there all that is larger than 2 pixels
#else
#define wished wide
#define soon (8.0 * wide)
#endif
            bool enough = float(low) < wide;
#ifdef GOES_ON
            if (enough && first.missing) { first.steps = steps; first.reads = reads; return first; }
#endif
            if (enough) return Found(t, w, n.w, false, steps, reads, shift);
            bool passed = false;
            if (n.z < FIRST_CHILD) {
#ifdef ASKS
                if (n.z == LAST && float(low) >= wished) ask(node, LAST, SPLIT, p, shift + 2, w, float(low) > soon);
#endif
                STOP(Found(t, w, n.w, true, steps, reads, shift))
                passed = true;
            }
            if (!passed) {
            uint next = child(n, high, bit);
            uvec4 m = nodes[next];
            reads++;
            if (m.z < LAST) {
#ifdef ASKS
                if (float(low) >= wished) ask(next, NEW, ASKED, p, shift, w, float(low) > soon);
#endif
                STOP(Found(t, w, n.w, true, steps, reads, shift))
                passed = true;
            }
            if (!passed) {
#ifdef ASKS
            if (m.w >> 25 != now) nodes[next].w = m.w & 0x1ffffffu | now << 25;       // somebody was here: gc.comp leaves it alone
#endif
            above[shift >> 1] = node;
            node = next; n = m; shift -= 2;
            continue;
            }
            }
        }
        // Empty. The larger the empty cell around us, the longer the step.
        if ((n.x | n.y) == 0u) low = (4u << shift) - 1u;
        else if ((word >> ((c.x & 2u) | (c.y & 2u) << 2) & 0x00330033u) == 0u) low = (2u << shift) - 1u;
        uvec3 from = p & ~uvec3(low), to = p | uvec3(low);
        vec3 wall = mix(vec3(eye - from), vec3(to - eye) + 1.0, plus) * inv;
        t = min(wall.x, min(wall.y, wall.z));
        if (t > end) {
            if (w >= last) { away = true; break; }
            uvec3 home = uvec3(HERE.eyes[w].xyz);
            w++;                                                                // the same place in the next window
            eye = uvec3(HERE.eyes[w].xyz) + uvec3(ivec3(eye - home) >> WINDOW_STEP);
            t = min(t, end) * (1.0 / 65536.0); size0 *= 1.0 / 65536.0;
            edge = mix(vec3(eye), vec3(~eye), plus) * inv;
            end = min(2.0e9, 0.999 * min(edge.x, min(edge.y, edge.z)));
            p = eye + uvec3(ivec3(floor(d * t)));
            shift = known = common_with(w, p);
            node = control.path[w * 16 + (shift >> 1)];
            n = nodes[node];
            reads++;
            continue;
        }
        uvec3 q = clamp(eye + uvec3(ivec3(floor(d * t))), from, to);
        bvec3 through = lessThanEqual(wall, vec3(t));
        q = mix(q, mix(from - 1u, to + 1u, plus), through);
        steps++;
        uvec3 other = p ^ q;
        int h = findMSB(other.x | other.y | other.z);
        p = q;
        if (h >= shift + 2) {                                                   // out of this node: up to the one that holds both places
            shift = h & ~1;
            if (shift >= known) { known = shift; node = control.path[w * 16 + (shift >> 1)]; }
            else node = above[shift >> 1];
            n = nodes[node];
            reads++;
        }
    }
#ifdef GOES_ON
    if (first.missing) { first.steps = steps; first.reads = reads; return first; }
#endif
    // A ray that skims over ridge after ridge and still has not left after so many steps sees stone. Up to 0.1.3 it saw the sky: thin black slits below the horizon.
    if (!away) return Found(t, w, n.w, false, steps, reads, shift);
    return Found(SKY, w, 0u, false, steps, reads, 0);
}

// The same for a ray from the eye. deep: log2 of where it starts, in steps of the first window; below 0 for the eye itself.
Found look_out(vec3 d, float deep, float size1, int last) {
    int w = deep < 29.0 ? 0 : window_at(deep);
    return walk(w, uvec3(HERE.eyes[w].xyz), d, deep < 0.0 ? 0.0 : steps_in(deep, w), 0.0, size1, last);
}
float deep_at(Found f) { return log2(max(f.t, 1.0)) + 16.0 * float(f.w); }
