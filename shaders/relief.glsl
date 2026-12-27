// The rule of the planet: a ball of 950 km radius with waves on it. The longest are 64 km long, each next one half as long, and there is no shortest one: whoever zooms in
// finds new ones without an end. Nothing of it is stored. Every cell asks the rule when somebody looks. native/deep.cpp has the same rule for the processor.
// The hand of the player adds and carves (shape of a stroke: a ball moved along a line). Later strokes win over earlier ones.
const int LONGEST = 27;                                   // 2^27 units = 64 km
float steep(int k) { return k > LONGEST ? 0.0 : k >= 22 ? 0.012 : 0.05; }        // how high a wave is, of its length. k: 2^k units of the world. Waves longer than 2 km are flatter
float height_left(int k, int e) {                                                 // all waves shorter than 2^k together, at most. In units of 2^e
    k = min(k, LONGEST + 1 - e);
    return exp2(float(k)) * steep(min(k + e, LONGEST)) + (k + e >= 22 ? 0.038 * exp2(float(22 - e)) : 0.0);
}

// A place in the world: the lowest 64 bits, in units of its window. Of a corner of a wave only the low 16 bits count: a wave comes back after 65536 lengths.
struct Spot { uvec3 lo, hi; };
Spot spot(int w, uvec3 p) { uvec3 lo = WINDOW(w).lo + p; return Spot(lo, WINDOW(w).hi + uvec3(lessThan(lo, p))); }
float chance(uvec3 c, int k) {
    c &= 0xffffu;
    uint h = c.x * 0x8da6b343u ^ c.y * 0xd8163841u ^ c.z * 0xcb1ab31fu ^ uint(k) * 0x9e3779b9u;
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 13;
    return float(h & 0xffffu) * (2.0 / 65535.0) - 1.0;
}
uvec3 corner_of(Spot s, int k) { return k < 32 ? s.lo >> k | s.hi << (32 - k) : s.hi >> (k - 32); }      // k: 1 to 60
vec3 inside_wave(Spot s, vec3 more, int k) {
    return k < 32 ? (vec3(s.lo & ((1u << k) - 1u)) + more) * exp2(float(-k)) : (vec3(s.hi & ((1u << (k - 32)) - 1u)) * 4294967296.0 + vec3(s.lo)) * exp2(float(-k));
}
vec3 soft(vec3 f) { return f * f * (3.0 - 2.0 * f); }
// One wave: xyz how it changes along each axis, for one length of it, w its height, -1 to 1. It is 2^k units of the window long, and the unit is 2^e.
vec4 wave(Spot s, vec3 more, int k, int e) {
    uvec3 c = corner_of(s, k);
    vec3 f = inside_wave(s, more, k), u = soft(f), du = 6.0 * f * (1.0 - f);
    int o = e + k;
    float a = chance(c, o), b = chance(c + uvec3(1, 0, 0), o), e1 = chance(c + uvec3(0, 1, 0), o), g = chance(c + uvec3(1, 1, 0), o);
    float h = chance(c + uvec3(0, 0, 1), o), i = chance(c + uvec3(1, 0, 1), o), j = chance(c + uvec3(0, 1, 1), o), l = chance(c + uvec3(1, 1, 1), o);
    float k1 = b - a, k2 = e1 - a, k3 = h - a, k4 = a - b - e1 + g, k5 = a - e1 - h + j, k6 = a - b - h + i, k7 = -a + b + e1 - g + h - i - j + l;
    return vec4(du * vec3(k1 + k4 * u.y + k6 * u.z + k7 * u.y * u.z, k2 + k5 * u.z + k4 * u.x + k7 * u.z * u.x, k3 + k6 * u.x + k5 * u.y + k7 * u.x * u.y),
                a + k1 * u.x + k2 * u.y + k3 * u.z + k4 * u.x * u.y + k5 * u.y * u.z + k6 * u.z * u.x + k7 * u.x * u.y * u.z);
}

