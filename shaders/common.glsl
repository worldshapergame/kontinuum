// Stage 0, shared by every shader: the buffers, the camera, and where a pixel lies in memory.
// One set of bindings for everything, so the C layer binds once and never again.
// A shader that writes into a buffer says so before it includes this file: #define FAR_W and so on. All others are only read.

// The world is a cube of 2^32 units, one unit is 2^-11 m (about half a millimetre). A node splits it into 4 x 4 x 4 cells, 16 times over.
// x, y: which of the 64 cells hold something. z: state, or where its children begin. w: its direction and shade.
#define NEW 0u          // nobody has worked it out yet
#define ASKED 1u        // on the list of things to make
#define LAST 2u         // worked out, and its cells were as small as a pixel: it has no children
#define SPLIT 3u        // was LAST, but the eye came nearer: on the list to get children
#define FIRST_CHILD 16u // z from here on: number of its first child

#ifndef NODES_W
#define NODES_W readonly
#endif
#ifndef SEEN_W
#define SEEN_W readonly
#endif
#ifndef CONTROL_W
#define CONTROL_W readonly
#endif
#ifndef WISH_W
#define WISH_W readonly
#endif
#ifndef FAR_W
#define FAR_W readonly
#endif
#ifndef LOOK_W
#define LOOK_W readonly
#endif
#ifndef BLOCKS_W
#define BLOCKS_W readonly
#endif
#ifndef LIST_W
#define LIST_W readonly
#endif
#ifndef TOLD_W
#define TOLD_W readonly
#endif

layout(std430, binding = 0) NODES_W buffer Nodes { uvec4 nodes[]; };
layout(std430, binding = 1) SEEN_W buffer Seen { uvec2 seen[]; };                    // two pictures: x: pack_where, y: look and marks (below)

layout(std430, binding = 2) CONTROL_W buffer Control {
    uint nodes_used, asked, nodes_full, asked_lost;                             // asked: urgent wishes, in the first part of `wish`
    uint make_x, make_y, make_z, make_count;                                    // groups for make.comp
    uint ray_x, ray_y, ray_z, rays;                                             // groups for ray.comp, and entries in the first half of `list`
    uint sun_x, sun_y, sun_z, suns;                                             // the same for sun.comp, second half
    uint made, holes, poor, cracks;                                             // made: nodes so far. The others: pixels of this picture
    uint path_low, checks, missing, load;                                       // missing: rays that met missing detail. load: work given to ray.comp
    uint path[16];                                                              // the nodes around the eye: path[k] has cells of 2^2k units. Down to 2^path_low
    uint thick_x, thick_y, thick_z, thicks;                                     // for thick.comp: tiles of 8 x 8 pixels with many holes
    uint lent, late, make_first, make_most;                                     // lent: pixels with the light of a neighbour. late: wishes that can wait, in the second part
    uint fill_x, fill_y, fill_z, fills;                                         // groups for fill.comp, and entries at the end of the first list, backwards
    uint scouts, scouts_missing;                                                // rays that looked ahead (scout.comp), and how many of them met missing detail
#ifdef KOSMOS
    uint late_x, late_y, late_z, lates;                                         // groups for the second round of ray.comp, and entries at the end of the second list, backwards: pixels where stone and sky meet
    uint late_most;                                                             // so many of them are done at most
    uint sunny, shady, dusk;                                                    // at the edge of the last picture, one pixel in each tile: does the sun shine there for certain, or not? dusk: so many pictures more a new place lies in the shade until its light ray was there, because three quarters of the edge do. 0: in the sun
    uint again;                                                                 // what rays took that had to go on because they had only come near to the stone, in 64ths of a ray
    uvec4 goes_on[24];                                                          // from byte 256: groups for the rays that were too long for one piece of work (docs/18), and how many they are
    uint steps, fill_steps;                                                     // all steps of all rays of this picture so far, and those of fill.comp alone (docs/19)
#endif
} control;
layout(std430, binding = 3) WISH_W buffer Wishes { uvec4 wish[]; };                  // xyz: a place inside the cell, w: pack_node
#ifdef KOSMOS
#define WISH_PART min(uint(wish.length()) / 4u, uint(pc.wishes))                      // two entries each: a place and its node, then frame, size and what the node was
#else
#define WISH_PART min(uint(wish.length()) / 2u, uint(pc.wishes))                      // so many fit into each part
#endif
#ifndef KOSMOS
layout(std430, binding = 4) FAR_W buffer Far { float far[]; };                      // the old ways: how far each pixel sees; SKY for nothing
layout(std430, binding = 5) LOOK_W buffer Look { uint look[]; };                     // the old ways: direction and shade of what it sees
layout(std430, binding = 8) readonly buffer Large { uvec4 large[]; };                // 32 MB of nothing, for speed.comp
#endif
layout(std430, binding = 6) BLOCKS_W buffer Blocks { uint blocks[]; };                 // for each pixel: which old one lands here. Old ways: where a ray may start
layout(std430, binding = 9) LIST_W buffer List { uint list[]; };                      // four lists: AT_* below
#define AT_SUN uint(pc.most)                    // first: pixels that need a ray. Here: pixels that need a light ray
#define AT_THICK uint(pc.most * 2)              // tiles that need a thick ray
#define AT_START uint(pc.most * 2 + pc.most / 64)   // for each tile: how far the thick ray found nothing
#ifdef KOSMOS
// Rays that were too long for one piece of work. Two lists of three words each: its pixel, how far it is known to be free, and in which round it was. One is read while the other one is written.
#define MORE_MOST (uint(pc.most) >> 1)
#define AT_MORE(which, k) (uint(pc.most) * 2u + (uint(pc.most) >> 5) + (uint(which) & 1u) * 3u * MORE_MOST + 3u * (k))
#endif
layout(std430, binding = 10) TOLD_W buffer Told { uint told[]; };                    // numbers for the processor

