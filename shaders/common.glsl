// Shared by every shader: the buffers, the camera, the windows of the zoom, and where a pixel lies in memory.
// One set of bindings for everything, so the C layer binds once and never again.
// A shader that writes into a buffer says so before it includes this file: #define FAR_W and so on. All others are only read.

// One unit of the world is 2^-11 m (about half a millimetre). The world is one tree: a node is a cube, split into 4 x 4 x 4 cells, and so on without an end.
// A picture sees it through windows (native/deep.h): each is a cube of 2^32 of its own units around the eye, and the unit of the next one is 2^16 times larger.
// x, y: which of the 64 cells hold something. z: state, or where its children begin. w: 0, or EDITED and which strokes of the hand matter in it.
#define NEW 0u          // nobody has worked it out yet
#define ASKED 1u        // on the list of things to make
#define LAST 2u         // worked out, and its cells were as small as a pixel: it has no children
#define SPLIT 3u        // was LAST, but the eye came nearer: on the list to get children
#define FIRST_CHILD 16u // z from here on: number of its first child

#define EDITED (1u << 30)
#define ALL 0x3fffffffu // w & ALL == ALL: all strokes. Else a place in `lists`: how many, then their numbers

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
#ifndef TOPS_W
#define TOPS_W readonly
#endif
#ifndef LISTS_W
#define LISTS_W readonly
#endif
#ifndef GLOW_W
#define GLOW_W readonly
#endif

layout(std430, binding = 0) NODES_W buffer Nodes { uvec4 nodes[]; };
layout(std430, binding = 1) SEEN_W buffer Seen { uvec2 seen[]; };                    // two pictures: x: pack_where, y: look and marks (below)

layout(std430, binding = 2) CONTROL_W buffer Control {
    uint nodes_used, asked, nodes_full, asked_lost;                             // asked: urgent wishes, in the first part of `wish`
    uint make_x, make_y, make_z, make_count;                                    // groups for make.comp
    uint ray_x, ray_y, ray_z, rays;                                             // groups for ray.comp, and entries in the first half of `list`
    uint sun_x, sun_y, sun_z, suns;                                             // the same for sun.comp, second half
    uint made, holes, poor, cracks;                                             // made: nodes so far. The others: pixels of this picture
    uint made_now, checks, missing, load;                                       // missing: rays that met missing detail. load: work given to ray.comp. made_now: nodes that chain.comp had to make
    uint used[2], lists_used[2];                                                // of the memory of each of the two trees: nodes, and words in `lists`
    uint edit_x, edit_y, edit_z, edits;                                         // groups for ray_edits, and entries in its list
    uint recut, stale, grown, glow_rays;                                        // recut: nodes that cut.comp made anew. stale: pixels that see a change. grown: rays of grow.comp that met missing detail. glow_rays: rays of bounce.comp
    uint glow_x, glow_y, glow_z, glows;                                         // for bounce.comp: tiles that look for bounced light
    uint thick_x, thick_y, thick_z, thicks;                                     // for thick.comp: tiles of 8 x 8 pixels with many holes
    uint lent, late, make_first, make_most;                                     // lent: pixels with the light of a neighbour. late: wishes that can wait, in the second part
    uint fill_x, fill_y, fill_z, fills;                                         // groups for fill.comp, and entries at the end of the first list, backwards
    uint scouts, scouts_missing;                                                // rays that looked ahead (scout.comp), and how many of them met missing detail
    uint bright_sum, bright_count;                                              // how bright the picture is: one pixel of each tile, added up, and how many
    uint young;                                                                 // tiles that know next to nothing about their bounced light
} control;
layout(std430, binding = 3) WISH_W buffer Wishes { uvec4 wish[]; };                  // pack_wish
#define WISH_PART min(uint(wish.length()) / 2u, uint(pc.wishes))                      // so many fit into each part
layout(std430, binding = 4) FAR_W buffer Far { float far[]; };                      // the old ways: how far each pixel sees; SKY for nothing
layout(std430, binding = 5) LOOK_W buffer Look { uint look[]; };                     // the old ways: direction and shade of what it sees
layout(std430, binding = 6) BLOCKS_W buffer Blocks { uint blocks[]; };                 // for each pixel: which old one lands here. Old ways: where a ray may start
layout(std430, binding = 8) readonly buffer Large { uvec4 large[]; };                // 32 MB of nothing, for speed.comp
layout(std430, binding = 9) LIST_W buffer List { uint list[]; };                      // four lists: AT_* below
#define AT_SUN uint(pc.most)                    // first: pixels that need a ray. Here: pixels that need a light ray
#define AT_THICK uint(pc.most * 2)              // tiles that need a thick ray
#define AT_START uint(pc.most * 2 + pc.most / 64)   // for each tile: how far the thick ray found nothing, log2
#define AT_EDITS uint(pc.most * 2 + pc.most / 32)   // pixels that see a place where the hand was
layout(std430, binding = 10) TOLD_W buffer Told { uint told[]; };                    // numbers for the processor

