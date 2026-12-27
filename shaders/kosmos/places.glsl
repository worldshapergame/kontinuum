// Stage 1: what the processor says about the eye and about the rule around it (native/place.h), and the memory of the tree.
//
// A place has thousands of digits. This chip gets it in frames: frame f counts in 2^(low + 16 f) units and holds the lowest 32 bits. So near things are exact to a unit, and far ones to
// a 65536th of their distance or better. `low` follows the zoom: the nearest stone is always about 4,000 to 16,000 units away. A LEVEL is the size of a cell: 2^level units of frame 0.
#ifndef STATE_W
#define STATE_W readonly
#endif
#define FRAMES 280
#define LEVELS 2112             // of path: cells of 1, 4, 16, … units
#define KINDS 8                 // blocks of 8, 16, … 64 nodes
#define ROUNDS 48               // of redo.comp in one picture
#define DROPS 32768u

struct Eye { int low, frames, levels, rule; float pixel; int longest, edits, epoch; uint seed, spare1, spare2, spare3; vec4 sun, dots[2], edit[4][2]; uvec4 at[FRAMES]; };
// low: one unit is 2^low half millimetres. levels: of the tree, from the whole cube down to cells of one unit. 0: the eye is outside of it. rule: which of RULES. edits, edit: what changes
// with this picture: from (xyz, radius) to (xyz, how), seen from the eye. sun: the way to its middle in 2^w units. dots: bodies too small for the tree, see shade.comp.
layout(std430, binding = 4) readonly buffer Eyes { Eye eyes[8]; };
#define EYE eyes[pc.now & 7]

struct Surface { vec4 normal, axis; vec4 ends; ivec4 powers; };
struct Group { vec4 middle, half_size; };
struct Rule { int low, waves, strokes, tops; ivec4 level[4]; uvec4 at[FRAMES]; vec4 wave[4200]; Surface bodies[2]; Group groups[9364]; Surface strokes_at[65536]; };
layout(std430, binding = 5) readonly buffer Rules { Rule rules[4]; };

layout(std430, binding = 8) STATE_W buffer State {
    uint first_new, sweep_from, stale, forgotten;                               // first_new: from here on no node was ever used. stale: how old a block must be to be forgotten
    uvec4 sweep, drop;                                                          // groups for sweep.comp and for drop.comp. drop.w: which half of `drops` is read in this picture
    uvec4 redo[ROUNDS + 1];                                                     // groups for each round of redo.comp
    int loose[KINDS];                                                           // how many free blocks of each size
    uint loose_at[KINDS];                                                       // where their list begins in `heap`
    uint path_low, drops_more, drops_next, redone;                              // path_low: the finest level of `path`. drops_more: see `cut_off`
    uint sun_beyond, light_jobs, bright, dark;                                  // sun_beyond: is the way to the sun free, far away from the eye? 1: yes, 2: no. The others: light.comp
    uvec4 light;                                                                // groups for bounce.comp. w: how wide the eye is open, a small number
    uint path[LEVELS];                                                          // the nodes around the eye: path[k] has cells of level 2 k
    uint drops[2 * DROPS];                                                      // blocks that nobody points to any more
    uint heap[];
} state;

// One place, one frame up. `d` = p - eye must be below 2^31 in size.
uvec3 up(uvec3 p, int f) { uvec3 e = EYE.at[f].xyz; return EYE.at[f + 1].xyz + uvec3(ivec3(p - e) + ivec3(e & 0xffffu) >> 16); }
int highest(uvec3 a, uvec3 b) { uvec3 x = a ^ b; return findMSB(x.x | x.y | x.z); }
// The level of the cells of the smallest node that holds two places.
int level_of(uvec3 a, uvec3 b, int f) {
    int h = highest(a, b);
    while (h >= 30 && f + 2 < EYE.frames) { a = up(a, f); b = up(b, f); f++; h = highest(a, b); }
    return 16 * f + (max(h, 0) & ~1);
}

// How long something is, also when its square is larger than any small number: from the deep one looks out over 2^64 units and more, and `length` alone would say "endless" then.
float long_of(vec3 v) { float m = max(max(abs(v.x), abs(v.y)), abs(v.z)); return m > 0.0 ? length(v / m) * m : 0.0; }
float widest(vec3 v) { return max(max(abs(v.x), abs(v.y)), abs(v.z)); }
// Every loop here ends after a fixed number of steps, whatever the numbers are: a loop without an end takes the whole phone down.

