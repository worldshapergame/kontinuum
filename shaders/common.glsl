// Stage 0, shared by every shader: the buffers, the camera, and where a pixel lies in memory.
// One set of bindings for everything, so the C layer binds once and never again.
// A shader that writes into a buffer says so before it includes this file: #define FAR_W and so on. All others are only read.

// The world is a chain of windows around the eye (native/far.cpp). Each window is a cube of 2^32 units, and its unit is 2^16 times as large as that of the window inside it. So a
// grain of sand is in the first one, and a galaxy would be in the fifth. In each window lies a tree: a node splits its cube into 4 x 4 x 4 cells, 16 times over.
// x, y: which of the 64 cells hold something. z: state, or where its children begin. w: its direction, marks, and when a ray was here last.
#define NEW 0u          // nobody has worked it out yet
#define ASKED 1u        // on the list of things to make
#define LAST 2u         // worked out, and its cells were as small as a pixel: it has no children
#define SPLIT 3u        // was LAST, but the eye came nearer: on the list to get children
#define FIRST_CHILD 16u // z from here on: number of its first child. Nodes 0 to 15 are the roots of the windows
#define FIRST_FREE 64u  // from here on, memory is given away in blocks of 4 to 64 nodes
#define HAND (1u << 22)     // a stroke of the hand reaches into this node: who wants to know the colour has to ask the strokes
#define GLOWS (1u << 23)    // this is the sun
#define BURIED (1u << 24)   // nobody can come here any more. sweep.comp takes its children apart, then the node itself
#define AGE_AT 25           // 6 bits: the time when a ray was here last, in steps of 32 pictures
#define OLD (1u << 31)      // a hand has changed something in here, and there was no time yet to make it again: it still shows what was there before. The next ray that comes by asks for it
#define LISTED BURIED       // together with OLD: it is on the list, for this picture
#define LOOK_BITS 0x3fffffu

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
#ifndef GLOW_W
#define GLOW_W readonly
#endif
#ifndef SPARE_W
#define SPARE_W readonly
#endif

layout(std430, binding = 0) NODES_W buffer Nodes { uvec4 nodes[]; };
layout(std430, binding = 1) SEEN_W buffer Seen { uvec2 seen[]; };                    // two pictures: x: pack_where, y: look and marks (below)

#define WINDOWS 14
#define SIZES 16        // blocks of 4, 8, 12 ... 64 nodes
layout(std430, binding = 2) CONTROL_W buffer Control {
    uint nodes_used, asked, nodes_full, asked_lost;                             // nodes_used: the memory above it was never used. asked: urgent wishes, in the first part of `wish`
    uint make_x, make_y, make_z, make_count;                                    // groups for make.comp
    uint ray_x, ray_y, ray_z, rays;                                             // groups for ray.comp, and entries in the first half of `list`
    uint sun_x, sun_y, sun_z, suns;                                             // the same for sun.comp, second half
    uint made, holes, poor, cracks;                                             // made: nodes so far. The others: pixels of this picture
    uint live, checks, missing, load;                                           // live: nodes that are in use now. missing: rays that met missing detail. load: work given to ray.comp
    uint thick_x, thick_y, thick_z, thicks;                                     // for thick.comp: tiles of 8 x 8 pixels with many holes
    uint lent, late, make_first, make_most;                                     // lent: pixels with the light of a neighbour. late: wishes that can wait, in the second part
    uint scouts, scouts_missing, bounces, freed;                                // rays that looked ahead (scout.comp), and how many of them met missing detail. freed: nodes that were forgotten
    uint again_x, again_y, again_z, again_count;                                // for make.comp when stone changed: nodes to make again on this level
    uint again_next, again_from, bright, bright_count;                          // on the next level, and in which half of the list this level is. bright: how light the picture is
    float exposure, mean_glow; uint glow_sum, glow_count;                       // how far the eye is open, and the light that a place gets when nobody knows better
    int spare_count[SIZES];                                                     // blocks of each size that wait to be used again
    uint path_low[16];                                                          // for each window: the nodes around the eye. path[16 j + k] has cells of 2^2k units. Down to 2^path_low
    uint path[16 * WINDOWS];
    uint fill_x, fill_y, fill_z, fills;                                         // groups for fill.comp, and entries at the end of the first list, backwards
    uint again_room, again_done, stale;                                         // so many more nodes may be made again in this picture, so many were. stale: pixels that are STALE
    uint hits, hit_share;                                                       // pixels that a hand has just changed, and how many of them get a ray at once, of 65536
    uint path_old[WINDOWS];                                                     // for each window: the eye itself is in an OLD node, 2^(this - 1) units wide. 0: it is not
} control;
layout(std430, binding = 3) WISH_W buffer Wishes { uvec4 wish[]; };                  // xyz: a place inside the cell, w: pack_node
#define AGAIN_ROOM 16384u                                                      // the end of it: two lists of nodes to make again
#define WISH_PART min((uint(wish.length()) - 2u * AGAIN_ROOM) / 2u, uint(pc.wishes))   // so many fit into each part
#define AT_AGAIN (uint(wish.length()) - 2u * AGAIN_ROOM)
#define AT_NEXT (AT_AGAIN + (1u - control.again_from) * AGAIN_ROOM)              // the list of the next level. Its first places are for the nodes around the eye, one for each window:
#define AGAIN_FIRST 16u                                                        // they are always made at once, since every ray begins there. NO_NODE: that place is free
#define NO_NODE 0xffffffffu
layout(std430, binding = 4) FAR_W buffer Far { float far[]; };                      // the old ways: how far each pixel sees; SKY for nothing
layout(std430, binding = 5) LOOK_W buffer Look { uint look[]; };                     // the old ways: direction and shade of what it sees
layout(std430, binding = 6) BLOCKS_W buffer Blocks { uint blocks[]; };                 // for each pixel: which old one lands here. Old ways: where a ray may start
layout(std430, binding = 8) readonly buffer Large { uvec4 large[]; };                // 32 MB of nothing, for speed.comp
layout(std430, binding = 9) LIST_W buffer List { uint list[]; };                      // four lists: AT_* below
#define AT_SUN uint(pc.most)                    // first: pixels that need a ray. Here: pixels that need a light ray
#define AT_THICK uint(pc.most * 2)              // tiles that need a thick ray
#define AT_START uint(pc.most * 2 + pc.most / 64)   // for each tile: how far the thick ray found nothing
layout(std430, binding = 10) TOLD_W buffer Told { uint told[]; };                    // numbers for the processor


