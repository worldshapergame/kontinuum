// Stage 1, shared by every shader of the endless stone: the buffers, the camera, and where a pixel lies in memory. See docs/13-ENDLESS-STONE.md.
// A shader that writes into a buffer says so before it includes this file: #define NODES_W and so on. All others are only read.

// The tree. A node splits its cube into 4 x 4 x 4 cells. x, y: which of the 64 cells hold something. z: state, or where its children begin. w: its look.
#define NEW 0u          // nobody has worked it out yet
#define ASKED 1u        // on the list of things to make
#define LAST 2u         // worked out, and its cells were as small as a pixel: it has no children
#define SPLIT 3u        // was LAST, but the eye came nearer: on the list to get children
#define FIRST_CHILD 16u // z from here on: number of its first child
#define PAGE 8u         // children lie in blocks of 1 to 8 pages of 8 nodes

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
#ifndef PAGES_W
#define PAGES_W readonly
#endif
#ifndef FREE_W
#define FREE_W readonly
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
#ifndef TABLES_W
#define TABLES_W readonly
#endif
#ifndef TILES_W
#define TILES_W readonly
#endif

layout(std430, binding = 0) NODES_W buffer Nodes { uvec4 nodes[]; };
layout(std430, binding = 1) SEEN_W buffer Seen { uvec2 seen[]; };                    // two pictures: x: pack_where, y: look and marks (below)
layout(std430, binding = 2) CONTROL_W buffer Control {
    uint in_use, asked, nodes_full, asked_lost;                                 // in_use: nodes that belong to somebody. asked: urgent wishes, in the first part of `wish`
    uint make_x, make_y, make_z, make_count;                                    // groups for make.comp
    uint ray_x, ray_y, ray_z, rays;                                             // groups for ray.comp, and entries in the first half of `list`
    uint sun_x, sun_y, sun_z, suns;                                             // the same for sun.comp
    uint made, holes, poor, cracks;                                             // made: nodes so far. The others: pixels of this picture
    uint swept, checks, missing, load;                                          // swept: nodes given back so far. missing: rays that met missing detail. load: work given to ray.comp
    uint pages_used, broom, bright, bright_count;                               // pages that were ever taken; where sweep.comp goes on; how bright this picture is
    int spare[8];                                                               // for each size of block: how many lie ready in `free`
    uint mend_x, mend_y, mend_z, mended;                                        // for mend.comp: the nodes that a touch of the hand may have changed
    uint thick_x, thick_y, thick_z, thicks;                                     // for thick.comp: tiles of 8 x 8 pixels with many holes
    uint lent, late, make_first, make_most;                                     // lent: pixels with the light of a neighbour. late: wishes that can wait, in the second part
    uint scouts, scouts_missing, mend_next, touched;                            // rays that looked ahead (scout.comp), and how many of them met missing detail. touched: pixels that the hand changed
    uint bounces, bounce_missing, sun_seen, asked_most;                         // rays of the light that comes from all around. sun_seen: pixels that see the sun
    uint fill_x, fill_y, fill_z, fills;                                         // groups for fill.comp, and entries at the end of the first list, backwards
} control;
layout(std430, binding = 3) WISH_W buffer Wishes { uvec4 wish[]; };                  // xyz: a place inside the cell, the low 6 bits of x: which window. w: pack_node
#define WISH_PART min(uint(wish.length()) / 4u, uint(pc.wishes))                      // so many fit into each part
#define SWEPT_AT_ONCE 8192u      // blocks that sweep.comp looks at in each picture: 64 times SWEEP of src/endless.goose
layout(std430, binding = 4) PAGES_W buffer Pages { uvec4 pages[]; };                 // for the first page of a block: x: whose children. y: when it was used last << 4 | how many pages. z, w: the light that comes from all around
layout(std430, binding = 5) FREE_W buffer Free { uint free[]; };                     // eight stacks of blocks that nobody uses
layout(std430, binding = 6) BLOCKS_W buffer Blocks { uint blocks[]; };                 // for each pixel: which old one lands here
layout(std430, binding = 9) LIST_W buffer List { uint list[]; };                      // four lists: AT_* below
#define AT_SUN uint(pc.most)                    // first: pixels that need a ray. Here: pixels that need a light ray, two words each
#define AT_THICK uint(pc.most * 3)              // tiles that need a thick ray
#define AT_START uint(pc.most * 3 + pc.most / 64)   // for each tile: how far the thick ray found nothing, as a logarithm
layout(std430, binding = 10) TOLD_W buffer Told { uint told[]; };                    // numbers for the processor

