// Stage 1: the rule of the kosmos, asked close to the eye. native/place.cpp works out with thousands of digits how high every wave of the ground is at one place near the eye (the
// anchor), how it leans there, and how far each surface is away. Here only the difference between the anchor and a cell is added.
// Wave i is 2^i units of frame 0 long. A surface is a ball or a piece of a brush stroke, minus all waves up to its `longest`:
//    T(x) = z + side * (n * y + y * y * round / 2) - waves,   where y is x without the part along the axis of the stroke
#define RULE rules[EYE.rule]
#define LONGEST_ALL 27          // 2^27 half millimetres = 64 km
#define DIRECT 24               // so many waves are worked out at the node itself, the longer ones are straight there

float tall(int i) { return i + EYE.low >= 22 ? 0.012 : 0.05; }                  // a wave is so high, for each unit of its length: those longer than 2 km are flatter
float chance(uvec3 c, int i) {
    uint k = uint(i + EYE.low);
    uint h = (c.x & 0xffffu) * 0x8da6b343u ^ (c.y & 0xffffu) * 0xd8163841u ^ (c.z & 0xffffu) * 0xcb1ab31fu ^ k * 0x9e3779b9u ^ EYE.seed;
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 13;
    return float(h & 0xffffu) * (2.0 / 65535.0) - 1.0;
}
float power(int e) { return exp2(clamp(float(e), -100.0, 100.0)); }              // larger than any place that matters here, but never endless
float scaled(float v, int e) { return clamp(v * exp2(clamp(float(e / 2), -62.0, 62.0)) * exp2(clamp(float(e - e / 2), -62.0, 62.0)), -1e30, 1e30); }
// Does a ray from the eye meet the sun itself? The tree has a box around it, and that is far too large while the sun is not in it finely yet. more: so far beside it counts, too (radians).
bool on_sun(vec3 d, float more) {
    float far_off = length(EYE.sun.xyz), round = RULE.bodies[1].ends.z;
    if (!(far_off > 0.0) || !(round > 0.0)) return false;
    float wide = exp2(clamp(-log2(round) - float(RULE.bodies[1].powers.z + EYE.low) - log2(far_off) - EYE.sun.w, -60.0, 0.0));         // its radius over its distance
    vec3 s = EYE.sun.xyz / far_off;
    return dot(d, s) > 0.0 && length(cross(d, s)) < wide + more;
}
vec3 soft(vec3 f) { return f * f * (3.0 - 2.0 * f); }

// The corner of the grid of a wave that is 2^k units long (k counts from frame f), below place p, and how far p is inside. p1, p2: the same place one and two frames up.
uvec3 corner_below(uvec3 p, uvec3 p1, uvec3 p2, int k) { return k <= 16 ? p >> k : k <= 32 ? p1 >> (k - 16) : p2 >> (k - 32); }
vec3 inside_grid(uvec3 p, uvec3 p1, int k) {
    return k <= 31 ? vec3(p & ((1u << k) - 1u)) * exp2(-float(k)) : k == 32 ? vec3(p) * exp2(-32.0) : vec3(p1 & ((1u << (k - 16)) - 1u)) * exp2(16.0 - float(k));
}
vec4 four(uvec3 c, int i) { return vec4(chance(c, i), chance(c + uvec3(1, 0, 0), i), chance(c + uvec3(0, 1, 0), i), chance(c + uvec3(1, 1, 0), i)); }
float between(vec4 low, vec4 high, vec3 u) {                                     // the corners of a cube, and a place in it
    vec4 v = mix(low, high, u.z);
    vec2 w = mix(v.xz, v.yw, u.x);
    return mix(w.x, w.y, u.y);
}

// How the ground leans at place p of frame f, down to waves that are `wide` units long, and its shade. The node there knows the waves that are long for its cells of 2^shift units.
uint fine_look(uvec3 p, int f, uint node, int shift, float wide) {
    if ((node >> 22 & 7u) == SUN) return node & LOOK;
    int least = clamp(int(ceil(log2(max(wide, 1.0)))), 1, 22), longest = min(shift + 3, EYE.longest - 16 * f);
    uvec3 p1 = up(p, f);
    vec3 lean = vec3(0.0);
    for (int k = longest; k >= least; k--) {
        int i = k + 16 * f;
        uvec3 c = corner_below(p, p1, p1, k);
        vec3 q = inside_grid(p, p1, k), u = soft(q), du = 6.0 * q * (1.0 - q);
        vec4 v = four(c, i), w = four(c + uvec3(0, 0, 1), i);
        vec4 m = mix(v, w, u.z);
        vec2 x = mix(m.xz, m.yw, u.x);
        vec4 low_x = vec4(mix(v.xz, v.yw, u.x), mix(w.xz, w.yw, u.x));
        lean += vec3(du.x * mix(m.y - m.x, m.w - m.z, u.y), du.y * (x.y - x.x), du.z * (mix(low_x.z, low_x.w, u.y) - mix(low_x.x, low_x.y, u.y))) * tall(i);
    }
    uint shade = uint(chance(corner_below(p, p1, p1, least + 1), least + 1 + 16 * f) * 2.49 + 2.5);
    if ((node >> 22 & 7u) >= WORKED) shade = WORKED + (shade & 1u);
    return pack_look(normalize(direction(node) - lean), shade);
}
