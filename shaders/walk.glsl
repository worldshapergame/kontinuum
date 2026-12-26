// Stage 0: a ray walks through the tree. It stops at the first full cell that is not larger than a pixel there.
// Places are whole numbers, so nothing shakes; only distances from the eye are fractions.
#include "common.glsl"

struct Found { float t; uint look; bool missing; int steps, reads, shift; };    // missing: there will be finer detail soon. shift: the full cell is 2^shift wide

#ifdef ASKS
void ask(uint node, uint is, uint then, uvec3 p, int size, bool urgent) {       // this detail is missing: put it on the list, once. The node is 2^size units wide
    if (nodes[node].z != is || atomicCompSwap(nodes[node].z, is, then) != is) return;
    uint i = urgent ? atomicAdd(control.asked, 1u) : atomicAdd(control.late, 1u);
    if (i < WISH_PART) wish[urgent ? i : WISH_PART + i] = uvec4(p, pack_node(node, size));
    else { nodes[node].z = is; atomicAdd(control.asked_lost, 1u); }
}
#endif

// Which child of a node belongs to cell (word, bit)?
uint child(uvec4 n, bool high, uint bit) {
    uint below = (1u << bit) - 1u;
    return n.z + (high ? uint(bitCount(n.x) + bitCount(n.y & below)) : uint(bitCount(n.x & below)));
}

// The node that holds both the eye of the camera and the place p. Everything above it needs no reading.
int common_with(uvec3 home, uvec3 p) {
    uvec3 other = home ^ p;
    return max(findMSB(other.x | other.y | other.z) & ~1, int(control.path_low));
}

// eye, d: the ray. t: where it starts. A cell is small enough when it is <= size0 + size1 * t.
// shift: the ray begins in the node around the eye of the camera whose cells are 2^shift large. 30: the whole cube.
// GOES_ON: where detail is missing, the ray asks for it and then goes on, a few cells further. Behind a coarse hill stands the next coarse one, and else they
// would be asked for one after the other. For rays that only look ahead.
Found walk(uvec3 eye, vec3 d, float t, float size0, float size1, int shift) {
#ifdef GOES_ON
    Found first = Found(SKY, 0u, false, 0, 0, 0);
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
    vec3 edge = mix(vec3(eye), vec3(~eye), plus) * inv;                         // where the cube ends
    float end = min(2.0e9, 0.999 * min(edge.x, min(edge.y, edge.z)));
    uvec3 p = eye + uvec3(ivec3(floor(d * t)));
    int known = shift;                                                          // from here up, the nodes around the ray are those around the eye
    uint node = control.path[shift >> 1];
    uvec4 n = nodes[node];
    int steps = 0, reads = 1;
    bool away = false;
    for (int guard = 0; guard < 2048; guard++) {
        uvec3 c = p >> shift & 3u;
        bool high = c.z > 1u;
        uint word = high ? n.y : n.x, bit = c.x | c.y << 2 | (c.z & 1u) << 4;
        uint low = (1u << shift) - 1u;                                          // the bits inside this cell
        if ((word >> bit & 1u) != 0u) {
            bool enough = float(low) < size0 + size1 * t;
#ifdef GOES_ON
            if (enough && first.missing) { first.steps = steps; first.reads = reads; return first; }
#endif
            if (enough) return Found(t, n.w, false, steps, reads, shift);
            bool passed = false;
            if (n.z < FIRST_CHILD) {
#ifdef ASKS
                if (n.z == LAST) ask(node, LAST, SPLIT, p, shift + 2, float(low) > 8.0 * (size0 + size1 * t));
#endif
                STOP(Found(t, n.w, true, steps, reads, shift))
                passed = true;
            }
            if (!passed) {
            uint next = child(n, high, bit);
            uvec4 m = nodes[next];
            reads++;
            if (m.z < LAST) {
#ifdef ASKS
                ask(next, NEW, ASKED, p, shift, float(low) > 8.0 * (size0 + size1 * t));
#endif
                STOP(Found(t, n.w, true, steps, reads, shift))
                passed = true;
            }
            if (!passed) {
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
        if (t > end) { away = true; break; }
        uvec3 q = clamp(eye + uvec3(ivec3(floor(d * t))), from, to);
        bvec3 through = lessThanEqual(wall, vec3(t));
        q = mix(q, mix(from - 1u, to + 1u, plus), through);
        steps++;
        uvec3 other = p ^ q;
        int h = findMSB(other.x | other.y | other.z);
        p = q;
        if (h >= shift + 2) {                                                   // out of this node: up to the one that holds both places
            shift = h & ~1;
            if (shift >= known) { known = shift; node = control.path[shift >> 1]; }
            else node = above[shift >> 1];
            n = nodes[node];
            reads++;
        }
    }
#ifdef GOES_ON
    if (first.missing) { first.steps = steps; first.reads = reads; return first; }
#endif
    // A ray that skims over ridge after ridge and still has not left after so many steps sees stone. Up to 0.1.3 it saw the sky: thin black slits below the horizon.
    if (!away) return Found(t, n.w, false, steps, reads, shift);
    return Found(SKY, 0u, false, steps, reads, 0);
}
