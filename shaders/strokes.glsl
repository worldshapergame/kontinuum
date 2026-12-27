// What the hand did, for make.comp. A stroke is a ball that went along a line. It is cut into runs of up to 16 points, and boxes lie around them (native/deep.cpp).
// Carving: the height above the stone is at least how deep a place is inside the stroke. Adding: at most how far outside it is. In the order in which they were drawn. The new
// surface has waves, too, but only those that are shorter than the brush is wide.
struct Run { vec3 from; float radius; uint first, many; bool adds; int own; };      // in steps of this window. from: its first point, seen from HERE.eye_seen's zero. own: its waves are shorter than 2^own
#define MOST_RUNS_HERE 32u
shared uint runs_here, run_here[MOST_RUNS_HERE], pieces_here[MOST_RUNS_HERE], small_adds[2], small_carves[2];       // pieces: which pieces matter for this node. Bit 16: the whole node lies deep inside
shared vec4 centre[8];                                                        // which way the surface looks in the eight cells in the middle, 1: the hand made it

float scale_to(int from, int window) { return exp2(clamp(16.0 * float(from - window), -120.0, 120.0)); }
Run run_of(uint id, int window) {
    vec4 a = strokes[uint(HERE.strokes.y) + id * 2u];
    uvec4 b = floatBitsToUint(strokes[uint(HERE.strokes.y) + id * 2u + 1u]);
    float s = scale_to(int(b.y >> 16), window);
    return Run(a.xyz * s, a.w * s, b.x, b.y & 255u, (b.y & 256u) != 0u, int(b.z) - 16 * window);
}
// From the nearest place on piece g of a run to q.
vec3 from_piece(Run r, uint g, vec3 q) {
    vec3 a = points[r.first + g].xyz * r.radius;
    if (r.many < 2u) return q - a;
    vec3 d = points[r.first + g + 1u].xyz * r.radius - a;
    q -= a;
    float l = dot(d, d);
    return q - d * (l > 0.0 ? clamp(dot(q, d) / l, 0.0, 1.0) : 0.0);
}

// Which runs come near this node? One thread goes through the boxes, then all of them look at the pieces.
void collect(uint i, int window, vec3 to, float c, int size) {
    vec3 at = to + HERE.eye_seen.xyz * scale_to(0, window);
    if (i < MOST_RUNS_HERE) pieces_here[i] = 0u;
    if (i < 2u) small_adds[i] = small_carves[i] = 0u;
    if (i == 0u) {
        uint n = 0u, most = uint(HERE.strokes.w);
        float half_of = 2.0 * c + 1.2 * c;
        for (uint b = 0u, guard = 0u; b < most && guard < 8192u; guard++) {
            vec4 lo = strokes[uint(HERE.strokes.z) + b * 2u], hi = strokes[uint(HERE.strokes.z) + b * 2u + 1u];
            uint after = floatBitsToUint(lo.w), id = floatBitsToUint(hi.w);
            float s = scale_to(int(after >> 24), window);
            after &= 0xffffffu;
            vec3 l = lo.xyz * s - at, h = hi.xyz * s - at;
            if (int(floatBitsToUint(lo.w) >> 24) - window > 5 || any(greaterThan(l, vec3(half_of))) || any(lessThan(h, vec3(-half_of)))) {
                if (int(floatBitsToUint(lo.w) >> 24) - window > 5 && id == 0x7fffffffu) { b++; continue; }        // endlessly large: look inside
                b = after; continue;
            }
            if (max(h.x - l.x, max(h.y - l.y, h.z - l.z)) < 0.5 * c) {            // smaller than half a cell: the cells around it are full, that is all one can see of it here
                uvec3 a = uvec3(clamp(floor((l - 0.3 * c) / c + 2.0), 0.0, 3.0)), z = uvec3(clamp(floor((h + 0.3 * c) / c + 2.0), 0.0, 3.0));
                bool adds = id == 0x7fffffffu || (floatBitsToUint(strokes[uint(HERE.strokes.y) + id * 2u + 1u].y) & 256u) != 0u, carves = id == 0x7fffffffu || !adds;
                for (uint zz = a.z; zz <= z.z; zz++) for (uint yy = a.y; yy <= z.y; yy++) for (uint xx = a.x; xx <= z.x; xx++) {
                    uint k = xx | yy << 2 | zz << 4, bit = 1u << (k & 31u);
                    if (adds) small_adds[k >> 5] |= bit;
                    if (carves) small_carves[k >> 5] |= bit;
                }
                b = after; continue;
            }
            if (id != 0x7fffffffu) {                                              // in the order in which they were drawn; if there are too many, the oldest one goes
                if (n == MOST_RUNS_HERE && id > run_here[0]) { for (uint k = 1u; k < n; k++) run_here[k - 1u] = run_here[k]; n--; }
                if (n < MOST_RUNS_HERE) {
                    uint k = n++;
                    for (; k > 0u && run_here[k - 1u] > id; k--) run_here[k] = run_here[k - 1u];
                    run_here[k] = id;
                }
            }
            b++;
        }
        runs_here = n;
    }
    barrier();
    for (uint s = i; s < runs_here * 16u; s += 64u) {
        uint k = s >> 4, g = s & 15u;
        Run r = run_of(run_here[k], window);
        if (g >= max(r.many, 2u) - 1u) continue;
        float d = length(from_piece(r, g, at - r.from)), reach = 3.5 * c + 0.03 * r.radius + length(at) * 1e-6 + 1.0;
        if (abs(d - r.radius) < reach) atomicOr(pieces_here[k], 1u << g);
        else if (d < r.radius) atomicOr(pieces_here[k], 65536u);
    }
}

