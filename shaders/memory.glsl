// Places for nodes. Children of one node lie side by side, in a block of 8, 16, ... 64 places. A block that nobody needs goes on a pile, one pile for each size, and the next
// node takes it from there. In one step of the picture blocks are only taken, in another only given back: so two threads never fight for one.
uint most_nodes() { return uint(nodes.length()); }
uint size_of(uint many) { return (many + 7u) / 8u - 1u; }                                // 0 to 7
const uint PILE[8] = { 0u, 840u, 1260u, 1540u, 1750u, 1918u, 2058u, 2178u };            // 840 (1 + 1/2 + 1/3 ...): each pile is so high that all of the memory fits on it
uint pile(uint size) { return (most_nodes() / 6720u + 1u) * PILE[size]; }
#define TRASH 262144u
uint trash_at(uint i) { return (most_nodes() / 6720u + 1u) * 2283u + (i & (TRASH - 1u)); }
#ifdef TAKES
uint take_block(uint many) {                               // 0: the memory is full
    uint size = size_of(many), at = 0u, places = size * 8u + 8u;
    if (int(control.free_blocks[size]) > 0) {
        int i = int(atomicAdd(control.free_blocks[size], 0xffffffffu)) - 1;             // plan.comp puts it right when this goes below 0
        if (i >= 0) at = frees[pile(size) + uint(i)];
    }
    if (at == 0u && control.nodes_used + 65536u <= most_nodes()) at = atomicAdd(control.nodes_used, places);
    if (at == 0u) { control.nodes_full = 1u; return 0u; }
    atomicAdd(control.in_use, places);
    return at;
}
void throw_away(uint first, uint many) { frees[trash_at(atomicAdd(control.trash_to, 1u))] = first << 7 | many; }          // with everything below it
#endif
#ifdef GIVES
void give_block(uint first, uint many) {
    uint size = size_of(many), i = atomicAdd(control.free_blocks[size], 1u);
    frees[pile(size) + i] = first;
    atomicAdd(control.in_use, 0xffffffffu - (size * 8u + 7u)); atomicAdd(control.swept, size * 8u + 8u);
}
#endif
