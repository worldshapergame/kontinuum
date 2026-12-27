// Stage 1: the rule of the stone, as seen from the eye. native/kosmos.cpp asks the same rule with exact numbers.
// The stone is a ball of 950 km radius with waves on it, the longest 64 km, each half as long as the one before, without an end. Over it lie the strokes of the brush: rounded
// lines with waves of their own, no longer than half their size. Each one adds stone or takes stone away, one after the other.
//
// Nothing here is exact but the numbers of the lattice that the waves hang on. Everything else counts from the eye. Waves much longer than the way from the eye are straight on that way: the
// processor adds them up once for each picture (world.waves). So only about 20 waves are left to ask, whether one looks at a grain or at the whole ball.
const int LONGEST = 176, SAME = 149;                      // the longest wave: 2^176 units = 64 km. Wave k is wave k - 149 of Stage 0

float height_of(int g, int k) { return exp2(float(k)) * (k + 16 * g - SAME >= 22 ? 0.012 : 0.05); }     // of the wave that is 2^k steps of window g long. Longer than 2 km: flatter
float height_left(int g, int k) { return height_of(g, k) + (k + 16 * g - SAME >= 22 ? 0.038 * exp2(float(22 + SAME - 16 * g)) : 0.0); }        // all waves shorter than 2^k together, at most

float chance(uvec3 c, uint k) {
    uint h = c.x * 0x8da6b343u ^ c.y * 0xd8163841u ^ c.z * 0xcb1ab31fu ^ k * 0x9e3779b9u;
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 13;
    return float(h & 0xffffu) * (2.0 / 65535.0) - 1.0;
}
// Which cube of the lattice of a wave holds this place, and where in it.
void lattice(int g, uvec3 p, vec3 more, int k, out uvec3 c, out vec3 f) {
    uvec3 low = world.windows[g].low.xyz;
    if (k <= 30) {
        c = (low << uint(30 - k)) + (p >> uint(k));
        f = (vec3(p & uvec3((1u << uint(k)) - 1u)) + more) * exp2(float(-k));
    } else {
        uvec3 s = low + (p >> 30u), h = world.windows[g].high.xyz + uvec3(lessThan(s, low));
        uint j = uint(k - 30);
        c = s >> j | h << (32u - j);
        f = (vec3(s & uvec3((1u << j) - 1u)) + vec3(p & 0x3fffffffu) * exp2(-30.0)) * exp2(-float(j));
    }
}
uint number_of(int g, int k) { return uint(k + 16 * g - SAME); }                 // of a wave, for chance()

// One wave: xyz its slope for each step, w its height in steps.
vec4 wave(int g, uvec3 p, vec3 more, int k) {
    uvec3 c; vec3 f;
    lattice(g, p, more, k, c, f);
    vec3 u = f * f * (3.0 - 2.0 * f), du = 6.0 * f * (1.0 - f);
    uint o = number_of(g, k);
    float a = chance(c, o), b = chance(c + uvec3(1, 0, 0), o), e = chance(c + uvec3(0, 1, 0), o), i3 = chance(c + uvec3(1, 1, 0), o);
    float h = chance(c + uvec3(0, 0, 1), o), i = chance(c + uvec3(1, 0, 1), o), j = chance(c + uvec3(0, 1, 1), o), l = chance(c + uvec3(1, 1, 1), o);
    float k1 = b - a, k2 = e - a, k3 = h - a, k4 = a - b - e + i3, k5 = a - e - h + j, k6 = a - b - h + i, k7 = -a + b + e - i3 + h - i - j + l;
    float size = height_of(g, k);
    return vec4(du * vec3(k1 + k4 * u.y + k6 * u.z + k7 * u.y * u.z, k2 + k5 * u.z + k4 * u.x + k7 * u.z * u.x, k3 + k6 * u.x + k5 * u.y + k7 * u.x * u.y) * size * exp2(float(-k)),
                (a + k1 * u.x + k2 * u.y + k3 * u.z + k4 * u.x * u.y + k5 * u.y * u.z + k6 * u.z * u.x + k7 * u.x * u.y * u.z) * size);
}

// Waves longer than 2^cut steps are straight as far as x steps from the eye.
int straight_from(int g, float x) { return min(max(int(ceil(log2(max(x, 1.0)))) + 12, world.base.z - 16 * g), LONGEST - 16 * g); }

