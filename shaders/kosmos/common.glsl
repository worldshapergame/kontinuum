// Stage 1, shared by every shader of the kosmos: the buffers, the windows, the camera, and where a pixel lies in memory. The words of Stage 0 (shaders/common.glsl) mean the
// same here, unless something is said about them.
//
// Places. The world is a cube of 2^256 units; a unit is 2^-160 m. The processor knows all places exactly (native/kosmos.cpp). Here there are windows, one inside the other: window g
// is a cube of 2^32 steps around the eye, and one of its steps is 2^(16 g) units. Window 14 is the whole world. A ray is in the window where its distance is 2^13 to 2^29 steps.
//
// Lengths have three measures: steps of a window; `far units` of 2^128 units, in which every length fits into a float; and for the depth of a pixel the logarithm of
// `picture units` of 2^base units, chosen so that the nearest stone is about 8192 to 16384 of them away.
//
// The tree is one tree from the whole world down to the finest cell. A node splits its cube into 4 x 4 x 4 cells. x, y: which of the 64 cells hold something. z: state, or where its
// children begin. w: its direction. The memory has two halves. New nodes go into one of them. What rays still need from the other one is copied over, the rest is forgotten.
#define NEW 0u          // nobody has worked it out yet
#define ASKED 1u        // on the list of things to make
#define LAST 2u         // worked out, and its cells were as small as a pixel: it has no children
#define SPLIT 3u        // was LAST, but the eye came nearer: on the list to get children
#define TABLE 4u        // the top of a window: its 64 children are in control.table
#define MOVED 5u        // only while blocks are copied: this node lies in the other half now, at w
#define FIRST_CHILD 16u // z from here on: number of its first child
#define COPY (1u << 30) // its children lie in the old half and are on the list to be copied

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
#ifndef KNOWN_W
#define KNOWN_W readonly
#endif
#ifndef LIGHT_W
#define LIGHT_W readonly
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
layout(std430, binding = 1) SEEN_W buffer Seen { uvec2 seen[]; };                    // two pictures: x: pack_where, y: look and marks
layout(std430, binding = 2) CONTROL_W buffer Control {
    uint nodes_used, asked, nodes_full, asked_lost;                             // nodes_used: in the half that is filled now
    uint make_x, make_y, make_z, make_count;
    uint ray_x, ray_y, ray_z, rays;
    uint sun_x, sun_y, sun_z, suns;
    uint made, holes, poor, cracks;
    uint edited, checks, missing, load;                                         // edited: nodes that a change of the stone made anew in this picture
    uint bounce_x, bounce_y, bounce_z, bounces;                                 // for bounce.comp
    uint copy_x, copy_y, copy_z, copies;                                        // for copy.comp: blocks of children that move to the new half
    uint edit_x, edit_y, edit_z, edit_to;                                       // for edit.comp: its list goes from edit_from to edit_to
    uint edit_from, half_size, edit_end, copied;                                // half_size: nodes in each half of the memory. copied: blocks that move in this picture
    uint thick_x, thick_y, thick_z, thicks;
    uint lent, late, make_first, make_most;
    uint fill_x, fill_y, fill_z, fills;
    uint scouts, scouts_missing, glow, glows;                                   // glow / glows: how bright the picture is
    uint tiles_new, asked_light, make_light, take_first, take_light, take_late, searched, spare;      // tiles_new: places that know little about their light yet. asked_light: wishes of the light rays. take_*: so many of each kind are made. searched: how often a ray looked for the ground by the rule
    uint path[256];                                                             // the nodes around the eye: path[16 g + k] has cells of 2^2k steps of window g
    uint path_low[16];                                                          // down to 2^this
    uint table[1024];                                                           // table[64 g + cell]: the node in each of the 64 largest cells of window g. 0: nothing there, GAP: not made yet
} control;
#define GAP (1u << 30)
layout(std430, binding = 3) WISH_W buffer Wishes { uvec4 wish[]; };                  // xyz: a place inside the cell, w: pack_node
#define WISH_PART min(uint(wish.length()) / 4u, uint(pc.wishes))                      // so many fit into each of the two parts: urgent ones, and those that can wait
#define AT_LATE (uint(wish.length()) / 4u)
#define AT_LIGHT (uint(wish.length()) / 8u * 3u)                                      // half of the second part: urgent wishes of light rays. The rays of the eye ask first, and they must not take everything
#define HALF_PART min(uint(wish.length()) / 8u, uint(pc.wishes))
#define AT_COPY (uint(wish.length()) / 2u)                                            // third part: what copy.comp shall do
#define AT_EDIT (uint(wish.length()) / 4u * 3u)                                       // fourth part: the list of edit.comp
layout(std430, binding = 4) KNOWN_W buffer Known { uvec2 known[]; };                 // for each node: the light that comes to it from the stone and the sky around it (light.glsl)
layout(std430, binding = 5) LIGHT_W buffer Light { uint light_at[]; };               // for each tile of 4 x 4 pixels two words: its light. Behind them the list for bounce.comp
#define AT_BOUNCE uint(pc.most / 8)
#define MOST_BOUNCES uint(pc.most / 32)
layout(std430, binding = 6) BLOCKS_W buffer Blocks { uint blocks[]; };                 // for each pixel: which old one lands here
layout(std430, binding = 9) LIST_W buffer List { uint list[]; };                      // four lists: AT_* below
#define AT_SUN uint(pc.most)
#define AT_THICK uint(pc.most * 2)
#define AT_START uint(pc.most * 2 + pc.most / 64)
layout(std430, binding = 10) TOLD_W buffer Told { uint told[]; };                    // numbers for the processor

