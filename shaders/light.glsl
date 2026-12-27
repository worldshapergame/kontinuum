// Light that bounces. Every place of the stone remembers how much light other stone sends to it, and it learns that a little better with each picture (bounce.comp).
//   glow   lives in the world: a table of small cubes, each about 8 pixels wide where it is seen, one entry for each of six sides. Turn around, and it is still there.
//   warm   lives in the picture: 8 x 8 pixels together know how much of that light comes, and from which side more. It makes the steps between the cubes soft.
// All light is counted as "what a white wall would send back": 1 in a room where everything shines with 1.
// Needs walk.glsl before it, except for shade.comp (SHADES).
#ifndef GLOW_W
#define GLOW_W readonly
#endif
#ifndef WARM_W
#define WARM_W readonly
#endif
layout(std430, binding = 17) GLOW_W buffer Glow { uvec4 glow[]; };               // x: which cube, y: red and green, z: blue and how many rays it stands on, w: when it was needed last
layout(std430, binding = 18) WARM_W buffer Warm { uvec4 warm[]; };               // two pictures: x: how much, and how much more towards +x. y: +y and +z. z: red and blue, in parts of the whole. w: how deep, and how many pictures it stands on
#define SUNLIGHT (vec3(1.0, 0.95, 0.88) * 2.2)
#define STARLIGHT (vec3(0.8, 0.9, 1.0) * 0.0022)                                 // much more than the real one, so that the night is dark and not black
#define FURNACE ((pc.flags & 256) != 0)                                          // a test: no sun, a sky that shines with 1, and stone that sends back a half and glows with the other half. Then everything has to be 1
float white_of(uint l) { return 0.45 + float(l >> 22 & 7u) * 0.014; }
#define STONE 0.5
#define SHINES (FURNACE ? 0.5 : 0.0)
float bright(vec3 c) { return dot(c, vec3(0.25, 0.6, 0.15)); }

struct Tile { float light; vec3 lean; vec2 tint; float deep, count; };
Tile tile_from(uvec4 w) {
    vec2 a = unpackHalf2x16(w.x), b = unpackHalf2x16(w.y), c = unpackHalf2x16(w.z), d = unpackHalf2x16(w.w);
    return Tile(a.x, vec3(a.y, b), c, d.x, d.y);
}
uvec4 tile_word(Tile t) { return uvec4(packHalf2x16(vec2(t.light, t.lean.x)), packHalf2x16(t.lean.yz), packHalf2x16(t.tint), packHalf2x16(vec2(t.deep, t.count))); }
float tile_light(Tile t, vec3 n) { return max(t.light + dot(t.lean, n), 0.2 * t.light); }
vec2 tint_of(vec3 c) { float b = bright(c); return b > 1e-5 ? clamp(c.rb / b, 0.0, 3.0) : vec2(1.0); }
vec3 tinted(float light, vec2 tint) { return light * vec3(tint.x, (1.0 - 0.25 * tint.x - 0.15 * tint.y) / 0.6, tint.y); }

#ifndef SHADES
// ── The table ───────────────────────────────────────────────────────────────────────────

#define TRIES 4u
uint face_of(vec3 n) { vec3 a = abs(n); return a.x > a.y && a.x > a.z ? (n.x > 0.0 ? 0u : 1u) : a.y > a.z ? (n.y > 0.0 ? 2u : 3u) : (n.z > 0.0 ? 4u : 5u); }
int level_of(float t) { return clamp(int(ceil(log2(max(t * cameras[pc.now].ahead.w * 8.0, 1.0)))), 0, 28); }
// Which cube is it, on all levels of the kosmos the same number? x: where in the table, y: its name.
uvec2 name_of(int band, uvec3 p, int level, uint face) {
    uvec3 c = (p >> level) + (OVER_LOW(band).xyz >> level) + (OVER_HIGH(band).xyz << (31 - level) << 1);
    uint salt = uint(band * 16 + level) * 8u + face;
    uint a = mixed(c + salt * 0x9e3779b9u), b = mixed(c.zxy * 0x85ebca6bu + (salt ^ 0x5bd1e995u) * 0xc2b2ae35u);
    return uvec2(a, b | 1u);
}
int find_glow(uvec2 name) {
    uint most = uint(glow.length()) - 1u;
    for (uint k = 0u; k < TRIES; k++) { uint i = (name.x + k) & most; if (glow[i].x == name.y) return int(i); }
    return -1;
}
vec3 light_in(uvec4 g) { return vec3(unpackHalf2x16(g.y), unpackHalf2x16(g.z).x); }
float count_in(uvec4 g) { return unpackHalf2x16(g.z).y; }
// What is known there, also from the next larger or smaller cubes. w: on how many rays it stands, 0: nothing.
vec4 known_glow(int band, uvec3 p, int level, uint face) {
    int i = find_glow(name_of(band, p, level, face));
    if (i >= 0) return vec4(light_in(glow[i]), count_in(glow[i]));
    for (int k = 1; k <= 3; k++) {
        i = find_glow(name_of(band, p, min(level + k, 30), face));
        if (i < 0 && k < 3 && level >= k) i = find_glow(name_of(band, p, level - k, face));
        if (i >= 0) return vec4(light_in(glow[i]), min(count_in(glow[i]), 6.0));
    }
    return vec4(0.0);
}

