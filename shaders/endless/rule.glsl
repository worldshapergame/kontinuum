// Stage 1: the rule of the stone, as native/deep.cpp has it. The ground is a ball, pushed in and out by an endless row of waves and craters. Wave j is 2^(19 - j) m long.
// Even powers of two are waves, odd ones have a crater or a boulder in some of their cells. Nothing is stored. Every cell asks the rule when somebody looks.
#define LONGEST 19

// All slopes add up, from the longest wave to the shortest. If they were as steep on every scale, the stone would become a sponge in the depth, and always dark. So below 2^-30 m
// they are half as steep, below 2^-120 m a quarter, below 2^-500 m an eighth.
int gentle(int k) { return k >= -30 ? 0 : k >= -120 ? 1 : k >= -500 ? 2 : 3; }
int flat_wave(int k) { return (k <= 9 ? 4 : 6) + gentle(k); }
int flat_crater(int k) { return (k <= 7 ? 2 : k <= 13 ? 3 : k == 15 ? 4 : k == 17 ? 5 : 6) + gentle(k); }
float left_of(int k, float length_of) { return length_of * (k <= 9 ? 0.2 : 0.105); }        // all waves of 2^k m and shorter together, at most

uint rule_hash(uvec3 c, uint j) {
    uint h = c.x * 0x8da6b343u ^ c.y * 0xd8163841u ^ c.z * 0xcb1ab31fu ^ j * 0x9e3779b9u ^ uint(HERE.scale.w) * 0x85ebca6bu;
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 13;
    return h;
}
float corner_of(uvec3 c, uint j) { return float(int(rule_hash(c, j) & 0xffffu) - 32768) / 32768.0; }

// Where a place lies in the grid of wave j, which is 2^i units of this window long. e, part: the eye. p: the place. rel: from the eye to it.
void in_grid(int j, int i, uvec3 e, uvec3 p, vec3 rel, out uvec3 cell, out vec3 f) {
    if (i <= 30) {
        cell = HERE.waves[j].cell + ((p >> i) - (e >> i));
        f = vec3(p & uvec3((1u << i) - 1u)) * exp2(float(-i));
    } else {
        f = HERE.waves[j].part + rel * exp2(float(-i));
        vec3 whole = floor(f);
        cell = HERE.waves[j].cell + uvec3(ivec3(whole));
        f -= whole;
    }
}
vec3 soft(vec3 f) { return f * f * (3.0 - 2.0 * f); }

// The crater or boulder of one cell. xyz: its middle, w: its radius, both in lengths of the cell. high: above 0 a crater so deep, below 0 a boulder so high, 0: nothing here.
// A boulder is 0.56 of its radius high. From 0.65 on some would float in the air.
vec4 ball_of(uvec3 c, int j, out float high) {
    int k = LONGEST - j;
    uint h = rule_hash(c, uint(j)), kind = h & 255u;
    bool crater = kind < 96u;
    high = 0.0;
    if (!crater && (kind >= 144u || k > 7)) return vec4(0.0);
    uint g = h * 0x297a2d39u;
    g ^= g >> 15;
    float m = crater ? float(16u + ((h >> 8 & 15u) * 12u >> 4)) : float(6u + ((h >> 8 & 15u) * 9u >> 4));
    high = crater ? m * exp2(float(-6 - flat_crater(k))) : -9.0 * m * exp2(float(-10 - gentle(k)));
    return vec4((m * 256.0 + (64.0 - 2.0 * m) * vec3(g & 255u, g >> 8 & 255u, g >> 16 & 255u)) / 16384.0, m / 64.0);
}
// Its height at q (from its middle, in radii). way: its slope is q * way.
float ball_height(vec3 q, float high, out float way) {
    float s = dot(q, q), t = 1.0 - s;
    way = 0.0;
    if (t <= 0.0) return 0.0;
    if (high > 0.0) { way = t * (12.0 - 24.0 * s) * high; return t * t * (4.0 * s - 1.0) * high; }
    way = 4.0 * t * high;
    return -t * t * high;
}

// One wave at a place in its grid. xyz: its slope, w: its height in lengths of the wave. even: its height, from -1 to 1.
vec4 wave_in(uvec3 c, vec3 f, int j, out float even) {
    int k = LONGEST - j;
    even = 0.0;
    if ((k & 1) == 0) {
        vec3 u = soft(f), du = 6.0 * f * (1.0 - f);
        uint o = uint(j);
        float a = corner_of(c, o), b = corner_of(c + uvec3(1, 0, 0), o), e = corner_of(c + uvec3(0, 1, 0), o), g = corner_of(c + uvec3(1, 1, 0), o);
        float h = corner_of(c + uvec3(0, 0, 1), o), i = corner_of(c + uvec3(1, 0, 1), o), m = corner_of(c + uvec3(0, 1, 1), o), l = corner_of(c + uvec3(1, 1, 1), o);
        float k1 = b - a, k2 = e - a, k3 = h - a, k4 = a - b - e + g, k5 = a - e - h + m, k6 = a - b - h + i, k7 = -a + b + e - g + h - i - m + l, size = exp2(float(-flat_wave(k)));
        even = a + k1 * u.x + k2 * u.y + k3 * u.z + k4 * u.x * u.y + k5 * u.y * u.z + k6 * u.z * u.x + k7 * u.x * u.y * u.z;
        return vec4(du * vec3(k1 + k4 * u.y + k6 * u.z + k7 * u.y * u.z, k2 + k5 * u.z + k4 * u.x + k7 * u.z * u.x, k3 + k6 * u.x + k5 * u.y + k7 * u.x * u.y), even) * size;
    }
    float high, way;
    vec4 ball = ball_of(c, j, high);
    if (high == 0.0) return vec4(0.0);
    vec3 q = (f - ball.xyz) / ball.w;
    float w = ball_height(q, high, way);
    return vec4(q * way / ball.w, w);
}
float tone_after(float tone, float even) { return tone * 0.85 + even * 0.3; }
