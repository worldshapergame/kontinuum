// A ray walks through the tree. It stops at the first full cell that is not larger than a pixel there.
// Places are whole numbers, so nothing shakes; only distances from the eye are fractions. Where a cube of the chain ends, the ray goes on in the next one, whose units are
// 65,536 times as long: so it never matters how far a ray goes, or how small the place is where it began.
#include "common.glsl"
#define GOES_WALKING

struct Found { float t; uint look; bool missing; int steps, reads, shift, cube; };    // t: in units of `cube`. missing: there will be finer detail soon. shift: the full cell is 2^shift wide

#ifdef ASKS
void ask(uint node, uint is, uint then, uvec3 p, int cube, int size, bool urgent) {       // this detail is missing: put it on the list, once. The node is 2^size units wide
    if (nodes[node].z != is || atomicCompSwap(nodes[node].z, is, then) != is) return;
    uint i = urgent ? atomicAdd(control.asked, 1u) : atomicAdd(control.late, 1u);
    if (i < WISH_PART) wish[urgent ? i : WISH_PART + i] = in_wish(p, cube, node, size);
    else { nodes[node].z = is; atomicAdd(control.asked_lost, 1u); }
}
#endif

// Which child of a node belongs to cell (word, bit)? 0: nobody knows yet. Only a cube of the chain says that.
uint child(uint node, uvec4 n, bool high, uint bit) {
    if (node < TOPS) return ways.link[node * 64u + bit + (high ? 32u : 0u)];
    uint below = (1u << bit) - 1u;
    return n.z + (high ? uint(bitCount(n.x) + bitCount(n.y & below)) : uint(bitCount(n.x & below)));
}

// The node that holds both the eye of the camera and the place p. Everything above it needs no reading.
int common_with(int f, uvec3 p) {
    uvec3 other = CUBE(f).eye.xyz ^ p;
    return max(findMSB(other.x | other.y | other.z) & ~1, int(ways.path_low[f]));
}

// How far a ray goes until it is above the highest stone there is, in units of cube f. x: where it begins, from the eye. from: before that, it is still outside. 0: it meets nothing.
float leaves(vec3 x, vec3 d, int f, out float from) {
    vec4 up = CUBE(f).up;
    vec3 q = x * up.w, p = up.xyz + q;
    vec3 beside = cross(p, d);                                                  // how near it passes to the middle of the planet
    float c = CUBE(f).sky.y + 2.0 * dot(up.xyz, q) + dot(q, q), b = dot(p, d), root = CUBE(f).sky.z - dot(beside, beside);
    from = 0.0;
    if (c > 0.0) {
        if (b >= 0.0 || root <= 0.0) return 0.0;
        root = sqrt(root);
        from = c / (root - b) / up.w;
        return (root - b) / up.w;
    }
    root = sqrt(max(root, 0.0));
    return min((b > 0.0 ? -c / (b + root) : root - b) / max(up.w, 1e-37), 1e37);
}

