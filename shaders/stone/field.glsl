// Stage 1: what is where. Seen from the eye, in units of a band: how far is a place from the ground (below 0: inside the stone), and which way is out?
// Nothing of it is stored: the ground is a rule, and strokes are kept as their pieces. The same sums are in tests/deep_test.cpp, which checks them against exact numbers.

float chance(uvec3 c, uint k) {
    uint h = c.x * 0x8da6b343u ^ c.y * 0xd8163841u ^ c.z * 0xcb1ab31fu ^ k * 0x9e3779b9u;
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 13;
    return float(h & 0xffffu) * (2.0 / 65535.0) - 1.0;
}
// Waves are counted from the middle of the world, with 64 digits: these are the upper ones and the lower ones for a place in a window.
struct Spot { uvec3 x, h; };
Spot spot_of(int b, ivec3 p) {
    uvec3 x = uvec3(p) + bands[b].low.xyz;
    return Spot(x, bands[b].high.xyz + uvec3(lessThan(x, bands[b].low.xyz)) - uvec3(lessThan(p, ivec3(0))));
}
uvec3 cell_of(Spot s, int k) { return s.x >> k | (s.h << 1) << (31 - k); }      // k: 0 to 31
// One wave: xyz its slope, w its height, both without its size.
vec4 raw_wave(Spot s, vec3 more, int k, uint o) {
    uvec3 c = cell_of(s, k);
    float short_by = exp2(float(-k));
    vec3 f = (vec3(s.x & uvec3((1u << k) - 1u)) + more) * short_by, u = f * f * (3.0 - 2.0 * f), du = 6.0 * f * (1.0 - f);
    float a = chance(c, o), e = chance(c + uvec3(1, 0, 0), o), g = chance(c + uvec3(0, 1, 0), o), h = chance(c + uvec3(1, 1, 0), o);
    float i = chance(c + uvec3(0, 0, 1), o), j = chance(c + uvec3(1, 0, 1), o), l = chance(c + uvec3(0, 1, 1), o), m = chance(c + uvec3(1, 1, 1), o);
    vec4 v = mix(vec4(a, e, g, h), vec4(i, j, l, m), u.z);
    vec2 w = mix(v.xz, v.yw, u.x), y = mix(vec2(e - a, h - g), vec2(j - i, m - l), u.z);
    vec4 z = vec4(i, j, l, m) - vec4(a, e, g, h);
    vec2 zz = mix(z.xz, z.yw, u.x);
    return vec4(du * vec3(mix(y.x, y.y, u.y), w.y - w.x, mix(zz.x, zz.y, u.y)) * short_by, mix(w.x, w.y, u.y));
}
vec4 wave(int b, Spot s, vec3 more, int k) { return raw_wave(s, more, k, bands[b].low.w + uint(k)) * bands[b].size[k]; }

// Waves much longer than the distance are straight there: `lean` has them, for the eye. So only waves up to 2^this units are asked.
int longest_for(float far) { return clamp(int(ceil(log2(max(far, 1.0)))) + 10, 23, 30); }
// How much higher than the eye is a place, over the smooth ball? Without large numbers.
float rise_of(int b, vec3 at, out vec3 up) {
    vec4 u = bands[b].up;
    vec3 v = u.xyz + at * u.w;
    float l = length(v);
    up = v / max(l, 1e-20);
    return (2.0 * dot(at, u.xyz) + dot(at, at) * u.w) / (l + 1.0);
}

