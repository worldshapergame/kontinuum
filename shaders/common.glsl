// Stage 0, shared by every shader: the buffers, the camera, and where a pixel lies in memory.
// One set of bindings for everything, so the C layer binds once and never again.
// A shader that writes into a buffer says so before it includes this file: #define FAR_W and so on. All others are only read.

// The world is one tree without an end. A node splits its cube into 4 x 4 x 4 cells, again and again, down to where nobody has looked yet.
// The chip has only numbers with 32 digits. So it sees the tree through a chain of cubes around the eye (struct Cube below): each is 2^32 of its units wide, and each unit is
// 65,536 times as long as the one before. The eye is always in the second of the four cells of a cube, so every cube goes on at least a quarter of its width on each side.
// x, y: which of the 64 cells hold something. z: state, or where its children begin. w: its direction, marks, and when it was seen.
#define NEW 0u          // nobody has worked it out yet
#define ASKED 1u        // on the list of things to make
#define LAST 2u         // worked out, and its cells were as small as a pixel: it has no children
#define SPLIT 3u        // was LAST, but the eye came nearer: on the list to get children
#define FIRST_CHILD 256u // z from here on: number of its first child
#define TOPS 64u        // nodes 0 to 63 are the cubes around the eye, made anew for each picture (begin.comp): their children lie anywhere in the tree (`link`)
#define ABOVE_ALL 256u  // the first node of the tree is this one, 2^34 units of 2^-11 m wide with the planet in its middle. Those after it are each four times as large, for an eye far away
#define FIRST_FREE 320u  // here the memory for all others begins
#define WHOLE 34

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
#ifndef WAYS_W
#define WAYS_W readonly
#endif
#ifndef TILES_W
#define TILES_W readonly
#endif
#ifndef FREES_W
#define FREES_W readonly
#endif

layout(std430, binding = 0) NODES_W buffer Nodes { uvec4 nodes[]; };
layout(std430, binding = 1) SEEN_W buffer Seen { uvec2 seen[]; };                    // two pictures: x: pack_where, y: look and marks (below)

layout(std430, binding = 2) CONTROL_W buffer Control {
    uint nodes_used, asked, nodes_full, asked_lost;                             // asked: urgent wishes, in the first part of `wish`
    uint make_x, make_y, make_z, make_count;                                    // groups for make.comp
    uint ray_x, ray_y, ray_z, rays;                                             // groups for ray.comp, and entries in the first half of `list`
    uint sun_x, sun_y, sun_z, suns;                                             // the same for sun.comp, second half
    uint made, holes, poor, cracks;                                             // made: nodes so far. The others: pixels of this picture
    uint in_use, checks, missing, load;                                         // in_use: places in `nodes`. missing: rays that met missing detail. load: work given to ray.comp
    uint free_blocks[8];                                                        // how many of each size lie in `frees`
    uint trash_from, trash_to, cut_all, cut_lost;                               // blocks that a stroke threw away (frees.trash). cut_all: nodes that a stroke changed in this picture
    uint sweeps, swept, spare_1, spare_2;                                       // swept: places given back by sweep.comp
    uint thick_x, thick_y, thick_z, thicks;                                     // for thick.comp: tiles of 8 x 8 pixels with many holes
    uint lent, late, make_first, make_most;                                     // lent: pixels with the light of a neighbour. late: wishes that can wait, in the second part
    uint fill_x, fill_y, fill_z, fills;                                         // groups for fill.comp, and entries at the end of the first list, backwards
    uint scouts, scouts_missing, bounces, spare_3;                              // rays that looked ahead (scout.comp), and how many of them met missing detail. bounces: for bounced light
    uint cut_groups[192];                                                       // for cut.comp: groups for each step, x y z
} control;
layout(std430, binding = 3) WISH_W buffer Wishes { uvec4 wish[]; };                  // xyz: a place inside the cell, w: pack_node. Its lowest two digits say which cube (in_wish)
#define WISH_PART min(uint(wish.length()) / 2u, uint(pc.wishes))                      // so many fit into each part
layout(std430, binding = 4) FAR_W buffer Far { float far[]; };                      // the old ways: how far each pixel sees; SKY for nothing
layout(std430, binding = 5) LOOK_W buffer Look { uint look[]; };                     // the old ways: direction and shade of what it sees
layout(std430, binding = 6) BLOCKS_W buffer Blocks { uint blocks[]; };                 // for each pixel: which old one lands here. Old ways: where a ray may start
layout(std430, binding = 8) readonly buffer Large { uvec4 large[]; };                // 32 MB of nothing, for speed.comp
layout(std430, binding = 9) LIST_W buffer List { uint list[]; };                      // four lists: AT_* below
#define AT_SUN uint(pc.most)                    // first: pixels that need a ray. Here: pixels that need a light ray
#define AT_THICK uint(pc.most * 2)              // tiles that need a thick ray
#define AT_START uint(pc.most * 2 + pc.most / 64)   // for each tile: how far the thick ray found nothing
layout(std430, binding = 10) TOLD_W buffer Told { uint told[]; };                    // numbers for the processor

