// The rule of the planet: a ball of 950 km radius with waves on it from 64 km down, each half as long as the one before, without an end. Nothing of it is stored. Every
// cell asks the rule when somebody looks. native/world.cpp knows the same rule, with more digits.
// Waves that are long, seen from here, are nearly straight between the eye and the place. native/world.cpp adds them up once for each picture (`rows` of a cube): this is why
// a number of the chip is always fine enough, and why it costs no more to stand on a grain of dust than on a hill.
const int LONGEST = 27;                                   // 2^27 units = 64 km
const uint CORNER = 3u;                                   // the tree begins 3 * 2^31 units before 0: waves are counted from 0
#define FAR_WAVES 10                                      // waves 2^10 times longer than the way from the eye are straight enough

// How high a wave is, as a part of its length. Down to a millimetre it is the stone of Stage 0. Below that it changes on the way: every twelve halvings the stone gets
// rougher and smoother again, so that zooming in always shows something else.
const float CHANGE[12] = { 0.05, 0.055, 0.065, 0.075, 0.0675, 0.055, 0.04, 0.03, 0.025, 0.0275, 0.035, 0.0425 };
float steep(int wave) {
    if (wave >= 1) return wave >= 22 ? 0.012 : 0.05;                            // waves longer than 2 km are flatter
    int x = 1 - wave;
    return CHANGE[x - (x * 43691 >> 19) * 12];                                  // x % 12, but a chip is slow at dividing
}

float chance(uvec3 c, uint k) {
    uint h = c.x * 0x8da6b343u ^ c.y * 0xd8163841u ^ c.z * 0xcb1ab31fu ^ k * 0x9e3779b9u;
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 13;
    return float(h & 0xffffu) * (2.0 / 65535.0) - 1.0;
}

// The cube that places are counted in from here on.
uvec3 cube_low, cube_high;
int cube_unit, in_f;
void go_into(int f) { in_f = f; cube_low = CUBE(f).low.xyz; cube_high = CUBE(f).high.xyz; cube_unit = int(CUBE(f).eye.w); }

// Which wave of 2^k units it is at place p, counted from 0 in the whole world, and where in it.
uvec3 which_wave(uvec3 p, int k) {
    int wave = k + cube_unit;
    uvec3 c;
    if (k <= 30) c = (cube_low << uint(30 - k)) + (p >> uint(k));
    else {
        uvec3 s = cube_low + (p >> 30u), h = cube_high + uvec3(lessThan(s, cube_low));
        c = s >> uint(k - 30) | h << uint(62 - k);
    }
    return wave >= 0 && wave < 32 ? c - (CORNER << uint(31 - wave)) : c;
}
vec3 in_wave(uvec3 p, vec3 more, int k) {
    if (k <= 30) return (vec3(p & uvec3((1u << uint(k)) - 1u)) + more) * exp2(float(-k));
    return (vec3((cube_low + (p >> 30u)) & uvec3((1u << uint(k - 30)) - 1u)) + vec3(p & 0x3fffffffu) * exp2(-30.0)) * exp2(float(30 - k));
}
// One wave at place p: xyz its slope for each unit, w its height.
vec4 wave(uvec3 p, vec3 more, int k) {
    uvec3 c = which_wave(p, k);
    vec3 f = in_wave(p, more, k);
    vec3 u = f * f * (3.0 - 2.0 * f), du = 6.0 * f * (1.0 - f);
    uint o = uint(k + cube_unit);
    float a = chance(c, o), b = chance(c + uvec3(1, 0, 0), o), e = chance(c + uvec3(0, 1, 0), o), g = chance(c + uvec3(1, 1, 0), o);
    float h = chance(c + uvec3(0, 0, 1), o), i = chance(c + uvec3(1, 0, 1), o), j = chance(c + uvec3(0, 1, 1), o), l = chance(c + uvec3(1, 1, 1), o);
    float k1 = b - a, k2 = e - a, k3 = h - a, k4 = a - b - e + g, k5 = a - e - h + j, k6 = a - b - h + i, k7 = -a + b + e - g + h - i - j + l;
    float size = steep(k + cube_unit);
    return vec4(du * vec3(k1 + k4 * u.y + k6 * u.z + k7 * u.y * u.z, k2 + k5 * u.z + k4 * u.x + k7 * u.z * u.x, k3 + k6 * u.x + k5 * u.y + k7 * u.x * u.y) * size,
                (a + k1 * u.x + k2 * u.y + k3 * u.z + k4 * u.x * u.y + k5 * u.y * u.z + k6 * u.z * u.x + k7 * u.x * u.y * u.z) * size * exp2(float(k)));
}
int longest() { return LONGEST - cube_unit; }             // the longest wave, counted in this cube. Below 0: there is none
int first_far(float way) { return clamp(int(ceil(log2(max(way, 1.0)))) + FAR_WAVES, 0, clamp(longest() + 1, 0, 45)); }       // from here on, waves are straight on this way from the eye

// How much higher above the smooth ball than the eye is a place x from it? And the direction away from the planet there.
float rise(vec3 x, vec4 up) { vec3 q = x * up.w; return (2.0 * dot(up.xyz, x) + dot(x, q)) / (1.0 + length(up.xyz + q)); }
vec3 up_at(vec3 x) { vec4 up = CUBE(in_f).up; return normalize(up.xyz + x * up.w); }