// Everything that the processor worked out for the place of the eye, one for each camera: the same words as in native/far.cpp. Lengths count units of the window (or of the part),
// and all places are measured from the eye.
struct Window {
    uvec3 eye; uint root; uvec3 low; int octave;                                // eye: where it is in the window. low, high, top: where the window begins in the world. octave: the wave that is 1 unit long
    uvec3 high; float unit; uvec3 top; float over;                              // unit: in units of the first window. over: 1 / unit
    vec4 ball, sun, gap;                                                        // from the eye to the middle of the ball around the planet, and d d - r r. gap: xyz: how the ground lies as a whole where this window ends, w: 1: much lies between this one and the next
    float next, ball_size, sun_size, free_way;                                  // next: from units of this window to units of the next one. free_way: 1: nothing stands between the end of this window and the sun
};
struct Part {                                                                   // a ball that is pushed along a line. Lengths count 2^scale units of the first window
    vec3 off; float over; vec3 line; float from;                                // off: from its line to the eye, 1 long. over: 1 / that distance. line: where it goes
    float to, size, gap; int gap_at;                                            // from, to: where the line begins and ends, seen from the eye. gap: how far the eye is outside of its stone, 2^gap_at units of the first window
    int scale, waves, kind, waves_at;                                           // it has all waves below `waves`. waves_at: that entry of Place.waves
};
#define WAVES 288                                                               // so many from the finest on, and the last WAVES_TOP up to the longest one: the windows far out need those
#define WAVES_TOP 104
struct Place {
    uint parts_at, parts, groups, windows;
    int waves_from, changes, spare_a, spare_b;
    Window win[16];
    Part ball[2];                                                               // the planet and the sun
    vec4 changed[6];                                                            // where stone changed since the picture before: units of the first window
    vec4 waves[WAVES + 64];                                                          // xyz: how all waves from this number on lean at the eye. w: how high those below it are, in lengths of this one
    ivec4 moved[16];                                                            // for each root: by how many cells its window moved. w: 1: moved, 2: it is a new one
    vec4 side, skyline[8];                                                      // what the ground hides between two windows that are no neighbours: how high it stands in 32 directions, as a slope. side: number 0
    vec4 dot_at[2];                                                             // the planet and the sun as seen from here: direction, and how large, as part of the distance
    vec4 dot_light;                                                             // how bright they are when they are smaller than a pixel
};
layout(std430, binding = 7) readonly buffer Places { Place places[]; };
layout(std430, binding = 14) readonly buffer Parts { Part parts[]; };                // first one ball around each group of 64 (off: its middle seen from the eye, its radius is 1; over: 1 / its radius in 2^scale units), then the strokes themselves
#define PART_GROUPS 256u
layout(std430, binding = 15) GLOW_W buffer Glow { uvec4 glow[]; };                   // light that comes from the stone around: see glow.glsl
layout(std430, binding = 16) SPARE_W buffer Spare { uint spare[]; };                 // blocks of nodes that nobody uses, a stack for each size
#define P places[pc.now]

