// Stage 1: a ray walks through the tree. It stops at the first full cell that is not larger than a pixel there.
// It walks in one window after the other. In each window places are whole numbers of 32 bits, so nothing shakes; and because a ray gets wider with its way,
// it never needs the small cells of a window that it has left.
#include "stone.glsl"

struct Found { float t; int w; uint look; bool missing; int steps, reads, shift; uint node; };    // t: in units of window w; below 0: the sky. missing: there will be finer detail soon. shift: the full cell is 2^shift wide
bool sky_found(Found f) { return f.t < 0.0; }

#ifdef ASKS
void ask(uint node, uint is, uint then, uvec3 p, int w, int size, bool urgent) {       // this detail is missing: put it on the list, once. The node is 2^size units wide
    if (nodes[node].z != is || atomicCompSwap(nodes[node].z, is, then) != is) return;
    uint i = urgent ? atomicAdd(control.asked, 1u) : atomicAdd(control.late, 1u);
    if (i < WISH_PART) wish[urgent ? i : WISH_PART + i] = uvec4(p.x & ~63u | uint(w), p.yz, pack_node(node, size));
    else { nodes[node].z = is; atomicAdd(control.asked_lost, 1u); }
}
#endif
#ifdef MARKS
void mark(uint page) {                                                          // this block is in use: sweep.comp must not take it away
    uint y = pages[page].y;
    if ((y >> 4) + 32u < uint(pc.turn)) pages[page].y = uint(pc.turn) << 4 | y & 15u;
}
#endif

// Which child of a node belongs to cell (word, bit)?
uint child(uvec4 n, bool high, uint bit) {
    uint below = (1u << bit) - 1u;
    return n.z + (high ? uint(bitCount(n.x) + bitCount(n.y & below)) : uint(bitCount(n.x & below)));
}

// The node that holds both the eye and the place p of window w. Everything above it needs no reading.
int common_with(int w, uvec3 p) {
    uvec3 other = HERE.windows[w].eye ^ p;
    return max(findMSB(other.x | other.y | other.z) & ~1, int(tables.full[w].z));
}

