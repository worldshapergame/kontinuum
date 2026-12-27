// The rule of the stone: a planet of 1900 km with waves on it from 64 km down without end, each half as long as the one before, and the strokes of the hand.
// Nothing of it is stored. Every cell asks the rule when somebody looks. native/far.cpp has the same rule with exact numbers, and works out for the eye what all of it adds up to there.
// Here only differences from the eye are asked for. So the numbers stay small at every size.
const int LONGEST = 27;                                   // 2^27 units of 2^-11 m = 64 km

float height_of(int k) { return k >= 22 ? 786.0 / 65536.0 : 3277.0 / 65536.0; }      // of a wave, in its own lengths: waves longer than 2 km are flatter
// All waves shorter than 2^s units of a window together, at most, in these units. o: the wave that is one unit long there.
float height_left(int s, int o) {
    int k = min(s + o, LONGEST + 1);
    return k >= 22 ? 0.012 * pow2(k - o) + 0.0381 * pow2(22 - o) : 0.0501 * pow2(k - o);
}

float chance(uvec3 c, uint k) {
    uint h = c.x * 0x8da6b343u ^ c.y * 0xd8163841u ^ c.z * 0xcb1ab31fu ^ k * 0x9e3779b9u;
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 13;
    return float(h & 0xffffu) / 32768.0 - 1.0;
}

// The place that everything below asks about: p in window j, as a place in the world with 96 bits. Read from memory once and not for every wave, because memory is what the phone is slow at.
uvec3 at_low, at_high, at_top;
int at_octave;
void stand_at(int j, uvec3 p) {
    at_low = P.win[j].low + p;
    uvec3 over = uvec3(lessThan(at_low, p));
    at_high = P.win[j].high + over;
    at_top = P.win[j].top + uvec3(lessThan(at_high, over));
    at_octave = P.win[j].octave;
}
// Where that is in the net of the wave that is 2^s units long: in which cube, and where in there.
void net(int s, out uvec3 cube, out vec3 inside) {
    if (s < 32) {
        cube = s == 0 ? at_low : at_low >> s | at_high << (32 - s);
        inside = vec3(at_low & uvec3((1u << s) - 1u)) * pow2(-s);
    } else {
        int t = s - 32;
        cube = t == 0 ? at_high : at_high >> t | at_top << (32 - t);
        inside = vec3(t == 0 ? at_low : at_high << (32 - t) | at_low >> t) / 4294967296.0;
    }
}
// chance() at four corners of a cube, its lower or its upper side. What they have in common is worked out once.
const uvec3 MIX = uvec3(0x8da6b343u, 0xd8163841u, 0xcb1ab31fu);
vec4 four(uvec3 c, uint k) {
    uvec3 a = c * MIX, b = a + MIX;
    uvec4 h = uvec4(a.x, b.x, a.x, b.x) ^ uvec4(a.yy, b.yy) ^ (a.z ^ k * 0x9e3779b9u);
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 13;
    return vec4(h & 0xffffu) / 32768.0 - 1.0;
}
vec3 soft(vec3 f) { return f * f * (3.0 - 2.0 * f); }
float between(vec4 low, vec4 high, vec3 u) {                                     // the corners of a cube, and a place in it
    vec4 v = mix(low, high, u.z);
    vec2 w = mix(v.xz, v.yw, u.x);
    return mix(w.x, w.y, u.y);
}
// One wave in the middle of that cell: xyz its slope for each unit, w its height in units.
vec4 wave(int s) {
    uvec3 c; vec3 f;
    net(s, c, f);
    f += 0.5 * pow2(-s);
    vec3 u = soft(f), du = 6.0 * f * (1.0 - f);
    int k = s + at_octave;
    vec4 a = four(c, uint(k)), b = four(c + uvec3(0, 0, 1), uint(k)), m = mix(a, b, u.z), d = b - a;
    vec2 x = mix(m.xz, m.yw, u.x), y = mix(d.xz, d.yw, u.x);
    float size = height_of(k);
    return vec4(du * vec3(mix(m.y - m.x, m.w - m.z, u.y), x.y - x.x, mix(y.x, y.y, u.y)) * size, mix(x.x, x.y, u.y) * size * pow2(s));
}

// What the processor knows about the waves at the eye.
vec4 at_eye(int k) {
    int i = k - P.waves_from, fine = WAVES - WAVES_TOP;
    return P.waves[i < fine ? max(i, 0) : clamp(WAVES + k - (LONGEST + 2), fine, WAVES - 1)];
}
vec3 lean_from(int k) { return at_eye(k).xyz; }                                   // all waves from number k on together
float below(int k, int o) { return k <= P.waves_from ? 0.0 : at_eye(k).w * pow2(k - o); }      // the height of all waves below number k, in units of a window