// A block of nodes in one word: its first node is a multiple of 8, so there is room for its size.
uint block_kind(uint many) { return (many - 1u) >> 3; }
uint nodes_in(uint kind) { return (kind + 1u) << 3; }
#ifdef CUTS
// Nobody points to this block any more: drop.comp takes it back in the next picture, and what hangs below it after that. When a mountain full of fine detail is cut off, there may be more of
// them than `drops` has places. Then each one says which came before it, in its own first node, and plan.comp gets them from there when there is time.
void cut_off(uint block) {
    uint q = atomicAdd(state.drops_next, 1u);
    if (q < DROPS) state.drops[(state.drop.w ^ 1u) * DROPS + q] = block;
    else { uint before = atomicExchange(state.drops_more, block); nodes[block & ~7u].w = before; }
}
#endif

// What the brush does with this picture. `how` of a change: 1 stone is added there, or comes back. 2 the next change is the same piece of the stroke as it is now, and this is how it was: only
// where the two differ, anything is new. 4 the stone there is right already, but for a fraction of a pixel: no hurry. 8 i + 512 n: only the i-th of n parts of its length, the others come later
#define ADDS 1
#define PAIR 2
#define QUIET 4
int how(int k) { return int(EYE.edit[k][1].w); }
bool in_part(int code, float along, float all, float margin) {
    float i = float(code >> 3 & 63), n = float(code >> 9);
    return n < 1.0 || (i < 0.5 || along > all * i / n - margin) && (i > n - 1.5 || along < all * (i + 1.0) / n + margin);
}
vec3 off_axis(vec3 p, vec3 a, vec3 b, out float along, out float all) {          // from the nearest place on the axis of a piece
    vec3 way = b - a;
    all = length(way);
    vec3 axis = all > 0.0 ? way / all : vec3(0.0);
    along = dot(p - a, axis);
    return p - a - axis * clamp(along, 0.0, all);
}
// Does change k touch a cell of this size around p? unit: one unit of frame 0 here. fine: less than that nobody sees. A pair counts as one: then k goes on by one.
bool touches(inout int k, vec3 p, float cell, float unit, float fine) {
    int code = how(k);
    float r = EYE.edit[k][0].w * unit, wide = 2.6 * cell + 2.0 * unit, along, all;
    vec3 x = off_axis(p, EYE.edit[k][0].xyz * unit, EYE.edit[k][1].xyz * unit, along, all);
    float far_off = length(x);
    if ((code & PAIR) == 0) return far_off < 1.06 * r + wide && in_part(code, along, all, 1.8 * cell + 2.0 * unit);
    k++;
    vec3 y = off_axis(p, EYE.edit[k][0].xyz * unit, EYE.edit[k][1].xyz * unit, along, all);
    float now = length(y);
    if (min(far_off, now) > 1.06 * r + wide || max(far_off, now) < 0.94 * r - wide) return false;
    return cell > 0.2 * r || abs(far_off - now) + cell * length(x / max(far_off, 1e-20) - y / max(now, 1e-20)) > fine;
}

// How far a place, seen from the eye, is from the stone that the brush changes with this picture.
float to_change(vec3 p, int k) {
    vec3 a = EYE.edit[k][0].xyz, way = EYE.edit[k][1].xyz - a;
    float r = EYE.edit[k][0].w, all = dot(way / r, way / r), along = all > 0.0 ? clamp(dot((p - a) / r, way / r) / all, 0.0, 1.0) : 0.0;
    return length((p - a - way * along) / r) * r - 1.06 * r;
}

// What a ray leaves on every node that it reads: when it was there, 6 bits. Nodes that nobody needs for long are forgotten (sweep.comp).
#define LOOK 0x1ffffffu
uint stamped(uint w) { return w & LOOK | uint(EYE.epoch) << 25; }
bool stale_stamp(uint w) { return (w >> 25 & 63u) != uint(EYE.epoch); }

// Which stone it is: the three bits of its shade.
#define WORKED 5u               // 5 and 6: cut or added by hand
#define SUN 7u                  // it shines