// Stage 1 keeps the binding numbers and reads other things there: kosmos/places.glsl.
// eye: units. right, up, ahead: the last word of `ahead` is the size of a pixel. move: takes a point of the picture before (x z, y z, z, 1) to this one.
// back: takes a pixel of this picture to the picture before, for things that are endlessly far away.
struct Camera { ivec4 eye; vec4 right, up, ahead, move[3], back[3]; };
layout(std140, binding = 13) uniform Cameras { Camera cameras[64]; };

layout(push_constant) uniform Push {
    int now, before;            // which camera
    int width, height;          // of the picture, multiples of 8
    int at_now, at_before;      // where the two pictures begin
    int turn;                   // counts pictures
    int flags;
    float reach;                // how far the eye will move while this tree is used, in units
    float a, b, c;
    int was_width, was_height;  // of the picture before
    int shift_x, shift_y;       // how far the middle of the picture moved, in old pixels
    int holes, poor, check;     // how many of the pixels of each kind get a ray, of 65536
    int check_at;               // whose turn it is
    int room, wishes;           // at most so much work for rays (a ray where nothing is known counts 2), and so many nodes to make
    int most;                   // pixels of the largest picture
    float fine;                 // the largest voxel, in pixels
    int lead_x, lead_y;         // so many pixels beside the picture scout.comp looks ahead: right and down, or left and up below 0
    int scouts_x, scout_at;     // the first groups look sideways, the others up or down; whose turn it is
} pc;

#define SKY 1e30
#ifdef KOSMOS
#include "kosmos/places.glsl"
#endif

// A node and the size of its cells (2^shift) in one word. The size lies in the low 4 bits, so the top bit is never set.
// 0.1.0 had it in the top 4 bits. On the Adreno 810 the tree then ended at its second node and the picture stayed gray. 0.1.1 tried it again on the phone:
// the size in the top bits alone gave 2 nodes instead of 7. So no packed word here uses the top bit.
uint pack_node(uint node, int shift) { return node << 4 | uint(shift) >> 1; }
uint node_of(uint w) { return w >> 4; }
int shift_of(uint w) { return int(w & 15u) * 2; }

int place_in(ivec2 p, int width) {            // 8 x 8 pixels lie together
    ivec2 t = p >> 3;
    return (t.y * (width >> 3) + t.x) * 64 + (p.y & 7) * 8 + (p.x & 7);
}
int place(ivec2 p) { return place_in(p, pc.width); }
vec3 along(Camera c, vec2 pixel) {            // one unit deep
    vec2 s = (pixel - vec2(pc.width, pc.height) * 0.5) * c.ahead.w;
    return c.ahead.xyz + c.right.xyz * s.x - c.up.xyz * s.y;
}
vec3 look_along(Camera c, vec2 pixel) { return normalize(along(c, pixel)); }

