// Shared by every shader: the buffers, the camera, and where a pixel lies in memory.
// One set of bindings for everything, so the C layer binds once and never again.
// A shader that writes into a buffer says so before it includes this file: #define FAR_W and so on. All others are only read.

// The world is a cube of 2^256 steps of 2^-161 m: more than everything one can see, down to less than anything there is. A node splits it into 4 x 4 x 4 cells, 128 times over.
// No shader knows such numbers. Each picture has a unit that fits its nearest stone, and WINDOWS on the world: window 0 counts in units, window 1 in 65536 units and so on. Each
// one holds the lowest 32 bits of a place in its own units. A ray walks in one window at a time. `level` is always the size of a cell as 2^level units of window 0.
// A node: x, y: which of the 64 cells hold something. z: state, or where its children begin. w: its direction, its marks (N_*), and when it was last seen.
#define NEW 0u          // nobody has worked it out yet
#define ASKED 1u        // on the list of things to make
#define LAST 2u         // worked out, and its cells were as small as a pixel: it has no children
#define SPLIT 3u        // was LAST, but the eye came nearer: on the list to get children
#define FIRST_CHILD 16u // z from here on: number of its first child. One place before that is the head of the block (ROOMS below)
#define N_STROKES (1u << 22)    // a hand changed something in here
#define N_SUN (1u << 23)        // this is the sun
#define N_LOOK 0x3fffffu        // its direction
#define N_KEEP 0x1ffffffu       // all but the time
#define EPOCH uint(pc.turn >> 5 & 63)           // the time, in steps of 32 pictures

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
#ifndef ROOMS_W
#define ROOMS_W readonly
#endif
#ifndef GLOW_W
#define GLOW_W readonly
#endif
#ifndef LAMPS_W
#define LAMPS_W readonly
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
    uint spare[16];
    uint thick_x, thick_y, thick_z, thicks;                                     // for thick.comp: tiles of 8 x 8 pixels with many holes
    uint lent, late, make_first, make_most;                                     // lent: pixels with the light of a neighbour. late: wishes that can wait, in the second part
    uint fill_x, fill_y, fill_z, fills;                                         // groups for fill.comp, and entries at the end of the first list, backwards
    uint scouts, scouts_missing;                                                // rays that looked ahead (scout.comp), and how many of them met missing detail
    uint live, blocks, sweep_at, sweep_x, sweep_y, sweep_z;                     // places for nodes that are in use; blocks that were ever made; whose turn it is to be forgotten; groups for sweep.comp
    uint redo_x, redo_y, redo_z, redos, redo_next;                              // groups for redo.comp, nodes on its list, and on the list for the next level
    uint glow_x, glow_y, glow_z, glows, bright, brights, redone;                // glows: rays from stone to stone. bright: how bright some pixels with stone are, together, and how many. redone: nodes that strokes changed
    uint path[128];                                                             // the nodes around the eye: path[k] has cells of 2^2k units. Down to 2^path_low
} control;
layout(std430, binding = 3) WISH_W buffer Wishes { uvec4 wish[]; };                  // xyz: a place inside the cell, w: pack_node
#define WISH_PART min(uint(wish.length()) / 2u, uint(pc.wishes))                      // so many fit into each part
layout(std430, binding = 4) FAR_W buffer Far { float far[]; };                      // the old ways: how far each pixel sees; SKY for nothing
layout(std430, binding = 5) LOOK_W buffer Look { uint look[]; };                     // the old ways: direction and shade of what it sees
layout(std430, binding = 6) BLOCKS_W buffer Blocks { uint blocks[]; };                 // for each pixel: which old one lands here. Old ways: where a ray may start
struct Window { uvec4 eye, rule; vec4 under, over, bends; };                        // native/place.h tells what all of this is
struct Frame { ivec4 how, more; uvec4 levels; vec4 planet, sun, reach, light, fresh[8][2]; ivec4 cut_how; uvec4 cut[2][8], place[8]; Window window[20]; vec4 waves[192], close[16][48]; };
layout(std430, binding = 7) readonly buffer Frames { Frame frames[]; };
#define FR frames[pc.now]
layout(std430, binding = 8) readonly buffer Large { uvec4 large[]; };                // 32 MB of nothing, for speed.comp
layout(std430, binding = 9) LIST_W buffer List { uint list[]; };                      // four lists: AT_* below
#define AT_SUN uint(pc.most)                    // first: pixels that need a ray. Here: pixels that need a light ray
#define AT_THICK uint(pc.most * 2)              // tiles that need a thick ray
#define AT_START uint(pc.most * 2 + pc.most / 64)   // for each tile: how far the thick ray found nothing
#define AT_REDO uint(pc.most * 2 + pc.most / 32)   // two lists of nodes that a stroke changed, 4 words each: this level, and the next one
#define REDO_MOST 4096u
layout(std430, binding = 10) TOLD_W buffer Told { uint told[]; };                    // numbers for the processor

