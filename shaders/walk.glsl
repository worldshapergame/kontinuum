// A ray walks through the trees of the windows. It stops at the first full cell that is not larger than a pixel there.
// Places are whole numbers, so nothing shakes; only distances from the eye are fractions.
#include "common.glsl"

struct Found { float t; uint look; bool missing; int steps, reads, shift, window; };    // t: units of this window. missing: there will be finer detail soon. shift: the full cell is 2^shift wide

#ifdef ASKS
void ask(uint node, uint is, uint then, uvec3 p, int window, int size, bool urgent) {   // this detail is missing: put it on the list, once. The node is 2^size units wide
    if (nodes[node].z != is || atomicCompSwap(nodes[node].z, is, then) != is) return;
    uint i = urgent ? atomicAdd(control.asked, 1u) : atomicAdd(control.late, 1u);
    if (i < WISH_PART) wish[urgent ? i : WISH_PART + i] = uvec4(p, pack_node(node, window, size));
    else { nodes[node].z = is; atomicAdd(control.asked_lost, 1u); }
}
// A hand has changed what is in this node. The ray that comes first puts it on the list; the others see OLD, too, until it is made again, so nobody asks for a node inside it. That
// matters: a node that is made again moves the ones below it, and nothing else may touch them at the same time.
void ask_again(uint node, uvec3 p, int window, int size) {
    if (control.again_next >= control.again_room || (atomicOr(nodes[node].w, LISTED) & LISTED) != 0u) return;
    uint i = atomicAdd(control.again_next, 1u);
    if (i < control.again_room) wish[AT_NEXT + AGAIN_FIRST + i] = uvec4(p, pack_node(node, window, size));
    else atomicAnd(nodes[node].w, ~LISTED);
}
#endif
bool met_old = false;                                                             // the last ray went through stone that has to be made again

// Which child of a node belongs to cell (word, bit)?
uint child(uvec4 n, bool high, uint bit) {
    uint below = (1u << bit) - 1u;
    return n.z + (high ? uint(bitCount(n.x) + bitCount(n.y & below)) : uint(bitCount(n.x & below)));
}

// Space is empty but for a few balls: the planet with everything on it, and the sun. From where to where is a ray in one of them? from: where it begins, seen from the eye.
vec2 through(vec4 ball, float size, vec3 from, vec3 d) {
    vec3 c = ball.xyz - from, beside = c - d * dot(c, d);
    float b = dot(c, d), off = length(beside), out_by = ball.w - 2.0 * dot(ball.xyz, from) + dot(from, from);      // below 0: it begins inside
    if (off >= size || out_by > 1e35) return vec2(SKY, -1.0);
    float half_of = sqrt((size - off) * (size + off));
    if (out_by < 0.0) return vec2(0.0, b > 0.0 ? b + half_of : -out_by / (half_of - b));
    return b > 0.0 ? vec2(out_by / (b + half_of), b + half_of) : vec2(SKY, -1.0);
}

