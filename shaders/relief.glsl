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
// One wave at place p: xyz its slope for each unit, w its height in units.
vec4 wave_of(int band, uvec3 p, vec3 more, int k) {
    Cell w = cell_of(band, p, more, k);
    vec3 u = soft(w.f), du = 6.0 * w.f * (1.0 - w.f);
    vec4 l = four(w.c, w.salt), h = four(w.c + uvec3(0, 0, 1), w.salt), v = mix(l, h, u.z), up = h - l;
    vec2 a = mix(v.xz, v.yw, u.x), b = mix(up.xz, up.yw, u.x);
    return vec4(vec3(mix(v.y - v.x, v.w - v.z, u.y), a.y - a.x, mix(b.x, b.y, u.y)) * du, mix(a.x, a.y, u.y) * exp2(float(k))) * w.size;
}

// A node knows the direction of its ground (22 bits) and how steep the rule changes along it (7 bits), from waves that are long for it.
uint pack_ground(vec3 g) { float l = length(g); return pack_look(g / max(l, 1e-9), 0u) | uint(clamp(log2(max(l, 1e-9)) * 16.0 + 64.0, 0.0, 127.0)) << 22; }
vec3 ground_of(uint w) { return direction(w) * exp2((float(w >> 22 & 127u) - 64.0) / 16.0); }
#define TOUCHED (1u << 30)      // the hand has changed the ground in this node: the rule alone is not right here
// How the ground leans at place p, down to waves that are `wide` units long, and its shade. `node`: what the node there knows, whose cells are 2^shift units large.
// So each pixel gets its own colour, however coarse the stone still is: in 0.1.2 up to 64 cells had one colour, and coarse stone looked like blotches.
uint fine_look(int band, uvec3 p, uint node, int shift, float wide) {
    int least = clamp(int(ceil(log2(max(wide, 1.0)))), 1, 30);
    vec3 lean = vec3(0.0);
    for (int k = min(shift + 3, LONGEST_BIT - 16 * band); k >= least; k--) lean += wave_of(band, p, vec3(0.5), k).xyz;
    Cell stone = cell_of(band, p, vec3(0.0), least + 1);
    return pack_look(normalize(ground_of(node) - lean), uint(chance(stone.c, 77u) * 3.75 + 4.0));
}
// How much farther from a line or a point is it at x than at the eye? u: from there to the eye, bend: 1 / how far. |q + x| - |q|, without large numbers.
float grown(vec3 u, float bend, vec3 x) {
    vec3 s = abs(x);
    float m = max(s.x, max(s.y, s.z));
    if (m == 0.0) return 0.0;
    vec3 y = x / m;
    float b = bend * m, a = 2.0 * dot(u, y) + b * dot(y, y);
    return m * a / (1.0 + sqrt(max(1.0 + b * a, 0.0)));
}
// The land without strokes, r units from the eye: how much higher than at the eye? `ground`: the waves there, from the shortest that counts to wave `longest`.
float land_change(int band, int longest, vec3 r, float ground) {
    vec4 beyond = WAVES_IN(16 * band + longest);
    return grown(normalize(cameras[pc.now].ball.xyz), uintBitsToFloat(OVER_LOW(band).w), r) + beyond.w * exp2(float(longest)) - dot(beyond.xyz, r) - ground;
}

// A ray stops at the front of a cell, and that is up to a cell and a half above the ground. Seen flat, the ground itself is many pixels farther. As long as the eye only
// turns, nobody sees that. When it walks, a point at the wrong distance slides over the ground, and up to 0.1.6 this tore the grain of the stone into soft spots. So from
// the place `t` along the ray d, the ray goes on to the ground itself, but at most to `from` or `to`. The rule is asked, not the tree: so the point and its look are the
// same however large the cell was. All lengths are in units of the band. Gives back the look; t is made right.
// `off`: how far the ground was from the last place it looked at, in sizes of two pixels. The last step goes there, so what is left is much less. 9: it did not get there,
// and was above the ground all the way. -9: it did not get there either, but was below it once.
// `way`: how far it may have to go. Waves four times as long as that are nearly straight there, and are asked only once. Waves 256 times as long as the way from the eye
// are straight all along that way: the eye knows them. The rule knows nothing of the hand, so where the hand was (TOUCHED), nobody may ask it.
#define RAY_TRIES 3             // each try asks about 8 waves, and the first one 9 more
#define FILL_TRIES 1
bool rule_counts(int band, float pixel) { return 64.0 * pixel < uintBitsToFloat(EYE_IN(band).w); }          // or the whole moon is only some pixels large
uint on_ground(int band, vec3 d, inout float t, float from, float to, float way, float two_pixels, int tries, out float off) {
    uvec3 eye = EYE_IN(band).xyz, p;
    vec3 first = d * t, whole = floor(first), n;
    int longest = LONGEST_BIT - 16 * band, last = min(int(ceil(log2(max(t, 1.0)))) + 8, longest), least = 1;
    int some = clamp(int(ceil(log2(4.0 * way))), clamp(int(ceil(log2(max(two_pixels * t, 1.0)))), 1, 30) + 1, max(last, 1) + 1);
    bool above = true;
    vec4 long_ones = vec4(0.0), beyond = WAVES_IN(16 * band + last);
    for (int k = last; k >= some; k--) long_ones += wave_of(band, eye + uvec3(ivec3(whole)), first - whole, k);
    for (int i = 0; i < tries; i++) {
        vec3 at = d * t;
        whole = floor(at);
        p = eye + uvec3(ivec3(whole));
        least = clamp(int(ceil(log2(max(two_pixels * t, 1.0)))), 1, 30);
        vec4 sum = long_ones;
        for (int k = min(some - 1, last); k >= least; k--) sum += wave_of(band, p, at - whole, k);
        n = normalize(cameras[pc.now].ball.xyz + at / uintBitsToFloat(EYE_IN(band).w)) - beyond.xyz - sum.xyz;
        off = uintBitsToFloat(LIFT_IN(band).w) + land_change(band, last, at, sum.w + dot(long_ones.xyz, at - first));
        above = above && off > 0.0;
        float steep = max(-dot(n, d), 0.05), next = clamp(t + off / steep, from, to), left = off - (next - t) * steep;
        off = abs(left) > 0.5 * two_pixels * t ? (above ? 9.0 : -9.0) : off / (two_pixels * t);
        t = next;
    }
    Cell stone = cell_of(band, p, vec3(0.0), least + 1);
    return pack_look(normalize(n), uint(chance(stone.c, 77u) * 3.75 + 4.0));
}