// What the processor worked out for this picture (`Header` in native/kosmos.cpp), and the lines that everything is made of.
struct Window { uvec4 eye; vec4 part; uvec4 low, high; };                       // the eye: whole steps and the rest. low, high: where the window begins, in 2^30 steps, 64 bits
struct Line { vec4 to, along, how; };                                           // to: from the nearest place on it to the eye, and its size (below 0: it carves). along: its way, and how high the eye is over it.
                                                                                // how: the same height over its long waves (c), and where along it the eye is: over, low, most
layout(std430, binding = 7) readonly buffer World {
    vec4 sun, up, glow;                                                         // ways to the sun, away from the stone, and to the bright middle of the galaxy
    ivec4 base;                                                                 // base; the finest window; the longest wave that bends near the eye; pictures since the stone changed
    uvec4 count;                                                                // lines, groups, supers, changed lines
    vec4 light;                                                                 // how bright; how many rays a place remembers; 1; how far everything but the sun reaches from the middle of the stone
    vec4 lamp[2];                                                               // sun and stone on the picture: x, y, radius in pixels, how bright
    vec4 start;                                                                 // how near the nearest stone is: in steps of the finest window, in far units; 1: the eye is in the stone; how far the eye moved since the last picture, far units
    Window windows[16];
    vec4 waves[192];                                                            // all waves longer than 2^k units together, at the eye: their slope, and their height against those of base.z, in 2^k units
    Line changed[8];                                                            // always two: a line as it was before this picture (size 0: there was none), and as it is now
    vec4 supers[64], groups[4096];                                              // balls around 4096 and around 64 lines. Below 0: nothing in it
    Line lines[];
} world;

struct Camera { ivec4 eye; vec4 right, up, ahead, move[3], back[3]; };             // eye: base of this picture, and how much more that is than for the picture before
layout(std140, binding = 13) uniform Cameras { Camera cameras[64]; };

layout(push_constant) uniform Push {
    int now, before, width, height, at_now, at_before, turn;
    int flags;                  // 16: no picture before. 256: every second new pixel gets no ray. 512: the second half of the memory is filled now. 1024: what lies in the old half is copied. 2048: the halves change now
    float reach, a, b;
    float copies;               // at most so many blocks move to the new half in this picture
    int was_width, was_height, shift_x, shift_y, holes, poor, check, check_at, room, wishes, most;
    float fine;
    int lead_x, lead_y, scouts_x, scout_at;
} pc;

#define SKY 1e30
#define LAST_WINDOW 14
float far_unit(int g) { return exp2(float(16 * g - 128)); }                       // a step of window g in far units

// A node, the window that it was found in, and how wide it is there (2^size steps, 32 is written as 0), in one word. The top bit is never set: the Adreno 810 does not like that.
uint pack_node(uint node, int g, int size) { return node << 8 | uint(g) << 4 | uint(size) >> 1 & 15u; }
uint node_of(uint w) { return w >> 8; }
int window_of(uint w) { return int(w >> 4 & 15u); }
int size_of(uint w) { int s = int(w & 15u) * 2; return s == 0 ? 32 : s; }

