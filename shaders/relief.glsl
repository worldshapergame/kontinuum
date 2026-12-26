// The rule of the moon: a ball of 950 km radius with waves on it, from 64 km down without an end, each half as long as the one before.
// Nothing of it is stored. Every cell asks the rule when somebody looks. The same rule is in native/deep.cpp, with as many digits as anybody needs.
// Wave k of a band is 2^k units of that band long.
float chance(uvec3 c, uint k) {
    uint h = c.x * 0x8da6b343u ^ c.y * 0xd8163841u ^ c.z * 0xcb1ab31fu ^ k * 0x9e3779b9u;
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 13;
    return float(h & 0xffffu) * (2.0 / 65535.0) - 1.0;
}
float height_left(int bit) {                                                     // all waves shorter than 2^bit together, at most, in lengths of that one
    int k = bit - UNIT_BIT;
    return k > 22 ? 0.012 + 0.038 * exp2(float(22 - k)) : k > 0 ? 0.05 : 0.0727;
}
// In which of its cells does wave k have the place p (and `more`, a part of a unit), and where inside?
struct Cell { uvec3 c; vec3 f; uint salt; float size; };                         // size: its height / its length
Cell cell_of(int band, uvec3 p, vec3 more, int k) {
    int bit = band * 16 + k;
    while (k > 30) { more = (vec3(p & 65535u) + more) * (1.0 / 65536.0); p = (p >> 16) + LIFT_IN(band).xyz; band++; k -= 16; }
    return Cell((p >> k) + (OVER_LOW(band).xyz >> k) + (OVER_HIGH(band).xyz << (31 - k) << 1), (vec3(p & ((1u << k) - 1u)) + more) * exp2(float(-k)), uint(bit - UNIT_BIT), size_of_wave(bit));
}
vec4 four(uvec3 c, uint k) { return vec4(chance(c, k), chance(c + uvec3(1, 0, 0), k), chance(c + uvec3(0, 1, 0), k), chance(c + uvec3(1, 1, 0), k)); }
vec3 soft(vec3 f) { return f * f * (3.0 - 2.0 * f); }
// Its slope at place p.
vec3 slope_of(int band, uvec3 p, int k) {
    Cell w = cell_of(band, p, vec3(0.5), k);
    vec3 u = soft(w.f), du = 6.0 * w.f * (1.0 - w.f);
    vec4 l = four(w.c, w.salt), h = four(w.c + uvec3(0, 0, 1), w.salt), v = mix(l, h, u.z), up = h - l;
    vec2 a = mix(v.xz, v.yw, u.x), b = mix(up.xz, up.yw, u.x);
    return vec3(mix(v.y - v.x, v.w - v.z, u.y), a.y - a.x, mix(b.x, b.y, u.y)) * du * w.size;
}

// A node knows the direction of its ground (22 bits) and how steep the rule changes along it (7 bits), from waves that are long for it.
uint pack_ground(vec3 g) { float l = length(g); return pack_look(g / max(l, 1e-9), 0u) | uint(clamp(log2(max(l, 1e-9)) * 16.0 + 64.0, 0.0, 127.0)) << 22; }
vec3 ground_of(uint w) { return direction(w) * exp2((float(w >> 22 & 127u) - 64.0) / 16.0); }
#define TOUCHED (1u << 30)      // a stroke of the hand is in this node
// How the ground leans at place p, down to waves that are `wide` units long, and its shade. `node`: what the node there knows, whose cells are 2^shift units large.
// So each pixel gets its own colour, however coarse the stone still is: in 0.1.2 up to 64 cells had one colour, and coarse stone looked like blotches.
uint fine_look(int band, uvec3 p, uint node, int shift, float wide) {
    int least = clamp(int(ceil(log2(max(wide, 1.0)))), 1, 30);
    vec3 lean = vec3(0.0);
    for (int k = min(shift + 3, LONGEST_BIT - 16 * band); k >= least; k--) lean += slope_of(band, p, k);
    Cell stone = cell_of(band, p, vec3(0.0), least + 1);
    return pack_look(normalize(ground_of(node) - lean), uint(chance(stone.c, 77u) * 3.75 + 4.0));
}