// How much farther is a place r (units of window j, from the eye) from the line of a part than the eye is? turned: the direction from the line to there.
float farther(Part e, int j, vec3 r, out vec3 turned) {
    int m = e.scale + P.win[0].octave - P.win[j].octave;                          // 2^m units of this window are 1 unit of the part
    float over = e.over * pow2(-m);
    vec3 w = r;
    if (e.from != e.to) {
        float a = dot(r, e.line), size = pow2(m), from = e.from * size, to = e.to * size, go;
        if (e.from > 0.0) go = a > to ? to - from : max(a - from, 0.0);
        else if (e.to < 0.0) go = a < from ? from - to : min(a - to, 0.0);
        else go = clamp(a, from, to);
        w -= go * e.line;
    }
    vec3 to = e.off + w * over;
    float l = length(to);
    turned = to / max(l, 1e-9);
    return (2.0 * dot(e.off, w) + dot(w, w) * over) / (l + 1.0);
}
float gap_of(Part e, int j) { return e.gap * pow2(e.gap_at + P.win[0].octave - P.win[j].octave); }                  // how far the eye is outside of it, units of window j
vec3 lean_over(Part e) { return P.waves[e.waves_at].xyz; }                                                          // of all waves that it does not have
// Could a place be in one of the strokes of a group? r: seen from the eye, units of window j. room: so near counts, too. Everything in radii of its ball: in units, a stroke of the
// hand can be so large and so far away, seen from deep down in the hole that it made, that no float holds it.
bool near_group(Part ball, int j, vec3 r, float room) {
    float size = ball.over * pow2(P.win[j].octave - P.win[0].octave - ball.scale), reach = 1.02 + room * size;
    vec3 d = r * size - ball.off;
    return dot(d, d) < reach * reach;
}
vec3 up_at(int j, vec3 r) {                                                       // away from the middle of the planet
    Part e = P.ball[0];
    return normalize(e.off + r * (e.over * pow2(P.win[j].octave - P.win[0].octave - e.scale)));
}
#define ADD 0
#define CARVE 1

// Everything about one place: how far it is outside of the stone, how the surface leans there, and who made it. Waves shorter than 2^least units do not count.
// Costs much. Only for the few pixels that see what a hand has made. finest: how much the shortest wave counts for the direction, 0 to 1.
struct Stone { float gap; vec3 side; int who; };                                 // who: 0: the planet, 1: the sun, 2 and more: a stroke
vec4 waves_here[27];                                                             // all waves from number `from` up to here together
void ask_part(inout Stone all, Part e, int j, vec3 r, int from, int to, int who) {
    int o = P.win[j].octave, know = clamp(e.waves - o, from, to);
    vec3 side;
    float far_off = farther(e, j, r, side), sign_of = e.kind == CARVE ? -1.0 : 1.0;
    vec4 w = waves_here[know - from];
    vec3 rest = e.waves > to + o ? lean_from(to + o) - lean_over(e) : vec3(0.0);
    float gap = gap_of(e, j) + sign_of * far_off - (w.w - below(min(e.waves, to + o), o) + dot(rest, r));
    if (e.kind == CARVE ? gap > all.gap : gap < all.gap) all = Stone(gap, side * sign_of - w.xyz - rest, who);
}
Stone stone_at(int j, vec3 r, uvec3 p, int least, float finest, bool hand) {
    int o = P.win[j].octave, to = min(exponent(max(length(r), 1.0)) + 13, LONGEST + 1 - o), from = clamp(least, to - 26, to);
    vec4 sum = vec4(0.0);
    stand_at(j, p);
    for (int i = 0; i < 27; i++) {
        waves_here[i] = sum;
        if (from + i < to) sum += wave(from + i) * (i == 0 ? vec4(vec3(finest), 1.0) : vec4(1.0));
    }
    Stone all = Stone(1e30, vec3(0.0, 1.0, 0.0), 0);
    ask_part(all, P.ball[0], j, r, from, to, 0);
    ask_part(all, P.ball[1], j, r, from, to, 1);
    if (hand) for (uint g = 0u; g < P.groups; g++) {
        Part ball = parts[P.parts_at + g];
        if (!near_group(ball, j, r, 2.0)) continue;
        for (uint i = g * 64u; i < min(g * 64u + 64u, P.parts); i++) ask_part(all, parts[P.parts_at + PART_GROUPS + i], j, r, from, to, int(i) + 2);
    }
    return all;
}

// The shortest wave fades in: it counts nothing while it is only 2 pixels long, and all when it has 4. Up to 0.1.7 it came at once, and that was a line across the ground.
int finest_wave(float wide) { return clamp(int(ceil(log2(max(wide, 1.0)))), 1, 30); }
float finest_part(float wide) { return clamp(pow2(finest_wave(wide)) / max(wide, 1.0) - 1.0, 0.0, 1.0); }
uint shade_at(int least) {
    uvec3 cube; vec3 inside;
    net(least + 1, cube, inside);
    return uint(chance(cube, uint(least + 78 + at_octave)) * 3.75 + 4.0);
}