// How much farther from the surface of a line than the eye is a place r from the eye, without its waves? And which way is out there. All in far units.
float beyond(Line l, vec3 r, out vec3 way) {
    vec3 go = r - l.along.xyz * clamp(dot(r, l.along.xyz) + l.how.y, l.how.z, l.how.w);
    float s = max(max(max(abs(l.to.x), abs(l.to.y)), max(abs(l.to.z), abs(l.to.w))), max(abs(go.x), max(abs(go.y), abs(go.z)))) * 2.0;
    vec3 v = l.to.xyz / s, q = go / s, w = v + q;
    float far = length(w);
    way = w / max(far, 1e-30);
    return (2.0 * dot(v, go) + dot(q, go)) / max(far + length(v), 1e-30);
}
// The height of a place r (far units) over a line, when `low` is the sum of its waves there up to 2^cut or up to its longest one. whole_cut: cut in units, not steps.
float over_line(Line l, bool long_ones, vec3 r, int longest, int whole_cut, vec4 sum, out vec3 n) {
    vec3 way;
    float d = beyond(l, r, way);
    if (long_ones) {
        vec4 w = world.waves[whole_cut];
        vec3 lean = w.xyz - world.waves[min(longest, LONGEST)].xyz;
        n = way - lean - sum.xyz;
        return l.how.x + d + w.w * exp2(float(whole_cut - 128)) - dot(lean, r) - sum.w;
    }
    n = way - sum.xyz;
    return l.along.w + d - sum.w;
}
int waves_of(Line l) { return max(int(floor(log2(abs(l.to.w)) + 128.0 + 0.01)) - 1, 0); }       // the longest wave on a stroke, in units: half its size
bool near_ball(vec4 ball, vec3 r, float more) {
    float reach = ball.w + more;
    vec3 v = ball.xyz - r;
    return ball.w > 0.0 && all(lessThan(abs(v), vec3(reach))) && length(v / reach) < 1.0;
}
bool near_line(Line l, vec3 r, float more) { vec3 way; return beyond(l, r, way) + l.along.w < 0.12 * abs(l.to.w) + more; }     // may its surface or its inside be so near?

// How the ground leans at a place, down to waves that are `wide` steps long, and its shade. `node`: what the node there knows, whose cells are 2^shift steps large.
#define RAY_TRIES 4
#define FILL_TRIES 2
// The shade is a soft grain, about 4 to 8 pixels wide: a little of the two shortest waves that can be seen there. While you zoom, one fades in as the other fades out. (First it was a number for
// each cell: from space, where the ground is nearly flat, one saw squares, and they jumped each time the zoom had doubled.)
float grain_of(int g, int k, float height, float pixels) { return max(1.0 - abs(float(k) - pixels - 1.0), 0.0) * height / height_of(g, k); }        // pixels: log2 of the size of two pixels
uint shade_of(float grain) { return uint(clamp(grain * 7.0 + 4.0, 0.0, 7.0)); }
uint fine_look(int g, uvec3 p, uint node, int shift, float wide) {
    int least = clamp(int(ceil(log2(max(wide, 1.0)))), 1, 24), most = min(shift + 3, LONGEST - 16 * g);
    vec3 lean = vec3(0.0), long_ones = direction(node);
    float grain = 0.0, pixels = log2(max(wide, 1.0));
    for (int k = most; k >= least; k--) {
        vec4 v = wave(g, p, vec3(0.0), k);
        lean += v.xyz;
        grain += grain_of(g, k, v.w, pixels);
    }
    return pack_look(normalize(long_ones - lean), shade_of(grain));
}

// The strokes near a place: the last eight that matter. One that holds everything around it makes all before it forgotten.
#define MOST_NEAR 10
int strokes_near(vec3 r, float around, out uint which[MOST_NEAR]) {
    int n = 0;
    if (world.count.x <= 2u) return 0;
    for (uint s = 0u; s < world.count.z; s++) {
        if (!near_ball(world.supers[s], r, around)) continue;
        for (uint i = s * 64u; i < min(world.count.y, s * 64u + 64u); i++) {
            if (!near_ball(world.groups[i], r, around)) continue;
            for (uint j = max(i * 64u, 2u); j < min(world.count.x, i * 64u + 64u); j++) {
                if (!near_line(world.lines[j], r, around)) continue;
                vec3 way;
                if (beyond(world.lines[j], r, way) + world.lines[j].along.w < -0.12 * abs(world.lines[j].to.w) - around) n = 0;
                if (n == MOST_NEAR) { for (int k = 1; k < MOST_NEAR; k++) which[k - 1] = which[k]; n--; }
                which[n++] = j;
            }
        }
    }
    return n;
}

