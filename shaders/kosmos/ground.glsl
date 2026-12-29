#ifdef SIMPLE
#include "simple_ground.glsl"
#else
// Stage 1: from the front of a cell to the stone itself. As in ../relief.glsl since 0.1.8 (docs/11): a point at the wrong distance slides over the ground when the eye moves, and that tears
// the grain of the stone into soft spots. Here the ground has waves without an end, and strokes of the brush in it.
#define RAY_TRIES 4
#define PASS_TRIES 24           // for a ray that may go over the stone: so many steps before the tree is asked again
#define ON_IT 0.3               // so near to the stone, in sizes of two pixels, a ray has met it
#define FILL_TRIES 2
// How long the lists of one ray are. A graphics chip keeps them in 48 places of its own, and what does not fit goes to the slow main memory. The compiler for his chip (docs/17-THE-START.md) says how much that
// is: with 32 pieces and 8 sizes, as in 0.2.3 and 0.2.4, a ray of the eye had 4,581 such slow moves in its code, a light ray 4,336. In 0.2.2, with 6 pieces, it was 1,288 and none.
#ifndef NEAR_MOST
#define SORTS 3                 // strokes of one size have the same waves on them. So many sizes may meet at one place
#define NEAR_MOST 12            // so many pieces of strokes count at one place. If more meet there, the way ends before the farthest one that found no room
#endif
#define HIGHS 40
#define STEEP 0.4               // the waves on a stroke are nowhere steeper than this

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
int spent = 0;
#endif
#ifndef RAY_FROM                // sun.comp: a ray that does not begin at the eye, and how wide it is at least, in units of frame f
#define RAY_FROM vec3(0.0)
#define DOT_LEAST 0.0
#endif
bool cut_short = false;         // the way ended before `to`, because too many strokes meet here: go on from there
#ifndef ENOUGH
#define ENOUGH false             // ray.comp: no time left for more steps
#endif
uint on_ground(int f, vec3 d, inout float t, float from, float to, float way, float two_pixels, int tries, bool careful, float leave, out float off) {
    if (careful) careful_steps++;                                               // the long waves are as much work as one step
    int base = 16 * f, down = -EYE.low - base;
    uvec3 eye = EYE.at[f].xyz, anchor = RULE.at[f].xyz;
    vec3 rest = f > 0 ? vec3(ivec3(EYE.at[f - 1].xyz & 0xffffu) - ivec3(RULE.at[f - 1].xyz & 0xffffu)) * exp2(-16.0) : vec3(0.0);        // what is below one unit of this frame
    vec3 eye_rest = f > 0 ? vec3(EYE.at[f - 1].xyz & 0xffffu) * exp2(-16.0) : vec3(0.0), x = vec3(ivec3(eye - anchor)) + rest + RAY_FROM + d * t;
    Surface ball = RULE.bodies[0];
    vec4 long_ones = vec4(0.0);
    int longest = ball.powers.w >> 4, waves = RULE.waves + 1;
    // Waves up to `direct` are worked out at the place itself, the longer ones are straight between the anchor and here.
    int direct = clamp(int(ceil(log2(max(length(x), 1.0)))) + 12 + base, base + 2, max(waves, base + 2));
    direct = min(direct, base + 46);
    int least = clamp(int(ceil(log2(max((two_pixels * t + DOT_LEAST), 1.0)))), 1, 24), some = clamp(int(ceil(log2(4.0 * way))) + (careful ? LONGER : 0), least + 1, max(least + 1, direct - base));
    vec3 at = RAY_FROM + d * t + eye_rest, whole = floor(at), first = x, slope = vec3(0.0);
    uvec3 p = eye + uvec3(ivec3(whole)), p1 = up(p, f), p2 = up(p1, f + 1);
    int end = min(longest + 1, direct), from_here = base + some;
    int lowest = RULE.strokes > 0 ? min(base + least, end) : from_here;
    float high_at[HIGHS], high_here = 0.0;                                       // how high all waves from `lowest` up to one of them are here, together
    high_at[0] = 0.0;
    spent += max(end - lowest, 0) + 4;
    for (int i = lowest; i < end; i++) {
        vec4 v = wave_at(p, p1, p2, at - whole, i - base, f);
        if (i >= from_here) long_ones += v;
        high_here += v.w;
        if (RULE.strokes > 0) high_at[min(i + 1 - lowest, HIGHS - 1)] = high_here;
    }
    // The pieces of strokes near here, the newest one first. How high each one is above this place is exact here. In the middle of a wide groove there is air, whatever was there before, and inside of a
    // thick ridge there is stone. So when this place is so far inside of a stroke that the way cannot leave it, all older ones and the ground itself are forgotten, and nobody looks at them any more.
    // Up to 0.2.2 all of them were asked from the oldest on, and where many strokes met, one ray took as much time as twenty.
    int near[NEAR_MOST], many = 0;
    float left_out = 1e30;                                                      // so far away is the nearest piece that found no room in `near`
    float near_by[NEAR_MOST], held = 0.0, held_far = 4.0 * way;                  // held: 1 a stroke made air of all this, -1 it made stone of it
    if (RULE.strokes > 0) {
        vec3 over = 1.0 / mix(d, vec3(1e-20), lessThan(abs(d), vec3(1e-20)));    // only strokes whose box the ray goes through on this way
        float back = careful ? 0.0 : from - t, ahead = to - t, beside = two_pixels * to + DOT_LEAST;
        int l = RULE.tops - 1, g = RULE.strokes - 1 >> 3 + 3 * l;
        int guard = 0;
        for (; guard < 4000 && g >= 0 && held == 0.0; guard++) {
            Group box = RULE.groups[RULE.level[l].x + g];
#ifndef FILLS
            spent++;
#endif
            float unit = power(floatBitsToInt(box.middle.w) + down);
            vec3 to_it = (box.middle.xyz * unit - x) * over, half_way = (box.half_size.xyz * unit + beside) * abs(over), into = to_it - half_way, out_of = to_it + half_way;
            if (max(max(into.x, into.y), max(into.z, back)) <= min(min(out_of.x, out_of.y), min(out_of.z, ahead))) {
                if (l > 0) { l--; g = min(g * 8 + 7, RULE.strokes - 1 >> 3 + 3 * l); continue; }
#ifndef FILLS
                spent += 8;
#endif
                for (int q = min(g * 8 + 8, RULE.strokes) - 1; q >= g * 8; q--) {
                    Surface s = RULE.strokes_at[q];
                    if ((s.powers.w & 4) != 0) continue;
                    float su = power(s.powers.y + down), bend = scaled(s.ends.z, s.powers.z - down);
                    if (bend * (two_pixels * t + DOT_LEAST) > 1.0) continue;                   // smaller than a pixel
                    int to = min((s.powers.w >> 4) + 1, direct);
                    vec3 y = x - s.axis.xyz * clamp(dot(x, s.axis.xyz) + s.axis.w * su, s.ends.x * su, s.ends.y * su);
                    vec4 all_ones = RULE.wave[(s.powers.w >> 4) + 1], some_ones = RULE.wave[to];
                    float side = (s.powers.w & 1) != 0 ? 1.0 : -1.0, high = scaled(s.normal.w, s.powers.x + down) + scaled(some_ones.w, to - base) - high_at[clamp(min(to, end) - lowest, 0, HIGHS - 1)] - dot(all_ones.xyz - some_ones.xyz, x)
                               + side * (dot(s.normal.xyz, y) + 0.5 * dot(y, y) * bend);
                    bool inside = side * high < 0.0;
                    if (abs(high) > 2.0 * way) {
                        if (inside) { held = sign(high); break; }
                        continue;
                    }
                    // Does the way go through it at all? As far as its waves may be tilted (STEEP), and as if it had no ends: then how deep the way goes in is a parabola.
                    if (!inside) {
                        float along = dot(x, s.axis.xyz) + s.axis.w * su, tilt = dot(d, s.axis.xyz);
                        vec3 y0 = x - s.axis.xyz * along, d0 = d - s.axis.xyz * tilt;
                        float falls = dot(s.normal.xyz + y0 * bend, d0) - STEEP, curve = max(dot(d0, d0) * bend, 1e-30), on = clamp(-falls / curve, 0.0, ahead);
                        float deep = side * high - dot(s.normal.xyz, y - y0) - 0.5 * (dot(y, y) - dot(y0, y0)) * bend + (falls + 0.5 * curve * on) * on;
                        if (deep > beside - 2.0 * back) continue;
                    }
                    if (many == NEAR_MOST) {                                     // too many: the farthest one goes, and the way ends before it. Up to there it is all air or all stone, or nothing
                        int worst = -1;
                        float far_off = abs(high);
                        for (int k = 0; k < NEAR_MOST; k++) if (abs(near_by[k]) > far_off) { worst = k; far_off = abs(near_by[k]); }
                        left_out = min(left_out, 0.7 * far_off);
                        if (worst < 0) { if (inside) { held = sign(high); held_far = left_out; break; } continue; }
                        if ((RULE.strokes_at[near[worst]].powers.w & 1) != 0 ? near_by[worst] < 0.0 : near_by[worst] > 0.0) { held = sign(near_by[worst]); held_far = left_out; many = worst; break; }
                        for (int k = worst + 1; k < NEAR_MOST; k++) { near[k - 1] = near[k]; near_by[k - 1] = near_by[k]; }
                        many--;
                    }
                    near[many] = q; near_by[many] = high; many++;
                }
            }
            while (l < RULE.tops - 1 && (g & 7) == 0) { g >>= 3; l++; }
            g--;
        }
#ifdef FILLS
        spent += 4 * guard + 16 * many + 16;                                    // about right. Counted inside the loops it cost 300 slow moves on the chip of the phone (docs/17)
#endif
    }
    // Strokes with the same waves on them share the work for those. Up to 0.2.2 each stroke had its own, so there was room for only six of them, and where more met, the picture was full of specks.
    int until[SORTS], sorts = 0;                                                 // waves up to here are on strokes of this sort
    vec4 long_part[SORTS], part[SORTS];
    for (int k = 0; k < many; k++) {
        int to = min((RULE.strokes_at[near[k]].powers.w >> 4) + 1, direct), c = 0, closest = 0;
        while (c < sorts && until[c] != to) { if (abs(until[c] - to) < abs(until[closest] - to)) closest = c; c++; }
        if (c == SORTS) c = closest;
        else if (c == sorts) { until[c] = to; long_part[c] = to >= end ? long_ones : vec4(0.0); sorts++; }
        near[k] |= c << 24;
    }
    if (many > 0) {                                                              // the same long waves once more, now with their slopes, for those strokes that do not have all of them
        int last = 0;
        for (int c = 0; c < sorts; c++) if (until[c] < end) last = max(last, until[c]);
        vec4 sum = vec4(0.0);
        for (int i = from_here; i < last; i++) {
            sum += wave_at(p, p1, p2, at - whole, i - base, f);
            for (int c = 0; c < sorts; c++) if (until[c] == i + 1) long_part[c] = sum;
        }
    }
    bool worked = false;
    vec4 far_ones = RULE.wave[longest + 1], near_ones = RULE.wave[end];
    float straight = scaled(ball.normal.w, ball.powers.x + down) + scaled(near_ones.w, end - base), turn = scaled(ball.ends.z, ball.powers.z - down);
    // Where it was best. A ray that just misses a ridge goes on into the air behind it, and one can also jump into a hill: then the front of the cell is the better place.
    float best = 1e30, best_t = t, room = 1e30, t_out = t, off_out = -1.0;
    cut_short = careful && t + left_out < to;
    if (cut_short) to = t + max(left_out, 0.25 * (two_pixels * t + DOT_LEAST));
    vec3 best_slope = vec3(0.0);
    bool best_worked = false;
    for (int go = 0; go < tries; go++) {
        if (go > 0) {
            at = RAY_FROM + d * t + eye_rest; whole = floor(at);
            p = eye + uvec3(ivec3(whole)); p1 = up(p, f); p2 = up(p1, f + 1);
            x = vec3(ivec3(eye - anchor)) + rest + RAY_FROM + d * t;
            least = clamp(int(ceil(log2(max((two_pixels * t + DOT_LEAST), 1.0)))), 1, 24);
        }
#ifndef FILLS
        spent += max(min(base + some, end) - base - least, 0) + many;
#endif
        vec4 sum = vec4(0.0);
        for (int c = 0; c < sorts; c++) part[c] = vec4(0.0);
        for (int i = base + least; i < min(base + some, end); i++) {
            for (int c = 0; c < sorts; c++) if (until[c] == i) part[c] = sum;
            sum += wave_at(p, p1, p2, at - whole, i - base, f);
        }
        for (int c = 0; c < sorts; c++) if (until[c] >= min(base + some, end)) { part[c] = sum + long_part[c]; part[c].w += dot(long_part[c].xyz, x - first); }
        sum += long_ones; sum.w += dot(long_ones.xyz, x - first);
        slope = ball.normal.xyz + x * turn;
        float size = max(length(slope), 1.0);
        off = (straight - sum.w - dot(far_ones.xyz - near_ones.xyz, x) + dot(ball.normal.xyz, x) + 0.5 * dot(x, x) * turn) / size;
        slope = (slope - (far_ones.xyz - near_ones.xyz) - sum.xyz) / size;
        worked = held != 0.0;
        room = 1e30;
        if (worked) off = held_far * held;
        for (int k = many - 1; k >= 0; k--) {                                    // from the oldest to the newest
            Surface s = RULE.strokes_at[near[k] & 0xffffff];
            int c = near[k] >> 24;
            float su = power(s.powers.y + down), side = (s.powers.w & 1) != 0 ? 1.0 : -1.0, bend = scaled(s.ends.z, s.powers.z - down);
            vec3 y = x - s.axis.xyz * clamp(dot(x, s.axis.xyz) + s.axis.w * su, s.ends.x * su, s.ends.y * su);
            vec4 all_ones = RULE.wave[(s.powers.w >> 4) + 1], some_ones = RULE.wave[until[c]];
            float high = scaled(s.normal.w, s.powers.x + down) + scaled(some_ones.w, until[c] - base) - part[c].w - dot(all_ones.xyz - some_ones.xyz, x) + side * (dot(s.normal.xyz, y) + 0.5 * dot(y, y) * bend);
            if (side > 0.0) room = min(room, (sqrt(1.0 + 2.0 * max(high, 0.0) * bend) - 1.0) / max(bend, 1e-30));        // a ridge is steep: never farther than up to it
            else room = max(room, high);                                         // but where a later stroke carved it away again, there is only air up to the wall of that groove
            if (side > 0.0 ? high < off : high > off) { off = high; slope = side * (s.normal.xyz + y * bend) - (all_ones.xyz - some_ones.xyz) - part[c].xyz; worked = true; }
        }
        if (careful) {
            careful_steps++;
            if (off < -ON_IT * (two_pixels * t + DOT_LEAST) && off_out > 0.0) {               // it jumped into the stone: back, to where the line between the two places meets the ground
                t = t_out + (t - t_out) * clamp(off_out / (off_out - off), 0.05, 0.95);
                continue;
            }
            best = max(off, 0.0); best_t = t; best_slope = slope; best_worked = worked;
            if (off <= ON_IT * (two_pixels * t + DOT_LEAST) || t >= to) { cut_short = cut_short && t >= to; break; }
            float on = min(t + max(min(off / max(0.10 - dot(slope, d), 0.10), room), 0.25 * (two_pixels * t + DOT_LEAST)), to);        // a wave is a tenth as high as it is long: so the ground ahead may rise by 0.10 more than it does here
            if (off > leave) { best_t = on; cut_short = cut_short && on >= to; break; }                            // from there the tree goes on. Up to 0.2.2 it was asked again at the same place, and a coarse tree sent the ray back here, until it gave up
            if ((careful_steps & 3) == 0 && ENOUGH || go == tries - 1) { cut_short = false; break; }
            t_out = t; off_out = off;
            t = on;
            continue;
        }
        if (go == 0 || go == tries - 1 && abs(off) < max(best, 0.5 * (two_pixels * t + DOT_LEAST))) { best = abs(off); best_t = t; best_slope = slope; best_worked = worked; }
        if (go < tries - 1) t = clamp(t + off / max(-dot(slope, d), 0.05), from, to);
    }
    if (best_t != t || careful) { at = RAY_FROM + d * best_t + eye_rest; p = eye + uvec3(ivec3(floor(at))); p1 = up(p, f); }       // and the shade is the one from there
    t = best_t; slope = best_slope; worked = best_worked; off = best / ((two_pixels * t + DOT_LEAST));
    uint shade = uint(chance(corner_below(p, p1, p1, least + 1), least + 1 + base) * 2.49 + 2.5);
    return pack_look(normalize(slope), worked ? WORKED + (shade & 1u) : shade);
}
#endif