// The pieces of strokes: a ball that is pulled along a line. d: how far its smooth surface is, n: away from it. x: from the middle of the window. at: the same place from the eye.
// Very large ones are kept as seen from the eye, together with the long waves on them. cut: the longest wave on it that is still missing.
#define OP_ADD 0u
#define OP_CARVE 1u
#define OP_GLOW 2u
void piece_at(int b, uint index, vec3 x, vec3 at, int longest, out float d, out vec3 n, out int cut, out uint op, out float wide) {
    vec4 pa = pieces[index * 3u], pb = pieces[index * 3u + 1u], pc_ = pieces[index * 3u + 2u];
    uint what = floatBitsToUint(pc_.z);
    op = what & 3u;
    float from = pa.w;
    vec3 slope = vec3(0.0);
    cut = int(what >> 8) - 64;
    wide = pc_.y;
    if ((what & 4u) != 0u) {
        uint h = (bands[b].hand.w + uint(pc_.w) * 4u) * 3u;
        pa = pieces[h]; pb = pieces[h + 1u]; pc_ = pieces[h + 2u];
        vec4 lean = pieces[h + 3u + uint(longest - 23)];
        cut = int(pa.w); wide = 1e30; x = at;
        from = lean.w - dot(lean.xyz, at); slope = lean.xyz;
    }
    float e = dot(pb.xyz, x), low = pb.w, high = low - pc_.x, on = min(low, 0.0) + max(high, 0.0);
    float more = (low < 0.0 && low + e < 0.0) || (high > 0.0 && high + e > 0.0) ? e : min(low + e, 0.0) + max(high + e, 0.0) - on;
    vec3 side = x - pb.xyz * e, q = pa.xyz + side + pb.xyz * (on + more);
    float far = length(q), here = sqrt(dot(pa.xyz, pa.xyz) + on * on);
    d = from + (2.0 * dot(pa.xyz, side) + dot(side, side) + more * (2.0 * on + more)) / max(far + here, 1e-20);
    n = (far > 0.0 ? q / far : vec3(0.0, 0.0, 1.0)) - slope;
}
#define PIECE_AT(b, g, j) (bands[b].hand.x + (g) * 9u + 1u + (j))              // piece j of group g. Before the 8 pieces of a group lies the ball that holds them
// Every 8th group has a ball for 8 groups there, too, and every 64th one for 64: so far strokes cost next to nothing, however many there are. Gives back how many groups to leave out.
uint far_groups(int b, uint g, vec3 m, float near) {
    uint at = (bands[b].hand.x + g * 9u) * 3u;
    for (uint more = 64u, k = 2u; k > 0u; more >>= 3, k--) {
        if ((g & more - 1u) != 0u) continue;
        vec4 ball = pieces[at + k];
        vec3 off = m - ball.xyz;
        if (dot(off, off) > (ball.w + near) * (ball.w + near)) return more;
    }
    vec4 ball = pieces[at];
    vec3 off = m - ball.xyz;
    return dot(off, off) > (ball.w + near) * (ball.w + near) ? 1u : 0u;
}
vec3 from_middle(int b, vec3 at) { return vec3(bands[b].eye.xyz - 8388608) + bands[b].part.xyz + at; }

// The whole field at a place: ground and strokes. least: the shortest wave that counts, faint: how much of that one. near: only strokes so close matter.
float field(int b, vec3 at, int least, float faint, bool by_hand, float near, out vec3 n, out uint op) {
    int longest = longest_for(length(at));
    vec3 x = at + bands[b].part.xyz, whole = floor(x), up;
    Spot s = spot_of(b, bands[b].eye.xyz + ivec3(whole));
    vec4 sum = vec4(0.0), upto[8];
    for (int i = 0; i < 8; i++) upto[i] = vec4(0.0);
    for (int k = least; k <= longest; k++) {
        vec4 w = wave(b, s, x - whole, k);
        sum += k == least ? w * faint : w;
        if ((k + int(bands[b].low.w) & 3) == 0) upto[k >> 2] = sum;
    }
    float f, u = bands[b].part.w;
    op = OP_ADD;
    if (bands[b].high.w == BASE_GROUND) {
        vec4 lean = bands[b].lean[longest - 23];
        f = lean.w + rise_of(b, at, up) * u - dot(lean.xyz, at) - sum.w;
        n = up * u - lean.xyz - sum.xyz;
        float steep = length(n);
        f /= steep; n /= steep;
    } else { f = bands[b].high.w == BASE_EMPTY ? SKY : -SKY; n = bands[b].up.xyz; }
    if (!by_hand) return f;
    vec3 m = from_middle(b, at);
    uint groups = bands[b].hand.y + 7u >> 3;
    for (uint g = 0u; g < groups;) {
        uint skip = far_groups(b, g, m, near);
        if (skip > 0u) { g += skip; continue; }
        for (uint j = 0u; j < 8u && g * 8u + j < bands[b].hand.y; j++) {
            float d, wide;
            vec3 q;
            int cut;
            uint what;
            piece_at(b, PIECE_AT(b, g, j), m, at, longest, d, q, cut, what, wide);
            if (abs(d) < wide * 0.1 + near) {
                vec4 w = cut >= longest ? sum : cut < least ? vec4(0.0) : upto[cut >> 2];
                d -= w.w / u; q -= w.xyz / u;
            }
            float steep = length(q);
            d /= steep; q /= steep;
            if (what != OP_CARVE) { if (d < f) { f = d; n = q; op = what; } }
            else if (-d > f) { f = -d; n = -q; op = OP_ADD; }
        }
        g++;
    }
    return f;
}