// Direction (octahedral, 11 bits each) and shade (3 bits) of a node. What a pixel sees has marks above them.
#ifdef KOSMOS
// The two neighbours of a wide gap (settle.comp, fill.comp): 0, 1: across a corner. 2 to 7: along a row or a column, one or both of them two pixels away.
const ivec4 GAPS[8] = ivec4[8](ivec4(-1, -1, 1, 1), ivec4(-1, 1, 1, -1), ivec4(-2, 0, 1, 0), ivec4(-1, 0, 2, 0), ivec4(0, -2, 0, 1), ivec4(0, -1, 0, 2), ivec4(-2, 0, 2, 0), ivec4(0, -2, 0, 2));
#define GAP_ONE(k) GAPS[k].xy
#define GAP_TWO(k) GAPS[k].zw
#endif
#define LENT (1u << 25)         // its light comes from a new pixel beside it: ask the sun when there is time
#define LIT (1u << 26)          // the sun reaches it
#define UNLIT (1u << 27)        // nobody asked the sun yet
#define POOR (1u << 28)         // only nearly right: a filled crack, or detail that was still missing. To be looked at again soon
#define GUESS (1u << 29)        // no ray was here yet: copied from beside it, so that the picture is never empty
#define EMPTY (1u << 30)        // sees the sky
#ifdef KOSMOS
#define SHOWN (1u << 31)        // only shown here: it is the point of the pixel beside it, and does not go on to the next picture (settle.comp)
#endif
uint pack_look(vec3 n, uint shade) {
    n /= abs(n.x) + abs(n.y) + abs(n.z);
    vec2 e = n.z >= 0.0 ? n.xy : (1.0 - abs(n.yx)) * vec2(n.x >= 0.0 ? 1.0 : -1.0, n.y >= 0.0 ? 1.0 : -1.0);
    uvec2 q = uvec2(clamp(e * 0.5 + 0.5, 0.0, 1.0) * 2047.0 + 0.5);
    return q.x | q.y << 11 | (shade & 7u) << 22;
}
vec3 direction(uint l) {
    vec2 e = vec2(l & 2047u, l >> 11 & 2047u) / 2047.0 * 2.0 - 1.0;
    vec3 n = vec3(e, 1.0 - abs(e.x) - abs(e.y));
    float t = max(-n.z, 0.0);
    n.xy += vec2(n.x >= 0.0 ? -t : t, n.y >= 0.0 ? -t : t);
    return normalize(n);
}

// Where the point of a pixel is: how deep (17 bits, in steps of 0.017 %) and where inside the pixel (7 bits each). So a point does not drift when it is
// carried from picture to picture, and does not stick to the screen when the eye moves slowly.
#ifdef KOSMOS
// From a grain to a planet behind it: 24 doublings in steps as fine as above, then 96 more in steps of 0.2 %. What is still farther away does not move when the eye does.
#define FARTHEST 2.5e33         // 2^111 units. Times 1,112 pixels, times 4 when the units change, it still fits into a small number
uint pack_where(float deep, vec2 inside) {
    uvec2 q = uvec2(clamp(inside, 0.0, 0.999) * 128.0);
    float l = log2(clamp(deep, 1.0, FARTHEST));
    return uint(min(l < 24.0 ? l * 4096.0 : 98304.0 + (l - 24.0) * 341.0, 131070.0)) << 14 | q.y << 7 | q.x;
}
float doublings(float s) { return s < 98304.0 ? s / 4096.0 : 24.0 + (s - 98304.0) / 341.0; }
float deep_of(uint w) { return exp2(doublings(float(w >> 14) + 0.5)); }
float nearest_of(uint b) { return exp2(doublings(float(b >> 16) * 4.0)); }     // a word of `blocks`
#else
uint pack_where(float deep, vec2 inside) {
    uvec2 q = uvec2(clamp(inside, 0.0, 0.999) * 128.0);
    return uint(clamp(log2(max(deep, 1.0)) * 4096.0, 0.0, 131071.0)) << 14 | q.y << 7 | q.x;
}
float deep_of(uint w) { return exp2((float(w >> 14) + 0.5) / 4096.0); }
#endif
vec2 inside_of(uint w) { return (vec2(w & 127u, w >> 7 & 127u) + 0.5) / 128.0; }

// The words in `blocks` for the new way: the nearest wins. 15 bits: how deep. 8 + 8 bits: which old pixel, counted from the one that would be here anyway.
#define NOBODY 0x7fffffffu
ivec2 usual(ivec2 pixel) { return pixel * ivec2(pc.was_width, pc.was_height) / ivec2(pc.width, pc.height) + ivec2(pc.shift_x, pc.shift_y); }
vec3 carry(Camera c, ivec2 old, uint where) {                                   // xy / z: the pixel now, z: how deep now
    float z = deep_of(where);
    vec4 p = vec4((vec2(old) + inside_of(where)) * z, z, 1.0);
    return vec3(dot(c.move[0], p), dot(c.move[1], p), dot(c.move[2], p));
}
#ifdef KOSMOS
// In a new place every fourth pixel in both directions gets a ray at once, and so do the last ones at the edge. fill.comp works out the others between them.
bool on_grid(ivec2 p) { return ((p.x & 3) == 0 || p.x == pc.width - 1) && ((p.y & 3) == 0 || p.y == pc.height - 1); }
#endif
uint mixed(uvec3 v) {
    uint h = v.x * 0x8da6b343u ^ v.y * 0xd8163841u ^ v.z * 0xcb1ab31fu;
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 13;
    return h;
}
