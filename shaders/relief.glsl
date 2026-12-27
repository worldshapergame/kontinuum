// The rule of the stone: a ball with waves on it, from 64 km down without an end, each half as long as the one before. Nothing of it is stored. Every cell asks the rule when
// somebody looks. The same rule is in native/deep.cpp, for the processor.
// k: a wave of 2^k steps of window w. Its real length, in units of 2^-11 m, is 2^(k + HERE.eyes[w].w).
float height_of(int k, int e) { return exp2(float(k)) * (k + e >= 22 ? 0.012 : 0.05); }     // waves longer than 2 km are flatter
float height_left(int k, int e) { return height_of(k, e) + (k + e >= 22 ? 0.038 * exp2(float(22 - e)) : 0.0); }        // all waves shorter than 2^k together, at most

float chance(uvec3 c, uint k) {
    uint h = c.x * 0x8da6b343u ^ c.y * 0xd8163841u ^ c.z * 0xcb1ab31fu ^ k * 0x9e3779b9u;
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 13;
    return float(h & 0xffffu) * (2.0 / 65535.0) - 1.0;
}
// A place counted from where the waves begin has 96 bits. Which cube of the grid of a wave is it in, and where in that?
struct Long { uvec3 lo, hi, top; };
Long long_of(int w, uvec3 p) {
    uvec3 lo = HERE.windows[w].lo.xyz + p, one = uvec3(lessThan(lo, p)), hi = HERE.windows[w].hi.xyz + one;
    return Long(lo, hi, HERE.windows[w].top.xyz + uvec3(lessThan(hi, one)));
}
uvec3 cube_of(Long p, int k) {
    if (k < 32) return k == 0 ? p.lo : p.lo >> k | p.hi << (32 - k);
    return k == 32 ? p.hi : p.hi >> (k - 32) | p.top << (64 - k);
}
vec3 inside_cube(Long p, int k) {
    if (k <= 32) return vec3(k == 32 ? p.lo : p.lo & uvec3((1u << k) - 1u)) * exp2(float(-k));
    return (vec3(p.hi & uvec3((1u << (k - 32)) - 1u)) * 4294967296.0 + vec3(p.lo)) * exp2(float(-k));
}
// One wave at place p: xyz its slope for each step, w its height. salt: of its ball.
vec4 wave(Long p, int k, int e, uint salt) {
    uvec3 c = cube_of(p, k);
    vec3 f = inside_cube(p, k), u = f * f * (3.0 - 2.0 * f), du = 6.0 * f * (1.0 - f);
    uint o = uint(k + e) + salt;
    float a = chance(c, o), b = chance(c + uvec3(1, 0, 0), o), g1 = chance(c + uvec3(0, 1, 0), o), g = chance(c + uvec3(1, 1, 0), o);
    float h = chance(c + uvec3(0, 0, 1), o), i = chance(c + uvec3(1, 0, 1), o), j = chance(c + uvec3(0, 1, 1), o), l = chance(c + uvec3(1, 1, 1), o);
    float k1 = b - a, k2 = g1 - a, k3 = h - a, k4 = a - b - g1 + g, k5 = a - g1 - h + j, k6 = a - b - h + i, k7 = -a + b + g1 - g + h - i - j + l;
    float size = height_of(k, e);
    return vec4(du * vec3(k1 + k4 * u.y + k6 * u.z + k7 * u.y * u.z, k2 + k5 * u.z + k4 * u.x + k7 * u.z * u.x, k3 + k6 * u.x + k5 * u.y + k7 * u.x * u.y) * size * exp2(float(-k)),
                (a + k1 * u.x + k2 * u.y + k3 * u.z + k4 * u.x * u.y + k5 * u.y * u.z + k6 * u.z * u.x + k7 * u.x * u.y * u.z) * size);
}
// How the ground leans at place p of window w, down to waves that are `wide` steps long, and its shade. `node`: what the node there knows, whose cells are 2^shift steps large. It
// holds only waves that are long for it. So each pixel gets its own colour, however coarse the stone still is: in 0.1.2 up to 64 cells had one colour, and coarse stone looked like
// blotches. up: away from the middle of the ball.
#define SHADE_HAND 1u            // shade of a node: the hand made this surface
#define SHADE_NEAR 2u            // the hand was near: the rule alone does not know this place
#define SHADE_SUN 7u             // and of a node and a pixel: this is the sun itself
#ifdef ROAM
// The endless stone has a grain: lighter and darker places as large as the waves around the size of a pixel, and up to 60 times larger. So there is something to see at every size,
// also where the sun does not come. Each wave fades in and out slowly while one zooms.
struct Grain { float sum, all; };
void grain(inout Grain g, int k, int e, float wide, float high) {
    float x = (float(k) - log2(max(wide, 1.0))) / 7.0, much = max(4.0 * x * (1.0 - x), 0.0);
    g.sum += much * high / height_of(k, e); g.all += much * much;
}
uint grain_of(Grain g, float dice) { return uint(clamp(3.0 + 3.8 * g.sum / sqrt(max(g.all, 0.01)) + dice, 0.0, 6.99)); }
#endif
uint fine_look(int w, uvec3 p, vec3 up, uint node, int shift, float wide) {
    int least = clamp(int(ceil(log2(max(wide, 1.0)))), 1, 28), e = HERE.eyes[w].w, longest = int(HERE.windows[w].body.z);
    uint kind = node >> 22 & 7u;
    if (kind == SHADE_SUN && HERE.salt.z == 0) return node & 0x1ffffffu;          // the sun far away: its waves are smaller than a pixel
    vec3 long_ones = direction(node), lean = vec3(0.0);
    Long at = long_of(w, p);
#ifdef ROAM
    Grain g = Grain(0.0, 0.0);
    for (int k = min(max(shift + 3, least + 6), longest); k >= least; k--) {
        vec4 one = wave(at, k, e, uint(HERE.salt.x));
        if (k <= shift + 3) lean += one.xyz;
        grain(g, k, e, wide, one.w);
    }
    uint shade = kind == SHADE_SUN ? SHADE_SUN : grain_of(g, 0.5 * chance(cube_of(at, max(least - 1, 0)), 77u) + 0.5);
#else
    for (int k = min(shift + 3, longest); k >= least; k--) lean += wave(at, k, e, uint(HERE.salt.x)).xyz;
    uint shade = kind == SHADE_SUN ? SHADE_SUN : uint(chance(cube_of(at, least + 1), 77u) * 3.45 + 3.5);
#endif
    return pack_look(unit_of(long_ones * (kind == SHADE_HAND ? 1.0 : 1.0 / max(dot(long_ones, up), 0.2)) - lean), shade);
}
