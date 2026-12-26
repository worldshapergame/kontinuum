// Stage 0, shared by every shader: the buffers, the camera, and where a pixel lies in memory.
// One set of bindings for everything, so the C layer binds once and never again.
// A shader that writes into a buffer says so before it includes this file: #define FAR_W and so on. All others are only read.

// The world is a cube of 2^32 units, one unit is 2^-11 m (about half a millimetre). A node splits it into 4 x 4 x 4 cells, 16 times over.
// x, y: which of the 64 cells hold something. z: state, or where its children begin. w: its direction and shade.
#define NEW 0u          // nobody has worked it out yet
#define ASKED 1u        // on the list of things to make
#define LAST 2u         // worked out, and its cells are as small as a pixel: it has no children
#define FIRST_CHILD 16u // z from here on: number of its first child

#ifndef NODES_W
#define NODES_W readonly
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
#ifndef LIT_W
#define LIT_W readonly
#endif
#ifndef BOXES_W
#define BOXES_W readonly
#endif
#ifndef MARKS_W
#define MARKS_W readonly
#endif
#ifndef TOLD_W
#define TOLD_W readonly
#endif

layout(std430, binding = 0) NODES_W buffer Nodes { uvec4 nodes[]; };
#ifdef TWO_NAMES
layout(std430, binding = 1) NODES_W buffer Raw { uint raw[]; };                       // the same memory again, for single words. Only as in 0.1.0
#endif

layout(std430, binding = 2) CONTROL_W buffer Control {
    uint nodes_used, asked, nodes_full, asked_lost;                             // asked: how many entries `wish` has
    uint make_x, make_y, make_z, make_count;                                    // groups for make.comp
    uint box_corners, box_count, box_first, box_base;                           // for drawing the boxes
    uint made, spare0, spare1, spare2;
} control;
layout(std430, binding = 3) WISH_W buffer Wishes { uvec4 wish[]; };                  // xyz: a place inside the cell, w: pack_node
layout(std430, binding = 4) FAR_W buffer Far { float far[]; };                      // two pictures: how far each pixel sees; SKY for nothing
layout(std430, binding = 5) LOOK_W buffer Look { uint look[]; };                     // two pictures: direction and shade of what it sees
layout(std430, binding = 6) BLOCKS_W buffer Blocks { uint blocks[]; };                 // for each block of pixels: where a ray may start
layout(std430, binding = 7) LIT_W buffer Shade { float lit[]; };                    // for each 2 x 4 pixels: does the sun reach it?
layout(std430, binding = 8) BOXES_W buffer Boxes { uvec4 boxes[]; };                  // xyz: corner, w: pack_node
layout(std430, binding = 9) MARKS_W buffer Marks { uint marks[]; };                   // for each node: the picture that last put it on the list of boxes
layout(std430, binding = 10) TOLD_W buffer Told { uint told[]; };                    // numbers for the processor

struct Camera { ivec4 eye; vec4 right, up, ahead; };                          // eye: units. right, up, ahead: the last word of `ahead` is the size of a pixel
layout(std140, binding = 13) uniform Cameras { Camera cameras[128]; };

layout(push_constant) uniform Push {
    int now, before;            // which camera
    int width, height;          // of the picture, multiples of 8
    int at_now, at_before;      // where the two pictures begin in `far` and `look`
    int turn;                   // counts pictures
    int flags;
    float reach;                // how far the eye will move while this tree is used, in units
    float a, b, c;
} pc;

#define SKY 1e30
#ifndef BLOCK
#define BLOCK 2             // way 2: blocks of 4 x 4 pixels. 1: of 2 x 2
#endif

// A node and the size of its cells (2^shift) in one word. The size lies in the low 4 bits, so the top bit is never set.
// 0.1.0 had it in the top 4 bits. On the Adreno 810 the tree then ended at its second node and the picture stayed gray. 0.1.1 tried it again on the phone
// (rays::why): the size in the top bits alone gives 2 nodes, the second name for the tree (`raw`) alone gives 7, as it should. So never use the top bit here.
#ifndef SIZE_ON_TOP
uint pack_node(uint node, int shift) { return node << 4 | uint(shift) >> 1; }
uint node_of(uint w) { return w >> 4; }
int shift_of(uint w) { return int(w & 15u) * 2; }
#else
uint pack_node(uint node, int shift) { return node | uint(shift) >> 1 << 28; }
uint node_of(uint w) { return w & 0x0fffffffu; }
int shift_of(uint w) { return int(w >> 28) * 2; }
#endif

int place(ivec2 p) {            // 8 x 8 pixels lie together
    ivec2 t = p >> 3;
    return (t.y * (pc.width >> 3) + t.x) * 64 + (p.y & 7) * 8 + (p.x & 7);
}
vec3 look_along(Camera c, vec2 pixel) {
    vec2 s = (pixel - vec2(pc.width, pc.height) * 0.5) * c.ahead.w;
    return normalize(c.ahead.xyz + c.right.xyz * s.x - c.up.xyz * s.y);
}

uint pack_look(vec3 n, uint shade) {                                            // octahedral, 12 bits each
    n /= abs(n.x) + abs(n.y) + abs(n.z);
    vec2 e = n.z >= 0.0 ? n.xy : (1.0 - abs(n.yx)) * vec2(n.x >= 0.0 ? 1.0 : -1.0, n.y >= 0.0 ? 1.0 : -1.0);
    uvec2 q = uvec2(clamp(e * 0.5 + 0.5, 0.0, 1.0) * 4095.0 + 0.5);
    return q.x | q.y << 12 | (shade & 255u) << 24;
}
vec3 direction(uint l) {
    vec2 e = vec2(l & 4095u, l >> 12 & 4095u) / 4095.0 * 2.0 - 1.0;
    vec3 n = vec3(e, 1.0 - abs(e.x) - abs(e.y));
    float t = max(-n.z, 0.0);
    n.xy += vec2(n.x >= 0.0 ? -t : t, n.y >= 0.0 ? -t : t);
    return normalize(n);
}
