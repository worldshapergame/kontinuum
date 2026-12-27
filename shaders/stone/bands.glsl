// Stage 1: the endless stone. Shared by every shader in this folder: the buffers, the camera, the bands of sizes, and where a pixel lies in memory.
// The shaders of Stage 0 beside this folder stay as they were measured on the phone. These here grew out of them.

// The world on the way of a ray is cut into bands: the first one holds everything up to 2^20 of its units from the eye, each next one goes 256 times as far with units 256 times
// as large. Each band has its own window of 2^24 units around the eye, and in it its own tree. A node splits a cube into 4 x 4 x 4 cells, at most 12 times over. So a number
// here never needs more than 24 digits, a galaxy is as near as a stone, and there is no last size in either direction. native/deep.cpp moves the windows.
// nodes: x, y: which of the 64 cells hold something. z: state, or where its children begin. w: its direction and what it is.
#define NEW 0u          // nobody has worked it out yet
#define ASKED 1u        // on the list of things to make
#define LAST 2u         // worked out, and its cells were as small as a pixel: it has no children
#define SPLIT 3u        // was LAST, but the eye came nearer: on the list to get children
#define ROOTS 128u      // the memory begins with the roots of all bands. So a child has at least this number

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
#ifndef PROBES_W
#define PROBES_W readonly
#endif
#ifndef GLOW_W
#define GLOW_W readonly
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
    uint nodes_used[2], nodes_full, asked_lost;                                 // nodes_used: of each of the two memories (collect.comp)
    uint make_x, make_y, make_z, make_count;                                    // groups for make.comp
    uint ray_x, ray_y, ray_z, rays;                                             // groups for ray.comp, and entries in the first list
    uint sun_x, sun_y, sun_z, suns;                                             // the same for sun.comp
    uint made, holes, poor, cracks;                                             // made: nodes so far. The others: pixels of this picture
    uint asked, late, make_first, make_most;                                    // asked: urgent wishes, in the first part of `wish`. late: wishes that can wait, in the second part
    uint fill_x, fill_y, fill_z, fills;                                         // groups for fill.comp, and entries at the end of the first list, backwards
    uint thick_x, thick_y, thick_z, thicks;                                     // for thick.comp: tiles of 8 x 8 pixels with many holes
    uint missing, load, checks, lent;                                           // missing: rays that met missing detail. load: work given to ray.comp. lent: pixels with the light of a neighbour
    uint scouts, scouts_missing, renewed, renewed_missing;                      // rays that looked ahead (scout.comp), and how many of them met missing detail. renewed: nodes that collect.comp moved
    uint queue, queue_done, queue_end, edited;                                  // nodes that have to be made in this picture, level by level: in the third part of `wish`
    float bright, sun_open, steady, spare_a;                                    // bright: how bright the picture is shown. sun_open: how much of the sun the eye sees
    uint bright_sum, bright_count, bounced, bounced_missing;
    uint collect_x, collect_y, collect_z, collect_from, collect_till, collect_end;   // for collect.comp: groups, and the nodes that wait in the last part of `wish`: number `from` ... `till` in this picture, up to `end` in all
    uint sun_free_from, spare[1];                                               // no stone stands in front of the sun in this band and all larger ones, seen from the eye
} control;
layout(std430, binding = 3) WISH_W buffer Wishes { uvec4 wish[]; };                  // pack_wish
#define WISH_PART min(uint(wish.length()) >> 2, uint(pc.wishes))                      // so many fit into each of the first two parts
#define QUEUE_AT (uint(wish.length()) >> 1)                                           // the third part, as large as each of them
#define QUEUE_PART (uint(wish.length()) >> 2)
#define COLLECT_AT (QUEUE_AT + QUEUE_PART)                                             // the fourth part, a ring
layout(std430, binding = 4) PROBES_W buffer Probes { uvec4 probes[]; };              // the light from all sides, for each tile of 8 x 8 pixels. Two pictures
layout(std430, binding = 5) GLOW_W buffer Glow { uint glow[]; };                     // for each node: how much light comes from it (light.glsl)
#ifdef OTHER_W
layout(std430, binding = 14) OTHER_W buffer Other { uvec4 other_nodes[]; };          // the second memory for the tree, and its glow
layout(std430, binding = 15) OTHER_W buffer OtherGlow { uint other_glow[]; };
#endif
layout(std430, binding = 6) BLOCKS_W buffer Blocks { uint blocks[]; };                 // for each pixel: which old one lands here
struct Band {                                                                         // the same words as in native/deep.h
    ivec4 eye; vec4 part; uvec4 low, high; vec4 up; ivec4 work; uvec4 hand; vec4 ball, lean[8]; float size[32], left[32];
};
layout(std430, binding = 7) readonly buffer Bands { Band bands[]; };                  // four parts, for pictures that are still on their way
layout(std430, binding = 8) readonly buffer Pieces { vec4 pieces[]; };                // three for each piece of a stroke
layout(std430, binding = 9) LIST_W buffer List { uint list[]; };                      // four lists: AT_* below
#define AT_SUN uint(pc.most)                    // first: pixels that need a ray. Here: pixels that need a light ray
#define AT_THICK uint(pc.most * 2)              // tiles that need a thick ray
#define AT_START uint(pc.most * 2 + pc.most / 64)   // for each tile: how far the thick ray found nothing
layout(std430, binding = 10) TOLD_W buffer Told { uint told[]; };                    // numbers for the processor

