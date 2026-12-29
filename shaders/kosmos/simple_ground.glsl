// The careful way to start (docs/17-THE-START.md): this file as it was in 0.2.2, which ran on the phone of the owner. It is only used after a start that stopped in the middle. Six pieces of strokes may meet
// at one place here, so where many strokes meet there are specks, as in 0.2.2.
// Stage 1: from the front of a cell to the stone itself. As in ../relief.glsl since 0.1.8 (docs/11): a point at the wrong distance slides over the ground when the eye moves, and that tears
// the grain of the stone into soft spots. Here the ground has waves without an end, and strokes of the brush in it.
#define RAY_TRIES 4
#define PASS_TRIES 24           // for a ray that may go over the stone: so many steps before the tree is asked again
#define ON_IT 0.3               // so near to the stone, in sizes of two pixels, a ray has met it
#define FILL_TRIES 2
#define NEAR_MOST 6             // so many pieces of strokes may meet at one place. If there are more, the nearest count
#define HIGHS 40

// One wave at a place of frame f: how it leans, and how high it is there. more: the rest of the place below one unit.
vec4 wave_at(uvec3 p, uvec3 p1, uvec3 p2, vec3 more, int k, int f) {
    uvec3 c = corner_below(p, p1, p2, k);
    vec3 q = inside_grid(p, p1, k) + more * exp2(-float(k)), u = soft(q), du = 6.0 * q * (1.0 - q);
    int i = k + 16 * f;
    vec4 v = four(c, i), w = four(c + uvec3(0, 0, 1), i);
    vec2 a = mix(v.xz, v.yw, u.x), b = mix(w.xz, w.yw, u.x);
    vec4 m = mix(v, w, u.z);
    float one = mix(a.x, a.y, u.y), two = mix(b.x, b.y, u.y);
    return vec4(du.x * mix(m.y - m.x, m.w - m.z, u.y), du.y * mix(a.y - a.x, b.y - b.x, u.z), du.z * (two - one), mix(one, two, u.z) * exp2(float(k))) * tall(i);
}