#define AT_TILES uint(pc.most * 2 + pc.most / 32)   // tiles that ask for bounced light

// right, up, ahead: the last word of `ahead` is the size of a pixel. move: takes a point of the picture before (x z, y z, z, 1) to this one.
// back: takes a pixel of this picture to the picture before, for things that are endlessly far away.
struct Camera { ivec4 nothing; vec4 right, up, ahead, move[3], back[3]; };
layout(std140, binding = 13) uniform Cameras { Camera cameras[64]; };

// One cube of the chain, and the rule of the ground seen from the eye. native/world.cpp works them out with as many digits as they need.
struct Cube {
    uvec4 eye;                  // xyz: where the eye is in this cube. w: its unit is 2^w times 2^-11 m
    uvec4 low, high;            // where the cube begins in the tree, in quarters of its width: 64 digits
    vec4 up;                    // away from the planet; 1 / how far away its middle is
    vec4 to_sun;                // from the eye; how large the sun looks: radius / distance
    vec4 sky;                   // x: the same for the planet. y: how high the eye is above the highest stone there is, 1 - z. z: (that radius / distance)^2
    vec4 cuts;                  // xyz: from the eye to the place that the strokes are counted from. w: logarithm of their unit in this one
    ivec4 more;                 // where the strokes begin, how many; cubes in the chain; the longest wave in this unit
    ivec4 other;                // room for strokes: behind it lie the blocks. y to z: strokes that this picture sees for the first time. w: strokes in `nears`
    vec4 rows[46];              // [k]: waves of 2^k units and longer together: how they lean at the eye, and how high the eye is above them
    vec4 sizes[46];             // [k]: y: all shorter waves together, at most. z: what they are at the eye
};
layout(std430, binding = 7) readonly buffer Cubes { Cube cubes[]; };                 // 64 for each of 64 eyes
#define CUBE(f) cubes[pc.now * 64 + (f)]
layout(std430, binding = 16) WAYS_W buffer Ways {                                    // where the eye is in the tree (begin.comp)
    uint path[1024];                                                            // [16 f + k]: the node around the eye in cube f whose cells are 4^k units wide
    uint path_low[64];                                                          // [f]: down to cells of 2^this
    uint link[4096];                                                            // [64 f + i]: the node in cell i of cube f. 0: its parent has no children yet
} ways;
layout(std430, binding = 17) FREES_W buffer Frees { uint frees[]; };                 // free places in `nodes`, and what strokes threw away (memory.glsl)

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
    int stamp;                  // 1 to 63: the time, in half seconds, written into every node that is looked at
    int step;                   // of cut.comp
    int age, sweep;             // sweep.comp: how old a node must be to be forgotten, and where it begins
} pc;

#define SKY 1e30

