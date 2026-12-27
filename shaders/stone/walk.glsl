// Stage 1: a ray walks through the trees of the bands, from near to far. It stops at the first full cell that is not larger than a pixel there.
#include "bands.glsl"

// t: how far, in units of band `band`; SKY: it met nothing. node: the one whose cell it met. cell: that is 2^cell units wide. missing: there will be finer detail soon.
struct Found { float t; int band; uint node; int cell; bool missing; int steps, reads; };

#ifdef ASKS
void ask(uint node, uint is, uint then, ivec3 p, int i, int size, bool urgent) {      // this detail is missing: put it on the list, once. The node is 2^size units wide
    if (nodes[node].z != is || atomicCompSwap(nodes[node].z, is, then) != is) return;
    uint k = urgent ? atomicAdd(control.asked, 1u) : atomicAdd(control.late, 1u);
    if (k < WISH_PART) wish[urgent ? k : WISH_PART + k] = pack_wish(p, slot_of(i), size, node, 0u);
    else { nodes[node].z = is; atomicAdd(control.asked_lost, 1u); }
}
#endif

// Which child of a node belongs to cell (word, bit)?
uint child(uvec4 n, bool high, uint bit) {
    uint below = (1u << bit) - 1u;
    return n.z + (high ? uint(bitCount(n.x) + bitCount(n.y & below)) : uint(bitCount(n.x & below)));
}

// The ray begins at `off` from the eye, goes along d, and starts at t, all in units of band i. A cell is small enough when it is <= size0 + size1 * t. At most so many `bands`.
// other: in the half of the memory that is being made anew.
// GOES_ON: where detail is missing, the ray asks for it and then goes on, a few cells further. Behind a coarse hill stands the next coarse one, and else they would be asked for one
// after the other. For rays that only look ahead.
Found walk(int i, vec3 off, vec3 d, float t, float size0, float size1, int most_bands, bool other) {
    Found nothing = Found(SKY, 0, 0u, 0, false, 0, 0);
#ifdef GOES_ON
    Found first = nothing;
    int more = 6;
    float most = SKY;
#define STOP { if (!first.missing) { first = Found(t, i, node, shift, true, 0, 0); most = t + 8.0 * float(low); } if (--more == 0 || t > most) { first.steps = steps; first.reads = reads; return first; } passed = true; }
#else
#define STOP return Found(t, i, node, shift, true, steps, reads);
#endif
    int steps = 0, reads = 0, last = min(BAND_COUNT, i + most_bands);
    bool behind = false;                                                        // a whole band was missing: the answer is not sure
    d = mix(d, vec3(1e-9), lessThan(abs(d), vec3(1e-9)));
    vec3 inv = abs(1.0 / d);
    bvec3 plus = greaterThan(d, vec3(0.0));
    for (; i < last; i++, off *= 0.00390625, t *= 0.00390625, size0 *= 0.00390625) {
        if (t >= BAND_END && i < last - 1) continue;
        int b = band_at(i);
        if (nothing_in(b)) { t = max(t, BAND_END); continue; }
        uint node = root_of(i, other), above[12];
        uvec4 n = nodes[node];
        reads++;
        vec3 o = off + bands[b].part.xyz, o_whole = floor(o);
        ivec3 eye = bands[b].eye.xyz + ivec3(o_whole);                          // the start of the ray: whole units and the rest
        o -= o_whole;
        ivec3 p = eye + ivec3(floor(o + d * t));
        int shift = 22;
        if (any(lessThan(p, ivec3(0))) || any(greaterThan(p, ivec3(16777215)))) { t = max(t, BAND_END); continue; }
        if (n.z < LAST) {
#ifdef ASKS
            ask(node, NEW, ASKED, p, i, 24, true);
#endif
            behind = true; t = max(t, BAND_END);
            continue;
        }
        int guard = 0;
        for (; guard < 768; guard++) {
            uvec3 c = uvec3(p) >> shift & 3u;
            bool high = c.z > 1u;
            uint word = high ? n.y : n.x, bit = c.x | c.y << 2 | (c.z & 1u) << 4;
            int low = (1 << shift) - 1;                                         // the bits inside this cell
            if ((word >> bit & 1u) != 0u) {
                bool enough = float(low) < size0 + size1 * t;
#ifdef GOES_ON
                if (enough && first.missing) { first.steps = steps; first.reads = reads; return first; }
#endif
                if (enough) return Found(t, i, node, shift, behind, steps, reads);
                bool passed = false;
                if (n.z < ROOTS) {
#ifdef ASKS
                    if (n.z == LAST) ask(node, LAST, SPLIT, p, i, shift + 2, float(low) > 8.0 * (size0 + size1 * t));
#endif
                    STOP
                }
                if (!passed) {
                    uint next = child(n, high, bit);
                    uvec4 m = nodes[next];
                    reads++;
                    if (m.z < LAST) {
#ifdef ASKS
                        ask(next, NEW, ASKED, p, i, shift, float(low) > 8.0 * (size0 + size1 * t));
#endif
                        STOP
                    }
                    if (!passed) { above[shift >> 1] = node; node = next; n = m; shift -= 2; continue; }
                }
            }
            // Empty. The larger the empty cell around us, the longer the step.
            if ((n.x | n.y) == 0u) low = (4 << shift) - 1;
            else if ((word >> ((c.x & 2u) | (c.y & 2u) << 2) & 0x00330033u) == 0u) low = (2 << shift) - 1;
            ivec3 from = p & ~low, to = p | low;
            vec3 wall = mix(vec3(eye - from) + o, vec3(to - eye) + 1.0 - o, plus) * inv;
            t = min(wall.x, min(wall.y, wall.z));
            steps++;
            if (t >= BAND_END) break;
            ivec3 q = clamp(eye + ivec3(floor(o + d * t)), from, to);
            q = mix(q, mix(from - 1, to + 1, plus), lessThanEqual(wall, vec3(t)));
            ivec3 other_bits = p ^ q;
            int h = findMSB(uint(other_bits.x | other_bits.y | other_bits.z));
            p = q;
            if (h >= 24) break;                                                 // out of the window: only the last band is seen so far
            if (h >= shift + 2) { shift = h & ~1; node = above[shift >> 1]; n = nodes[node]; reads++; }      // up to the node that holds both places
        }
        // A ray that skims over ridge after ridge and still has not left after so many steps sees stone, not thin black slits below the horizon.
        if (guard == 768) return Found(t, i, node, shift, true, steps, reads);
        t = max(t, BAND_END);
    }
#ifdef GOES_ON
    if (first.missing) { first.steps = steps; first.reads = reads; return first; }
#endif
    nothing.missing = behind; nothing.steps = steps; nothing.reads = reads;
    return nothing;
}
bool found(Found f) { return f.t < 1e29; }