// home.x: units of the first window in one unit of the camera, home.yzw: up. right, up, ahead: the last word of `ahead` is the size of a pixel. move: takes a point of the picture
// before (x z, y z, z, 1) to this one. back: takes a pixel of this picture to the picture before, for things that are endlessly far away.
struct Camera { vec4 home, right, up, ahead, move[3], back[3]; };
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

// A node (23 bits), its window and its size (2^shift; 32 is written as 0) in one word. The top bit is never set.
// 0.1.0 had the size in the top 4 bits. On the Adreno 810 the tree then ended at its second node and the picture stayed gray. 0.1.1 tried it again on the phone:
// the size in the top bits alone gave 2 nodes instead of 7. So no packed word here uses the top bit.
uint pack_node(uint node, int window, int shift) { return node << 8 | uint(window) << 4 | uint(shift) >> 1 & 15u; }
uint node_of(uint w) { return w >> 8; }
int window_of(uint w) { return int(w >> 4 & 15u); }
int shift_of(uint w) { return int(w & 15u) * 2; }
uint now_age() { return uint(pc.turn) >> 5 & 63u; }

float pow2(int e) { return e < -126 ? 0.0 : uintBitsToFloat(uint(min(e, 127) + 127) << 23); }     // exp2 is only nearly right on some chips
int exponent(float v) { return int(floatBitsToUint(v) >> 23 & 255u) - 127; }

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

// What a pixel sees: two words.
// x: where. 6 + 6 bits: where inside the pixel. 16 bits: how deep. So a point does not drift when it is carried from picture to picture, and does not stick to the screen.
#define LIT (1u << 28)          // the sun reaches it
#define LENT (1u << 29)         // its light comes from a new pixel beside it: ask the sun when there is time
#define BY_HAND (1u << 30)      // a hand has been here: fill.comp does not know what lies beside it
// y: 9 + 9 bits: direction, 3 bits: shade of the stone, 6 bits: light from the stone around, and marks:
#define UNLIT (1u << 27)        // nobody asked the sun yet
#define POOR (1u << 28)         // only nearly right: a filled crack, or detail that was still missing. To be looked at again soon
#define GUESS (1u << 29)        // no ray was here yet: copied from beside it, so that the picture is never empty
#define EMPTY (1u << 30)        // sees the sky
#define STALE (1u << 31)        // a hand has changed the stone here since: the next ray starts at the eye, since the new stone may stand before the old one
#define GLOW_AT 21
#define SUN_ITSELF 63u          // instead of the light from around: this pixel sees the sun

vec2 folded(vec3 n) {
    n /= abs(n.x) + abs(n.y) + abs(n.z);
    vec2 e = n.z >= 0.0 ? n.xy : (1.0 - abs(n.yx)) * vec2(n.x >= 0.0 ? 1.0 : -1.0, n.y >= 0.0 ? 1.0 : -1.0);
    return clamp(e * 0.5 + 0.5, 0.0, 1.0);
}
vec3 unfolded(vec2 e) {
    e = e * 2.0 - 1.0;
    vec3 n = vec3(e, 1.0 - abs(e.x) - abs(e.y));
    float t = max(-n.z, 0.0);
    n.xy += vec2(n.x >= 0.0 ? -t : t, n.y >= 0.0 ? -t : t);
    return normalize(n);
}
uint pack_look(vec3 n) { uvec2 q = uvec2(folded(n) * 2047.0 + 0.5); return q.x | q.y << 11; }                                     // of a node
vec3 direction(uint l) { return unfolded(vec2(l & 2047u, l >> 11 & 2047u) / 2047.0); }
uint pack_side(vec3 n, uint shade) { uvec2 q = uvec2(folded(n) * 511.0 + 0.5); return q.x | q.y << 9 | (shade & 7u) << 18; }      // of a pixel
vec3 side_of(uint y) { return unfolded(vec2(y & 511u, y >> 9 & 511u) / 511.0); }
float stone_of(uint y) { return 0.45 + float(y >> 18 & 7u) * 0.014; }                                                             // how much light the stone gives back
// The light of the stars, about a thousandth of the sun's, and more from the side where the band of the galaxy is: low above the ground where one begins, a quarter turn from the sun.
// A ray that bounces off the ground and meets no stone brings it back: starlight(where the ray goes).
const vec3 BAND = vec3(-0.117, -0.312, 0.943);
float starlight(vec3 d) { float side = 0.5 + 0.5 * dot(d, BAND); return 0.0003 + 0.0024 * side * side; }
// A part of it reaches every place, even one in the deepest pit, and more the more the ground there faces the band. The sun stands low, so far down nearly every second place lies in
// shadow. The bounced light is measured for a patch, not for a pixel, so such a place would be one flat gray. This light grazes the slopes that lie in shadow, and their bumps are seen.
float star_shape(vec3 n) { return 0.0002 + 0.005 * max(dot(n, BAND) + 0.2, 0.0); }
#define BOUNCED 0.5                                                                                                              // the same on average

