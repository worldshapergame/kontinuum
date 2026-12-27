// Stage 1: a ray walks through the tree, as in Stage 0 (shaders/walk.glsl). New: when it has gone far, it goes on in the next window, where everything is 65,536 times smaller. And it
// knows the ball that holds all stone: outside of it there is nothing to look for.
struct Found { float t; uint look; bool missing; int steps, reads, shift, g; uint node; };      // t: steps of window g. missing: there will be finer detail soon. shift: the full cell is 2^shift wide

#ifdef ASKS
void ask(uint node, uint is, uint then, uvec3 p, int g, int size, bool urgent) {       // this detail is missing: put it on the list, once. The node is 2^size steps wide
    if (nodes[node].z != is || atomicCompSwap(nodes[node].z, is, then) != is) return;
#ifdef FOR_LIGHT
    uint i = urgent ? atomicAdd(control.asked_light, 1u) : atomicAdd(control.late, 1u), at = urgent ? AT_LIGHT : AT_LATE, most = HALF_PART;
#else
    uint i = urgent ? atomicAdd(control.asked, 1u) : atomicAdd(control.late, 1u), at = urgent ? 0u : AT_LATE, most = urgent ? WISH_PART : HALF_PART;
#endif
    if (i < most) wish[at + i] = uvec4(p, pack_node(node, g, size));
    else { nodes[node].z = is; atomicAdd(control.asked_lost, 1u); }
}
void ask_copy(uint node, uint z) {                                              // its children lie in the old half: they shall move
    if (atomicCompSwap(nodes[node].z, z, z | COPY) != z) return;
    uint i = atomicAdd(control.copies, 1u);
    if (i < uint(pc.copies)) wish[AT_COPY + i] = uvec4(node, z, bitCount(nodes[node].x) + bitCount(nodes[node].y), 0u);
    else nodes[node].z = z;
}
void keep(uint node, uvec4 n) {                                                 // the same for nodes that no ray goes through, because it begins below them
    if ((pc.flags & 1024) == 0 || n.z < FIRST_CHILD || (n.z & COPY) != 0u) return;
    uint half_now = (pc.flags & 512) != 0 ? control.half_size : 0u;
    if ((n.z & control.half_size) != half_now) ask_copy(node, n.z);
}
#endif

uint child(uvec4 n, bool high, uint bit) {                                      // which child of a node belongs to cell (word, bit)?
    uint below = (1u << bit) - 1u;
    return (n.z & ~COPY) + (high ? uint(bitCount(n.x) + bitCount(n.y & below)) : uint(bitCount(n.x & below)));
}
int common_with(int g, uvec3 home, uvec3 p) {                                   // the node that holds both the eye and the place p. Everything above it needs no reading
    uvec3 other = home ^ p;
    return max(findMSB(other.x | other.y | other.z) & ~1, int(control.path_low[g]));
}
// GOES_ON: a ray goes on behind stone that is not made yet, and asks for what is missing there, too: the first such place is the answer. GUESSES: and when nothing but such places was
// in its way, its t is SKY: probably the way is free.
#ifdef GUESSES
#define GUESSED first.t = SKY;
#define MAY_ASK more > 4                                                         // only for the first two
#else
#define GUESSED
#define MAY_ASK true
#endif
#ifdef GOES_ON
#define STOP(what) { if (!first.missing) { first = what; most = t + 8.0 * float(low); last_g = g; } if (--more == 0 || t > most || g != last_g) { GUESSED first.steps = steps; first.reads = reads; return first; } }
#else
#define STOP(what) return what;
#endif