// Waves much longer than the way from the eye to a place are straight there. The processor has added them all up, with as many digits as that needs: HERE.far.
// So a place asks only the waves from here down, however deep the zoom is.
int far_from(float t, int w) { return min(int(ceil(log2(max(t, 1.0)))) + 11, HERE.far_top - STEP * w); }
int least_of(float wide, int most) { return min(max(int(ceil(log2(max(wide, 1.0)))), 1), most); }
// How fast a height grows on the way straight out of the stone. On flat ground 1. But the slopes of all waves add up, and deep in the zoom it is 3 or more: only a height divided by
// this is how far the stone is.
float grows(vec3 n) { return max(length(n), 1.0); }
float beside(float nr, float rr, float ih) { return (2.0 * nr + rr * ih) / (sqrt(max(1.0 + 2.0 * nr * ih + rr * ih * ih, 0.0)) + 1.0); }      // how much farther from a middle, without large numbers

float brightness(float colour) { return 0.5 + 0.5 * sin(colour); }              // each wave of the ground also makes the stone brighter or darker
uint dice_of(Spot s) { return mixed(s.lo); }

#define RAY_TRIES 4
#define FILL_TRIES 2
// A ray stops at the front of a cell, and that is up to a cell and a half above the ground. Seen flat, the ground itself is many pixels farther. As long as the eye only
// turns, nobody sees that. When it walks, a point at the wrong distance slides over the ground, and up to 0.1.6 this tore the grain of the stone into soft spots. So from
// the place `t` along the ray d (in window w, from the eye), the ray goes on to the ground itself, but at most to `from` or `to`. The rule is asked, not the tree: so the point
// and its look are the same however large the cell was. Gives back the look; t is made right; `off`: how high that is above the ground still, in sizes of two pixels.
// `way`: how far it may have to go. Waves four times as long as that are nearly straight there, and are asked only once.
uint on_ground(int w, vec3 d, inout float t, float from, float to, float way, float two_pixels, int tries, out float off) {
    uvec3 home = WINDOW(w).eye;
    vec4 up = WINDOW(w).planet;
    int e = WINDOW(w).e, most = far_from(t, w), some = clamp(int(ceil(log2(max(4.0 * way, 1.0)))), least_of(two_pixels * t, most), most);
    vec4 far = HERE.far[2 * (most + STEP * w)], tint = HERE.far[2 * (most + STEP * w) + 1];
    vec3 first = d * t, whole = floor(first), lean = far.xyz, n;
    Spot s = spot(w, home + uvec3(ivec3(whole)));
    float high = far.w * exp2(float(most)) - dot(far.xyz, first), colour = tint.w + dot(tint.xyz, first) * exp2(float(-most)), more;
    for (int k = most - 1; k >= some; k--) {
        vec4 v = wave(s, first - whole, k, e);
        float a = steep(e + k);
        lean += v.xyz * a; high -= v.w * a * exp2(float(k)); colour += 0.5 * v.w;
    }
    for (int i = 0; i < tries; i++) {
        vec3 at = d * t;
        whole = floor(at);
        s = spot(w, home + uvec3(ivec3(whole)));
        n = lean;
        off = high - dot(lean, at - first); more = 0.0;
        for (int k = some - 1; k >= least_of(two_pixels * t, most); k--) {
            vec4 v = wave(s, at - whole, k, e);
            float a = steep(e + k);
            n += v.xyz * a; off -= v.w * a * exp2(float(k)); more += 0.5 * v.w;
        }
        off += beside(dot(up.xyz, at), dot(at, at), up.w);
        n = normalize(up.xyz + at * up.w) - n;
        if (i < tries - 1) t = clamp(t + off / max(-dot(n, d), 0.05), from, to);
        else off /= two_pixels * t * grows(n);
    }
    return pack_look(normalize(n), brightness(colour + more), dice_of(s));
}

// The lengths of a stroke in units of window w. Each comes with a power of two of its own, because they can be 2^500 apart.
float in_window(float v, int e, int w) { return v * exp2(float(clamp(e - STEP * w, -120, 120))); }
float outside_of(Sheet h, int w) { return in_window(h.v, h.e.z, w); }
float eye_outside(Sheet h, int w) { return in_window(h.n.w, h.e.x, w); }
float size_in(Sheet h, int w) { return h.size - float(STEP * w); }                // log2 of its radius
// How far a place is from the smooth shape of a stroke: above 0 outside. r: from the eye, in window w. n: the way out.
float shape_of(Sheet h, vec3 r, int w, out vec3 n) {
    float size = clamp(size_in(h, w), -60.0, 120.0), was = clamp(h.along, 0.0, h.far), go = clamp(h.along + dot(r, h.u.xyz) * exp2(-size), 0.0, h.far) - was;
    vec3 x = go == 0.0 ? r : r - h.u.xyz * (go * exp2(size));
    float ih = in_window(h.u.w, STEP * w - h.e.y, 0);
    n = normalize(h.n.xyz + x * ih);
    return outside_of(h, w) + beside(dot(x, h.n.xyz), dot(x, x), ih);
}