// What the processor worked out for this picture: the same words as in native/deep.h, which explains them.
struct Window { uvec3 eye; int e; uvec3 lo; uint chain; uvec3 hi; float smaller; vec4 planet; };
struct Sheet { vec4 n, u; float along, far, size, v; vec3 slope; int kind; ivec4 e; };
struct Root { int up, node, from, anew, save, to, link, link_node; };
struct Scene {
    int e0, windows, far_top, strokes, cuts, top_cell, top_level, sheets;
    vec4 sun_to, sun;
    float sun_far, planet_wide, sun_block, solid;
    uvec3 cut_lo; int cut_window; uvec3 cut_hi; int cut_levels;
    Root root[2];
    Sheet cut[8];
    Window window[40];
    vec4 far[1280];
    float waves[640];
};
layout(std430, binding = 14) readonly buffer Scenes { Scene scenes[]; };
layout(std430, binding = 15) readonly buffer Sheets { Sheet sheets[]; };
#define HERE scenes[pc.now]
#define WINDOW(w) scenes[pc.now].window[w]
#define STEP 16                 // from one window to the next
#define RAY_WINDOWS 34          // a ray goes on to 2^558 units at most: more does not fit into `seen`
#define SMALLER (1.0 / 65536.0)

// How the tree looks from the eye (chain.comp). For each window: the nodes of its 64 cells of 2^30 units, and the nodes around the eye: PATH(w, k) has cells of 2^2k units.
// There are two trees, and `nodes` is one of them. While one is used and its memory gets full, the other one grows. pc.tree says which one this is.
layout(std430, binding = 16) TOPS_W buffer Tops { uint tops[]; };
#define AT_TREE uint(pc.tree) * 10368u
#define TOP(w, cell) tops[AT_TREE + uint(w) * 64u + (cell)]
#define PATH(w, k) tops[AT_TREE + 8192u + uint(w) * 16u + uint(k)]
#define LOW(w) tops[AT_TREE + 10240u + uint(w)]
#define CUT_GROUPS(level) (20736u + uint(level) * 4u)      // for cut.comp: how many nodes each level has to make anew, as the groups to start
#define ROOT HERE.root[pc.tree]
// The first 320 nodes of each tree: one for each window (its 64 cells), then from 128 on all stone in one node, and the ones that are larger. From 192 on twice 64 cells: where the tree begins deep in the zoom
layout(std430, binding = 17) LISTS_W buffer Lists { uint lists[]; };

// Light that comes from other stone: for each tile of 8 x 8 pixels of three pictures two entries. Then the list for bounce.comp.
// light: how much comes from above the ground there, in the middle of all directions, and (yzw) where it comes from. known: how many rays that is made of, 0: nothing. deep: log2, as in pack_where
struct Glow { vec4 light; float known, deep, more, last; };
layout(std430, binding = 18) GLOW_W buffer Glows { Glow glow[]; };
#define TILES (pc.most / 64)
#define GLOW(at, tile) glow[(at) / 64 + int(tile)]
#define AT_GLOWS (TILES * 3)

// right, up, ahead: the last word of `ahead` is the size of a pixel. gone: how far the eye moved since the picture before, w: log2 of how much larger a unit was then.
// move: takes a point of the picture before (x z, y z, z, 1) to this one. back: takes a pixel of this picture to the picture before, for things that are endlessly far away.
struct Camera { vec4 gone, right, up, ahead, move[3], back[3]; };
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
    int tree, level;            // which of the two trees. level: of cut.comp
} pc;

#define SKY 1e30

// A node and its size (2^size) in one word. The size lies in the low 4 bits, so the top bit is never set.
// 0.1.0 had it in the top 4 bits. On the Adreno 810 the tree then ended at its second node and the picture stayed gray. 0.1.1 tried it again on the phone:
// the size in the top bits alone gave 2 nodes instead of 7. So no packed word here uses the top bit.
uint pack_node(uint node, int size) { return node << 4 | uint(size) >> 1; }
uint node_of(uint w) { return w >> 4 & 0x7fffffu; }
int size_of(uint w) { return int(w & 15u) * 2; }
// The same with a place inside it. Its window lies in the lowest bits, because a node is never smaller than 4 units, and its last bit beside the node.
uvec4 pack_wish(uvec3 p, int w, uint node, int size) { return uvec4(p & ~3u | uvec3(w, w >> 2, w >> 4) & 3u, pack_node(node, size) | uint(w >> 6) << 27); }
int window_of(uvec4 q) { return int((q.x & 3u) | (q.y & 3u) << 2 | (q.z & 3u) << 4 | q.w >> 27 << 6); }

// Distances reach from 1 unit to 2^500 units: too much for a number of the chip. So they are kept as their logarithm (base 2, in units of window 0), or as a number in a window.
int split(float l, out float t) {             // the window where something so far away is best seen, and how far that is there
    int w = clamp(int((l - 12.0) / 16.0), 0, min(HERE.windows, RAY_WINDOWS) - 1);
    t = exp2(l - float(STEP * w));
    return w;
}