// The height at a cell with all strokes. high: without them. lean: which way the surface looks there.
float strokes_at(uint i, int window, vec3 r, vec3 off, float c, int cell, int K, int row, float near_waves[4], float high, inout vec3 lean, inout bool by_hand) {
    vec3 at = r + HERE.eye_seen.xyz * scale_to(0, window);
    float v = high, far = length(r), out_of = exp2(16.0 * float(min(window, 7)));     // steps of the first window in one of this one
    int cover = HERE.salt.w - 1;                                                  // everything around the eye lies deep inside this run, which is larger than any number here
    bool covered = cover >= 0 && log2(far + 4.0 * c) + 16.0 * float(window) < HERE.eye_seen.w;
    if (covered) v = HERE.more[0].w > 0.5 ? -1e30 : 1e30;
    for (uint k = 0u; k < runs_here; k++) {
        uint m = pieces_here[k], id = run_here[k];
        if (covered && int(id) <= cover) continue;
        Run q = run_of(id, window);
        float a = q.adds ? 1e30 : -1e30;
        vec3 way = lean;
        bool large = false;
        if (window < 8) for (int j = 0; j < 8; j++) {                             // seen from very near, a large stroke is nearly flat, and only the processor knows how far away it is
            vec4 l0 = HERE.larges[j * 4], l1 = HERE.larges[j * 4 + 1], l2 = HERE.larges[j * 4 + 2], l3 = HERE.larges[j * 4 + 3];
            if (floatBitsToUint(l3.w) != id + 1u || far > q.radius * 0.0156) continue;
            large = true;
            int own = int(l2.w) - 16 * window, K2 = min(K, own), row2 = (max(K2, FIRST_LONG) - FIRST_LONG) * 3;
            vec4 ta = HERE.windows[window].waves[row2], tb = HERE.windows[window].waves[row2 + 1], tc = HERE.windows[window].waves[row2 + 2], more = HERE.more[j];
            float across = dot(l1.xyz, r), beside = dot(l2.xyz, r);
            float u = l0.w / out_of + tc.w + dot(l0.xyz, r) - 0.5 * l1.w * out_of * (dot(r, r) - across * across - beside * beside);
            u += out_of * (0.5 * dot(l3.xyz * r, r) + more.x * r.x * r.y + more.y * r.x * r.z + more.z * r.y * r.z);
            u -= dot(ta.xyz, r) + 0.5 * dot(tb.xyz * r, r) + tb.w * r.x * r.y + tc.x * r.x * r.z + tc.y * r.y * r.z;
            vec4 some_of = some[clamp(K - K2, 0, 24)];
            u -= near_waves[2] + some_of.w + dot(some_of.xyz, off);
            if (q.adds ? u < a : u > a) { a = u; way = l0.xyz - ta.xyz - some_of.xyz; }
        }
        if (!large) {
            if (m == 0u) continue;
            if ((m & 65536u) != 0u) a = -a;
            else {
                float least = 1e30;
                vec3 out_from = vec3(0.0);
                for (; m != 0u; m &= m - 1u) {
                    vec3 o = from_piece(q, uint(findLSB(m)), at - q.from);
                    float d = dot(o, o);
                    if (d < least) { least = d; out_from = o; }
                }
                least = sqrt(least);
                vec4 some_of = q.own > cell + 4 ? some[clamp(K - q.own, 0, 24)] : vec4(0.0);
                float waves = (q.own > cell + 3 ? near_waves[2] : q.own > cell + 2 ? near_waves[1] : q.own > cell + 1 ? near_waves[0] : 0.0) + some_of.w + dot(some_of.xyz, off);
                a = (q.adds ? least - q.radius : q.radius - least) - waves;
                way = out_from / max(least, 1e-20) * (q.adds ? 1.0 : -1.0) - some_of.xyz;
            }
        }
        if (q.adds ? a < v : a > v) { v = a; lean = way; by_hand = true; }
    }
    return v;
}
bool small_at(uint i, float v, float left) {
    uint bit = 1u << (i & 31u);
    return (small_adds[i >> 5] & bit) != 0u && v > -left || (small_carves[i >> 5] & bit) != 0u && v < left;
}