// from, f: where the ray starts, in cube f. d: its way. t: how far from there it begins. A cell is small enough when it is <= size0 + size1 * t.
// shift: the ray begins in the node around the eye of the camera whose cells are 2^shift large. 30: the whole cube.
// GOES_ON: where detail is missing, the ray asks for it and then goes on, a few cells further. Behind a coarse hill stands the next coarse one, and else they
// would be asked for one after the other. For rays that only look ahead.
Found walk(uvec3 from, int f, vec3 d, float t, float size0, float size1, int shift) {
#ifdef GOES_ON
    Found first = Found(SKY, 0u, false, 0, 0, 0, 0);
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
    int steps = 0, reads = 1;
    float enters, sky = leaves(vec3(ivec3(from - CUBE(f).eye.xyz)), d, f, enters);
    if (sky <= t) return Found(SKY, 0u, false, 0, 0, 0, f);
    if (enters > t) {                                                           // from far away: the ray jumps to the highest stone. In which cube is that?
        t = enters * 0.9999;
        shift = 30;
        while (t > 5.0e8 && f < CUBE(0).more.z - 1) {
            from = CUBE(f + 1).eye.xyz + uvec3(ivec3(from - CUBE(f).eye.xyz) >> 16);
            f++; t *= exp2(-16.0); size0 *= exp2(-16.0); sky *= exp2(-16.0);
        }
    }
    vec3 edge = mix(vec3(from), vec3(~from), plus) * inv;                       // where the cube ends
    float end = min(2.0e9, 0.999 * min(edge.x, min(edge.y, edge.z)));
    uvec3 p = from + uvec3(ivec3(floor(d * t)));
    int known = shift;                                                          // from here up, the nodes around the ray are those around the eye
    uint node = ways.path[f * 16 + (shift >> 1)];
    uvec4 n = nodes[node];
    bool away = false;
    uint now = uint(pc.stamp);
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
            if (enough) return Found(t, n.w, false, steps, reads, shift, f);
            bool passed = false;
            if (n.z < FIRST_CHILD) {
#ifdef ASKS
                if (n.z == LAST) ask(node, LAST, SPLIT, p, f, shift + 2, float(low) > 8.0 * (size0 + size1 * t));
#endif
                STOP(Found(t, n.w, true, steps, reads, shift, f))
                passed = true;
            }
            if (!passed) {
            uint next = child(node, n, high, bit);
            uvec4 m = nodes[next];
            reads++;
            if (next == 0u || m.z < LAST) {
#ifdef ASKS
                if (next != 0u) ask(next, NEW, ASKED, p, f, shift, float(low) > 8.0 * (size0 + size1 * t));
#endif
                STOP(Found(t, n.w, true, steps, reads, shift, f))
                passed = true;
            }
            if (!passed) {
#ifdef ASKS
            if (STAMP_OF(m.w) != now) nodes[next].w = m.w & 0x1ffffffu | now << 25; // somebody still looks at it: it is not forgotten (sweep.comp)
#endif
            above[shift >> 1] = node;
            node = next; n = m; shift -= 2;
            continue;
            }
            }
        }
        // Empty. The larger the empty cell around us, the longer the step.
        if ((n.x | n.y) == 0u) low = shift < 30 ? (4u << shift) - 1u : ~0u;
        else if ((word >> ((c.x & 2u) | (c.y & 2u) << 2) & 0x00330033u) == 0u) low = (2u << shift) - 1u;
        uvec3 one = p & ~uvec3(low), to = p | uvec3(low);
        vec3 wall = mix(vec3(from - one), vec3(to - from) + 1.0, plus) * inv;
        t = min(wall.x, min(wall.y, wall.z));
        steps++;
        if (t > sky) { away = true; break; }
        if (t > end) {                                                          // into the next cube
            if (f + 1 >= CUBE(0).more.z) { away = true; break; }
            from = CUBE(f + 1).eye.xyz + uvec3(ivec3(from - CUBE(f).eye.xyz) >> 16);
            f++;
            t = min(t, end * 1.002) * exp2(-16.0); size0 *= exp2(-16.0); sky = sky < 1e36 ? sky * exp2(-16.0) : leaves(vec3(ivec3(from - CUBE(f).eye.xyz)), d, f, enters);
            edge = mix(vec3(from), vec3(~from), plus) * inv;
            end = min(2.0e9, 0.999 * min(edge.x, min(edge.y, edge.z)));
            p = from + uvec3(ivec3(floor(d * t)));
            shift = known = common_with(f, p);
            node = ways.path[f * 16 + (shift >> 1)];
            n = nodes[node];
            reads++;
            continue;
        }
        uvec3 q = clamp(from + uvec3(ivec3(floor(d * t))), one, to);
        bvec3 through = lessThanEqual(wall, vec3(t));
        q = mix(q, mix(one - 1u, to + 1u, plus), through);
        uvec3 other = p ^ q;
        int h = findMSB(other.x | other.y | other.z);
        p = q;
        if (h >= shift + 2) {                                                   // out of this node: up to the one that holds both places
            shift = h & ~1;
            if (shift >= known) { known = shift; node = ways.path[f * 16 + (shift >> 1)]; }
            else node = above[shift >> 1];
            n = nodes[node];
            reads++;
        }
    }
#ifdef GOES_ON
    if (first.missing) { first.steps = steps; first.reads = reads; return first; }
#endif
    // A ray that skims over ridge after ridge and still has not left after so many steps sees stone. Up to 0.1.3 it saw the sky: thin black slits below the horizon.
    if (!away) return Found(t, n.w, false, steps, reads, shift, f);
    return Found(SKY, 0u, false, steps, reads, 0, f);
}
// The cube, the place and the node where a ray from the eye begins that starts after 2^deep units of the smallest cube.
Found walk_from_eye(vec3 d, float deep, float size1) {
    int f = cube_at(deep);
    float t = in_cube(deep, f);
    uvec3 eye = CUBE(f).eye.xyz;
    return walk(eye, f, d, t, 0.0, size1, common_with(f, eye + uvec3(ivec3(floor(d * t)))));
}
float deep_in(Found f) { return log2(f.t) + 16.0 * float(f.cube); }           // logarithm of units of the smallest cube
