// Shared by every shader: the buffers, the camera, the windows around the eye, and where a pixel lies in memory.
// One set of bindings for everything, so the C layer binds once and never again.
// A shader that writes into a buffer says so before it includes this file: #define FAR_W and so on. All others are only read.

// The world is one tree. A node splits its cube into 4 x 4 x 4 cells, and that goes on without an end: there is no smallest cell. No number of the chip can hold a place in it.
// So the chip only knows windows around the eye (native/deep.cpp). Each is a cube of 2^32 steps. The first one has the finest steps, each next one 65,536 times larger ones.
// x, y: which of the 64 cells hold something. z: state, or where its children begin. w: its direction and shade, and from bit 25 on when a ray was here last.
#define NEW 0u          // nobody has worked it out yet
#define ASKED 1u        // on the list of things to make
#define LAST 2u         // worked out, and its cells were as small as a pixel: it has no children
#define SPLIT 3u        // was LAST, but the eye came nearer: on the list to get children
#define FIRST_CHILD 16u // z from here on: number of its first child
#define ROOT 16u        // the node that holds everything, 2^50 units wide
#define CHAIN 64u       // roots.comp: nodes from the largest window down to ROOT
#define WINDOW_ROOT(w) (128u + 65u * uint(w))     // each window has a root of its own: 64 cells of 2^30 steps. Their children are copies, made anew for each picture
#define FREE 4352u      // the first node that can be given away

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
#ifndef HEAP_W
#define HEAP_W readonly
#endif
#ifndef TILES_W
#define TILES_W readonly
#endif

layout(std430, binding = 0) NODES_W buffer Nodes { uvec4 nodes[]; };
layout(std430, binding = 1) SEEN_W buffer Seen { uvec2 seen[]; };                    // two pictures: x: pack_where, y: look and marks (below)

layout(std430, binding = 2) CONTROL_W buffer Control {
    uint nodes_used, asked, nodes_full, asked_lost;                             // asked: urgent wishes, in the first part of `wish`
    uint make_x, make_y, make_z, make_count;                                    // groups for make.comp
    uint ray_x, ray_y, ray_z, rays;                                             // groups for ray.comp, and entries in the first half of `list`
    uint sun_x, sun_y, sun_z, suns;                                             // the same for sun.comp, second half
    uint made, holes, poor, cracks;                                             // made: nodes so far. The others: pixels of this picture
    uint live, checks, missing, load;                                           // live: nodes in use. missing: rays that met missing detail. load: work given to ray.comp
    uint edit_x, edit_y, edit_z, edits;                                         // for edit.comp: nodes that a stroke touches, in one level of the tree. The list lies in `heap`
    uint orphan_x, orphan_y, orphan_z, edits_next;                              // for gc.comp. edits_next: nodes for the next level
    uint light_x, light_y, light_z, lights;                                     // for light.comp: tiles that send a ray
    uint orphans, orphans_done, bright, bright_count;                           // groups of nodes that nobody holds any more. bright: how light the picture is
    uint thick_x, thick_y, thick_z, thicks;                                     // for thick.comp: tiles of 8 x 8 pixels with many holes
    uint lent, late, make_first, make_most;                                     // lent: pixels with the light of a neighbour. late: wishes that can wait, in the second part
    uint scouts, scouts_missing, freed, edit_lost;                              // rays that looked ahead (scout.comp), and how many of them met missing detail
    uint light_sum, light_many, orphans_taken, squares;                         // the light in all tiles together, and how many tiles. orphans_taken: by gc.comp in this picture. squares: of 2 x 2 pixels with a hole
    int free[8];                                                                // for each size of group: how many lie in `heap`
    uint path_low[64];                                                          // for each window: down to where the nodes around the eye are known
    uint path[1024];                                                            // for each window 16: the nodes around the eye. path[16 w + k] has cells of 2^2k steps
    uint origin[4352];                                                          // what a copy is a copy of
    uint fill_x, fill_y, fill_z, fills;                                         // groups for fill.comp, and entries at the end of the first list, backwards. At byte 22016: FILL_AT in rays.goose
} control;
layout(std430, binding = 3) WISH_W buffer Wishes { uvec4 wish[]; };                  // xyz: a place inside the cell, w: pack_node
#define WISH_PART min(uint(wish.length()) / 2u, uint(pc.wishes))                      // so many fit into each part
layout(std430, binding = 4) FAR_W buffer Far { float far[]; };                      // the old ways: how far each pixel sees; SKY for nothing
layout(std430, binding = 5) LOOK_W buffer Look { uint look[]; };                     // the old ways: direction and shade of what it sees
layout(std430, binding = 6) BLOCKS_W buffer Blocks { uint blocks[]; };                 // for each pixel: which old one lands here. Old ways: where a ray may start
layout(std430, binding = 8) readonly buffer Large { uvec4 large[]; };                // 32 MB of nothing, for speed.comp
layout(std430, binding = 9) LIST_W buffer List { uint list[]; };                      // four lists: AT_* below
#define AT_SUN uint(pc.most)                    // first: pixels that need a ray. Here: pixels that need a light ray
#define AT_THICK uint(pc.most * 2)              // tiles that need a thick ray
#define AT_START uint(pc.most * 2 + pc.most / 64)   // for each tile: how far the thick ray found nothing
#define AT_LIGHT uint(pc.most * 2 + pc.most / 32)   // tiles that send a ray into any direction, for their light
layout(std430, binding = 10) TOLD_W buffer Told { uint told[]; };                    // numbers for the processor