// A little lighter or darker from place to place, at every size, so that stone never looks like plastic. Three sizes are mixed: the smallest one fades in when the eye comes closer.
uint shade_of(int b, vec3 at, int least, float faint) {
    Spot s = spot_of(b, bands[b].eye.xyz + ivec3(floor(at + bands[b].part.xyz)));
    uint o = 77u + bands[b].low.w + uint(least);
    float v = chance(cell_of(s, least), o) * faint + chance(cell_of(s, least + 1), o + 1u) + chance(cell_of(s, least + 2), o + 2u) * (1.0 - faint);
    return uint(clamp(v * 1.9 + 4.0, 0.0, 7.0));
}
// The shortest wave that a pixel can show, and how much of it: it grows from nothing while the eye comes closer.
int shortest_for(float two_pixels, out float faint) {
    float l = clamp(log2(max(two_pixels, 0.01)), 0.0, 22.0);
    int least = int(ceil(l));
    faint = least == 0 ? 1.0 : float(least) - l;
    if (faint <= 0.0) faint = 1.0;
    return least;
}

#define RAY_TRIES 4
#define FILL_TRIES 2
// A ray stops at the front of a cell, and that is up to a cell and a half above the ground. Seen flat, the ground itself is many pixels farther, and a point at the wrong distance would
// slide when the eye moves. So from the place `t` along the ray d the ray goes on to the ground itself, but at most to `from` or `to`. The rule is asked, not the tree: so the point and
// its look are the same however large the cell was. Gives back the look; t is made right; off: how far above the ground that is still, in sizes of two pixels.
// way: how far it may have to go. Waves four times as long as that are nearly straight there, and are asked only once.
uint on_ground(int b, vec3 d, inout float t, float from, float to, float way, float two_pixels, int tries, bool by_hand, out float off, out uint op) {
    vec3 n = vec3(0.0), up;
    float faint = 1.0;
    int least = 0;
    op = OP_ADD;
    if (by_hand) {
        for (int i = 0; i < tries; i++) {
            least = shortest_for(two_pixels * t, faint);
            off = field(b, d * t, least, faint, true, 2.0 * way, n, op);
            if (i < tries - 1) t = clamp(t + off / max(-dot(n, d), 0.05), from, to);
            else off /= two_pixels * t;
        }
    } else {
        vec3 first = d * t, x = first + bands[b].part.xyz, whole = floor(x);
        Spot s = spot_of(b, bands[b].eye.xyz + ivec3(whole));
        int longest = longest_for(max(t, 0.5 * way));
        shortest_for(two_pixels * t, faint);
        int some = clamp(int(ceil(log2(4.0 * way))), shortest_for(two_pixels * t, faint) + 1, longest + 1);
        vec4 long_ones = vec4(0.0), lean = bands[b].lean[longest - 23];
        for (int k = longest; k >= some; k--) long_ones += wave(b, s, x - whole, k);
        for (int i = 0; i < tries; i++) {
            vec3 at = d * t;
            x = at + bands[b].part.xyz; whole = floor(x);
            s = spot_of(b, bands[b].eye.xyz + ivec3(whole));
            least = min(shortest_for(two_pixels * t, faint), some - 1);
            vec4 sum = long_ones + wave(b, s, x - whole, least) * faint;
            for (int k = some - 1; k > least; k--) sum += wave(b, s, x - whole, k);
            off = lean.w + rise_of(b, at, up) * bands[b].part.w - dot(lean.xyz, at) - sum.w - dot(long_ones.xyz, at - first);
            n = up * bands[b].part.w - lean.xyz - sum.xyz;
            float steep = length(n);
            n /= steep; off /= steep;
            if (i < tries - 1) t = clamp(t + off / max(-dot(n, d), 0.05), from, to);
            else off /= two_pixels * t;
        }
    }
    return pack_look(normalize(n), shade_of(b, d * t, least, faint));
}
// The look of a place where the stone is still coarse: only what the rule says there, without going on.
uint look_at(int b, vec3 at, float two_pixels, bool by_hand, float near, out uint op) {
    float faint;
    vec3 n;
    int least = shortest_for(two_pixels, faint);
    field(b, at, least, faint, by_hand, near, n, op);
    return pack_look(n, shade_of(b, at, least, faint));
}