// What the processor worked out for this picture (native/deep.cpp).
struct Window { uvec3 eye; uint first; vec3 part; uint count; uvec3 up; uint base; float ground, curve, spare_a, spare_b; };
struct Wave { uvec3 cell; float rest; vec3 part; float tone; vec3 lean; float spare; };
struct Prim { vec3 n; float curve; vec3 along; uint info; float a, side, b, per; };
struct World {
    vec4 ground;                // from the middle of the planet to the eye, in radii
    ivec4 scale;                // how many windows; the wave that is one unit of the smallest window long; the unit of the picture is 2^z units of the smallest window; the seed
    vec4 sun;                   // which way it is, and how bright the picture is shown
    vec4 touch_a, touch_b;      // what the hand did last: from here to there, seen from the camera (right, down, deep), in units of the picture. touch_a.w: how wide
    ivec4 touch;                // x: 1: carved, 2: added, 0: nothing. y, z: a pixel that the processor wants to know. w: the smallest window that holds the touch
    Window windows[64];
    Wave waves[928];
    vec4 clusters[2048];        // for each sixteen parts of strokes: a ball around them
    vec4 groups[2048];          // the same for eight of those, in the place of the first one
    Prim prims[32768];
};
layout(std430, binding = 8) readonly buffer Worlds { World worlds[4]; };
#define HERE worlds[pc.now & 3]
#define WINDOWS (HERE.scale.x)
#define HOME (HERE.scale.x - 1)                 // the largest window is the home cube: it does not move with the eye

// Around the eye, for each window: what is in its 4 x 4 x 4 largest cells, and the nodes that hold the eye (plan.comp).
layout(std430, binding = 14) TABLES_W buffer Tables { uvec4 full[64]; uint top[4096]; uint path[1024]; } tables;      // full: x, y: which cells hold something. z: the smallest cells around the eye that are known, as a shift
#define UNKNOWN 0x40000000u     // in `top`: not worked out yet. The rest of the word is a larger node there
layout(std430, binding = 15) TILES_W buffer Tiles { uvec4 tiles[]; };                // for each 8 x 8 pixels: x: how deep, as a logarithm. y, z: the light from all around. w: normal

// right, up, ahead: the last word of `ahead` is the size of a pixel. move: takes a point of the picture before (x z, y z, z, 1) to this one.
// back: takes a pixel of this picture to the picture before, for things that are endlessly far away.
struct Camera { ivec4 eye; vec4 right, up, ahead, move[3], back[3]; };
layout(std140, binding = 13) uniform Cameras { Camera cameras[64]; };

