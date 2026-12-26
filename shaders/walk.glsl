// A ray walks through the tree. It stops at the first full cell that is not larger than a pixel there.
// Places are whole numbers, so nothing shakes; only distances from the beginning of the ray are fractions. When a ray gets far, it goes on in the next band, where numbers count 65,536 times larger steps.
#include "common.glsl"

struct Found { float t; uint look; bool missing; int steps, reads, shift, band; };       // t: in units of `band`. missing: there will be finer detail soon. shift: the full cell is 2^shift wide

#ifdef ASKS
void ask(uint node, uint is, uint then, int band, uvec3 p, int size, bool urgent) {       // this detail is missing: put it on the list, once. The node is 2^size units wide
    if (nodes[node].z != is || atomicCompSwap(nodes[node].z, is, then) != is) return;
    uint i = urgent ? atomicAdd(control.asked, 1u) : atomicAdd(control.late, 1u);
    if (i < WISH_PART) wish[urgent ? i : WISH_PART + i] = uvec4(p & ~3u | uvec3(band, band >> 2, band >> 4) & 3u, pack_node(node, size));
    else { nodes[node].z = is; atomicAdd(control.asked_lost, 1u); }
}
#endif

#ifdef MARKS
bool marks = false;                                                             // this ray tells the memory what is still looked at: one of eight does
void mark(uint node) { uint w = owner[node >> 2]; if (w >> 23 != STAMP) owner[node >> 2] = OWNED_BY(w) | STAMP << 23; }
#endif

// Which child of a node belongs to cell (word, bit)?
uint child(uvec4 n, bool high, uint bit) {
    uint below = (1u << bit) - 1u;
    return n.z + (high ? uint(bitCount(n.x) + bitCount(n.y & below)) : uint(bitCount(n.x & below)));
}

#ifndef TOPS_ONLY
// The node that holds both the eye and the place p. Everything above it needs no reading.
int common_with(int band, uvec3 home, uvec3 p) {
    uvec3 other = home ^ p;
    return max(findMSB(other.x | other.y | other.z) & ~1, int(tops[band * 96 + 82]));
}
// The window of a band is like a node with cells of 2^30 units. It has the number 0.
uvec4 node_at(int band, uint node) { return node == 0u ? uvec4(tops[band * 96 + 80], tops[band * 96 + 81], FIRST_CHILD, tops[band * 96 + 83]) : nodes[node]; }
uint around_eye(int band, int shift) { return shift >= 30 ? 0u : tops[band * 96 + 64 + (shift >> 1)]; }

// Where does a ray begin that starts t units of the first band from the eye? Changes t to units of the band that it gives back.
int band_for(inout float t) {
    int band = cameras[pc.now].info.x;
    while (t >= BAND_END && band < cameras[pc.now].info.y) { t *= 1.0 / 65536.0; band++; }
    return band;
}
float to_picture(float t, int band) {                                           // units of a band -> units of the picture
    return min(t * exp2(float(min(16 * (band - cameras[pc.now].info.x), 100))) / cameras[pc.now].right.w, FARTHEST);
}
// Where a ray from place e meets the ball that holds all stone, and where it leaves it. In radii of the moon.
bool meets_ball(vec3 e, vec3 d, out float from, out float to) {
    float middle = -dot(e, d), most = cameras[pc.now].ball.w;
    vec3 beside = e + d * middle;
    float half_way = most * most - dot(beside, beside);
    from = to = 0.0;
    if (half_way < 0.0) return false;
    half_way = sqrt(half_way);
    from = max(middle - half_way, 0.0); to = middle + half_way;
    return to > 0.0;
}

