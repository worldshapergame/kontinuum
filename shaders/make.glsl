// Makes one node: which of its 64 cells touch the ground? All 64 threads of a group work on the same one.
// Long waves are nearly straight inside one node: the 64 threads work them out once, together, half a wave each. Only the three shortest are asked for each cell, and the
// corners of the longer two of them are the same for all cells. So nothing is worked out twice: before 0.1.4 it took about twice as many sums.
#include "relief.glsl"
shared vec4 part[48], some[8], corners[4], under[26];                           // under[i]: where the hand was: the long waves up to number i of them, together
shared uint mask[2];
#ifdef EDITS
shared uint keep[512], large_ones[512], keep_last, keep_list, chosen_count, chosen[256];      // strokes that matter in this node, one bit each. large_ones: those that its cells can show, chosen_count of them, 256 at once in `chosen`
#endif
shared vec4 whole;

vec4 four(uvec3 c, int k) { return vec4(chance(c, k), chance(c + uvec3(1, 0, 0), k), chance(c + uvec3(0, 1, 0), k), chance(c + uvec3(1, 1, 0), k)); }
float between(vec4 low, vec4 high, vec3 u) {                                     // the corners of a cube, and a place in it
    vec4 v = mix(low, high, u.z);
    vec2 w = mix(v.xz, v.yw, u.x);
    return mix(w.x, w.y, u.y);
}
// The lower or upper half of one wave at the middle of the node: xyz its slope for each unit, w its height. Both halves together are wave() in relief.glsl.
vec4 half_wave(Spot s, int k, int e, uint upper) {
    vec3 f = inside_wave(s, vec3(0.0), k), u = soft(f), du = 6.0 * f * (1.0 - f);
    vec4 v = four(corner_of(s, k) + uvec3(0, 0, upper), e + k);
    vec2 w = mix(v.xz, v.yw, u.x);
    float here = mix(w.x, w.y, u.y), part_of = upper == 1u ? u.z : 1.0 - u.z, more = upper == 1u ? du.z : -du.z;
    return vec4(vec3(du.x * mix(v.y - v.x, v.w - v.z, u.y) * part_of, du.y * (w.y - w.x) * part_of, here * more), here * part_of * exp2(float(k))) * steep(e + k);
}

// The first of the 64 cells of 2^size units around the eye, along each axis; the lowest 16 bits of its number. The eye is in the second or third.
uvec3 begin_of(Spot eye, int size) { return corner_of(eye, size) - 2u + (corner_of(eye, size - 1) & 1u) & 0xffffu; }

