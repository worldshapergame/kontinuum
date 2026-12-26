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
// with this picture: from (xyz, radius) to (xyz, 1: added), seen from the eye. sun: the way to its middle in 2^w units. dots: bodies too small for the tree, see shade.comp.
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
    uint path_low, path_count, drops_next, redone;                              // path_low: the finest level of `path`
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

// A block of nodes in one word: its first node is a multiple of 8, so there is room for its size.
uint block_kind(uint many) { return (many - 1u) >> 3; }
uint nodes_in(uint kind) { return (kind + 1u) << 3; }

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
