// Room for new nodes at the head of the ring, side by side. LAST: there is none. Freed nodes are all zero.
// `most`: so full the ring may get. New nodes leave a part of it free, or sweep.comp would have no place for what it wants to keep.
uint room_for(uint many, uint most) {
    many = (many + 3u) & ~3u;
    uint size = RING_SIZE;
    for (int again = 0; again < 3; again++) {
        if (control.head - control.tail + many > most) return LAST;
        uint first = atomicAdd(control.head, many);
        if (first + many > control.tail + size) return LAST;                    // many threads at once: this one came too late
        first %= size;
        if (first + many <= size) return RING_FROM + first;                     // else it would go over the end of the memory: leave that bit out
    }
    return LAST;
}