// j: the window where the ray begins. from: where, seen from the eye. d: its direction. t: from here on, all in units of the window. A cell is small enough when it is <= size0 + size1 * t.
// Where a window ends, or where its stone is not made yet and the next one knows it well enough, the ray goes on in the next.
// GOES_ON: where detail is missing, the ray asks for it and then goes on, a few cells further. Behind a coarse hill stands the next coarse one, and else they
// would be asked for one after the other. For rays that only look ahead, and for those to the sun.   DARK: looks only for shadow, not for the sun itself.
// Light rays need no more than two windows, at least 10^5 times as far as what they light: all places that one sees at once share the rest of the way, and native/far.cpp has gone it already.
// most_windows: after so many more, that answer counts (to_sun), or how the ground lies there as a whole.
// Between two windows that are no neighbours (gap.w) lies more than anybody can tell apart. There a ray meets the skyline that native/far.cpp has made, or it passes.
bool under_skyline(vec3 d) {
    vec3 up = cameras[pc.now].home.yzw;
    float rise = dot(d, up), u = dot(d, P.side.xyz), v = dot(d, cross(up, P.side.xyz)), l = sqrt(u * u + v * v), s = abs(u) + abs(v);
    if (l < 1e-6) return rise < 0.0;
    float p = (v >= 0.0 ? 1.0 - u / s : 3.0 + u / s) * 8.0;
    int q = min(int(p), 31), r = q + 1 & 31;
    return rise < l * mix(P.skyline[q >> 2][q & 3], P.skyline[r >> 2][r & 3], p - float(q));
}
int most_windows = 99;
bool to_sun = false;
Found walk(int j, vec3 from, vec3 d, float t, float size0, float size1) {
#ifdef GOES_ON
    Found first = Found(SKY, 0u, false, 0, 0, 0, 0);
    int more = 6;
    float most = 1e20;
#define STOP(what) { if (!first.missing) { first = what; most = t + 8.0 * float(low); } if (--more == 0 || t > most) { first.steps = steps; first.reads = reads; return first; } }
#define OUTWARD { float over = P.win[j].next; t *= over; from *= over; size0 *= over; most *= over; j++; }      // to the next window
#else
#define STOP(what) return what;
#define OUTWARD { float over = P.win[j].next; t *= over; from *= over; size0 *= over; j++; }
#endif
    uint above[16], age = now_age() << AGE_AT;
    d = mix(d, vec3(1e-9), lessThan(abs(d), vec3(1e-9)));
    vec3 inv = abs(1.0 / d);
    bvec3 plus = greaterThan(d, vec3(0.0));
    int all = int(P.windows) - 1, last = min(all, j + most_windows), steps = 0, reads = 0, shift = 30, known = 30, path_at = 0;
    float cube = 0.0, end = 0.0;                                                // where the window ends, and where the ray leaves the ball
    uvec3 eye = uvec3(0u), p = uvec3(0u);
    uint node = 0u;
    uvec4 n = uvec4(0u);
    bool away = false, enter = true;
    int under = -1;                                                             // inside an OLD node that is 2^under units wide
    met_old = false;
    for (int guard = 0; guard < 2048; guard++) {
        if (enter) {
            uvec3 home = P.win[j].eye;
            eye = home + uvec3(ivec3(floor(from)));
            vec3 edge = mix(vec3(eye), vec3(~eye), plus) * inv;
            cube = min(2.0e9, 0.999 * min(edge.x, min(edge.y, edge.z)));
            vec2 s = through(P.win[j].ball, P.win[j].ball_size, from, d);
            if (s.y <= t) s.x = SKY;
#ifndef DARK
            vec2 q = through(P.win[j].sun, P.win[j].sun_size, from, d);
            if (q.y > t && (s.x == SKY || q.x < s.x)) s = q;
#endif
            if (max(t, s.x) >= cube) {                                          // nothing in this window, or nothing more
                bool gap = P.win[j].gap.w > 0.0, under = gap ? under_skyline(d) : dot(P.win[j].gap.xyz, d) < 0.0;
                if (j == last || (gap && (under || to_sun))) { away = j == all || (to_sun ? P.win[j].free_way > 0.5 : !under); shift = 30; break; }
                t = max(t, s.x == SKY ? cube : s.x);
                OUTWARD
                if (gap) t = max(t, 16384.0);                                   // as if it came from the window before: around the eye itself the stone is in all cells
                continue;
            }
            t = max(t, s.x);
            end = min(cube, s.y);
            p = eye + uvec3(ivec3(floor(d * t)));
            uvec3 other = home ^ p;
            shift = max(findMSB(other.x | other.y | other.z) & ~1, int(control.path_low[j]));
            known = shift;                                                      // from here up, the nodes around the ray are those around the eye. Everything above needs no reading
            under = int(control.path_old[j]) - 1;
            if (shift >= under) under = -1; else met_old = true;
            path_at = j * 16;
            node = control.path[path_at + (shift >> 1)];
            n = nodes[node];
            reads++;
            enter = false;
        }
        uvec3 c = p >> shift & 3u;
        bool high = c.z > 1u;
        uint word = high ? n.y : n.x, bit = c.x | c.y << 2 | (c.z & 1u) << 4;
        uint low = (1u << shift) - 1u;                                          // the bits inside this cell
        if ((word >> bit & 1u) != 0u) {
            float fits = size0 + size1 * t;
            bool enough = float(low) < fits;
#ifdef GOES_ON
            if (enough && first.missing) {
#ifdef DARK
                return Found(t, n.w, false, steps, reads, shift, j);            // whatever is missing before it: this is shadow
#endif
                first.steps = steps; first.reads = reads; return first;
            }
#endif
            if (enough) return Found(t, n.w, false, steps, reads, shift, j);
            bool passed = false;
            uint next = 0u;
            uvec4 m = uvec4(0u);
            if (n.z < FIRST_CHILD) {
#ifdef ASKS
                if (n.z == LAST) ask(node, LAST, SPLIT, p, j, shift + 2, float(low) > 8.0 * fits);
#endif
                passed = true;
            } else {
                next = child(n, high, bit);
                m = nodes[next];
                reads++;
                if (m.z < LAST) {
#ifdef ASKS
                    ask(next, NEW, ASKED, p, j, shift, float(low) > 8.0 * fits);
#endif
                    passed = true;
                }
            }
            if (!passed) {
                if ((m.w & OLD) != 0u && under < 0) {
                    met_old = true; under = shift;
#ifdef ASKS
                    ask_again(next, p, j, shift);
#endif
                }
#ifdef ASKS
                if ((m.w & 63u << AGE_AT) != age && (m.w & OLD) == 0u) nodes[next].w = m.w & ~(63u << AGE_AT) | age;       // somebody was here: it is not forgotten yet
#endif
                above[shift >> 1] = node;
                node = next; n = m; shift -= 2;
                continue;
            }
            if (float(low) > 8.0 * fits && j < last && P.win[j].gap.w == 0.0 && fits * P.win[j].next > 0.7) {       // the next window knows this place, too, and well enough
                OUTWARD
                enter = true;
                continue;
            }
            STOP(Found(t, n.w, true, steps, reads, shift, j))
        }
        // Empty. The larger the empty cell around us, the longer the step.
        if ((n.x | n.y) == 0u) low = shift == 30 ? 0xffffffffu : (4u << shift) - 1u;
        else if ((word >> ((c.x & 2u) | (c.y & 2u) << 2) & 0x00330033u) == 0u) low = (2u << shift) - 1u;
        uvec3 a = p & ~uvec3(low), b = p | uvec3(low);
        vec3 wall = mix(vec3(eye - a), vec3(b - eye) + 1.0, plus) * inv;
        t = min(wall.x, min(wall.y, wall.z));
        steps++;
        if (t > end) { enter = true; continue; }                                // out of the ball or the window: the other ball, or the next window
        uvec3 q = clamp(eye + uvec3(ivec3(floor(d * t))), a, b);
        bvec3 out_there = lessThanEqual(wall, vec3(t));
        q = mix(q, mix(a - 1u, b + 1u, plus), out_there);
        uvec3 other = p ^ q;
        int h = findMSB(other.x | other.y | other.z);
        p = q;
        if (h >= shift + 2) {                                                   // out of this node: up to the one that holds both places
            shift = h & ~1;
            if (shift >= under) under = -1;
            if (shift >= known) { known = shift; node = control.path[path_at + (shift >> 1)]; }
            else node = above[shift >> 1];
            n = nodes[node];
            reads++;
        }
    }
#ifdef GOES_ON
    if (first.missing) {
#ifdef DARK
        if (away) first.t = SKY;                                                // nothing but stone that is not fine yet: probably sun, see sun.comp
#endif
        first.steps = steps; first.reads = reads; return first;
    }
#endif
    // A ray that skims over ridge after ridge and still has not left after so many steps sees stone. Up to 0.1.3 it saw the sky: thin black slits below the horizon.
    if (!away) return Found(t, n.w, false, steps, reads, shift, j);
    return Found(SKY, 0u, false, steps, reads, 0, j);
}
