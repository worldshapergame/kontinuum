// Shared by every shader: the buffers, the camera, and where a pixel lies in memory.
// One set of bindings for everything, so the C layer binds once and never again.
// A shader that writes into a buffer says so before it includes this file: #define FAR_W and so on. All others are only read.

// The world is one tree of cubes: a node splits its cube into 4 x 4 x 4 cells, over and over, from the whole cosmos down to 2^-895 m. Such numbers do not fit into a graphics
// chip. So it works in bands: band b counts in steps of 2^(16 b) of the smallest size, in a window of 32 bits around the eye. What is near is looked at in a low band, what is far
// away in a high one, and a ray changes to the next band on its way out. native/deep.cpp says for every picture where the eye is in each window (docs/01-WORLD.md).
// x, y: which of the 64 cells hold something. z: state, or where its children begin. w: its direction and shade.
#define NEW 0u          // nobody has worked it out yet
#define ASKED 1u        // on the list of things to make
#define LAST 2u         // worked out, and its cells were as small as a pixel: it has no children
#define SPLIT 3u        // was LAST, but the eye came nearer: on the list to get children
#define FIRST_CHILD 16u // z from here on: number of its first child
#define STILL_NODES 1024u   // nodes that never move: from the cube of the cosmos down to the cube of the moon
#define RING_FROM 4096u     // from here on nodes come and go, round and round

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
#ifndef OWNER_W
#define OWNER_W readonly
#endif
#ifndef TOPS_W
#define TOPS_W readonly
#endif

layout(std430, binding = 0) NODES_W buffer Nodes { uvec4 nodes[]; };
layout(std430, binding = 1) SEEN_W buffer Seen { uvec2 seen[]; };                    // two pictures: x: pack_where, y: look and marks (below)

layout(std430, binding = 2) CONTROL_W buffer Control {
    uint nodes_used, asked, nodes_full, asked_lost;                             // asked: urgent wishes, in the first part of `wish`
    uint make_x, make_y, make_z, make_count;                                    // groups for make.comp
    uint ray_x, ray_y, ray_z, rays;                                             // groups for ray.comp, and entries in the first half of `list`
    uint sun_x, sun_y, sun_z, suns;                                             // the same for sun.comp, second half
    uint made, holes, poor, cracks;                                             // made: nodes so far. The others: pixels of this picture
    uint spare, checks, missing, load;                                          // missing: rays that met missing detail. load: work given to ray.comp
    uint head, tail;                                                            // the ring of nodes: new ones go to the head, the oldest are at the tail. Both only grow; plan.comp takes away whole rounds
    uint sweep_x, sweep_y, sweep_z, sweep_from, sweep_many, life;               // for sweep.comp: groups of threads, the first group of 4 nodes, how many of them, and how old something may be
    uint moved, bounces, spares[6];                                             // bounces: rays for bounced light in this picture
    uint thick_x, thick_y, thick_z, thicks;                                     // for thick.comp: tiles of 8 x 8 pixels with many holes
    uint lent, late, make_first, make_most;                                     // lent: pixels with the light of a neighbour. late: wishes that can wait, in the second part
    uint fill_x, fill_y, fill_z, fills;                                         // groups for fill.comp, and entries at the end of the first list, backwards
    uint scouts, scouts_missing;                                                // rays that looked ahead (scout.comp), and how many of them met missing detail
} control;
layout(std430, binding = 3) WISH_W buffer Wishes { uvec4 wish[]; };                  // xyz: a place inside the cell, w: pack_node
#define WISH_PART min(uint(wish.length()) / 2u, uint(pc.wishes))                      // so many fit into each part
layout(std430, binding = 4) FAR_W buffer Far { float far[]; };                      // the old ways: how far each pixel sees; SKY for nothing
layout(std430, binding = 5) LOOK_W buffer Look { uint look[]; };                     // the old ways: direction and shade of what it sees
layout(std430, binding = 6) BLOCKS_W buffer Blocks { uint blocks[]; };                 // for each pixel: which old one lands here. Old ways: where a ray may start
layout(std430, binding = 8) readonly buffer Large { uvec4 large[]; };                // 32 MB of nothing, for speed.comp
layout(std430, binding = 9) LIST_W buffer List { uint list[]; };                      // four lists: AT_* below
#define AT_SUN uint(pc.most)                    // first: pixels that need a ray. Here: pixels that need a light ray
#define AT_THICK uint(pc.most * 3)              // tiles that need a thick ray. A light ray has two words before it: the pixel with the band, and where in that band it begins
#define AT_START uint(pc.most * 3 + pc.most / 64)   // for each tile: how far the thick ray found nothing
#define AT_FROM uint(pc.most * 3 + pc.most / 32)    // for each tile, two words: where in the picture before it was (+ 1024, x and y), and how deep it is now
layout(std430, binding = 10) TOLD_W buffer Told { uint told[]; };                    // numbers for the processor
#define FILLS_AT 640u           // here: how many pixels fill.comp got, in the last eight pictures