// From one end of the line of a stroke that is new in this picture to a place, both seen from the eye, in units of window 0.
vec3 from_line(Sheet h, vec3 o) { return o + h.n.xyz * (exp2(min(float(h.e.y), 100.0)) / max(h.u.w, 0.1)) + h.u.xyz * (clamp(h.along, 0.0, h.far) * exp2(h.size)); }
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

// What a pixel sees: direction (octahedral, 10 bits each), how bright the stone itself is (4 bits), and marks above them.
#define WORKED (1u << 24)       // the hand was here: its strokes have to be asked, too
#define LENT (1u << 25)         // its light comes from a new pixel beside it: ask the sun when there is time
#define LIT (1u << 26)          // the sun reaches it
#define UNLIT (1u << 27)        // nobody asked the sun yet
#define POOR (1u << 28)         // only nearly right: a filled crack, or detail that was still missing. To be looked at again soon
#define GUESS (1u << 29)        // no ray was here yet: copied from beside it, so that the picture is never empty
#define STALE (GUESS | POOR)    // both: the hand changed something here. It is shown until a ray was there, which has to begin at the eye
bool only_guess(uint l) { return (l & STALE) == GUESS; }
#define EMPTY (1u << 30)        // sees the sky
uint pack_look(vec3 n, float bright, uint dice) {                               // bright: 0 to 1. dice: rounds up or down, so that no steps are seen
    n /= abs(n.x) + abs(n.y) + abs(n.z);
    vec2 e = n.z >= 0.0 ? n.xy : (1.0 - abs(n.yx)) * vec2(n.x >= 0.0 ? 1.0 : -1.0, n.y >= 0.0 ? 1.0 : -1.0);
    uvec2 q = uvec2(clamp(e * 0.5 + 0.5, 0.0, 1.0) * 1023.0 + 0.5);
    return q.x | q.y << 10 | min(uint(bright * 14.99 + float(dice & 255u) / 256.0), 15u) << 20;
}
vec3 direction(uint l) {
    vec2 e = vec2(l & 1023u, l >> 10 & 1023u) / 1023.0 * 2.0 - 1.0;
    vec3 n = vec3(e, 1.0 - abs(e.x) - abs(e.y));
    float t = max(-n.z, 0.0);
    n.xy += vec2(n.x >= 0.0 ? -t : t, n.y >= 0.0 ? -t : t);
    return normalize(n);
}

// Where the point of a pixel is: how deep (17 bits, the logarithm: steps of 0.017 %, and beyond 2^28 units steps of 2 %) and where inside the pixel (7 bits each). So a point
// does not drift when it is carried from picture to picture, and does not stick to the screen when the eye moves slowly.
uint pack_where(float l, vec2 inside) {
    uvec2 q = uvec2(clamp(inside, 0.0, 0.999) * 128.0);
    return uint(clamp(l < 28.0 ? l * 4096.0 : 114688.0 + (l - 28.0) * 30.0, 0.0, 131071.0)) << 14 | q.y << 7 | q.x;
}
float deep_of(uint w) { float c = float(w >> 14) + 0.5; return c < 114688.0 ? c / 4096.0 : 28.0 + (c - 114688.0) / 30.0; }      // log2
vec2 inside_of(uint w) { return (vec2(w & 127u, w >> 7 & 127u) + 0.5) / 128.0; }

// The words in `blocks` for the new way: the nearest wins. 15 bits: how deep. 8 + 8 bits: which old pixel, counted from the one that would be here anyway.
#define NOBODY 0x7fffffffu
uint pack_near(float l) { return uint(clamp(l < 24.0 ? l * 1024.0 : 24576.0 + (l - 24.0) * 15.0, 0.0, 32766.0)); }
float near_of(uint w) { float c = float(w >> 16); return c < 24576.0 ? c / 1024.0 : 24.0 + (c - 24576.0) / 15.0; }      // log2, never too far
ivec2 usual(ivec2 pixel) { return pixel * ivec2(pc.was_width, pc.was_height) / ivec2(pc.width, pc.height) + ivec2(pc.shift_x, pc.shift_y); }
vec3 carry(Camera c, ivec2 old, uint where) {                                   // xy: the pixel now, z: how deep now, log2. Below 1: it is not in front of the eye
    float l = deep_of(where), some = min(l, 90.0), z = exp2(some);
    vec4 p = vec4((vec2(old) + inside_of(where)) * z, z, 1.0);
    vec3 q = vec3(dot(c.move[0], p), dot(c.move[1], p), dot(c.move[2], p));
    return vec3(q.xy / max(q.z, 1e-9), q.z > 2.0 ? log2(q.z) + l - some : 0.0);
}
uint mixed(uvec3 v) {
    uint h = v.x * 0x8da6b343u ^ v.y * 0xd8163841u ^ v.z * 0xcb1ab31fu;
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 13;
    return h;
}
