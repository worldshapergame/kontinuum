// Light that comes from the stone around. It lives in the world: every patch of ground about 16 pixels wide remembers how much reaches it, as part of the light of the sun.
// A few rays in each picture bounce off the ground (bounce.comp) and bring back what they find: light of the sun on other stone, and what that stone itself remembers. So light
// bounces on and on without extra rays, and when one turns around, the light is already there.
// A patch: which one it is, the sum of all light that was found (GLOW_ONE is all of the sun), how many rays that were, and when it was needed last. Four patches share a place.
#define GLOW_ONE 32768.0
#define GLOW_STEADY 1024u                                                         // a patch is the mean of about so many rays. More: steadier, but slower when something changes

uint glow_mix(uint h, uint v) { h = (h ^ v) * 0x2c1b3c6du; return h ^ h >> 15; }
// p: the place, s: patches are 2^s units wide, dice: which of the patches around it answers: the nearer ones more often. So there are no borders.
uint glow_cube(int j, uvec3 p, int s, uvec3 dice) {
    uvec3 cube; vec3 inside;
    p += (dice & uvec3((1u << s) - 1u)) - (1u << (s - 1));
    stand_at(j, p);
    net(s, cube, inside);
    return glow_mix(glow_mix(glow_mix(glow_mix(0x9e3779b9u, cube.x), cube.y), cube.z), uint(s + at_octave + 8192));
}
// Each patch has six sides, and each side has light of its own. n: how the ground leans there
uvec2 glow_key(uint cube, vec3 n, int side) {
    uint h = glow_mix(cube, uint(side * 2) + (n[side] < 0.0 ? 1u : 0u));
    return uvec2((h & uint(glow.length() / 4 - 1)) * 4u, glow_mix(h, 0x27d4eb2fu) >> 1 | 1u);
}
int glow_side(vec3 n, uint dice) {                                                // for a ray that brings light: one of the three sides it faces, the one it faces most the most often
    float one = float(dice >> 16) / 65536.0;
    return one < n.x * n.x ? 0 : one < n.x * n.x + n.y * n.y ? 1 : 2;
}
// wide: a pixel there, in units
int glow_size(float wide) { return clamp(int(floor(log2(max(wide, 0.25)) + 4.5)), 2, 30); }
float glow_read(uvec2 key, out uint many) {
    for (uint i = 0u; i < 4u; i++) {
        uvec4 g = glow[key.x + i];
        if (g.x == key.y && g.z > 0u) { many = g.z; return float(g.y) / GLOW_ONE / float(g.z); }
    }
    many = 0u;
    return -1.0;
}
// Below 0: nobody knows yet. The three sides that a place faces are mixed. (One of them by dice was not enough: on a round wall one side is dark and the next one bright, and that
// was salt and pepper until each pixel had asked a dozen times.)
float glow_at(int j, uvec3 p, vec3 n, float wide, uint h) {
    int s = glow_size(wide);
    uvec3 dice = uvec3(h, glow_mix(h, 1u), glow_mix(h, 2u));
    vec3 q = max(n * n - 0.1, 0.0);                                               // a side that it hardly faces is not worth reading
    uint near = glow_cube(j, p, s, dice), far = 0u;
    float sum = 0.0, all = 0.0;
    for (int side = 0; side < 3; side++) if (q[side] > 0.0) {
        uint many, more = 0u;
        float light = glow_read(glow_key(near, n, side), many);
        if (many < 64u) {
            // Too few rays yet. What does the larger patch say? And if that knows little, too, the mean of the picture counts more: else one lucky ray draws a group of bright dots into a shadow
            if (far == 0u) far = glow_cube(j, p, min(s + 2, 30), dice.yzx);
            float wider = glow_read(glow_key(far, n, side), more), few = float(many), some = min(float(more), 64.0);
            wider = (max(wider, 0.0) * some + control.mean_glow * 12.0) / (some + 12.0);
            light = mix(wider, max(light, 0.0), few / 64.0);
        }
        sum += q[side] * light;
        if (many + more > 0u) all = 1.0;
    }
    return all > 0.0 ? sum / (q.x + q.y + q.z) : -1.0;
}
