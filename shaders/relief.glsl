// Stage 0: the rule of the little moon. A ball of 1000 km radius with waves on it from 64 km down to a millimetre, each half as long.
// Nothing of it is stored. Every cell asks the rule when somebody looks.
const int LONGEST = 27;                                   // 2^27 units = 64 km
const uvec3 MIDDLE = uvec3(0x80000000u);

float height_of(int k) { return exp2(float(k)) * (k >= 22 ? 0.012 : 0.05); }     // waves longer than 2 km are flatter
float height_left(int k) { return height_of(k) + (k >= 22 ? 0.038 * 4194304.0 : 0.0); }        // all waves shorter than 2^k together, at most

float chance(uvec3 c, uint k) {
    uint h = c.x * 0x8da6b343u ^ c.y * 0xd8163841u ^ c.z * 0xcb1ab31fu ^ k * 0x9e3779b9u;
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 13;
    return float(h & 0xffffu) * (2.0 / 65535.0) - 1.0;
}
// How the ground leans at place p, down to waves that are `wide` units long, and its shade. `node`: what the node there knows, whose cells are 2^shift units large. It holds only
// waves that are long for it. So each pixel gets its own colour, however coarse the stone still is: in 0.1.2 up to 64 cells had one colour, and coarse stone looked like blotches.
vec4 wave(uvec3 p, vec3 more, int k);
uint fine_look(uvec3 p, uint node, int shift, float wide) {
    int least = clamp(int(ceil(log2(max(wide, 1.0)))), 1, 24);
    vec3 up = normalize(vec3(ivec3(p - MIDDLE))), long_ones = direction(node), lean = vec3(0.0);
    for (int k = min(shift + 3, LONGEST); k >= least; k--) lean += wave(p, vec3(0.0), k).xyz;
    uint shade = uint(chance(p >> uint(least + 1), 77u) * 3.75 + 4.0);
    return pack_look(normalize(long_ones / max(dot(long_ones, up), 0.2) - lean), shade);
}
// One wave at place p: xyz its slope for each unit, w its height.
vec4 wave(uvec3 p, vec3 more, int k) {
    uvec3 c = p >> k;
    vec3 f = (vec3(p & uvec3((1u << k) - 1u)) + more) * exp2(float(-k));
    vec3 u = f * f * (3.0 - 2.0 * f), du = 6.0 * f * (1.0 - f);
    uint o = uint(k);
    float a = chance(c, o), b = chance(c + uvec3(1, 0, 0), o), e = chance(c + uvec3(0, 1, 0), o), g = chance(c + uvec3(1, 1, 0), o);
    float h = chance(c + uvec3(0, 0, 1), o), i = chance(c + uvec3(1, 0, 1), o), j = chance(c + uvec3(0, 1, 1), o), l = chance(c + uvec3(1, 1, 1), o);
    float k1 = b - a, k2 = e - a, k3 = h - a, k4 = a - b - e + g, k5 = a - e - h + j, k6 = a - b - h + i, k7 = -a + b + e - g + h - i - j + l;
    float size = height_of(k);
    return vec4(du * vec3(k1 + k4 * u.y + k6 * u.z + k7 * u.y * u.z, k2 + k5 * u.z + k4 * u.x + k7 * u.z * u.x, k3 + k6 * u.x + k5 * u.y + k7 * u.x * u.y) * size * exp2(float(-k)),
                (a + k1 * u.x + k2 * u.y + k3 * u.z + k4 * u.x * u.y + k5 * u.y * u.z + k6 * u.z * u.x + k7 * u.x * u.y * u.z) * size);
}