// Light from around, as part of the light of the sun: 62 steps, each 16 % brighter than the one before, from all of it down to a 7,000th, which is less than the stars give. (They
// ended at a 2,000th first, and pits by starlight were full of black dots.) dice: 0 to 1, so that the steps cannot be seen.
uint pack_glow(float e, float dice) { return uint(clamp(log2(max(e, 1e-9)) * 4.75 + 62.0 + dice, 0.0, 62.0)); }
float glow_of(uint y) { uint c = y >> GLOW_AT & 63u; return c == 0u ? 0.0 : exp2((float(c) - 62.0) / 4.75); }

// How deep: 2,048 steps for each doubling (0.03 %) up to 2^28 units of the camera, a unit being a 256th to a 512th of the way to the nearest stone. Behind that only 80:
// what is a million times farther than the ground does not move. FARTHEST is where the numbers for it end. Out of a steep pit deep down one sees ground that is 10^700 times as far
// away: it gets this number, and rays may begin there (so it lies below 1e29, SKY). Its place is not known then, so ray.comp tells sun.comp
// where it is: in the same picture, the window in bits 26 to 29 of the list, and how deep in units of that window in the place of the depth.
#define FARTHEST 4e28
#define BEYOND 3.5e28
#define AWAY 1.0995116e12                                                        // 2^40, about 10^9 times as far as the ground below. The tests do not ask how far it is out there, only if it is stone and if it is lit
uint depth_code(float deep) { float l = log2(clamp(deep, 1.0, FARTHEST)); return uint(l < 28.0 ? l * 2048.0 : 57344.0 + (l - 28.0) * 80.0); }
float depth_from(uint c) { return exp2(c < 57344u ? (float(c) + 0.5) / 2048.0 : 28.0 + (float(c - 57344u) + 0.5) / 80.0); }
uint pack_where(float deep, vec2 inside) { uvec2 q = uvec2(clamp(inside, 0.0, 0.999) * 64.0); return depth_code(deep) << 12 | q.y << 6 | q.x; }
float deep_of(uint w) { return depth_from(w >> 12 & 65535u); }
vec2 inside_of(uint w) { return (vec2(w & 63u, w >> 6 & 63u) + 0.5) / 64.0; }

// A place `at` (seen from the eye, units of the camera) lies in the smallest window that holds it: there the rays looked for it. r: the place in units of that window.
int window_with(vec3 at, out vec3 r) {
    vec3 first = at * cameras[pc.now].home.x;
    int j = 0, last = int(P.windows) - 1;
    for (; j < last; j++) {
        r = first * P.win[j].over;
        uvec3 eye = P.win[j].eye;
        if (all(greaterThan(r, 8.0 - vec3(eye))) && all(lessThan(r, vec3(~eye) - 8.0)) && dot(r, r) < 4.0e18) return j;
    }
    r = first * P.win[j].over;
    return j;
}
uvec3 cell_at(int j, vec3 r) {                                                    // the cell of window j that holds a place, seen from the eye
    uvec3 eye = P.win[j].eye;
    return mix(eye - uvec3(ceil(-min(r, 0.0))), eye + uvec3(max(r, 0.0)), greaterThanEqual(r, vec3(0.0)));
}

// The words in `blocks`: the nearest wins. 15 bits: how deep, half as fine as above. 8 + 8 bits: which old pixel, counted from the one that would be here anyway.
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