// From the place `t` along the ray d the way goes on to the stone, but at most to `from` or `to`. All in units of frame f. node: what the tree knows there. way: how far it may have to go: waves
// that are four times as long are nearly straight on that way, and are asked only once. Gives back the look; t is made right; off: how far the stone still is, in sizes of two pixels, never below 0.
// careful: for a ray that may go over the stone and on to the sky. It goes from `t` to `to` in steps so short that no ridge slips through, but stops where the stone is farther away than `leave`: the tree
// finds the way through the empty space faster. off <= ON_IT: here is the stone. More: there is none up to t.
#define LONGER 3                // and with care waves that are 2^3 times longer still are asked again at each step
int careful_steps = 0;
#ifdef FILLS
int spent = 0;                  // as in ground.glsl: how much work this ray is. docs/18
#endif
const bool cut_short = false;    // ray.comp asks for it
#ifndef ENOUGH
#define ENOUGH false             // ray.comp: no time left for more steps
#endif
uint on_ground(int f, vec3 d, inout float t, float from, float to, float way, float two_pixels, int tries, bool careful, float leave, out float off) {
    if (careful) careful_steps++;                                               // the long waves are as much work as one step
    int base = 16 * f, down = -EYE.low - base;
    uvec3 eye = EYE.at[f].xyz, anchor = RULE.at[f].xyz;
    vec3 rest = f > 0 ? vec3(ivec3(EYE.at[f - 1].xyz & 0xffffu) - ivec3(RULE.at[f - 1].xyz & 0xffffu)) * exp2(-16.0) : vec3(0.0);        // what is below one unit of this frame
    vec3 eye_rest = f > 0 ? vec3(EYE.at[f - 1].xyz & 0xffffu) * exp2(-16.0) : vec3(0.0), x = vec3(ivec3(eye - anchor)) + rest + d * t;
    Surface ball = RULE.bodies[0];
    vec4 long_ones = vec4(0.0);
    int longest = ball.powers.w >> 4, waves = RULE.waves + 1;
    // Waves up to `direct` are worked out at the place itself, the longer ones are straight between the anchor and here.
    int direct = clamp(int(ceil(log2(max(length(x), 1.0)))) + 12 + base, base + 2, max(waves, base + 2));
    direct = min(direct, base + 46);
    int least = clamp(int(ceil(log2(max(two_pixels * t, 1.0)))), 1, 24), some = clamp(int(ceil(log2(4.0 * way))) + (careful ? LONGER : 0), least + 1, max(least + 1, direct - base));
    vec3 at = d * t + eye_rest, whole = floor(at), first = x, slope = vec3(0.0);
    uvec3 p = eye + uvec3(ivec3(whole)), p1 = up(p, f), p2 = up(p1, f + 1);
    int end = min(longest + 1, direct), from_here = base + some;
    float high_at[HIGHS];                                                       // how high all waves from `from_here` up to one of them are here, together
    high_at[0] = 0.0;
    for (int i = from_here; i < end; i++) {
        long_ones += wave_at(p, p1, p2, at - whole, i - base, f);
        if (RULE.strokes > 0) high_at[min(i + 1 - from_here, HIGHS - 1)] = long_ones.w;
    }
    // The pieces of strokes near here, in the order in which they were made. How high each one is above this place is nearly exact: only the waves shorter than 4 * way are left out, and those
    // are flat. A stroke whose own surface is far away can still count: in the middle of a wide groove there is air, whatever was there before, and inside of a thick ridge there is stone. So such
    // a stroke makes all earlier ones and the ground itself forgotten here. Before a test asked which way the stone leans, it was left out, and the ground stood in the groove as if nobody had carved.
    int near[NEAR_MOST], many = 0;
    float left_out = 1e30;                                                      // so far away is the nearest piece that found no room in `near`
    float near_by[NEAR_MOST], held = 0.0;                                        // held: 1 a stroke made air of all this, -1 it made stone of it
    if (RULE.strokes > 0) {
        int l = RULE.tops - 1, g = 0;
        for (int guard = 0; guard < 2000; guard++) {
            spent++;
            int covers = 8 << (3 * l);
            if (g * covers >= RULE.strokes) break;
            Group box = RULE.groups[RULE.level[l].x + g];
            float unit = power(floatBitsToInt(box.middle.w) + down);
            bool deeper = false;
            if (length(max(abs(x - box.middle.xyz * unit) - box.half_size.xyz * unit, vec3(0.0))) < way) {
                if (l > 0) { l--; g <<= 3; deeper = true; }
                else for (int q = g * 8; q < min(g * 8 + 8, RULE.strokes); q++) {
                    Surface s = RULE.strokes_at[q];
                    if ((s.powers.w & 4) != 0) continue;
                    float su = power(s.powers.y + down), bend = scaled(s.ends.z, s.powers.z - down);
                    if (bend * two_pixels * t > 1.0) continue;                   // smaller than a pixel
                    int to = min((s.powers.w >> 4) + 1, direct);
                    vec3 y = x - s.axis.xyz * clamp(dot(x, s.axis.xyz) + s.axis.w * su, s.ends.x * su, s.ends.y * su);
                    vec4 all_ones = RULE.wave[(s.powers.w >> 4) + 1], some_ones = RULE.wave[to];
                    float side = (s.powers.w & 1) != 0 ? 1.0 : -1.0, high = scaled(s.normal.w, s.powers.x + down) + scaled(some_ones.w, to - base) - high_at[clamp(min(to, end) - from_here, 0, HIGHS - 1)] - dot(all_ones.xyz - some_ones.xyz, x)
                               + side * (dot(s.normal.xyz, y) + 0.5 * dot(y, y) * bend);
                    if (abs(high) > 2.0 * way) {
                        if (side * high < 0.0) { held = sign(high); many = 0; }
                        continue;
                    }
                    high = abs(high);
                    if (many == NEAR_MOST) {                                     // too many: the farthest one goes
                        int worst = 0;
                        for (int k = 1; k < NEAR_MOST; k++) if (near_by[k] > near_by[worst]) worst = k;
                        left_out = min(left_out, max(near_by[worst], high));
                        if (near_by[worst] <= high) continue;
                        for (int k = worst + 1; k < NEAR_MOST; k++) { near[k - 1] = near[k]; near_by[k - 1] = near_by[k]; }
                        many--;
                    }
                    near[many] = q; near_by[many] = high; many++;
                }
            }
            if (!deeper) { g++; while ((g & 7) == 0 && l < RULE.tops - 1) { g >>= 3; l++; } }
        }
    }
    int until[NEAR_MOST];                                                        // waves up to here are on this stroke
    vec4 long_part[NEAR_MOST], part[NEAR_MOST];
    for (int k = 0; k < many; k++) { until[k] = min((RULE.strokes_at[near[k]].powers.w >> 4) + 1, direct); long_part[k] = until[k] >= end ? long_ones : vec4(0.0); }
    if (many > 0) {                                                              // the same long waves once more, now with their slopes, for those strokes that do not have all of them
        int last = 0;
        for (int k = 0; k < many; k++) if (until[k] < end) last = max(last, until[k]);
        vec4 sum = vec4(0.0);
        for (int i = from_here; i < last; i++) {
            sum += wave_at(p, p1, p2, at - whole, i - base, f);
            for (int k = 0; k < many; k++) if (until[k] == i + 1) long_part[k] = sum;
        }
    }
    bool worked = false;
    vec4 far_ones = RULE.wave[longest + 1], near_ones = RULE.wave[end];
    float straight = scaled(ball.normal.w, ball.powers.x + down) + scaled(near_ones.w, end - base), turn = scaled(ball.ends.z, ball.powers.z - down);
    // Where it was best. A ray that just misses a ridge goes on into the air behind it, and one can also jump into a hill: then the front of the cell is the better place.
    float best = 1e30, best_t = t, room = 1e30, t_out = t, off_out = -1.0;
    if (careful) to = min(to, t + left_out);
    vec3 best_slope = vec3(0.0);
    bool best_worked = false;
    for (int go = 0; go < tries; go++) {
        if (go > 0) {
            at = d * t + eye_rest; whole = floor(at);
            p = eye + uvec3(ivec3(whole)); p1 = up(p, f); p2 = up(p1, f + 1);
            x = vec3(ivec3(eye - anchor)) + rest + d * t;
            least = clamp(int(ceil(log2(max(two_pixels * t, 1.0)))), 1, 24);
        }
        vec4 sum = vec4(0.0);
        for (int k = 0; k < many; k++) part[k] = vec4(0.0);
        spent += max(min(base + some, end) - base - least, 0) + 8;
        for (int i = base + least; i < min(base + some, end); i++) {
            for (int k = 0; k < many; k++) if (until[k] == i) part[k] = sum;
            sum += wave_at(p, p1, p2, at - whole, i - base, f);
        }
        for (int k = 0; k < many; k++) if (until[k] >= min(base + some, end)) { part[k] = sum + long_part[k]; part[k].w += dot(long_part[k].xyz, x - first); }
        sum += long_ones; sum.w += dot(long_ones.xyz, x - first);
        slope = ball.normal.xyz + x * turn;
        float size = max(length(slope), 1.0);
        off = (straight - sum.w - dot(far_ones.xyz - near_ones.xyz, x) + dot(ball.normal.xyz, x) + 0.5 * dot(x, x) * turn) / size;
        slope = (slope - (far_ones.xyz - near_ones.xyz) - sum.xyz) / size;
        worked = held != 0.0;
        room = 1e30;
        if (worked) off = 4.0 * way * held;
        for (int k = 0; k < many; k++) {
            Surface s = RULE.strokes_at[near[k]];
            float su = power(s.powers.y + down), side = (s.powers.w & 1) != 0 ? 1.0 : -1.0, bend = scaled(s.ends.z, s.powers.z - down);
            vec3 y = x - s.axis.xyz * clamp(dot(x, s.axis.xyz) + s.axis.w * su, s.ends.x * su, s.ends.y * su);
            vec4 all_ones = RULE.wave[(s.powers.w >> 4) + 1], some_ones = RULE.wave[until[k]];
            float high = scaled(s.normal.w, s.powers.x + down) + scaled(some_ones.w, until[k] - base) - part[k].w - dot(all_ones.xyz - some_ones.xyz, x) + side * (dot(s.normal.xyz, y) + 0.5 * dot(y, y) * bend);
            if (side > 0.0) room = min(room, (sqrt(1.0 + 2.0 * max(high, 0.0) * bend) - 1.0) / max(bend, 1e-30));        // a ridge is steep: never farther than up to it
            if (side > 0.0 ? high < off : high > off) { off = high; slope = side * (s.normal.xyz + y * bend) - (all_ones.xyz - some_ones.xyz) - part[k].xyz; worked = true; }
        }
        if (careful) {
            careful_steps++;
            if (off < -ON_IT * two_pixels * t && off_out > 0.0) {               // it jumped into the stone: back, to where the line between the two places meets the ground
                t = t_out + (t - t_out) * clamp(off_out / (off_out - off), 0.05, 0.95);
                continue;
            }
            best = max(off, 0.0); best_t = t; best_slope = slope; best_worked = worked;
            if (off <= ON_IT * two_pixels * t || t >= to || off > leave || (careful_steps & 3) == 0 && ENOUGH) break;
            t_out = t; off_out = off;
            t = min(t + max(min(off / max(0.10 - dot(slope, d), 0.10), room), 0.25 * two_pixels * t), to);        // a wave is a tenth as high as it is long: so the ground ahead may rise by 0.10 more than it does here
            continue;
        }
        if (go == 0 || go == tries - 1 && abs(off) < max(best, 0.5 * two_pixels * t)) { best = abs(off); best_t = t; best_slope = slope; best_worked = worked; }
        if (go < tries - 1) t = clamp(t + off / max(-dot(slope, d), 0.05), from, to);
    }
    if (best_t != t || careful) { at = d * best_t + eye_rest; p = eye + uvec3(ivec3(floor(at))); p1 = up(p, f); }       // and the shade is the one from there
    t = best_t; slope = best_slope; worked = best_worked; off = best / (two_pixels * t);
    uint shade = uint(chance(corner_below(p, p1, p1, least + 1), least + 1 + base) * 2.49 + 2.5);
    return pack_look(normalize(slope), worked ? WORKED + (shade & 1u) : shade);
}
