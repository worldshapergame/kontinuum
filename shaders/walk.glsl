// A ray walks through the tree. It stops at the first full cell that is not larger than a pixel there.
// Places are whole numbers, so nothing shakes; only distances from the eye are fractions. When the ray leaves its window, it goes on in the next one, whose units are
// 65536 times larger. So a ray that begins between two grains of dust can end at a hill, and it never needs large numbers.
#include "common.glsl"

struct Found { float t; int w; uint edited; bool missing; int steps, reads, shift; };    // t: in units of window w. edited: the word w of the node. missing: there will be finer detail soon. shift: the full cell is 2^shift wide

#ifdef ASKS
void ask(uint node, uint is, uint then, uvec3 p, int w, int size, bool urgent) {       // this detail is missing: put it on the list, once. The node is 2^size units wide
    if (nodes[node].z != is || atomicCompSwap(nodes[node].z, is, then) != is) return;
#ifdef CAN_WAIT
    urgent = false;
#endif
    uint i = urgent ? atomicAdd(control.asked, 1u) : atomicAdd(control.late, 1u);
    if (i < WISH_PART) wish[urgent ? i : WISH_PART + i] = pack_wish(p, w, node, size);
    else { nodes[node].z = is; atomicAdd(control.asked_lost, 1u); }
}
#endif

// Which child of a node belongs to cell (word, bit)?
uint child(uvec4 n, bool high, uint bit) {
    uint below = (1u << bit) - 1u;
    return n.z + (high ? uint(bitCount(n.x) + bitCount(n.y & below)) : uint(bitCount(n.x & below)));
}

// The cells of the node that holds both the eye of the camera and the place p. Everything above it needs no reading.
int common_with(int w, uvec3 p) {
    uvec3 other = WINDOW(w).eye ^ p;
    return max(findMSB(other.x | other.y | other.z) & ~1, int(LOW(w)));
}
void larger(inout uvec3 p, inout int w) {                                         // the same place in the next window
    uvec3 lo = WINDOW(w).lo + p, hi = WINDOW(w).hi + uvec3(lessThan(lo, p));
    w++;
    p = (lo >> 16 | hi << 16) - WINDOW(w).lo;
}
// Does something that flies from here into direction d never come near the planet again? place: from its middle, compared with how far the eye is from it.
bool gone_for_good(vec3 place, vec3 d) {
    float inward = max(-dot(place, d), 0.0);
    return dot(place, place) - inward * inward > HERE.sun_to.w * HERE.sun_to.w;
}
// How far a look from the eye is empty for sure, log2 of units: from space the way to the planet is long. SKY: it does not meet the planet.
float empty_until(vec3 d) {
    float reach = HERE.sun_to.w;
    if (reach >= 1.0) return 0.0;
    vec4 up = WINDOW(0).planet;
    vec3 beside = cross(up.xyz, d);
    float off = reach * reach - dot(beside, beside), b = dot(up.xyz, d);
    return off <= 0.0 || b >= 0.0 ? SKY : log2(max(-b - sqrt(off), 0.0) / up.w + 1.0);
}