// ── A ray for bounced light ─────────────────────────────────────────────────────────────

vec3 around_normal(vec3 n, vec2 u) {                                             // more rays where they count more: straight up from the wall
    float r = sqrt(u.x), a = 6.2831853 * u.y;
    vec3 s = normalize(cross(n, abs(n.x) < 0.7 ? vec3(1, 0, 0) : vec3(0, 1, 0)));
    return normalize(s * (r * cos(a)) + cross(n, s) * (r * sin(a)) + n * sqrt(max(1.0 - u.x, 0.0)));
}
vec2 dice(uint a, uint b, uint c) { uint h = mixed(uvec3(a, b, c)), g = h * 0x2c1b3c6du ^ h >> 11; return vec2(h & 0xffffu, g >> 16) * (1.0 / 65536.0); }
float sun_from(int band) { return band > cameras[pc.now].info.y ? 1.0 : uintBitsToFloat(tops[band * 96 + 84]); }      // how much of the sun is free from this band on (far.comp)
vec4 far_light(int band) { uint at = uint(band * 96 + 85); return vec4(uintBitsToFloat(tops[at + 2u]), uintBitsToFloat(tops[at + 3u]), uintBitsToFloat(tops[at + 4u]), uintBitsToFloat(tops[at])); }
// What comes from direction d, from beyond this band: w for all directions together, and more from where xyz points.
vec3 far_glow(int band, vec3 d) {
    if (FURNACE) return vec3(1.0);
    if (band > cameras[pc.now].info.y) return STARLIGHT;
    vec4 l = far_light(band);
    return vec3(1.0, 0.97, 0.92) * max(l.w + dot(l.xyz, d), bright(STARLIGHT));
}
struct Place { int band; vec3 at; vec3 n; };                                     // at: from the eye, in units of the band
uvec3 in_window(Place p) { return EYE_IN(p.band).xyz + uvec3(ivec3(floor(p.at))); }
vec3 in_radii(Place p) { return cameras[pc.now].ball.xyz + p.at / uintBitsToFloat(EYE_IN(p.band).w); }

#define WIDE 0.05                                                                // a ray for bounced light is a wide cone: coarse stone is good enough
// How much of the sun falls on this place, with a shadow?
float sun_on(Place p, vec3 sun, float size) {
    float high = dot(p.n, sun);
    if (high <= 0.0 || FURNACE) return 0.0;
    Place from = Place(p.band, p.at + p.n * (2.5 * size + 2.0), p.n);
    Found f = walk_to_sun(p.band, in_window(from), sun, in_radii(from), size, WIDE);
    return f.t > 1e29 ? high * sun_from(p.band + 2) : 0.0;
}
// What comes back from direction d? Gives the place it met, too. 0: stone, 1: the sky, 2: too far away to know the place, 3: stone that is not made yet.
int meet(Place p, vec3 d, float size, out Place there, out float cell) {
    there = p; cell = 0.0;
    float enter, leave;
    if (!meets_ball(in_radii(p), d, enter, leave)) return 1;
    uvec3 start = in_window(p);
    Found f = walk(p.band, start, d, 0.0, size, WIDE, common_with(p.band, EYE_IN(p.band).xyz, start), leave, p.band + 2);
    if (f.shift == -1) { there.band = f.band; return 2; }
    if (f.t > 1e29) return 1;
    there = Place(f.band, p.at * exp2(-16.0 * float(f.band - p.band)) + d * f.t, direction(f.look));
    cell = exp2(float(f.shift));
    return f.missing && cell > 4.0 * (size + WIDE * f.t) ? 3 : 0;                 // a little too coarse does not matter
}
#endif