// What the processor knows about the place of the eye: `Window` and `Here` in native/deep.cpp. One for each camera.
#define TABLE 24
#define FIRST_LONG 18
struct Window {
    uvec4 lo, hi, top;          // the corner of the window, counted from where the waves begin: 96 bits
    vec4 rest;                  // where the eye is inside its step
    vec4 up;                    // away from the middle of the near ball; 1 / how far away that is
    vec4 away;                  // the way to the middle of the other ball; 1 / how far
    vec4 body;                  // how high the eye is above the near and the other ball. The longest wave of each: 2^this steps
    uvec4 into;                 // the corner of this window in the next one
    vec4 waves[TABLE * 3];      // all waves from 2^(18 + i) steps on, together, at the eye: slope and the height minus them; their bend: xx yy zz xy, xz yz, -, the waves between
};
struct Here {
    ivec4 eyes[64];             // the eye in each window. w: a step is 2^w units
    ivec4 count;                // windows; the last one with something of the near ball in it; the last one at all
    ivec4 strokes;              // new pieces; where the runs and their boxes begin; how many boxes
    ivec4 salt;                 // what makes the waves of the two balls different; which ball is the near one: 0 the moon, 1 the sun
    uvec4 root;                 // where the root begins in the last window, and 2^w steps is its size
    vec4 ball[2];               // the way to the near and the other ball, and the square of the sine of how wide it looks. Above 1: everywhere. Below 0: too small to be seen
    vec4 point[2];              // for one that is too small: the way to it, and how much light comes from it, for one pixel
    vec4 light;                 // how much light the eye lets in; light of the stars; share of the tiles that get a ray; the light from stone that is usual in this picture
    vec4 eye_seen;              // the eye, seen from where the strokes are counted from
    ivec4 memory;               // time in steps of half a second; how many of them a node is kept; where gc.comp looks now, and at how many
    vec4 dirty[16];             // new pieces of strokes: from, radius; to, 1: adds
    vec4 larges[32];            // pieces that are far larger than the view, four words each: native/deep.cpp, k_here
    vec4 more[8];
    Window windows[64];
};
layout(std430, binding = 7) readonly buffer AllHere { Here all_here[]; };
#define HERE all_here[pc.now]
layout(std430, binding = 14) readonly buffer Strokes { vec4 strokes[]; };
layout(std430, binding = 15) readonly buffer Points { vec4 points[]; };
layout(std430, binding = 16) HEAP_W buffer Heap { uint heap[]; };                      // free groups of nodes, orphans, and nodes to change: native order in heap.glsl
layout(std430, binding = 17) TILES_W buffer Tiles { uvec4 tiles[]; };                  // for each tile of 8 x 8 pixels: the light that comes from the stone around (light.glsl)

// eye: units. right, up, ahead: the last word of `ahead` is the size of a pixel. move: takes a point of the picture before (x z, y z, z, 1) to this one.
// back: takes a pixel of this picture to the picture before, for things that are endlessly far away. back[0].w: log2 of how much smaller the steps are now.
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

// A wish: a place in the node, the node itself, how large it is (2^size steps, at least 4) and which window that is for. The window hides in the lowest bits of the place, which
// say nothing. No packed word here uses its top bit: 0.1.0 did, and on the Adreno 810 the tree then ended at its second node and the picture stayed gray. 0.1.1 tried it again on
// the phone: the size in the top bits alone gave 2 nodes instead of 7.
uvec4 pack_wish(uint node, uvec3 p, int size, int w) { return uvec4(p & ~3u | uvec3(w & 3, w >> 2 & 3, w >> 4), node << 4 | uint(size) >> 1); }
uint node_of(uvec4 a) { return a.w >> 4; }
int size_of(uvec4 a) { return int(a.w & 15u) * 2; }
int window_of(uvec4 a) { return int(a.x & 3u | (a.y & 3u) << 2 | (a.z & 3u) << 4); }

int place_in(ivec2 p, int width) {            // 8 x 8 pixels lie together
    ivec2 t = p >> 3;
    return (t.y * (width >> 3) + t.x) * 64 + (p.y & 7) * 8 + (p.x & 7);
}
int place(ivec2 p) { return place_in(p, pc.width); }
vec3 along(Camera c, vec2 pixel) {            // one unit deep
    vec2 s = (pixel - vec2(pc.width, pc.height) * 0.5) * c.ahead.w;
    return c.ahead.xyz + c.right.xyz * s.x - c.up.xyz * s.y;
}
// `normalize` of nothing is not a number, and what a chip does with that is its own affair: in the middle of the moon no way is up, and one compiler left out the whole moon for it.
vec3 unit_of(vec3 v) { return v * inversesqrt(max(dot(v, v), 1e-30)); }
vec3 look_along(Camera c, vec2 pixel) { return normalize(along(c, pixel)); }

