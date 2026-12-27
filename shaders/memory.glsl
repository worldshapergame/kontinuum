// Memory for the stone, given away in blocks of 4 to 64 nodes. What nobody looks at any more comes back (sweep.comp) and waits in 16 stacks, one for each size.
// Blocks are only taken in one pass and only given back in another, so the stacks need no locks.
#define STACK (uint(spare.length()) / 16u)
uint size_of(uint many) { return (many + 3u) / 4u; }                              // 1 to 16: so many times 4 nodes
uint take_block(uint many) {                                                     // its first node, or 0: the memory is full. All its nodes are empty
    uint k = size_of(many);
    int left = atomicAdd(control.spare_count[k - 1u], -1);
    if (left > 0) { atomicAdd(control.live, k * 4u); return spare[(k - 1u) * STACK + uint(left) - 1u]; }
    atomicAdd(control.spare_count[k - 1u], 1);
    uint first = atomicAdd(control.nodes_used, k * 4u);
    if (first + k * 4u <= uint(nodes.length())) { atomicAdd(control.live, k * 4u); return first; }
    atomicAdd(control.nodes_used, 0u - k * 4u);
    control.nodes_full = 1u;
    return 0u;
}
bool give_block(uint first, uint many) {                                         // false: no room to remember it. It stays where it is until the next time
    uint k = size_of(many);
    int at = atomicAdd(control.spare_count[k - 1u], 1);
    if (at < 0 || uint(at) >= STACK) { atomicAdd(control.spare_count[k - 1u], -1); return false; }
    spare[(k - 1u) * STACK + uint(at)] = first;
    atomicAdd(control.live, 0u - k * 4u); atomicAdd(control.freed, k * 4u);
    return true;
}