#ifdef EDITS
// A list: how many strokes, how many of them its cells can show, the numbers of those, and then all numbers, if that is not the same.
uint list_length(uint list) { return list == ALL ? uint(HERE.strokes) : lists[list] & 0xffffu; }
uint large_length(uint list) { return list == ALL ? uint(HERE.strokes) : lists[list] >> 16; }
uint number_of(uint list, uint i) {
    if (list == ALL) return i;
    uint n = lists[list], large = n >> 16;
    return lists[list + 1u + (large < (n & 0xffffu) ? large : 0u) + i];
}
Sheet stroke(uint list, uint i) { return sheets[uint(HERE.sheets) + number_of(list, i)]; }
Sheet large_stroke(uint list, uint i) { return sheets[uint(HERE.sheets) + (list == ALL ? i : lists[list + 1u + i])]; }

// The same as on_ground, where the hand was. The ground is asked, and then one stroke after the other.
uint on_edited(int w, vec3 d, inout float t, float from, float to, float two_pixels, int tries, uint list, out float off) {
    uvec3 home = WINDOW(w).eye;
    vec4 up = WINDOW(w).planet;
    int e = WINDOW(w).e;
    vec4 below[25];                                                             // below[i]: all waves together that are shorter than 2^(least + i)
    vec3 n;
    float colour;
    Spot s;
    uint many = large_length(list);
    for (int i = 0; i < tries; i++) {
        vec3 r = d * t, whole = floor(r);
        s = spot(w, home + uvec3(ivec3(whole)));
        int most = far_from(t, w), least = max(least_of(two_pixels * t, most), most - 24);
        vec4 far = HERE.far[2 * (most + STEP * w)], tint = HERE.far[2 * (most + STEP * w) + 1], sum = vec4(0.0);
        colour = tint.w + dot(tint.xyz, r) * exp2(float(-most));
        below[0] = sum;
        for (int k = least; k < most; k++) {
            vec4 v = wave(s, r - whole, k, e);
            sum += vec4(v.xyz, v.w * exp2(float(k))) * steep(e + k);
            colour += 0.5 * v.w;
            below[k - least + 1] = sum;
        }
        float above = far.w * exp2(float(most)), eye_waves = HERE.waves[most + STEP * w] * exp2(float(most));       // eye_waves: at the eye, all waves shorter than the table is asked for
        off = above + beside(dot(up.xyz, r), dot(r, r), up.w) - dot(far.xyz, r) - sum.w;
        n = normalize(up.xyz + r * up.w) - far.xyz - sum.xyz;
        for (uint q = 0u; q < many; q++) {
            Sheet h = large_stroke(list, q);
            float size = size_in(h, w);
            if (size < -2.0) continue;                                          // smaller than a unit here
            vec3 out_of;
            float turned = (h.kind & 3) == 2 ? -1.0 : 1.0, smooth_one = shape_of(h, r, w, out_of), rough = turned * smooth_one, large = exp2(min(size, 60.0));
            if (turned > 0.0 ? rough > off + 0.1 * large : rough < off - 0.1 * large) continue;
            int first = (h.kind >> 2) - STEP * w;
            vec4 under = vec4(0.0);
            float value = rough;
            if (first > most) {                                                 // longer waves than those that were asked: the processor knows them
                vec3 left = h.slope - (HERE.far[0].xyz - far.xyz);
                under = vec4(left + sum.xyz, 0.0);
                value = eye_outside(h, w) + turned * (smooth_one - outside_of(h, w)) + eye_waves - dot(left, r) - sum.w;
            } else if (first > least) { under = below[first - least]; value = rough - under.w; }
            if (turned > 0.0 ? value < off : value > off) { off = value; n = turned * out_of - under.xyz; }
        }
        if (i < tries - 1) t = clamp(t + off / max(-dot(n, d), 0.4), from, to);
        else off /= two_pixels * t * grows(n);
    }
    return pack_look(normalize(n), brightness(colour), dice_of(s)) | WORKED;
}
#endif