#define WINDOW_END 536870912.0                                                  // 2^29 steps: from here on the ray is in the next window
float end_of(float leaves, int g) { float most = g == LAST_WINDOW ? 2.0e9 : WINDOW_END, unit = far_unit(g); return leaves >= most * unit ? most : leaves / unit; }
// from (and the part of a step): where the ray begins, in window g. d: its way. t: how far along it the work begins, in steps. A cell is small enough when it is <= size0 + size1 * t steps.
// leaves: behind this there is no stone, far units.
Found walk(int g, uvec3 from, vec3 part, vec3 d, float t, float size0, float size1, float leaves) {
    d = mix(d, vec3(1e-9), lessThan(abs(d), vec3(1e-9)));
    vec3 inv = abs(1.0 / d);
    bvec3 plus = greaterThan(d, vec3(0.0));
    int steps = 0, reads = 1;
#ifdef ASKS
    uint half_now = (pc.flags & 512) != 0 ? control.half_size : 0u, half_mask = (pc.flags & 1024) != 0 ? control.half_size : 0u;
#endif
#ifdef GOES_ON
    Found first = Found(SKY, 0u, false, 0, 0, 0, 0, 0u);
    int more = 6, last_g = g;
    float most = SKY;
#endif
    uint above[16];
    // Where the ray is now.
    uvec3 home = world.windows[g].eye.xyz, p = from + uvec3(ivec3(floor(part + d * t)));
    int known_from = min(common_with(g, home, p), 30), shift = known_from;
    uint node = control.path[16 * g + (shift >> 1)];
    uvec4 n = nodes[node];
    float end = end_of(leaves, g);
    for (int guard = 0; guard < 2048; guard++) {
        uvec3 c = p >> uint(shift) & 3u;
        bool high = c.z > 1u;
        uint word = high ? n.y : n.x, bit = c.x | c.y << 2 | (c.z & 1u) << 4;
        uint low = (1u << uint(shift)) - 1u;                                    // the bits inside this cell
        if ((word >> bit & 1u) != 0u) {
            float fine = size0 + size1 * t;
            bool enough = float(low) < fine;
#ifdef GOES_ON
            if (enough && first.missing) { first.steps = steps; first.reads = reads; return first; }
#endif
            if (enough) return Found(t, n.w, false, steps, reads, shift, g, node);
            bool passed = false;
            uint next = 0u;
            if (n.z < FIRST_CHILD) {
                if (n.z == TABLE) next = control.table[64u * uint(g) + bit + (high ? 32u : 0u)];
                if (next == 0u || (next & GAP) != 0u) {
#ifdef ASKS
                    if (n.z == LAST && MAY_ASK) ask(node, LAST, SPLIT, p, g, shift + 2, float(low) > 8.0 * fine);
#endif
                    STOP(Found(t, n.w, true, steps, reads, shift, g, node))
                    passed = true;
                }
            } else {
                next = child(n, high, bit);
#ifdef ASKS
                if ((n.z & half_mask) != (half_now & half_mask) && (n.z & COPY) == 0u) ask_copy(node, n.z);
#endif
            }
            if (!passed) {
                uvec4 m = nodes[next];
                reads++;
                if (m.z < LAST) {
#ifdef ASKS
                    if (MAY_ASK) ask(next, NEW, ASKED, p, g, shift, float(low) > 8.0 * fine);
#endif
                    STOP(Found(t, n.w, true, steps, reads, shift, g, node))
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
        if ((n.x | n.y) == 0u) low = (4u << uint(shift)) - 1u;
        else if ((word >> ((c.x & 2u) | (c.y & 2u) << 2) & 0x00330033u) == 0u) low = (2u << uint(shift)) - 1u;
        uvec3 lower = p & ~uvec3(low), upper = p | uvec3(low);
        vec3 wall = mix(vec3(from - lower) + part, vec3(upper - from) + 1.0 - part, plus) * inv;
        t = min(wall.x, min(wall.y, wall.z));
        steps++;
        if (t > end) {
            bool away = g == LAST_WINDOW || end < WINDOW_END;
            if (away) {
#ifdef GOES_ON
                if (first.missing) { GUESSED first.steps = steps; first.reads = reads; return first; }
#endif
                return Found(SKY, 0u, false, steps, reads, 0, g, 0u);
            }
            // On to the next window.
            vec3 off = vec3(ivec3(from - home)) + part;
            g++;
            t *= 1.0 / 65536.0; size0 *= 1.0 / 65536.0; off = off * (1.0 / 65536.0) + world.windows[g].part.xyz;
            home = world.windows[g].eye.xyz;
            from = home + uvec3(ivec3(floor(off))); part = fract(off);
            end = end_of(leaves, g);
            p = from + uvec3(ivec3(floor(part + d * t)));
            known_from = min(common_with(g, home, p), 30); shift = known_from;
            node = control.path[16 * g + (shift >> 1)];
            n = nodes[node];
            reads++;
            continue;
        }
        uvec3 q = clamp(from + uvec3(ivec3(floor(part + d * t))), lower, upper);
        bvec3 through = lessThanEqual(wall, vec3(t));
        q = mix(q, mix(lower - 1u, upper + 1u, plus), through);
        uvec3 other = p ^ q;
        int h = findMSB(other.x | other.y | other.z);
        p = q;
        if (h >= shift + 2) {                                                   // out of this node: up to the one that holds both places
            shift = h & ~1;
            if (shift >= known_from) { known_from = shift; node = control.path[16 * g + (shift >> 1)]; }
            else node = above[shift >> 1];
            n = nodes[node];
            reads++;
        }
    }
    // A ray that skims over ridge after ridge and still has not left after so many steps sees stone.
    return Found(t, n.w, false, steps, reads, shift, g, node);
}
