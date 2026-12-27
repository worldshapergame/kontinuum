// The memory for nodes. Children of a node lie together in a block: first its head, then 1 to 64 nodes. Blocks have 17 sizes: 4, 8 ... 68 places.
// A new block comes from the stack of free ones, or from the end of the memory. sweep.comp puts blocks back that nobody has looked at for long. So one can go on for ever.
// Nobody takes and puts back at the same time: sweep.comp has its own moment at the beginning of a picture.
// The head: x: whose children these are. y: the size, and one of these marks.
#define FREE 256u               // nobody uses it
#define WAITING 512u            // and it lies on the stack

uint make_room(uint many, uint parent) {                                        // gives back the number of the first child, or 0: the memory is full
    uint size = (many >> 2) + 1u;                                               // with its head, in steps of 4 places
    int i = atomicAdd(rooms[size], -1);
    uint head;
    if (i > 0 && i <= STACK) head = uint(rooms[SIZES + size * STACK + uint(i) - 1u]);
    else {
        head = atomicAdd(control.nodes_used, size * 4u);
        uint b = atomicAdd(control.blocks, 1u);
        if (head + size * 4u > uint(nodes.length()) || ALL_BLOCKS + b >= uint(rooms.length())) { control.nodes_full = 1u; return 0u; }
        rooms[ALL_BLOCKS + b] = int(head);
    }
    atomicAdd(control.live, size * 4u);
    nodes[head] = uvec4(parent, size, 0u, 0u);
    return head + 1u;
}