// What native/deep.cpp writes, see native/deep.h. In rows of 16 bytes.
layout(std430, binding = 7) readonly buffer Deep { uvec4 deep[]; };
#define UNIT_BIT 884                                                            // the unit of Stage 0, 2^-11 m
#define LONGEST_BIT 911                                                         // the longest wave: 64 km
#define BANDS 64
#define STILL_BAND 56                                                           // from here up the nodes around the eye never change
#define DEEP_SLOT (20480 / 16 + pc.now * (22016 / 16))
#define EYE_IN(b) deep[DEEP_SLOT + (b) * 4]                                     // xyz: the eye in the window of band b, w: radius of the moon
#define LIFT_IN(b) deep[DEEP_SLOT + (b) * 4 + 1]                                // xyz: (place >> 16) + this = the place in the next band, w: how high the eye is above the untouched land
#define OVER_LOW(b) deep[DEEP_SLOT + (b) * 4 + 2]                               // xyz: place + this = the true place, low half; w: 1 / distance to the middle of the moon
#define OVER_HIGH(b) deep[DEEP_SLOT + (b) * 4 + 3]                              // high half; w: how many strokes of the hand matter here
#define WAVES_IN(bit) uintBitsToFloat(deep[DEEP_SLOT + 256 + (bit)])            // of all waves that are longer than this one: xyz their slope at the eye. w: height of this one and all shorter ones there / 2^bit
float size_of_wave(int bit) { return uintBitsToFloat(deep[bit >> 2][bit & 3]); }        // height / length

// The nodes around the eye, in each band (tops.comp): 96 words. 0 to 63: the 64 cubes of 2^30 units that fill the window: their nodes, 0 where nobody knows yet.
// 64 to 79: the nodes that hold the eye, [64 + k] has cells of 2^2k units; 80, 81: which of the 64 cubes hold something; 82: down to 2^this the eye has nodes; 83: a look for the whole; 84: how much of the sun is free from here on, 0 to 1; 85: how much light comes from beyond
// Behind them, for a stroke of the hand: 4 words for each step of edit.comp and remake: how many nodes, 1, 1, and where in `wish` they begin.
#define EDIT_AT 6144
#define CHANGED uintBitsToFloat(deep[DEEP_SLOT + 1360])                         // the cube that holds what the hand has changed: from the eye to its middle, and half its side
layout(std430, binding = 15) TOPS_W buffer Tops { uint tops[]; };

// For each 4 nodes that lie side by side: whose children they are (23 bits), and when a ray was here last (8 bits, in steps of 8 pictures). Behind that: where sweep.comp moves them.
layout(std430, binding = 16) OWNER_W buffer Owner { uint owner[]; };
#define OWNED_BY(w) ((w) & 0x7fffffu)
#define STAMP uint(pc.turn >> 3 & 255)
#define RING_SIZE (uint(nodes.length()) - RING_FROM)
#define AGE(w) (STAMP - ((w) >> 23) & 255u)