// A ray stops at the front of a cell, and that is up to a cell and a half above the ground. Seen flat, the ground itself is many pixels farther. As long as the eye only
// turns, nobody sees that. When it walks, a point at the wrong distance slides over the ground, and up to 0.1.6 this tore the grain of the stone into soft spots. So from
// the place `t` along the ray d (from the eye, units of window j) the ray goes on to the ground itself, but at most to `from` or `to`. The rule is asked, not the tree: so the
// point and its look are the same however large the cell was. Only the planet's own ground: where a hand has been, stone_at() has to be asked.
// Gives back side and shade; t is made right; `off`: how high that is above the ground still, in sizes of two pixels.
// `way`: how far it may have to go. Waves four times as long as that are nearly straight there, and are asked only once.
#define RAY_TRIES 4
#define FILL_TRIES 2
uint on_ground(int j, vec3 d, inout float t, float from, float to, float way, float two_pixels, int tries, out float off) {
    Part e = P.ball[0];
    int o = P.win[j].octave, top = min(exponent(max(t, 1.0)) + 13, LONGEST + 1 - o), least = clamp(finest_wave(two_pixels * t), top - 26, top), some = clamp(int(ceil(log2(4.0 * way))), least, top);
    vec3 first = d * t, rest = e.waves > top + o ? lean_from(top + o) - lean_over(e) : vec3(0.0), n;
    float base = gap_of(e, j) + below(min(e.waves, top + o), o);
    vec4 long_ones = vec4(0.0);
    stand_at(j, cell_at(j, first));
    for (int s = top - 1; s >= some; s--) long_ones += wave(s);
    for (int i = 0; i < tries; i++) {
        vec3 at = d * t;
        stand_at(j, cell_at(j, at));
        least = clamp(finest_wave(two_pixels * t), top - 26, some);
        vec4 sum = long_ones;
        for (int s = some - 1; s >= least; s--) sum += wave(s) * (s == least ? vec4(vec3(finest_part(two_pixels * t)), 1.0) : vec4(1.0));
        vec3 side;
        off = base + farther(e, j, at, side) - sum.w - dot(long_ones.xyz, at - first) - dot(rest, at);
        n = side - sum.xyz - rest;
        if (i < tries - 1) t = clamp(t + off / max(-dot(n, d), 0.05 * length(n)), from, to);
        else off /= two_pixels * t;
    }
    return pack_side(normalize(n), shade_at(least));
}

// How the ground of the planet leans at place p, down to waves that are `wide` units long, and its shade. `node`: what the node there knows, whose cells are 2^shift units large.
// It holds only waves that are long for it. So each pixel gets its own colour, however coarse the stone still is: in 0.1.2 up to 64 cells had one colour, and coarse stone
// looked like blotches. Where a hand has been (HAND), the node does not know enough: stone_at() has to be asked.
uint fine_look(int j, vec3 r, uvec3 p, uint node, int shift, float wide) {
    int least = finest_wave(wide), o = P.win[j].octave;
    float finest = finest_part(wide);
    // The node knows the way in which its ground leans, but not how steep it is. That comes from the waves that are straight from here to the eye: `all` is what they and the ball make of it.
    vec3 all = up_at(j, r) - lean_from(min(exponent(max(length(r), 1.0)) + 13, LONGEST + 1 - o) + o), side = direction(node), lean = vec3(0.0);
    float steep = length(all);
    side *= steep * steep / max(dot(side, all), 0.2 * steep);
    stand_at(j, p);
    for (int s = min(shift + 3, LONGEST - o); s >= least; s--) lean += wave(s).xyz * (s == least ? finest : 1.0);
    return pack_side(normalize(side - lean), shade_at(least));
}

// What a ray sees, after it stopped at a cell (2^shift units) of window j with the word `node`: its side and shade, and t goes on to the true ground.
uint to_ground(int j, vec3 d, inout float t, uint node, int shift, float size) {
    if ((node & GLOWS) != 0u) return 0u;
    float cell = pow2(shift), px = size * t, off;
    if ((node & HAND) != 0u) {                                                    // the strokes cost much: asked once, and from there straight on
        vec3 front = d * t;
        Stone s = stone_at(j, front, cell_at(j, front), finest_wave(2.0 * px), finest_part(2.0 * px), true);
        float down = -dot(s.side, d);
        if (cell < 8.0 * px && down > 0.05 * length(s.side)) t += clamp(s.gap / down, -2.0 * cell, 3.0 * cell);
        return pack_side(normalize(s.side), shade_at(finest_wave(2.0 * px)));
    }
    if (cell < 8.0 * px) return on_ground(j, d, t, t - 2.0 * cell, t + 24.0 * cell, 24.0 * cell, 2.0 * size, RAY_TRIES, off);
    return fine_look(j, d * t, cell_at(j, d * t), node, shift, 2.0 * px);          // still very coarse: the true ground is too far away to be found from here
}