// w, eye: where the ray begins. d: its direction, one long. t: this far nothing is in its way. A cell is small enough when it is <= size0 + size1 * t.
// limit: it needs to go no farther than that, log2 of units. shift: at t, the ray is in the node around the eye of the camera whose cells are 2^shift large. 30: the whole window.
// GOES_ON: where detail is missing, the ray asks for it and then goes on, a few cells further. Behind a coarse hill stands the next coarse one, and else they
// would be asked for one after the other. ASK_CELLS: so many cells it goes on. `through`: behind the first missing cell the way was free as far as the sky.
#ifdef GOES_ON
#ifndef ASK_CELLS
#define ASK_CELLS 8.0
#endif
bool through = false;
#endif
Found walk(int w, uvec3 eye, vec3 d, float t, float size0, float size1, float limit, int shift) {
#ifdef GOES_ON
    Found first = Found(SKY, 0, 0u, false, 0, 0, 0);
    through = false;
    int more = 6;
    float most = SKY;
#define STOP(what) { if (!first.missing) { first = what; most = t + ASK_CELLS * float(low); } if (--more == 0 || t > most) { first.steps = steps; first.reads = reads; return first; } }
#else
#define STOP(what) return what;
#endif
    uint above[16];
    d = mix(d, vec3(1e-9), lessThan(abs(d), vec3(1e-9)));
    vec3 inv = abs(1.0 / d);
    bvec3 plus = greaterThan(d, vec3(0.0));
    vec3 edge = mix(vec3(eye), vec3(~eye), plus) * inv;                         // where the window ends
    float end = min(exp2(min(limit - float(STEP * w), 29.9)), 0.999 * min(edge.x, min(edge.y, edge.z)));
    uvec3 p = eye + uvec3(ivec3(floor(d * t)));
    int known = shift;                                                          // from here up, the nodes around the ray are those around the eye
    uint node = PATH(w, shift >> 1);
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
            if (enough) return Found(t, w, n.w, false, steps, reads, shift);
            bool passed = false;
            if (n.z < FIRST_CHILD) {
#ifdef ASKS
                if (n.z == LAST) ask(node, LAST, SPLIT, p, w, shift + 2, float(low) > 8.0 * (size0 + size1 * t));
#endif
                STOP(Found(t, w, n.w, true, steps, reads, shift))
                passed = true;
            }
            if (!passed) {
            uint next = shift == 30 ? TOP(w, bit | (c.z & 2u) << 4) : child(n, high, bit);
            uvec4 m = nodes[next];
            reads++;
            if (m.z < LAST) {
#ifdef ASKS
                ask(next, NEW, ASKED, p, w, shift, float(low) > 8.0 * (size0 + size1 * t));
#endif
                STOP(Found(t, w, m.w, true, steps, reads, shift))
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
        vec3 wall = mix(vec3(eye - from), vec3(to - eye) + 1.0, plus) * inv;
        t = min(wall.x, min(wall.y, wall.z));
        steps++;
        if (t > end) {                                                          // on to the next window
            if (w + 1 >= min(HERE.windows, RAY_WINDOWS) || limit - float(STEP * w) < 29.9 && t > exp2(limit - float(STEP * w))) { away = true; break; }
            larger(eye, w);
            t *= SMALLER; size0 *= SMALLER;
#ifdef GOES_ON
            most *= SMALLER;
#endif
            vec4 planet = WINDOW(w).planet;
            if (gone_for_good(planet.xyz + (vec3(ivec3(eye - WINDOW(w).eye)) + d * t) * planet.w, d)) { away = true; break; }
            edge = mix(vec3(eye), vec3(~eye), plus) * inv;
            end = min(exp2(min(limit - float(STEP * w), 29.9)), 0.999 * min(edge.x, min(edge.y, edge.z)));
            p = eye + uvec3(ivec3(floor(d * t)));
            known = shift = common_with(w, p);
            node = PATH(w, shift >> 1); n = nodes[node];
            reads++;
            continue;
        }
        uvec3 q = clamp(eye + uvec3(ivec3(floor(d * t))), from, to);
        bvec3 through = lessThanEqual(wall, vec3(t));
        q = mix(q, mix(from - 1u, to + 1u, plus), through);
        uvec3 other = p ^ q;
        int h = findMSB(other.x | other.y | other.z);
        p = q;
        if (h >= shift + 2) {                                                   // out of this node: up to the one that holds both places
            shift = h & ~1;
            if (shift >= known) { known = shift; node = PATH(w, shift >> 1); }
            else node = above[shift >> 1];
            n = nodes[node];
            reads++;
        }
    }
#ifdef GOES_ON
    if (first.missing) { through = away; first.steps = steps; first.reads = reads; return first; }
#endif
    // A ray that skims over ridge after ridge and still has not left after so many steps sees stone. Up to 0.1.3 it saw the sky: thin black slits below the horizon.
    if (!away) return Found(t, w, n.w, false, steps, reads, shift);
    return Found(SKY, w, 0u, false, steps, reads, 0);
}
// A look from the eye that is empty until log2 = l.
Found look_from_eye(vec3 d, float l, float size1) {
    float t = 0.0;
    int w = 0;
    if (l > 0.0) w = split(l, t);
    uvec3 eye = WINDOW(w).eye;
    return walk(w, eye, d, t, 0.0, size1, SKY, common_with(w, eye + uvec3(ivec3(floor(d * t)))));
}
// From a place on the ground to the sun. `start`: in window w, `t`: how far that is from the eye. The sun is a disc half a degree wide: far away, larger cells are fine enough.
// 512 times farther away than the eye, the processor knows better what stands in the way (sun_block in native/deep.cpp). f.t is SKY: the sun shines here.
Found to_sun(int w, uvec3 start, float t, float size0, float size1) {
    float limit = log2(max(t, 1.0)) + float(STEP * w) + 9.0;
    Found f = walk(w, start, HERE.sun_to.xyz, 0.0, size0, max(size1, 0.0093), limit, common_with(w, start));
    if (f.t > 1e29 && HERE.sun_block > limit) f.t = 0.0;
    return f;
}
