// Light that comes from other stone. It lies in the world and not on the screen: a table of small cubes, each about 16 pixels wide where it is seen, one for each of six
// directions that stone can face. A few rays in each picture (bounce.comp) add what they find to the average there, so the light gets better as long as one looks, and stays
// when one turns away. Units: the sun shines with 2.2, and stone gives back a half of what it gets.
#define LAMPS_ALL 65536u
#define SUNSHINE 2.2
#define STARS 0.03              // the light of the stars, from everywhere: so a deep hole is not quite black
// Not evenly: they stand close together in a band around the whole sky, most of all on one side of it, as our galaxy does. So stone has a bright and a dark side in the shade, too.
float stars(vec3 d) {
    float band = 1.0 - abs(dot(d, vec3(0.48, 0.62, -0.6207))), side = 0.5 + 0.5 * dot(d, vec3(-0.6, 0.76, 0.2951));
    return STARS * (0.2 + 6.6 * band * band * side * side);
}
#define AGE uint(pc.turn >> 5 & 0x3fffff)
struct Lamp { uint at, key; };
Lamp lamp_of(uvec3 c, int level, uint face) {
    uint h = c.x * 0x8da6b343u ^ c.y * 0xd8163841u ^ c.z * 0xcb1ab31fu ^ uint(level * 8 + int(face)) * 0x9e3779b9u;
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 13; h *= 0x297a2d39u; h ^= h >> 15;
    uint k = (c.x * 0x9e3779b1u ^ c.y * 0x85ebca77u ^ c.z * 0xc2b2ae3du ^ uint(level * 8 + int(face)) * 0x27d4eb2fu);
    k ^= k >> 13; k *= 0x165667b1u; k ^= k >> 16;
    return Lamp(h % (LAMPS_ALL - 3u), k & 0x3fffffffu | 0x40000000u);
}
uint face_of(vec3 n) {
    vec3 a = abs(n);
    return a.x >= a.y && a.x >= a.z ? (n.x > 0.0 ? 0u : 1u) : a.y >= a.z ? (n.y > 0.0 ? 2u : 3u) : (n.z > 0.0 ? 4u : 5u);
}
// The size of the cubes there, as a power of 2 of units of window w. far: how far it is from the eye.
int lamp_size(float far) { return max(int(floor(log2(max(16.0 * cameras[pc.now].ahead.w * far, 1.0)) + 0.5)), 1); }

// How much light lies there: y: how sure that is, 0 to 1.
vec2 lamps_facing(int w, vec3 x, uint face, int size) {
    float wide = exp2(float(size));
    vec3 low = x - 0.5 * wide, whole = floor(low);
    Spot s = spot(w, ivec3(whole), low - whole);
    uvec3 c = cell_of(s, size);
    vec3 f = part_of(s, size);
    f = f * f * (3.0 - 2.0 * f);
    vec2 sum = vec2(0.0);
    for (uint i = 0u; i < 8u; i++) {
        uvec3 o = uvec3(i & 1u, i >> 1 & 1u, i >> 2);
        vec3 v = mix(1.0 - f, f, vec3(o));
        float weight = v.x * v.y * v.z;
        if (weight < 0.02) continue;
        Lamp l = lamp_of(c + o, size + 16 * w + FR.how.x, face);
        for (uint j = 0u; j < 4u; j++) {
            uvec4 e = lamps[l.at + j];
            if (e.x != l.key) continue;
            weight *= min(float(e.z & 1023u), 8.0) * 0.125;
            sum += vec2(uintBitsToFloat(e.y), 1.0) * weight;
            break;
        }
    }
    return sum.y > 0.0 ? vec2(sum.x / sum.y, sum.y) : vec2(0.0);
}
vec2 lamps_near(int w, vec3 x, vec3 n, int size) { return lamps_facing(w, x, face_of(n), size); }
// The same for stone that faces between those directions: so one sees its shape in the shade, too.
vec2 lamps_around(int w, vec3 x, vec3 n, int size) {
    vec3 part = n * n;
    part = max(part - 0.04, 0.0); part /= part.x + part.y + part.z;
    vec2 sum = vec2(0.0);
    for (int i = 0; i < 3; i++) {
        if (part[i] <= 0.0) continue;
        vec2 one = lamps_facing(w, x, uint(i * 2 + (n[i] > 0.0 ? 0 : 1)), size) ;
        sum += vec2(one.x * one.y, one.y) * part[i];
    }
    return sum.y > 0.0 ? vec2(sum.x / sum.y, sum.y) : vec2(0.0);
}
#define GLOW_MOST 4.0
uint pack_glow(float g) { return uint(sqrt(clamp(g / GLOW_MOST, 0.0, 1.0)) * 4095.0 + 0.5); }
float glow_of(uint w) { float q = float(w & 4095u) / 4095.0; return q * q * GLOW_MOST; }
#define G_SPOT(s, c, w, at, l) \
    vec3 at = along(c, vec2(pixel) + inside_of(s.x)); float l = deep_of(s.x) + log2(length(at)); int w = window_for(l); at *= in_window(deep_of(s.x), w);