// The shade of the stone: spots of three sizes. The smallest ones fade away and the next larger ones come, so nothing jumps when one comes nearer.
// In the kosmos (flags 1024) one spot goes over into the next: seen from space the ground is nearly smooth, and the edges of the spots looked like cut paper there. There are only
// eight shades, so the smallest cells decide by chance between the two that are near.
float soft_chance(uvec3 p, int k, uint what) {
    uvec3 c = which_wave(p, k);
    vec3 f = in_wave(p, vec3(0.5), k), u = f * f * (3.0 - 2.0 * f);
    vec4 low = vec4(chance(c, what), chance(c + uvec3(1, 0, 0), what), chance(c + uvec3(0, 1, 0), what), chance(c + uvec3(1, 1, 0), what));
    vec4 high = vec4(chance(c + uvec3(0, 0, 1), what), chance(c + uvec3(1, 0, 1), what), chance(c + uvec3(0, 1, 1), what), chance(c + uvec3(1, 1, 1), what)), v = mix(low, high, u.z);
    vec2 w = mix(v.xz, v.yw, u.x);
    return mix(w.x, w.y, u.y);
}
uint shade_at(uvec3 p, float wide) {                       // wide: two pixels, in units
    float size = log2(max(wide, 1.0));
    int k = clamp(int(floor(size)) + 2, 1, 40);
    float part = fract(size), s = 0.0;
    if ((pc.flags & 1024) != 0) {
        for (int i = 0; i < 3; i++) s += soft_chance(p, k + i, uint(1000 + k + i + cube_unit)) * (i == 0 ? 1.0 - part : i == 1 ? 1.0 : part);
        return uint(clamp(s * 3.9 + 4.0 + 0.5 * chance(which_wave(p, max(k - 2, 0)), uint(2000 + k + cube_unit)), 0.0, 7.0));
    }
    for (int i = 0; i < 3; i++) s += chance(which_wave(p, k + i), uint(1000 + k + i + cube_unit)) * (i == 0 ? 1.0 - part : i == 1 ? 1.0 : part);
    return uint(clamp(s * 2.6 + 4.0, 0.0, 7.0));
}

#define RAY_TRIES 4
#define FILL_TRIES 2
#ifndef PLAIN_RELIEF
// How the ground leans at place p, down to waves that are `wide` units long, and its shade. `node`: what the node there knows, whose cells are 2^shift units large. It holds only
// waves that are long for it. So each pixel gets its own colour, however coarse the stone still is: in 0.1.2 up to 64 cells had one colour, and coarse stone looked like blotches.
uint fine_look(uvec3 p, vec3 x, uint node, int shift, float wide) {
    int least = clamp(int(ceil(log2(max(wide, 1.0)))), 1, 40);
    vec3 up = up_at(x), long_ones = direction(node), lean = vec3(0.0);
    for (int k = min(shift + 3, longest()); k >= least; k--) lean += wave(p, vec3(0.0), k).xyz;
    return pack_look(normalize(long_ones / max(dot(long_ones, up), 0.2) - lean), shade_at(p, wide));
}
// A ray stops at the front of a cell, and that is up to a cell and a half above the ground. Seen flat, the ground itself is many pixels farther. As long as the eye only
// turns, nobody sees that. When it walks, a point at the wrong distance slides over the ground, and up to 0.1.6 this tore the grain of the stone into soft spots. So from
// the place `t` along the ray d, the ray goes on to the ground itself, but at most to `from` or `to`. The rule is asked, not the tree: so the point and its look are the
// same however large the cell was. The ray begins at the eye. Gives back the look; t is made right; `off`: how high that is above the ground still, in sizes of two pixels.
// `way`: how far it may have to go. Waves four times as long as that are nearly straight there, and are asked only once.
uint on_ground(vec3 d, inout float t, float from, float to, float way, float two_pixels, int tries, out float off) {
    vec4 up = CUBE(in_f).up;
    uvec3 eye = CUBE(in_f).eye.xyz, p;
    vec3 first = d * t, whole = floor(first), n;
    p = eye + uvec3(ivec3(whole));
    int least = clamp(int(ceil(log2(max(two_pixels * t, 1.0)))), 1, 40), far = first_far(to), some = max(min(int(ceil(log2(4.0 * way))), far), least + 1);
    vec4 long_ones = vec4(0.0), row = CUBE(in_f).rows[far];
    for (int k = far - 1; k >= some; k--) long_ones += wave(p, first - whole, k);
    for (int i = 0; i < tries; i++) {
        vec3 at = d * t;
        whole = floor(at);
        p = eye + uvec3(ivec3(whole));
        float size = log2(max(two_pixels * t, 1.0));
        least = clamp(int(ceil(size)), 1, 40);
        vec4 sum = long_ones;
        for (int k = min(some, far) - 1; k > least; k--) sum += wave(p, at - whole, k);
        if (least < far) sum += wave(p, at - whole, least) * clamp(float(least) - size, 0.0, 1.0);            // the shortest wave comes slowly, or the stone would flicker when one comes nearer
        n = normalize(up.xyz + at * up.w) - row.xyz - sum.xyz;
        off = rise(at, up) + row.w - dot(row.xyz, at) - sum.w - dot(long_ones.xyz, at - first);
        if (i < tries - 1) t = clamp(t + off / max(-dot(n, d), 0.05), from, to);
        else off /= two_pixels * t;
    }
    return pack_look(normalize(n), shade_at(p, two_pixels * t));
}
#endif