// The strokes: a table of places in the tree, with 8 words for each, and behind it lists of numbers. And each piece of a stroke as seen from the eye.
layout(std430, binding = 14) readonly buffer Index { uint strokes[]; };
struct Piece { vec4 to_eye, axis, more; ivec4 how; };
layout(std430, binding = 15) readonly buffer Pieces { Piece pieces[]; };
// The memory for nodes: blocks with a head and 1 to 64 nodes, in 17 sizes of 4 places and more. For each size a stack of free blocks: how many, then their numbers. Then a list of all blocks.
layout(std430, binding = 16) ROOMS_W buffer Rooms { int rooms[]; };
#define SIZES 18
#define STACK 2048
#define ALL_BLOCKS (SIZES + SIZES * STACK)
layout(std430, binding = 17) LAMPS_W buffer Lamps { uvec4 lamps[]; };                // light that lies on the stone (light.glsl)
layout(std430, binding = 18) GLOW_W buffer Glow { uint glow[]; };                    // for each pixel of the two pictures: the light that comes from other stone

// right, up, ahead: the last word of `ahead` is the size of a pixel. move: takes a point of the picture before (x, y, 1, 1 / z) to this one. scale.x: what to add to its
// distance as a logarithm, because the unit changed. back: takes a pixel of this picture to the picture before, for things that are endlessly far away.
struct Camera { vec4 scale, right, up, ahead, move[3], back[3]; };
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
uint redo_at(int which, uint k) { return AT_REDO + (uint(which) * REDO_MOST + k) * 4u; }

// A node (23 bits), a window and a size of 2^shift there in one word. The top bit is never set.
// 0.1.0 had it in the top 4 bits. On the Adreno 810 the tree then ended at its second node and the picture stayed gray. 0.1.1 tried it again on the phone:
// the size in the top bits alone gave 2 nodes instead of 7. So no packed word here uses the top bit.
uint pack_node(uint node, int window, int shift) { return node << 8 | uint(window) << 4 | uint(shift) >> 1; }
uint node_of(uint w) { return w >> 8; }
int window_of(uint w) { return int(w >> 4 & 15u); }
int shift_of(uint w) { return int(w & 15u) * 2; }

// Distances are kept as logarithms to the base 2 of units of window 0. The window in which such a distance is a number that a ray can count with:
int window_for(float far_log) { return clamp(int(ceil((far_log - 29.0) / 16.0)), 0, 15); }
float in_window(float far_log, int w) { return exp2(clamp(far_log - 16.0 * float(w), -100.0, 100.0)); }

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
#define LENT (1u << 25)         // its light comes from a new pixel beside it: ask the sun when there is time
#define LIT (1u << 26)          // the sun reaches it
#define UNLIT (1u << 27)        // nobody asked the sun yet
#define POOR (1u << 28)         // only nearly right: a filled crack, or detail that was still missing. To be looked at again soon
#define GUESS (1u << 29)        // no ray was here yet: copied from beside it, so that the picture is never empty
#define EMPTY (1u << 30)        // sees the sky
#define G_SUN (1u << 16)        // in `glow`: this pixel sees the sun itself. Below that: the light from other stone (light.glsl)
#define G_COARSE (1u << 17)     // its stone is still so coarse that one sees the blocks: these pixels come first
#define G_KNOWN (1u << 12)      // and this light is really known
#define STARS_ONLY 355u         // the light of the stars alone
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

// Where the point of a pixel is: how deep (17 bits: a logarithm, in steps of 0.017 % for the near ones and 0.55 % for those that are 2^24 units away and more) and where
// inside the pixel (7 bits each). So a point does not drift when it is carried from picture to picture, and does not stick to the screen when the eye moves slowly.
uint pack_where(float deep_log, vec2 inside) {
    uvec2 q = uvec2(clamp(inside, 0.0, 0.999) * 128.0);
    float l = max(deep_log, 0.0);
    return uint(min(l < 24.0 ? l * 4096.0 : 98304.0 + (l - 24.0) * 127.0, 131071.0)) << 14 | q.y << 7 | q.x;
}
float deep_of(uint w) { float q = float(w >> 14) + 0.5; return q < 98304.0 ? q / 4096.0 : 24.0 + (q - 98304.0) / 127.0; }       // the logarithm
vec2 inside_of(uint w) { return (vec2(w & 127u, w >> 7 & 127u) + 0.5) / 128.0; }

// The words in `blocks` for the new way: the nearest wins. 15 bits: how deep, as a logarithm. 8 + 8 bits: which old pixel, counted from the one that would be here anyway.
#define NOBODY 0x7fffffffu
uint pack_near(float deep_log) { return uint(clamp(deep_log < 24.0 ? deep_log * 1024.0 : 24576.0 + (deep_log - 24.0) * 31.0, 0.0, 32766.0)); }
float near_of(uint w) { float q = float(w >> 16); return q < 24576.0 ? q / 1024.0 : 24.0 + (q - 24576.0) / 31.0; }
ivec2 usual(ivec2 pixel) { return pixel * ivec2(pc.was_width, pc.was_height) / ivec2(pc.width, pc.height) + ivec2(pc.shift_x, pc.shift_y); }
// xy: the pixel now, z: how deep now, as a logarithm; below 0: behind the eye.
vec3 carry(Camera c, ivec2 old, uint where) {
    float l = deep_of(where);
    vec4 p = vec4(vec2(old) + inside_of(where), 1.0, exp2(-min(l, 100.0)));
    float z = dot(c.move[2], p);
    return z > 0.0 ? vec3(dot(c.move[0], p) / z, dot(c.move[1], p) / z, l + log2(z) + c.scale.x) : vec3(-1.0);
}
uint mixed(uvec3 v) {
    uint h = v.x * 0x8da6b343u ^ v.y * 0xd8163841u ^ v.z * 0xcb1ab31fu;
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 13;
    return h;
}
