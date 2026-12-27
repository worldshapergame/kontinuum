// Stage 1: how bright is what a pixel sees? Light is counted in units where a white stone that faces the sun has 1.
// The stone of this planet: grey, a little warm. It gives back about a seventh to a fifth of the light, as the stone of our own moon and of deserts does.
vec3 stone_of(uint l) { return vec3(0.30, 0.285, 0.265) + float(l >> 22 & 7u) * vec3(0.011, 0.0105, 0.010); }
const vec3 SUNLIGHT = vec3(1.0, 0.95, 0.88);
const vec3 STARLIGHT = vec3(0.0016, 0.0019, 0.0025);        // what comes from an empty sky. Truly it is a million times less than the sun, but an eye that waits in the dark sees it
// One side of the sky is brighter: there lies the band of our galaxy. So you see the shape of a stone in the shade, too, and the hole that you carve there
vec3 starlight(vec3 n) { return STARLIGHT * (1.0 + 0.8 * dot(n, vec3(-0.36, 0.48, -0.8))); }
// Bright light presses the film together, dark light passes nearly as it is. The screen itself shows about the square of what it gets.
vec3 shown(vec3 light) { return sqrt(light / (1.0 + 0.4 * light)); }

// Bounced light (bounce.comp, smooth.comp) lies in three parts of `probes`: two pictures as in `seen`, and a smoothed one.
uint probes_at(int at) { return uint(at) >> 6; }
#define PROBES_SMOOTH (uint(pc.most) >> 5)
uint pack_from(vec3 v) { uvec3 q = uvec3(clamp(v / (8.0 * abs(v) + 0.25) * 4.0 + 0.5, 0.0, 1.0) * 1023.0 + 0.5); return q.x | q.y << 10 | q.z << 20; }      // small values exactly, large ones roughly
vec3 unpack_from(uint w) { vec3 q = (vec3(w & 1023u, w >> 10 & 1023u, w >> 20 & 1023u) / 1023.0 - 0.5) * 0.25; return 0.25 * q / max(1.0 - 8.0 * abs(q), 1e-3); }
// Do two places belong together? As deep, and turned the same way.
float likeness(float deep, vec3 n, float other_deep, vec3 other_n) {
    float apart = abs(deep - other_deep);
    return max(1.0 - apart * 5.0, 0.0) * pow(max(dot(n, other_n), 0.0), 3.0) + 1e-4 * max(1.0 - apart, 0.0);
}
// Where was a place in the last picture? d: along the view, one unit deep.
vec2 old_place(Camera c, vec3 d, float deep) {
    float w = float(pc.width) * 0.5, h = float(pc.height) * 0.5, in_ahead = c.move[2].w;
    vec3 gone = c.right.xyz * (c.move[0].w - in_ahead * w) * c.ahead.w - c.up.xyz * (c.move[1].w - in_ahead * h) * c.ahead.w + c.ahead.xyz * in_ahead, p = d - gone * exp2(-deep);
    Camera o = cameras[pc.before];
    float z = max(dot(p, o.ahead.xyz), 1e-6);
    return vec2(dot(p, o.right.xyz), -dot(p, o.up.xyz)) / (z * o.ahead.w) + vec2(pc.was_width, pc.was_height) * 0.5;
}
// The light that a place with this way out gets from all sides: of the sun by way of other stones, and how much of the sky it sees.
vec2 gathered(vec2 light, vec3 from, vec3 probe_n, vec3 n) {
    float turn = light.x > 1e-6 ? 1.5 * dot(from, n - probe_n) / light.x : 0.0;
    return vec2(light.x * clamp(1.0 + turn, 0.1, 2.5), light.y);
}