// o, d: the ray, o in the window of `band`. t: where it starts. A cell is small enough when it is <= size0 + size1 * t. exit: where it leaves the ball, in radii.
// stop: where the ray would go on in this band it ends instead, and gives it back with shift -1.
// shift: the ray begins in the node around the eye whose cells are 2^shift large. 30: the whole window.
// GOES_ON: where detail is missing, the ray asks for it and then goes on, a few cells further. Behind a coarse hill stands the next coarse one, and else they
// would be asked for one after the other. For rays that only look ahead.
Found walk(int band, uvec3 o, vec3 d, float t, float size0, float size1, int shift, float exit, int stop) {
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
    float leave = exit * uintBitsToFloat(EYE_IN(band).w);                       // where the ball ends
    float end = min(leave, BAND_END);
    int last = cameras[pc.now].info.y;
    uvec3 p = o + uvec3(ivec3(floor(d * t)));
    int known = shift;                                                          // from here up, the nodes around the ray are those around the eye
    uint node = around_eye(band, shift);
    uvec4 n = node_at(band, node);
    int steps = 0, reads = 1;
    bool away = t > leave;
    for (int guard = 0; guard < 4096 && !away; guard++) {
        uvec3 c = p >> shift & 3u;
        bool high = c.z > 1u;
        uint word = high ? n.y : n.x, bit = c.x | c.y << 2 | (c.z & 1u) << 4;
        uint low = (1u << shift) - 1u;                                          // the bits inside this cell
        if ((word >> bit & 1u) != 0u) {
            bool enough = float(low) < size0 + size1 * t;
#ifdef GOES_ON
            if (enough && first.missing) { first.steps = steps; first.reads = reads; return first; }
#endif
            if (enough) return Found(t, n.w, false, steps, reads, shift, band);
            bool passed = false;
            if (n.z < FIRST_CHILD) {
#ifdef ASKS
                if (n.z == LAST) ask(node, LAST, SPLIT, band, p, shift + 2, float(low) > 8.0 * (size0 + size1 * t));
#endif
                STOP(Found(t, n.w, true, steps, reads, shift, band))
                passed = true;
            }
            if (!passed) {
            uint next = node == 0u ? tops[band * 96 + int(bit) + (high ? 32 : 0)] : child(n, high, bit);
            uvec4 m = next == 0u ? uvec4(0u) : nodes[next];
            reads++;
            if (m.z < LAST) {
#ifdef ASKS
                if (next != 0u) ask(next, NEW, ASKED, band, p, shift, float(low) > 8.0 * (size0 + size1 * t));
#endif
                STOP(Found(t, n.w, true, steps, reads, shift, band))
                passed = true;
            }
            if (!passed) {
            above[shift >> 1] = node;
            node = next; n = m; shift -= 2;
#ifdef MARKS
            if (marks) mark(node);
#endif
            continue;
            }
            }
        }
        // Empty. The larger the empty cell around us, the longer the step.
        if ((n.x | n.y) == 0u) low = (4u << shift) - 1u;
        else if ((word >> ((c.x & 2u) | (c.y & 2u) << 2) & 0x00330033u) == 0u) low = (2u << shift) - 1u;
        uvec3 from = p & ~uvec3(low), to = p | uvec3(low);
        vec3 wall = mix(vec3(o - from), vec3(to - o) + 1.0, plus) * inv;
        t = min(wall.x, min(wall.y, wall.z));
        if (t > end) {
            if (t > leave || band == last) { away = true; break; }
            o = (o >> 16) + LIFT_IN(band).xyz;                                  // on in the next band
            band++;
            if (band == stop) { shift = -1; away = true; break; }
            t *= 1.0 / 65536.0; size0 *= 1.0 / 65536.0;
            leave = exit * uintBitsToFloat(EYE_IN(band).w); end = min(leave, BAND_END);
            p = o + uvec3(ivec3(floor(d * t)));
            shift = known = common_with(band, EYE_IN(band).xyz, p);
            node = around_eye(band, shift);
            n = node_at(band, node);
            steps++; reads++;
            continue;
        }
        uvec3 q = clamp(o + uvec3(ivec3(floor(d * t))), from, to);
        bvec3 through = lessThanEqual(wall, vec3(t));
        q = mix(q, mix(from - 1u, to + 1u, plus), through);
        steps++;
        uvec3 other = p ^ q;
        int h = findMSB(other.x | other.y | other.z);
        p = q;
        if (h >= shift + 2) {                                                   // out of this node: up to the one that holds both places
            shift = h & ~1;
            if (shift >= known) { known = shift; node = around_eye(band, shift); }
            else node = above[shift >> 1];
            n = node_at(band, node);
            reads++;
        }
    }
#ifdef GOES_ON
    if (first.missing) { first.steps = steps; first.reads = reads; return first; }
#endif
    // A ray that skims over ridge after ridge and still has not left after so many steps sees stone. Up to 0.1.3 it saw the sky: thin black slits below the horizon.
    if (!away) return Found(t, n.w, false, steps, reads, shift, band);
    return Found(SKY, 0u, false, steps, reads, min(shift, 0), band);
}
// A ray from the eye. `from`: units of the picture, where it begins.
Found walk_from_eye(vec3 d, float from, float size0, float size1, bool whole) {
    Camera c = cameras[pc.now];
    float enter, leave;
    if (!meets_ball(c.ball.xyz, d, enter, leave)) return Found(SKY, 0u, false, 0, 0, 0, 0);
    float t = max(from * c.right.w, enter * uintBitsToFloat(EYE_IN(c.info.x).w));
    int band = band_for(t);
    uvec3 eye = EYE_IN(band).xyz;
    return walk(band, eye, d, t, size0, size1, whole ? 30 : common_with(band, eye, eye + uvec3(ivec3(floor(d * t)))), leave, BANDS);
}
#define FREE 1u
#define BLOCKED 2u
// A ray to the sun, from the place `start` in the window of a band. `up_there`: the same place, from the middle of the moon in radii.
Found walk_to_sun(int band, uvec3 start, vec3 sun, vec3 up_there, float size0, float size1) {
    float enter, leave;
    if (!meets_ball(up_there, sun, enter, leave)) return Found(SKY, 0u, false, 0, 0, 0, 0);
    Found f = walk(band, start, sun, 0.0, size0, size1, common_with(band, EYE_IN(band).xyz, start), leave, band + 2);
    if (f.shift == -1) {                                                        // so far out, the way to the sun is the same from every place in the picture: far.comp went there once for all
        uint known = tops[f.band * 96 + 84];
        if (known != FREE) { f.t = 0.0; f.missing = known != BLOCKED; }
    }
    return f;
}
#endif