// A node and the size of its cells (2^shift) in one word. The size lies in the low 4 bits, so the top bit is never set.
// 0.1.0 had it in the top 4 bits. On the Adreno 810 the tree then ended at its second node and the picture stayed gray. 0.1.1 tried it again on the phone:
// the size in the top bits alone gave 2 nodes instead of 7. So no packed word here uses the top bit.
uint pack_node(uint node, int shift) { return node << 4 | uint(shift) >> 1 & 15u; }        // 32 is 0: no node is only one cell wide
uint node_of(uint w) { return w >> 4; }
int shift_of(uint w) { return (w & 15u) == 0u ? 32 : int(w & 15u) * 2; }
uvec4 in_wish(uvec3 p, int cube, uint node, int shift) { return uvec4(p & ~3u | uvec3(cube, cube >> 2, cube >> 4) & 3u, pack_node(node, shift)); }
int cube_of(uvec4 w) { return int(w.x & 3u | (w.y & 3u) << 2 | (w.z & 3u) << 4); }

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

// Direction (octahedral, 11 bits each) and shade (3 bits) of what a pixel sees, with marks above them. A node has the same direction, then CUT, and its time above bit 25.
#define CUT (1u << 22)          // of a node: a stroke went through it
#define STAMP_OF(w) ((w) >> 25 & 63u)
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

// Where the point of a pixel is: how deep (17 bits) and where inside the pixel (7 bits each). So a point does not drift when it is carried from picture to picture, and
// does not stick to the screen when the eye moves slowly. Depths are logarithms, because the eye may see a grain of dust and a mountain behind it, and no number of the chip
// reaches from one to the other when the zoom is deep. Fine steps (0.03 %) up to 2^40 units, 0.14 % up to 2^104, 2 % up to 2^1128: so far away nothing moves any more.
uint code_of(float deep) { return uint(clamp(deep < 40.0 ? (deep - 8.0) * 2048.0 : deep < 104.0 ? 65536.0 + (deep - 40.0) * 512.0 : 98304.0 + (deep - 104.0) * 32.0, 0.0, 131071.0)); }
float of_code(float c) { return c < 65536.0 ? 8.0 + c / 2048.0 : c < 98304.0 ? 40.0 + (c - 65536.0) / 512.0 : 104.0 + (c - 98304.0) / 32.0; }
uint pack_where(float deep, vec2 inside) {      // deep: logarithm of the units of the smallest cube
    uvec2 q = uvec2(clamp(inside, 0.0, 0.999) * 128.0);
    return code_of(deep) << 14 | q.y << 7 | q.x;
}
float deep_of(uint w) { return of_code(float(w >> 14) + 0.5); }
vec2 inside_of(uint w) { return (vec2(w & 127u, w >> 7 & 127u) + 0.5) / 128.0; }
int cube_at(float deep) { return clamp(int(ceil((deep - 29.0) / 16.0)), 0, CUBE(0).more.z - 1); }        // the cube to reach so far in, and how far that is there
float in_cube(float deep, int f) { return exp2(deep - 16.0 * float(f)); }

// The words in `blocks` for the new way: the nearest wins. 15 bits: how deep. 8 + 8 bits: which old pixel, counted from the one that would be here anyway.
#define NOBODY 0x7fffffffu
ivec2 usual(ivec2 pixel) { return pixel * ivec2(pc.was_width, pc.was_height) / ivec2(pc.width, pc.height) + ivec2(pc.shift_x, pc.shift_y); }
vec3 carry(Camera c, ivec2 old, uint where, out float more) {                   // xy / z: the pixel now, z: how deep now. more: add this to its logarithm
    float deep = deep_of(where);
    more = max(deep - 100.0, 0.0);
    float z = exp2(deep - more);
    vec4 p = vec4((vec2(old) + inside_of(where)) * z, z, 1.0);
    return vec3(dot(c.move[0], p), dot(c.move[1], p), dot(c.move[2], p));
}
uint mixed(uvec3 v) {
    uint h = v.x * 0x8da6b343u ^ v.y * 0xd8163841u ^ v.z * 0xcb1ab31fu;
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 13;
    return h;
}
