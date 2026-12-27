// Memory for the children of nodes. They lie together, and there are 1 to 64 of them, so groups come in eight sizes. What nobody has looked at for a while goes back (gc.comp).
// make.comp only takes, gc.comp only gives, and never at the same time: so one number for each size is enough.
const uint SLOTS_OF[8] = uint[8](4u, 8u, 12u, 16u, 24u, 32u, 48u, 64u);
const uint PART_OF[8] = uint[8](0u, 48u, 72u, 88u, 100u, 108u, 114u, 118u);       // where the free ones of each size are listed in `heap`: so many 192ths of the number of nodes
uint class_of(uint many) { return many <= 4u ? 0u : many <= 8u ? 1u : many <= 12u ? 2u : many <= 16u ? 3u : many <= 24u ? 4u : many <= 32u ? 5u : many <= 48u ? 6u : 7u; }
uint pool() { return uint(nodes.length()); }
#define ORPHANS (pool() / 192u * 121u)          // groups that were cut off by a stroke: where one begins, how many. 256: whatever hangs on it, too
#define RING (pool() / 32u)                     // so many of them
#define EDITS (ORPHANS + RING * 2u)             // nodes that a stroke touches, two lists: this level and the next one. Four words each, as a wish
#define MOST_EDITS 8192u

uint times_in(uvec4 n) { return uint(bitCount(n.x) + bitCount(n.y)); }            // how many children a node has
#define AGE_AT 25
uint stamp() { return uint(HERE.memory.x) << AGE_AT; }

#ifdef TAKES
void orphan(uint first, uint many, bool all) {
    uint i = atomicAdd(control.orphans, 1u);
    if (i - control.orphans_done >= RING) { atomicAdd(control.edit_lost, 1u); return; }
    i = ORPHANS + (i & RING - 1u) * 2u;
    heap[i] = first; heap[i + 1u] = many | (all ? 256u : 0u);
}
uint take_group(uint many) {                    // 0: nothing is left
    uint c = class_of(many), size = SLOTS_OF[c];
    if (control.free[c] > 0) {
        int i = atomicAdd(control.free[c], -1);
        if (i > 0) { atomicAdd(control.live, size); return heap[pool() / 192u * PART_OF[c] + uint(i) - 1u]; }
    }
    if (control.nodes_used + size <= pool()) {
        uint first = atomicAdd(control.nodes_used, size);
        if (first + size <= pool()) { atomicAdd(control.live, size); return first; }
    }
    for (uint k = c + 1u; k < 8u; k++) if (control.free[k] > 0) {                 // a larger one, and the rest of it goes back
        int i = atomicAdd(control.free[k], -1);
        if (i <= 0) continue;
        uint first = heap[pool() / 192u * PART_OF[k] + uint(i) - 1u], left = SLOTS_OF[k] - size, at = first + size;
        atomicAdd(control.live, SLOTS_OF[k]);
        for (int j = 7; j >= 0 && left > 0u; j--) while (left >= SLOTS_OF[j]) { orphan(at, SLOTS_OF[j], false); at += SLOTS_OF[j]; left -= SLOTS_OF[j]; }
        return first;
    }
    control.nodes_full = 1u;
    return 0u;
}
#endif
#ifdef GIVES
void give_group(uint first, uint many) {
    uint c = class_of(many), size = SLOTS_OF[c];
    for (uint k = 0u; k < size; k++) nodes[first + k] = uvec4(0u);
    int i = atomicAdd(control.free[c], 1);
    heap[pool() / 192u * PART_OF[c] + uint(max(i, 0))] = first;
    atomicAdd(control.live, uint(-int(size)));
    atomicAdd(control.freed, size);
}
#endif