// right, up, ahead: the last word of `ahead` is the size of a pixel, that of `right` the width of the sun. move: takes a point of the picture before (x, y, 1, 1 / z) to this one, everything
// divided by its old depth. back: takes a pixel of this picture to the picture before, for things that are endlessly far away. sun: where it is, and how large it looks.
struct Camera { vec4 sun, right, up, ahead, move[3], back[3]; };
layout(std140, binding = 13) uniform Cameras { Camera cameras[64]; };

layout(push_constant) uniform Push {
    int now, before;            // which camera. The last two bits also say which part of `bands`
    int width, height;          // of the picture, multiples of 8
    int at_now, at_before;      // where the two pictures begin
    int turn;                   // counts pictures
    int flags;
    int tree;                   // the slot of the first band, how many bands (<< 8), 1 << 16: a finer band is ready, too, 1 << 17: which of the two memories is `nodes` now, 1 << 18: the other one is being filled
    int drift;                  // how many doublings the unit of the first band is smaller than in the picture before
    float reach;                // how far the eye may move while this tree is used, in units of the first band
    int bounces;                // how many of 65536 tiles look for light in this picture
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
#define BAND_END 1048576.0      // a ray stays in its band for so many units
#define BAND_COUNT (pc.tree >> 8 & 255)
#define SUN cameras[pc.now].sun.xyz
int number_of(int slot) { return (slot - pc.tree + 1 & 127) - 1; }                     // back again
int slot_of(int i) { return (pc.tree + i) & 127; }                                    // i: 0 is the first band, 1 the next larger one, -1 one that is only made ready
int band_at(int i) { return ((pc.now & 3) << 7) + slot_of(i); }
uint root_of(int i) { return uint(slot_of(i)); }
#define MEMORY uint(pc.tree >> 17 & 1)
#define BASE_GROUND 0u
#define BASE_EMPTY 1u
#define BASE_SOLID 2u
bool nothing_in(int b) { return bands[b].high.w == BASE_EMPTY && bands[b].hand.y == 0u; }

// A place in a band, the number of the band and the size of the node there (2^size units). No packed word uses the top bit: on the Adreno 810 that went wrong twice (0.1.0).
uvec4 pack_wish(ivec3 p, int slot, int size, uint node, uint how) { return uvec4(uint(p.x) | uint(slot) << 24, uint(p.y) | uint(size >> 1) << 24, uint(p.z) | how << 24, node); }
#define AGAIN 1u                // this node exists, and strokes have changed: keep the children that they did not touch
#define MOVED 2u                // a root whose window moved: keep the children that are still in it
#define NOW 4u                  // its children, too, in the same picture

int place_in(ivec2 p, int width) {            // 8 x 8 pixels lie together
    ivec2 t = p >> 3;
    return (t.y * (width >> 3) + t.x) * 64 + (p.y & 7) * 8 + (p.x & 7);
}
int place(ivec2 p) { return place_in(p, pc.width); }
vec3 along(Camera c, vec2 pixel) {            // one unit deep
    vec2 s = (pixel - vec2(pc.width, pc.height) * 0.5) * c.ahead.w;
    return c.ahead.xyz + c.right.xyz * s.x - c.up.xyz * s.y;
}

// Direction (octahedral, 11 bits each) and shade (3 bits) of what a pixel sees, with marks above them.
#define LENT (1u << 25)         // its light comes from a new pixel beside it: ask the sun when there is time
#define LIT (1u << 26)          // the sun reaches it
#define UNLIT (1u << 27)        // nobody asked the sun yet
#define POOR (1u << 28)         // only nearly right: a filled crack, or detail that was still missing. To be looked at again soon
#define GUESS (1u << 29)        // no ray was here yet: copied from beside it, so that the picture is never empty
#define EMPTY (1u << 30)        // sees the sky
#define HOT (EMPTY | LIT)       // sees the sun
bool is_sky(uint l) { return (l & EMPTY) != 0u; }
// The same for a node, with other marks.
#define BY_HAND (1u << 25)      // strokes come near this node
#define HOT_NODE (1u << 26)     // the sun does
#define WAITS (1u << 27)        // in the memory that is being filled: z still says where its children are in the other one (collect.comp)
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

// Where the point of a pixel is: how deep, as the number of doublings of a unit of the first band (up to 256, in steps of 1/2048: 0.034 %), and where inside the pixel (6 bits each).
// So one word holds everything from a grain to a galaxy, a point does not drift when it is carried from picture to picture, and does not stick to the screen when the eye moves slowly.
uint pack_where(float doublings, vec2 inside) {
    uvec2 q = uvec2(clamp(inside, 0.0, 0.999) * 64.0);
    return uint(clamp(doublings * 2048.0, 0.0, 524287.0)) << 12 | q.y << 6 | q.x;
}
float doublings_of(uint w) { return (float(w >> 12) + 0.5) / 2048.0; }
vec2 inside_of(uint w) { return (vec2(w & 63u, w >> 6 & 63u) + 0.5) / 64.0; }
int band_of(float doublings) { return doublings < 20.0 ? 0 : min(int(doublings - 12.0) >> 3, BAND_COUNT - 1); }      // in which band something so far away is met
float in_band(float doublings, int i) { return exp2(min(doublings - float(8 * i), 40.0)); }
float to_doublings(float t, int i) { return log2(max(t, 1e-9)) + float(8 * i); }

// The words in `blocks`: the nearest wins. 15 bits: how deep, 128 steps for each doubling. 8 + 8 bits: which old pixel, counted from the one that would be here anyway.
#define NOBODY 0x7fffffffu
ivec2 usual(ivec2 pixel) { return pixel * ivec2(pc.was_width, pc.was_height) / ivec2(pc.width, pc.height) + ivec2(pc.shift_x, pc.shift_y); }
vec3 carry(ivec2 old, uint where, out float doublings) {                        // xy / z: the pixel now, z: how much deeper it is than it was
    float d = doublings_of(where) + float(pc.drift);
    vec4 p = vec4(vec2(old) + inside_of(where), 1.0, exp2(-d));
    vec3 q = vec3(dot(cameras[pc.now].move[0], p), dot(cameras[pc.now].move[1], p), dot(cameras[pc.now].move[2], p));
    doublings = d + log2(max(q.z, 1e-20));
    return q;
}
uint mixed(uvec3 v) {
    uint h = v.x * 0x8da6b343u ^ v.y * 0xd8163841u ^ v.z * 0xcb1ab31fu;
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 13;
    return h;
}
float some(uint h) { return float(h & 0xffffu) / 65536.0; }