layout(push_constant) uniform Push {
    int now, before;            // which camera. The two low bits of `now`: which part of `worlds`
    int width, height;          // of the picture, multiples of 8
    int at_now, at_before;      // where the two pictures begin
    int turn;                   // counts pictures
    int flags;
    float reach;                // how far the eye will move while this tree is used, in units of the smallest window
    float a, b, c;              // which way the sun is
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

// A node and the size of its cells (2^shift) in one word. The size lies in the low 4 bits, so the top bit is never set (docs/11: the Adreno 810 gets that wrong).
uint pack_node(uint node, int shift) { return node << 4 | uint(shift) >> 1 & 15u; }
uint node_of(uint w) { return w >> 4; }
int shift_of(uint w) { return int(w & 15u) * 2; }

int place_in(ivec2 p, int width) {            // 8 x 8 pixels lie together
    ivec2 t = p >> 3;
    return (t.y * (width >> 3) + t.x) * 64 + (p.y & 7) * 8 + (p.x & 7);
}
int place(ivec2 p) { return place_in(p, pc.width); }
bool outside(ivec2 p) { return any(lessThan(p, ivec2(0))) || p.x >= pc.width || p.y >= pc.height; }
// Which window is right for a place so far from the eye? far: log2 of the way, in units of the smallest window.
int window_for(float far) { return clamp(int(ceil((far - 30.0) / 16.0)), 0, HOME); }
vec3 along(Camera c, vec2 pixel) {            // one unit deep
    vec2 s = (pixel - vec2(pc.width, pc.height) * 0.5) * c.ahead.w;
    return c.ahead.xyz + c.right.xyz * s.x - c.up.xyz * s.y;
}

// Look: a direction (octahedral, 10 bits each) and a shade (5 bits). What a pixel sees has marks above them.
#define LENT (1u << 25)         // its light comes from a new pixel beside it: ask the sun when there is time
#define LIT (1u << 26)          // the sun reaches it
#define UNLIT (1u << 27)        // nobody asked the sun yet
#define POOR (1u << 28)         // only nearly right: a filled crack, or detail that was still missing. To be looked at again soon
#define GUESS (1u << 29)        // no ray was here yet: copied from beside it, so that the picture is never empty
#define EMPTY (1u << 30)        // sees the sky
#define SUN_LOOK 0x1ffffffu     // this is the sun itself
bool is_sun(uint l) { return (l & (SUN_LOOK | EMPTY)) == SUN_LOOK; }
uint pack_look(vec3 n, uint shade) {
    n /= abs(n.x) + abs(n.y) + abs(n.z);
    vec2 e = n.z >= 0.0 ? n.xy : (1.0 - abs(n.yx)) * vec2(n.x >= 0.0 ? 1.0 : -1.0, n.y >= 0.0 ? 1.0 : -1.0);
    uvec2 q = uvec2(clamp(e * 0.5 + 0.5, 0.0, 1.0) * 1022.0 + 0.5);              // never 1023: that is the sun
    return q.x | q.y << 10 | min(shade, 31u) << 20;
}
vec3 direction(uint l) {
    vec2 e = vec2(l & 1023u, l >> 10 & 1023u) / 1022.0 * 2.0 - 1.0;
    vec3 n = vec3(e, 1.0 - abs(e.x) - abs(e.y));
    float t = max(-n.z, 0.0);
    n.xy += vec2(n.x >= 0.0 ? -t : t, n.y >= 0.0 ? -t : t);
    return normalize(n);
}

// Where the point of a pixel is: how deep (17 bits, a logarithm in steps of 0.017 %, from 1 to 2^32 units of the picture) and where inside the pixel (7 bits each). So a
// point does not drift when it is carried from picture to picture. The unit of the picture is a 64th of the way to the nearest stone, or less. What is farther than
// 2^32 of them does not move in the picture when the eye does, so it does not matter that it all counts as 2^32.
uint pack_deep(float log2_deep, vec2 inside) {
    uvec2 q = uvec2(clamp(inside, 0.0, 0.999) * 128.0);
    return uint(clamp(log2_deep * 4096.0, 0.0, 131071.0)) << 14 | q.y << 7 | q.x;
}
uint pack_where(float deep, vec2 inside) { return pack_deep(log2(max(deep, 1.0)), inside); }
float log_deep_of(uint w) { return (float(w >> 14) + 0.5) / 4096.0; }
float deep_of(uint w) { return exp2(log_deep_of(w)); }
bool endless(uint w) { return w >> 14 >= 131070u; }                              // farther than can be told here
vec2 inside_of(uint w) { return (vec2(w & 127u, w >> 7 & 127u) + 0.5) / 128.0; }

// The words in `blocks`: the nearest wins. 15 bits: how deep. 8 + 8 bits: which old pixel, counted from the one that would be here anyway.
#define NOBODY 0x7fffffffu
uint pack_near(float deep) { return uint(clamp(log2(deep) * 1000.0, 0.0, 32766.0)); }
float near_of(uint w) { return float(w >> 16) / 1000.0; }                       // a logarithm
ivec2 usual(ivec2 pixel) { return pixel * ivec2(pc.was_width, pc.was_height) / ivec2(pc.width, pc.height) + ivec2(pc.shift_x, pc.shift_y); }
vec3 carry(Camera c, ivec2 old, uint where) {                                   // xy / z: the pixel now, z: how deep now
    float z = deep_of(where);
    bool far = endless(where);                                                  // a step of the eye does not move it
    vec4 p = vec4((vec2(old) + inside_of(where)) * z, z, far ? 0.0 : 1.0);
    vec3 r = vec3(dot(c.move[0], p), dot(c.move[1], p), dot(c.move[2], p));
    return far && r.z > 0.0 ? r * (4294967296.0 / r.z) : r;
}
uint mixed(uvec3 v) {
    uint h = v.x * 0x8da6b343u ^ v.y * 0xd8163841u ^ v.z * 0xcb1ab31fu;
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 13;
    return h;
}

vec3 in_world(Camera c, vec3 v) { return c.right.xyz * v.x - c.up.xyz * v.y + c.ahead.xyz * v.z; }       // v: right, down, deep
#define MEND_AT (uint(wish.length()) / 2u)      // the wishes use only the first half of their memory: two lists of nodes to mend lie in the second
#define MEND_ROOM (uint(wish.length()) / 4u)

// From here to there in a window: exact although the numbers are large. e + f: the start.
vec3 from_to(uvec3 e, vec3 f, uvec3 p) { return mix(-vec3(e - p), vec3(p - e), greaterThanEqual(p, e)) - f; }
uvec3 go_from(uvec3 e, vec3 v) { return mix(e - uvec3(ceil(abs(v))), e + uvec3(floor(abs(v))), greaterThanEqual(v, vec3(0.0))); }     // v below 2^32

// The hand's last touch, a ball or two with a cylinder between them, seen from the camera. How near does a line from p along d (length 1), at most `far` long, come to its axis?
float touch_near(vec3 p, vec3 d, float far) {
    vec3 a = HERE.touch_a.xyz, l = HERE.touch_b.xyz - a, v = p - a;
    float ll = dot(l, l), ld = dot(l, d), vl = dot(v, l), vd = dot(v, d), under = ll - ld * ld;
    float h = under > 1e-6 * ll ? clamp((vl - vd * ld) / under, 0.0, 1.0) : 0.0, t = clamp(h * ld - vd, 0.0, far);
    h = clamp((vl + t * ld) / max(ll, 1e-20), 0.0, 1.0);
    t = clamp(h * ld - vd, 0.0, far);
    return length(v + d * t - l * h);
}

// The light from all around at a patch of the world, in two words: how much on the whole (relative to the sun), which way it comes from, and how many rays told it.
uvec2 pack_glow(vec3 way, float all, float count) {
    uvec4 q = uvec4(clamp(way * 511.5 + 512.0, 0.0, 1023.0), clamp(sqrt(all) * 4095.0 + 0.5, 0.0, 65535.0));
    return uvec2(q.x | q.y << 10 | q.z << 20, q.w | uint(count) << 16);
}
vec4 glow_of(uvec2 g) { float s = float(g.y & 0xffffu) / 4095.0; return vec4((vec3(g.x & 1023u, g.x >> 10 & 1023u, g.x >> 20 & 1023u) - 512.0) / 511.5, s * s); }
float glow_count(uvec2 g) { return float(g.y >> 16 & 0x7fffu); }
