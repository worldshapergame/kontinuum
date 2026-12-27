// The rule of the planet. A ball of 950 km radius with waves on it, from 64 km down without end, each half as long as the one before.
// Nothing of it is stored. Every cell asks the rule when somebody looks.
// All places are seen from the eye: x units of window w beside it. How high the eye is above the ground, with all its digits, tells native/place.cpp once for each picture
// (FR.waves), and also how the long waves lean at the eye. They are straight as far as one sees here. So only waves are asked that are not much longer than x is far:
//     height above the ground = height of the eye above the long waves + how much higher x is on the ball - how the long waves rise up to x - all shorter waves at x
float height_of(int w, int k) { return exp2(float(k)) * (k >= FR.how.w - 16 * w ? 0.012 : 0.05); }     // waves longer than 2 km are flatter
float height_left(int w, int k) {                                               // all waves shorter than 2^k together, at most
    int flat_from = FR.how.w - 16 * w;
    return height_of(w, k) + (k >= flat_from ? 0.038 * exp2(float(flat_from)) : 0.0);
}
int longest_in(int w) { return FR.how.z - 16 * w; }
int to_ask(int w, float x) { return min(int(ceil(log2(max(x, 1.0)))) + 11, longest_in(w) + 1); }       // waves of this length and longer are straight up to a place so far away

float chance(uvec3 c, uint k) {
    uint h = c.x * 0x8da6b343u ^ c.y * 0xd8163841u ^ c.z * 0xcb1ab31fu ^ k * 0x9e3779b9u;
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 13;
    return float(h & 0xffffu) * (2.0 / 65535.0) - 1.0;
}
// A place with 96 bits, counted from the corner of the planet's cube, in units of window w. more: the fraction.
struct Spot { uvec3 low, high, top; vec3 more; };
Spot spot(int w, ivec3 off, vec3 more) {
    uvec3 e = FR.window[w].rule.xyz, h = FR.window[w + 2].rule.xyz, t = FR.window[w + 4].rule.xyz;
    uvec3 low = e + uvec3(off);
    ivec3 over = ivec3(lessThan(low, e)) + min(off >> 31, 0);                   // -1, 0 or 1 goes on into the upper words
    uvec3 high = h + uvec3(over);
    uvec3 top = t + uvec3(ivec3(equal(over, ivec3(1))) * ivec3(equal(high, uvec3(0u))) - ivec3(equal(over, ivec3(-1))) * ivec3(equal(h, uvec3(0u))));
    return Spot(low, high, top, more);
}
uvec3 cell_of(Spot s, int k) {                                                  // 32 bits of it from bit k on
    if (k >= 32) { k -= 32; s.low = s.high; s.high = s.top; }
    return k == 0 ? s.low : s.low >> k | s.high << (32 - k);
}
vec3 part_of(Spot s, int k) {                                                   // where in this cell, 0 to 1
    if (k < 32) return (vec3(s.low & (1u << k) - 1u) + s.more) * exp2(float(-k));
    return (vec3(s.high & (1u << (k - 32)) - 1u) + vec3(s.low) * exp2(-32.0)) * exp2(float(32 - k));
}
uint seed_of(int w, int k) { return uint(k + 16 * w + FR.more.x); }

// One wave of 2^k units: xyz its slope for each unit, w its height.
vec4 wave(Spot s, int w, int k) {
    uvec3 c = cell_of(s, k);
    vec3 f = part_of(s, k), u = f * f * (3.0 - 2.0 * f), du = 6.0 * f * (1.0 - f);
    uint o = seed_of(w, k);
    float a = chance(c, o), b = chance(c + uvec3(1, 0, 0), o), e = chance(c + uvec3(0, 1, 0), o), g = chance(c + uvec3(1, 1, 0), o);
    float h = chance(c + uvec3(0, 0, 1), o), i = chance(c + uvec3(1, 0, 1), o), j = chance(c + uvec3(0, 1, 1), o), l = chance(c + uvec3(1, 1, 1), o);
    float k1 = b - a, k2 = e - a, k3 = h - a, k4 = a - b - e + g, k5 = a - e - h + j, k6 = a - b - h + i, k7 = -a + b + e - g + h - i - j + l;
    float size = height_of(w, k);
    return vec4(du * vec3(k1 + k4 * u.y + k6 * u.z + k7 * u.y * u.z, k2 + k5 * u.z + k4 * u.x + k7 * u.z * u.x, k3 + k6 * u.x + k5 * u.y + k7 * u.x * u.y) * size * exp2(float(-k)),
                (a + k1 * u.x + k2 * u.y + k3 * u.z + k4 * u.x * u.y + k5 * u.y * u.z + k6 * u.z * u.x + k7 * u.x * u.y * u.z) * size);
}
// How much farther x is from a point than the eye is. n: direction from the point to the eye, bend: 1 / that distance. Also the new direction.
float farther(vec3 n, float bend, vec3 x, out vec3 direction_there) {
    vec3 there = n + x * bend;
    float l = length(there);
    direction_there = there / l;
    return (2.0 * dot(n, x) + dot(x, x) * bend) / (l + 1.0);
}