// right, up, ahead: the last word of `ahead` is the size of a pixel, that of `right` the unit of this picture (below) in units of its first band.
// move: takes a point of the picture before (x z, y z, z, 1) to this one. back: takes a pixel of this picture to the picture before, for things that are endlessly far away.
// info: the first band, the last one, strokes, the first stroke. ball: from the middle of the moon to the eye, in radii; w: no stone is farther from the middle than this.
// star: from the eye to the sun; w: how large it looks (its radius / its distance).
// up.w: the hand has worked here a moment ago, in a ball with this radius around (back[0].w, back[1].w, back[2].w). 0: nowhere.
// more: from the eye of the picture before to this one, w: how much larger its units were. edit: a ball around what the hand has just changed, from the eye. w: its radius, 0: nothing.
// The unit of a picture is chosen so that the nearest stone is 2^12 to 2^13 units away, however small everything is.
struct Camera { vec4 right, up, ahead, move[3], back[3]; ivec4 info; vec4 ball, star, more, edit; };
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

// Which child of a node belongs to cell (word, bit)?
uint child(uvec4 n, bool high, uint bit) {
    uint below = (1u << bit) - 1u;
    return n.z + (high ? uint(bitCount(n.x) + bitCount(n.y & below)) : uint(bitCount(n.x & below)));
}

#define SKY 1e30
#define FARTHEST 7e28           // and stone that is farther away than this counts as so far
#define BAND_END 268435456.0    // 2^28: here a ray goes on in the next band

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
#define LENT (1u << 25)         // its light comes from a new pixel beside it: ask the sun when there is time
#define LIT (1u << 26)          // the sun reaches it
#define UNLIT (1u << 27)        // nobody asked the sun yet
#define POOR (1u << 28)         // only nearly right: a filled crack, or detail that was still missing. To be looked at again soon
#define GUESS (1u << 29)        // no ray was here yet: copied from beside it, so that the picture is never empty
#define EMPTY (1u << 30)        // sees the sky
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

// Where the point of a pixel is: how deep (17 bits, in steps of 0.034 %, and of 2 % from 2^48 units on) and where inside the pixel (7 bits each). So a point does not drift when
// it is carried from picture to picture, and does not stick to the screen when the eye moves slowly.
uint deep_code(float z) {
    float l = log2(max(z, 1.0));
    return uint(l < 48.0 ? l * 2048.0 : min(98304.0 + (l - 48.0) * 32.0, 131067.0));
}
uint pack_where(float z, vec2 inside) {
    uvec2 q = uvec2(clamp(inside, 0.0, 0.999) * 128.0);
    return deep_code(z) << 14 | q.y << 7 | q.x;
}
float deep_from(float code) { return exp2(code < 98304.0 ? code / 2048.0 : min((code - 98304.0) / 32.0, 48.0) + 48.0); }
float deep_of(uint w) { return deep_from(float(w >> 14) + 0.5); }
vec2 inside_of(uint w) { return (vec2(w & 127u, w >> 7 & 127u) + 0.5) / 128.0; }

// The words in `blocks` for the new way: the nearest wins. 15 bits: how deep, a fourth of deep_code. 8 + 8 bits: which old pixel, counted from the one that would be here anyway.
#define NOBODY 0x7fffffffu
ivec2 usual(ivec2 pixel) { return pixel * ivec2(pc.was_width, pc.was_height) / ivec2(pc.width, pc.height) + ivec2(pc.shift_x, pc.shift_y); }
vec3 carry(Camera c, ivec2 old, uint where) {                                   // xy / z: the pixel now, z: how deep now
    float z = deep_of(where);
    vec4 p = vec4((vec2(old) + inside_of(where)) * z, z, 1.0);
    return vec3(dot(c.move[0], p), dot(c.move[1], p), dot(c.move[2], p));
}
uint mixed(uvec3 v) {
    uint h = v.x * 0x8da6b343u ^ v.y * 0xd8163841u ^ v.z * 0xcb1ab31fu;
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 13;
    return h;
}