// node: 2^size units of window w wide, `corner` is its first corner. Afterwards `mask` says which cells hold something, and keep_list which strokes matter.
void cells_of(uint node, int w, uvec3 corner, int size, uint i) {
    int cell = size - 2, e = WINDOW(w).e;
    uvec3 middle = corner + (1u << (size - 1));
    vec3 to = vec3(ivec3(middle - WINDOW(w).eye));                               // from the eye
    if (size > 29) to = vec3(middle) - vec3(WINDOW(w).eye);
    int most = max(far_from(length(to) + exp2(float(size)), w), min(size + 2, HERE.far_top - STEP * w));
    most = min(most, size + 26);
    Spot s = spot(w, middle), first = spot(w, corner);

    // First the long waves, down to four times the size of the node, and the corners of the two waves around the size of the node.
    if (i < 48u) {
        int k = size + 2 + int(i >> 1);
        part[i] = k < most ? half_wave(s, k, e, i & 1u) : vec4(0.0);
    } else if (i < 52u) {
        int k = cell + (i < 50u ? 2 : 3);
        corners[i - 48u] = k < most ? four(corner_of(first, k) + uvec3(0, 0, i & 1u), e + k) : vec4(0.0);
    }
    if (i < 2u) mask[i] = 0u;
    barrier();
    if (i < 8u) {
        vec4 sum = part[i];
        for (uint j = i + 8u; j < 48u; j += 8u) sum += part[j];
        some[i] = sum;
    }
    barrier();
    if (i == 0u) whole = some[0] + some[1] + some[2] + some[3] + some[4] + some[5] + some[6] + some[7];
    barrier();

    vec4 up = WINDOW(w).planet, far = HERE.far[2 * (most + STEP * w)];
    float c = exp2(float(cell));
    uvec3 which = uvec3(i & 3u, i >> 2 & 3u, i >> 4);
    vec3 off = (vec3(which) - 1.5) * c, r = to + off;                             // from the middle of the node to the middle of the cell, and from the eye
    float one = 0.0, two = 0.0, three = 0.0;                                      // the waves of two, four and eight cells
    if (cell + 1 < most) {
        uvec3 at_corner = corner_of(first, cell + 1) + (which >> 1);
        one = between(four(at_corner, e + cell + 1), four(at_corner + uvec3(0, 0, 1), e + cell + 1), soft((vec3(which & 1u) + 0.5) * 0.5)) * steep(e + cell + 1) * 2.0 * c;
    }
    if (cell + 2 < most) two = between(corners[0], corners[1], soft((vec3(which) + 0.5) * 0.25)) * steep(e + cell + 2) * 4.0 * c;
    if (cell + 3 < most) three = between(corners[2], corners[3], soft((vec3((first.lo >> cell & 7u) + which) + 0.5) * 0.125)) * steep(e + cell + 3) * 8.0 * c;
    float above = far.w * exp2(float(most));                                      // how high the eye is above the long waves
    float high = (above + beside(dot(up.xyz, r), dot(r, r), up.w) - dot(far.xyz, r) - whole.w - dot(whole.xyz, off) - one - two - three) / grows(up.xyz - far.xyz - whole.xyz);
    float left = height_left(cell + 1, e) + 1.2 * c + 0.75;                       // shorter waves, the corners of the cell, and rounding
#ifdef EDITS
    uint list = nodes[node].w;
    if (i == 0u) keep_list = 0u;
    if ((list & EDITED) != 0u) {
        // Which strokes matter here? One that fills the whole node hides all earlier ones, one that is far away does not count.
        list &= ALL;
        uint n = list_length(list), words = n + 31u >> 5;
        for (uint j = i; j < words; j += 64u) keep[j] = large_ones[j] = 0u;
        if (i == 0u) keep_last = 0u;
        // For the roughness of strokes: all long waves up to a number.
        if (i < 25u) {
            vec4 sum = vec4(0.0);
            for (uint j = 0u; j < 2u * i; j++) sum += part[j];
            under[i] = sum;
        }
        barrier();
        float round_it = 0.95 * exp2(float(size)), eye_waves = HERE.waves[most + STEP * w] * exp2(float(most));
        for (uint j = i; j < n; j += 64u) {
            Sheet h = stroke(list, j);
            vec3 out_of;
            float large = exp2(clamp(size_in(h, w), -60.0, 60.0));
            if (large < 0.02) {                                                   // no cell of this window can ever show it, but those of smaller windows may
                float far_off = 1.0 / max(in_window(h.u.w, STEP * w - h.e.y, 0), 1e-20);
                if (distance(to, h.n.xyz * -far_off) < round_it + h.far * large + 2.0 + 1e-6 * far_off) atomicOr(keep[j >> 5], 1u << (j & 31u));
                continue;
            }
            float v = shape_of(h, to, w, out_of), rough = 0.11 * large;
            if (v < round_it + rough + 1.0) {
                atomicOr(keep[j >> 5], 1u << (j & 31u));
                if (large > 0.25 * c) atomicOr(large_ones[j >> 5], 1u << (j & 31u));
            }
            if (v < -round_it - rough - 1.0) atomicMax(keep_last, j);
        }
        barrier();
        if (i == 0u) {                                                            // a list of its own, if that is shorter, or if these cells can show more of the strokes than larger ones
            uint all = 0u, some_of = 0u, at = 0u;
            for (uint j = 0u; j < words; j++) {
                uint hidden = j < keep_last >> 5 ? 0xffffffffu : j == keep_last >> 5 ? (1u << (keep_last & 31u)) - 1u : 0u;
                keep[j] &= ~hidden; large_ones[j] &= ~hidden;
                all += uint(bitCount(keep[j])); some_of += uint(bitCount(large_ones[j]));
            }
            keep_list = all == 0u ? 0u : EDITED | list;
            if (all < 4096u && all > 0u && (all < n || some_of != large_length(list))) {
                uint need = 1u + some_of + (some_of < all ? all : 0u), half_of = uint(lists.length()) / 2u;
                at = atomicAdd(control.lists_used[pc.tree], need);
                if (at + need <= half_of) {
                    at += uint(pc.tree) * half_of;
                    keep_list = EDITED | at;
                    lists[at++] = all | some_of << 16;
                } else at = 0u;
            }
            chosen_count = 0u;
            for (uint j = 0u; j < words; j++) for (uint b = large_ones[j]; b != 0u; b &= b - 1u) {
                uint q = number_of(list, j << 5 | uint(findLSB(b)));
                if (chosen_count < 256u) chosen[chosen_count] = q;
                chosen_count++;
                if (at != 0u) lists[at++] = q;
            }
            if (at != 0u && some_of < all) for (uint j = 0u; j < words; j++) for (uint b = keep[j]; b != 0u; b &= b - 1u) lists[at++] = number_of(list, j << 5 | uint(findLSB(b)));
        }
        barrier();
        // The shape of the ground and then of each stroke, one after the other, at the middle of the cell.
        for (uint from_here = 0u; from_here < chosen_count; from_here += 256u) {
        if (from_here > 0u) {                                                     // very many strokes in one place: the next 256
            barrier();
            if (i == 0u) {
                uint k = 0u;
                for (uint j = 0u; j < words; j++) {
                    uint more = uint(bitCount(large_ones[j]));
                    if (k + more <= from_here || k >= from_here + 256u) { k += more; continue; }
                    for (uint b = large_ones[j]; b != 0u; b &= b - 1u) { if (k >= from_here && k < from_here + 256u) chosen[k - from_here] = number_of(list, j << 5 | uint(findLSB(b))); k++; }
                }
            }
            barrier();
        }
        for (uint j = 0u; j < min(chosen_count - from_here, 256u); j++) {
            Sheet h = sheets[uint(HERE.sheets) + chosen[j]];
            float large = exp2(min(size_in(h, w), 60.0));
            vec3 out_of;
            float turned = (h.kind & 3) == 2 ? -1.0 : 1.0, v = shape_of(h, r, w, out_of), value = turned * v;
            if (turned > 0.0 ? value > high + 0.12 * large + left : value < high - 0.12 * large - left) continue;
            int from = (h.kind >> 2) - STEP * w;
            if (from > most) {
                vec3 long_ones = h.slope - (HERE.far[0].xyz - far.xyz);
                value = (eye_outside(h, w) + turned * (v - outside_of(h, w)) + eye_waves - dot(long_ones, r) - whole.w - dot(whole.xyz, off) - one - two - three) / grows(turned * out_of - long_ones - whole.xyz);
            } else {
                if (from > cell + 1) value -= one;
                if (from > cell + 2) value -= two;
                if (from > cell + 3) value -= three;
                if (from > cell + 4) { vec4 u = under[min(from - cell - 4, 24)]; value -= u.w + dot(u.xyz, off); }
            }
            high = turned > 0.0 ? min(high, value) : max(high, value);
        }
        }
    }
#endif
    if (abs(high) < left) atomicOr(mask[i >> 5], 1u << (i & 31u));
    barrier();
}
