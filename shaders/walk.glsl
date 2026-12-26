// Stage 0: a ray walks through the tree. It stops at the first full cell that is not larger than a pixel there.
// Places are whole numbers, so nothing shakes; only distances from the eye are fractions.
#include "common.glsl"

struct Found { float t; uint look, node; int shift, steps, reads; };

#ifdef ASKS
void ask(uint node, uvec3 p, int shift) {                                       // this detail is missing: put it on the list, once
#ifdef TWO_NAMES
#define STATE raw[node * 4u + 2u]
#else
#define STATE nodes[node].z
#endif
    if (STATE != NEW || atomicCompSwap(STATE, NEW, ASKED) != NEW) return;
    uint i = atomicAdd(control.asked, 1u);
    if (i < uint(wish.length())) wish[i] = uvec4(p, pack_node(node, shift));
    else { STATE = NEW; atomicAdd(control.asked_lost, 1u); }
}
#endif

// Which child of a node belongs to cell (word, bit)?
uint child(uvec4 n, bool high, uint bit) {
    uint below = (1u << bit) - 1u;
    return n.z + (high ? uint(bitCount(n.x) + bitCount(n.y & below)) : uint(bitCount(n.x & below)));
}

// eye, d: the ray. t: where it starts. A cell is small enough when it is <= size0 + size1 * t.
// node, shift: the node to begin in; its cells are 2^shift large. bound: shift of the box that the ray must not leave, or 32.
Found walk(uvec3 eye, vec3 d, float t, float size0, float size1, uint node, int shift, int bound) {
    uint above[16];
    d = mix(d, vec3(1e-9), lessThan(abs(d), vec3(1e-9)));
    vec3 inv = abs(1.0 / d);
    bvec3 plus = greaterThan(d, vec3(0.0));
    vec3 edge = mix(vec3(eye), vec3(~eye), plus) * inv;                         // where the cube ends
    float end = min(2.0e9, 0.999 * min(edge.x, min(edge.y, edge.z)));
    uvec3 p = eye + uvec3(ivec3(floor(d * t)));
    uvec4 n = nodes[node];
    int steps = 0, reads = 1;
    for (int guard = 0; guard < 1024; guard++) {
        uvec3 c = p >> shift & 3u;
        bool high = c.z > 1u;
        uint word = high ? n.y : n.x, bit = c.x | c.y << 2 | (c.z & 1u) << 4;
        uint low = (1u << shift) - 1u;                                          // the bits inside this cell
        if ((word >> bit & 1u) != 0u) {
            if (float(low) < size0 + size1 * t) return Found(t, n.w, node, shift, steps, reads);
            if (n.z < FIRST_CHILD) return Found(t, n.w, node, shift, steps, reads);
            uint next = child(n, high, bit);
            uvec4 m = nodes[next];
            reads++;
            if (m.z < LAST) {
#ifdef ASKS
                ask(next, p, shift);
#endif
                return Found(t, n.w, node, shift, steps, reads);
            }
            above[shift >> 1] = node;
            node = next; n = m; shift -= 2;
            continue;
        }
        // Empty. The larger the empty cell around us, the longer the step.
        if ((n.x | n.y) == 0u) low = (4u << shift) - 1u;
        else if ((word >> ((c.x & 2u) | (c.y & 2u) << 2) & 0x00330033u) == 0u) low = (2u << shift) - 1u;
        uvec3 from = p & ~uvec3(low), to = p | uvec3(low);
        vec3 wall = mix(vec3(eye - from), vec3(to - eye) + 1.0, plus) * inv;
        t = min(wall.x, min(wall.y, wall.z));
        if (t > end) break;
        uvec3 q = clamp(eye + uvec3(ivec3(floor(d * t))), from, to);
        bvec3 through = lessThanEqual(wall, vec3(t));
        q = mix(q, mix(from - 1u, to + 1u, plus), through);
        steps++;
        uvec3 other = p ^ q;
        int h = findMSB(other.x | other.y | other.z);
        p = q;
        if (h >= shift + 2) {                                                   // out of this node: up to the one that holds both places
            if (h >= bound) break;
            shift = h & ~1;
            node = above[shift >> 1];
            n = nodes[node];
            reads++;
        }
    }
    return Found(SKY, 0u, 0u, 0, steps, reads);
}