// Direction (octahedral, 11 bits each) and shade (3 bits) of a node. What a pixel sees has marks above them.
#define LENT (1u << 25)         // its light comes from a new pixel beside it: ask the sun when there is time
#define LIT (1u << 26)          // the sun reaches it
#define UNLIT (1u << 27)        // nobody asked the sun yet
#define POOR (1u << 28)         // only nearly right: a filled crack, or detail that was still missing. To be looked at again soon
#define GUESS (1u << 29)        // no ray was here yet: copied from beside it, so that the picture is never empty
#define EMPTY (1u << 30)        // sees the sky
uint pack_look(vec3 n, uint shade) {
    n /= max(abs(n.x) + abs(n.y) + abs(n.z), 1e-20);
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

// Where the point of a pixel is: how deep and where inside the pixel. So a point does not drift when it is carried from picture to picture, and does not stick to the screen when
// the eye moves slowly. Depth is a logarithm, because it may be 2^900 steps: 17 bits, in steps of 0.07 %, up to 2^96, and 7 + 7 bits for the place in the pixel. What is farther
// away never moves against the rest, so it gets 23 bits for all that is left, and 4 + 4 for its place.
// dice, 0 to 1: rounds up or down by chance. Rounded always the same way, a depth that changes slowly would never change at all.
uint pack_where(float deep, vec2 inside, float dice) {
    uvec2 q = uvec2(clamp(inside, 0.0, 0.999) * 128.0);
    if (deep < 95.99) return uint(clamp(deep * 1024.0 + dice, 0.0, 98303.0)) << 14 | q.y << 7 | q.x;
    uint more = uint(clamp((deep - 95.99) * 2048.0 + dice, 0.0, 2097151.0));
    return 98304u + (more >> 6) << 14 | (more & 63u) << 8 | q.y >> 3 << 4 | q.x >> 3;
}
float deep_of(uint w) {                                                        // log2 of it, in steps of the first window
    uint c = w >> 14;
    return c < 98304u ? float(c) / 1024.0 : 95.99 + float((c - 98304u) << 6 | w >> 8 & 63u) / 2048.0;
}
vec2 inside_of(uint w) { return w >> 14 < 98304u ? (vec2(w & 127u, w >> 7 & 127u) + 0.5) / 128.0 : (vec2(w & 15u, w >> 4 & 15u) + 0.5) / 16.0; }

// The words in `blocks` for the new way: the nearest wins. 15 bits: how deep. 8 + 8 bits: which old pixel, counted from the one that would be here anyway.
#define NOBODY 0x7fffffffu
uint order_of(float deep) { return uint(clamp(deep < 20.0 ? deep * 1024.0 : deep < 48.0 ? deep * 256.0 + 15360.0 : deep * 5.0 + 27408.0, 0.0, 32766.0)); }
float from_order(uint o) { float v = float(o); return o < 20480u ? v / 1024.0 : o < 27648u ? (v - 15360.0) / 256.0 : (v - 27408.0) / 5.0; }        // never deeper than it was
ivec2 usual(ivec2 pixel) { return pixel * ivec2(pc.was_width, pc.was_height) / ivec2(pc.width, pc.height) + ivec2(pc.shift_x, pc.shift_y); }
vec3 carry(Camera c, ivec2 old, uint where) {                                   // xy: the pixel now, z: how deep now, below 0: behind the eye
    float deep = deep_of(where) + c.back[0].w;
    bool moves = deep < 96.0;
    float z = moves ? exp2(deep) : 1.0;
    vec4 p = vec4((vec2(old) + inside_of(where)) * z, z, moves ? 1.0 : 0.0);
    vec3 q = vec3(dot(c.move[0], p), dot(c.move[1], p), dot(c.move[2], p));
    if (q.z < (moves ? 2.0 : 0.01)) return vec3(-1e9, -1e9, -1.0);
    return vec3(q.xy / q.z, log2(q.z) + (moves ? 0.0 : deep));
}
// A depth is larger than any number the chip has. So a place is always seen in the window where it is some thousand steps away or more: `t` steps of window w.
#define WINDOW_STEP 16
int window_at(float deep) { return clamp(int(floor((deep - 13.0) / 16.0)), 0, max(HERE.count.x - 1, 0)); }
float steps_in(float deep, int w) { return exp2(min(deep - 16.0 * float(w), 31.0)); }
uint mixed(uvec3 v) {
    uint h = v.x * 0x8da6b343u ^ v.y * 0xd8163841u ^ v.z * 0xcb1ab31fu;
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 13;
    return h;
}