// As in Stage 0: from the front of a cell, the ray goes on to the ground itself. d: its way, t: where it is, in steps from the eye. Gives back the look; t is made right; off: how high that is
// above the ground still, in sizes of two pixels. way: how far it may have to go.
uint on_ground(int g, vec3 d, inout float t, float from, float to, float way, float two_pixels, int tries, out float off) {
    Window w = world.windows[g];
    float unit = far_unit(g), grain = 0.0;
    int longest = LONGEST - 16 * g, cut = straight_from(g, t), whole_cut = cut + 16 * g;
    int least = clamp(int(ceil(log2(max(two_pixels * t, 1.0)))), 1, 24), some = clamp(int(ceil(log2(4.0 * way))), least + 1, max(cut, least) + 1);
    vec3 first = d * t, at = w.part.xyz + first, whole = floor(at), n = -d;
    uvec3 p = w.eye.xyz + uvec3(ivec3(whole));
    uint which[MOST_NEAR];
    int many = strokes_near(first * unit, way * unit, which);
    Line stone = world.lines[0];
    if (many == 0) {
        vec4 long_ones = vec4(0.0);
        for (int k = cut; k >= some; k--) long_ones += wave(g, p, at - whole, k);
        for (int i = 0; i < tries; i++) {
            vec3 r = d * t;
            at = w.part.xyz + r; whole = floor(at);
            p = w.eye.xyz + uvec3(ivec3(whole));
            least = clamp(int(ceil(log2(max(two_pixels * t, 1.0)))), 1, 24);
            vec4 sum = long_ones;
            sum.w += dot(long_ones.xyz, r - first);
            float pixels = log2(max(two_pixels * t, 1.0));
            grain = 0.0;
            for (int k = min(some - 1, cut); k >= least; k--) {
                vec4 v = wave(g, p, at - whole, k);
                sum += v;
                grain += grain_of(g, k, v.w, pixels);
            }
            off = over_line(stone, true, r * unit, LONGEST, whole_cut, vec4(sum.xyz, sum.w * unit), n) / unit;
            if (i < tries - 1) t = clamp(t + off / max(-dot(n, d), 0.05), from, to);
        }
    } else {
        // Each stroke has its own longest wave: the sums of the waves up to each length are needed.
        vec4 upto[28];
        int low = least;
        cut = max(min(cut, low + 27), low);
        for (int k = cut; k >= some && k >= low; k--) upto[k - low] = wave(g, p, at - whole, k);
        vec4 bends[28];
        for (int i = 0; i < tries; i++) {
            vec3 r = d * t;
            at = w.part.xyz + r; whole = floor(at);
            p = w.eye.xyz + uvec3(ivec3(whole));
            vec4 sum = vec4(0.0);
            float pixels = log2(max(two_pixels * t, 1.0));
            grain = 0.0;
            for (int k = low; k <= cut; k++) {
                vec4 v = k >= some ? upto[k - low] : wave(g, p, at - whole, k);
                if (k >= some) v.w += dot(v.xyz, r - first);
                sum += v;
                grain += grain_of(g, k, v.w, pixels);
                bends[k - low] = sum;
            }
            vec3 m;
            off = over_line(stone, true, r * unit, LONGEST, cut + 16 * g, vec4(sum.xyz, sum.w * unit), n) / unit;
            for (int j = 0; j < many; j++) {
                Line l = world.lines[which[j]];
                int most = waves_of(l), here = min(most - 16 * g, cut);
                vec4 s = here >= low ? bends[here - low] : vec4(0.0);
                float f = over_line(l, most > cut + 16 * g, r * unit, most, cut + 16 * g, vec4(s.xyz, s.w * unit), m) / unit;
                if (l.to.w < 0.0) { if (-f > off) { off = -f; n = -m; } }
                else if (f < off) { off = f; n = m; }
            }
            if (i < tries - 1) t = clamp(t + off / max(abs(dot(n, d)), 0.15) * (dot(n, d) < 0.0 ? 1.0 : 0.5), from, to);
        }
    }
    off /= two_pixels * t;
    return pack_look(normalize(n), shade_of(grain));
}