int place_in(ivec2 p, int width) {            // 8 x 8 pixels lie together
    ivec2 t = p >> 3;
    return (t.y * (width >> 3) + t.x) * 64 + (p.y & 7) * 8 + (p.x & 7);
}
int place(ivec2 p) { return place_in(p, pc.width); }
uint tile_of(ivec2 p) { return uint(p.y >> 2) * uint(pc.width >> 2) + uint(p.x >> 2); }
vec3 along(Camera c, vec2 pixel) {            // one unit deep
    vec2 s = (pixel - vec2(pc.width, pc.height) * 0.5) * c.ahead.w;
    return c.ahead.xyz + c.right.xyz * s.x - c.up.xyz * s.y;
}

// Direction (octahedral, 11 bits each) and shade (3 bits). What a pixel sees has marks above them.
#define LENT (1u << 25)         // its light comes from a new pixel beside it: ask the sun when there is time
#define LIT (1u << 26)          // the sun reaches it
#define UNLIT (1u << 27)        // nobody asked the sun yet
#define POOR (1u << 28)         // only nearly right: to be looked at again soon
#define GUESS (1u << 29)        // no ray was here yet: copied from beside it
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

// Where the point of a pixel is: how deep (17 bits) and where inside the pixel (7 bits each). The depth is the logarithm of picture units. Up to 2^24 of them it is exact to
// 0.017 %, as in Stage 0. Beyond that, up to 2^242, to 0.5 %: so far away nothing moves against the rest.
uint pack_where(float e, vec2 inside) {
    uvec2 q = uvec2(clamp(inside, 0.0, 0.999) * 128.0);
    e = max(e, 0.0);
    return uint(e < 24.0 ? e * 4096.0 : min(98304.0 + (e - 24.0) * 150.0, 131071.0)) << 14 | q.y << 7 | q.x;
}
float deep_of(uint w) { uint c = w >> 14; return c < 98304u ? (float(c) + 0.5) / 4096.0 : 24.0 + (float(c - 98304u) + 0.5) / 150.0; }       // the logarithm
vec2 inside_of(uint w) { return (vec2(w & 127u, w >> 7 & 127u) + 0.5) / 128.0; }
float near_of(uint w) { uint c = (w >> 16) << 2; return c < 98304u ? float(c) / 4096.0 : 24.0 + float(c - 98304u) / 150.0; }                  // of a word in `blocks`: its lower end

// A distance as a logarithm of picture units: in which window is it, and how many steps there?
int window_at(float e, out float t) {
    float all = e + float(world.base.x);
    int g = clamp(int(floor((all - 13.0) / 16.0)), world.base.y, LAST_WINDOW);
    t = exp2(all - 16.0 * float(g));
    return g;
}
float log_of(int g, float t) { return log2(max(t, 1e-30)) + float(16 * g - world.base.x); }

// The words in `blocks`: the nearest wins. 15 bits: how deep. 8 + 8 bits: which old pixel, counted from the one that would be here anyway.
#define NOBODY 0x7fffffffu
ivec2 usual(ivec2 pixel) { return pixel * ivec2(pc.was_width, pc.was_height) / ivec2(pc.width, pc.height) + ivec2(pc.shift_x, pc.shift_y); }
vec3 carry(Camera c, ivec2 old, uint where) {                                   // xy: the pixel now, z: how deep now (logarithm). Below -1e9: behind the eye
    float e = deep_of(where);
    vec4 p = vec4(vec2(old) + inside_of(where), 1.0, exp2(-e));
    vec3 q = vec3(dot(c.move[0], p), dot(c.move[1], p), dot(c.move[2], p));
    return q.z > 1e-20 ? vec3(q.xy / q.z, e + log2(q.z)) : vec3(0.0, 0.0, -1e10);
}
uint mixed(uvec3 v) {
    uint h = v.x * 0x8da6b343u ^ v.y * 0xd8163841u ^ v.z * 0xcb1ab31fu;
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 13;
    return h;
}

// The ball that holds all stone: where a ray comes into it and where it leaves. from: from the middle of the stone, d: its way, both in far units. False: it never meets it.
bool through_all(vec3 from, vec3 d, out float enters, out float leaves) {
    float size = max(max(abs(from.x), max(abs(from.y), abs(from.z))), world.light.w);
    vec3 v = from / size;
    float r = world.light.w / size, b = dot(v, d), beside = length(v - d * b), all = r + 4e-7;
    if (beside >= all) return false;
    float h = sqrt((all - beside) * (all + beside));
    enters = max((-h - b) * size, 0.0); leaves = (h - b) * size;
    return leaves > 0.0;
}