// o + f: where the ray starts, in window w. d: which way. t: how far from there it begins to look, in units of window w. A cell is small enough when it is <= size0 + size1 * t.
// marks: whatever it reads stays in memory.
// GOES_ON: where detail is missing, the ray asks for it and then goes on, so many cells further. For rays that only look ahead, and while nothing is known yet.
Found walk(int w, uvec3 o, vec3 f, vec3 d, float t, float size0, float size1, bool marks) {
#ifdef GOES_ON
    Found first = Found(-1.0, 0, 0u, false, 0, 0, 0, 0u);
    int more = GOES_ON;
    float most = 1e30;
#define STOP(what) { if (!first.missing) { first = what; if (GOES_ON < 10) most = t + 8.0 * float(low); } if (--more == 0 || t > most) { first.steps = steps; first.reads = reads; return first; } }
#else
#define STOP(what) return what;
#endif
    uint above[16];
    d = mix(d, vec3(1e-9), lessThan(abs(d), vec3(1e-9)));
    vec3 inv = abs(1.0 / d);
    bvec3 plus = greaterThan(d, vec3(0.0));
    int steps = 0, reads = 0, shift = 30, known = 30, home = HOME;
    uvec3 p = uvec3(0u);
    uint node = 0u;
    uvec4 n = uvec4(0u);
    float end = 0.0;
    bool enter = true, away = false;
    for (int guard = 0; guard < 2048; guard++) {
        if (enter) {                                                            // a new window: how far does it go, and which node is the first?
            enter = false;
            vec3 at = vec3(o) + f, walls = mix(at, 4294967296.0 - at, plus) * inv;
            end = 0.9999 * min(walls.x, min(walls.y, walls.z));
            if (w == home) {                                                    // the only window that the ray may enter from outside
                vec3 near = mix(at - 4294967296.0, -at, plus) * inv;
                float in_at = max(near.x, max(near.y, near.z));
                if (in_at > 0.0) t = max(t, in_at * 1.000001);
                if (in_at * size1 > 4294967296.0) { away = true; break; }       // the whole home cube is smaller than a pixel
            }
            if (t > end) {
                if (w == home) { away = true; break; }
            } else {
                p = go_from(o, d * t + f);
                shift = common_with(w, p);
                known = shift;
                if (shift >= 30) { shift = known = 30; n = uvec4(tables.full[w].xy, FIRST_CHILD, 0u); }
                else { node = tables.path[w * 16 + (shift >> 1)]; n = nodes[node]; reads++; }
            }
        }
        if (t > end) {                                                          // on to the next window
            if (w == home) { away = true; break; }
            uvec3 low_part = o & 0xffffu;
            f = (f + vec3(low_part)) / 65536.0;
            o = HERE.windows[w].up + (o >> 16);
            t /= 65536.0; size0 /= 65536.0;
#ifdef GOES_ON
            if (GOES_ON < 10 && first.missing) { first.steps = steps; first.reads = reads; return first; }
#endif
            w++;
            enter = true;
            continue;
        }
        uvec3 c = p >> shift & 3u;
        bool high = c.z > 1u;
        uint word = high ? n.y : n.x, bit = c.x | c.y << 2 | (c.z & 1u) << 4;
        uint low = (1u << shift) - 1u;                                          // the bits inside this cell
        if ((word >> bit & 1u) != 0u) {
            float wanted = size0 + size1 * t;
            bool enough = float(low) < wanted && shift < 30;
#ifdef GOES_ON
            if (enough && first.missing) { first.steps = steps; first.reads = reads; return first; }
#endif
            if (enough) return Found(t, w, n.w, false, steps, reads, shift, node);
            bool passed = false;
            uint next;
            if (shift == 30) {
                next = tables.top[uint(w) * 64u + (c.x | c.y << 2 | c.z << 4)];
                reads++;
                if ((next & UNKNOWN) != 0u) {
                    uint larger = next & ~UNKNOWN;
                    STOP(Found(t, w, nodes[larger].w, true, steps, reads, shift, larger))
                    passed = true;
                }
            } else {
                if (n.z < FIRST_CHILD) {
#ifdef ASKS
                    if (n.z == LAST) ask(node, LAST, SPLIT, p, w, shift + 2, float(low) > 8.0 * wanted);
#endif
                    STOP(Found(t, w, n.w, true, steps, reads, shift, node))
                    passed = true;
                }
                next = child(n, high, bit);
#ifdef MARKS
                if (marks && !passed) mark(n.z >> 3);
#endif
            }
            if (!passed) {
                uvec4 m = nodes[next];
                reads++;
                if (m.z < LAST) {
#ifdef ASKS
                    ask(next, NEW, ASKED, p, w, shift, float(low) > 8.0 * wanted);
#endif
                    STOP(Found(t, w, n.w, true, steps, reads, shift, node))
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
        if ((n.x | n.y) == 0u) low = shift == 30 ? 0xffffffffu : (4u << shift) - 1u;
        else if ((word >> ((c.x & 2u) | (c.y & 2u) << 2) & 0x00330033u) == 0u) low = (2u << shift) - 1u;
        uvec3 from = p & ~uvec3(low), to = p | uvec3(low);
        vec3 wall = mix(-from_to(o, f, from), from_to(o, f, to) + 1.0, plus) * inv;
        t = min(wall.x, min(wall.y, wall.z));
        steps++;
        if (t > end) continue;
        uvec3 q = clamp(go_from(o, d * t + f), from, to);
        bvec3 through = lessThanEqual(wall, vec3(t));
        q = mix(q, mix(from - 1u, to + 1u, plus), through);
        uvec3 other = p ^ q;
        int h = findMSB(other.x | other.y | other.z);
        p = q;
        if (h >= shift + 2) {                                                   // out of this node: up to the one that holds both places
            shift = min(h & ~1, 30);
            known = max(known, shift);
            if (shift == 30) n = uvec4(tables.full[w].xy, FIRST_CHILD, 0u);
            else {
                node = shift >= known ? tables.path[w * 16 + (shift >> 1)] : above[shift >> 1];
                n = nodes[node];
                reads++;
            }
        }
    }
#ifdef GOES_ON
    if (first.missing) { first.steps = steps; first.reads = reads; return first; }
#endif
    // A ray that skims over ridge after ridge and still has not left after so many steps sees stone, for now. shift -1 says so: ray.comp asks the rule if there is any.
    if (!away) return Found(t, w, n.w, false, steps, reads, -1, node);
    return Found(-1.0, w, 0u, false, steps, reads, 0, 0u);
}