// The shortest wave that one can see where `wide` is as large as two pixels. It comes in slowly (`part`, 0 to 1) while one goes nearer. So no line runs over the ground where a new
// wave begins, and nothing jumps while one zooms.
int waves_from(float wide, out float part) {
    float l = max(log2(max(wide, 1.0)) - 0.5, 0.001);
    int least = clamp(int(ceil(l)), 1, 24);
    part = clamp(float(least) - l, 0.0, 1.0);
    return least;
}
uint shade_of(Spot s, int least, float part) {
    return uint(mix(chance(cell_of(s, least + 2), 77u), chance(cell_of(s, least + 1), 77u), part) * 3.75 + 4.0);
}

// How the ground leans at place x, down to waves that are `wide` units long, and its shade. `node`: what the node there knows, whose cells are 2^shift units large. It holds only
// waves that are long for it. So each pixel gets its own colour, however coarse the stone still is: in 0.1.2 up to 64 cells had one colour, and coarse stone looked like blotches.
#define RAY_TRIES 4
#define FILL_TRIES 2
uint fine_look(int w, vec3 x, uint node, int shift, float wide) {
    float part;
    int least = waves_from(wide, part);
    vec3 up = normalize(FR.planet.xyz + x * FR.window[w].bends.x), long_ones = direction(node), lean = vec3(0.0);
    Spot s = spot(w, ivec3(floor(x)), vec3(0.0));
    for (int k = min(shift + 3, longest_in(w)); k >= least; k--) lean += wave(s, w, k).xyz * (k == least ? part : 1.0);
    return pack_look(normalize(long_ones / max(dot(long_ones, up), 0.2) - lean), shade_of(s, least, part));
}

// A ray stops at the front of a cell, and that is up to a cell and a half above the ground. Seen flat, the ground itself is many pixels farther. As long as the eye only
// turns, nobody sees that. When it walks, a point at the wrong distance slides over the ground, and up to 0.1.6 this tore the grain of the stone into soft spots. So from
// the place `t` along the ray d, the ray goes on to the ground itself, but at most to `from` or `to`. The rule is asked, not the tree: so the point and its look are the
// same however large the cell was. Gives back the look; t is made right; `off`: how high that is above the ground still, in sizes of two pixels.
// `way`: how far it may have to go. Waves four times as long as that are nearly straight there, and are asked only once. All in units of window w.
uint on_ground(int w, vec3 d, inout float t, float from, float to, float way, float two_pixels, int tries, out float off) {
    vec3 first = d * t, whole = floor(first), n;
    float part;
    int far_ones = to_ask(w, 2.0 * t), least = waves_from(two_pixels * t, part), some = clamp(int(ceil(log2(4.0 * way))), least + 1, max(far_ones, least + 1));
    vec4 known = FR.waves[clamp(16 * w + far_ones, 0, 191)];                     // the waves that are straight from here to there
    known.w *= exp2(float(far_ones));
    vec3 up = FR.planet.xyz;
    float bend = FR.window[w].bends.x;
    vec4 long_ones = vec4(0.0);
    Spot s = spot(w, ivec3(whole), first - whole);
    for (int k = far_ones - 1; k >= some; k--) long_ones += wave(s, w, k);
    for (int i = 0; i < tries; i++) {
        vec3 at = d * t;
        whole = floor(at);
        s = spot(w, ivec3(whole), at - whole);
        least = waves_from(two_pixels * t, part);
        vec4 sum = long_ones + vec4(known.xyz, dot(known.xyz, at) + dot(long_ones.xyz, at - first));
        for (int k = min(some, far_ones) - 1; k > least; k--) sum += wave(s, w, k);
        if (least < min(some, far_ones)) sum += wave(s, w, least) * part;
        off = farther(up, bend, at, n) + known.w - sum.w;
        n -= sum.xyz;
        if (i < tries - 1) t = clamp(t + off / max(-dot(n, d), 0.05), from, to);
        else off /= two_pixels * t;
    }
    return pack_look(normalize(n), shade_of(s, least, part));
}
#ifdef STROKES
#include "strokes.glsl"
#endif
#ifdef WALKS
// After a ray met something: from its cell to the ground itself. size: of a pixel, for each unit of distance.
uint touch_down(inout Found f, vec3 d, float size) {
    if ((f.marks & N_SUN) != 0u) return f.look;
    if (exp2(FR.reach.z - 16.0 * float(f.w)) < 6.0 * size * f.t) return f.look;  // the whole planet is only some pixels wide
    float cell = float(1u << f.shift), off;
#ifdef STROKES
    if ((f.marks & N_STROKES) != 0u && cell < 32.0 * size * f.t) {
        Hands h = hands_at(f.w, ivec3(floor(d * f.t)), clamp(f.shift, 2, 26));
        if (h.many > 0) return on_hands(h, f.w, d, f.t, f.t - 2.0 * cell, f.t + 24.0 * cell, 2.0 * size, RAY_TRIES + 1, off);
    }
#endif
    if (cell < 8.0 * size * f.t) return on_ground(f.w, d, f.t, f.t - 2.0 * cell, f.t + 24.0 * cell, 24.0 * cell, 2.0 * size, RAY_TRIES, off);
    return fine_look(f.w, d * f.t, f.look, f.shift, 2.0 * size * f.t);          // still very coarse: the true ground is too far away to be found from here
}
#endif
