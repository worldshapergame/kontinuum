// A stroke changes a node that is there already (make.comp, EDIT). Its cells that the stroke reaches are worked out anew, the others stay. Then it gets a new group of children: the
// old ones that are still right are taken along. In large cells the children themselves go on the list for the next level. In cells much smaller than the brush they are thrown
// away: the rays of this picture ask for them again, as for any stone.
shared uint touched[2];
uint next_list() { return EDITS + uint(1 - (pc.flags & 1)) * MOST_EDITS * 4u; }
void change(uint node, int window, float c, int cell, uvec3 corner, uint looks, bool deeper) {
    uvec4 was = nodes[node];
    bool fresh = was.z < LAST;
    if (fresh) { was = uvec4(0u, 0u, LAST, 0u); touched[0] = touched[1] = ~0u; }
    uvec2 now = uvec2(mask[0], mask[1]) & uvec2(touched[0], touched[1]) | was.xy & ~uvec2(touched[0], touched[1]);
    uint many = uint(bitCount(now.x) + bitCount(now.y)), first = 0u;
    bool had = was.z >= FIRST_CHILD, on = (pc.flags & 2) == 0;                    // on: there is a next level
    if (many > 0u && (had || fresh && deeper)) first = take_group(many);
    float brush = 1e30;
    for (int k = 0; k < HERE.strokes.x; k++) brush = min(brush, HERE.dirty[k * 2].w);
    bool drop = c * exp2(16.0 * float(min(window, 6))) <= brush * 0.0625;
    uint rank = 0u, old = 0u;
    for (uint k = 0u; k < 64u; k++) {
        uint bit = 1u << (k & 31u);
        bool is = (now[k >> 5] & bit) != 0u, was_there = had && (was[k >> 5] & bit) != 0u, new = (touched[k >> 5] & bit) != 0u;
        uvec4 child_was = was_there ? nodes[was.z + old] : uvec4(0u);
        if (was_there) nodes[was.z + old++] = uvec4(0u);                        // else gc.comp would meet the same children twice
        if (is && first != 0u) {
            uint to = first + rank++;
            uvec4 v = child_was;
            if (new && drop || !was_there) {
                if (child_was.z >= FIRST_CHILD) orphan(child_was.z, times_in(child_was), true);
                v = uvec4(0u, 0u, NEW, stamp());
            }
            if (new && !drop && on && (v.z >= LAST || !was_there)) {
                uint i = atomicAdd(control.edits_next, 1u);
                if (i < MOST_EDITS) {
                    if (!was_there) v.z = ASKED;
                    uvec4 w = pack_wish(to, corner + (uvec3(k & 3u, k >> 2 & 3u, k >> 4) << cell), cell, window);
                    uint at = next_list() + i * 4u;
                    heap[at] = w.x; heap[at + 1u] = w.y; heap[at + 2u] = w.z; heap[at + 3u] = w.w;
                } else atomicAdd(control.edit_lost, 1u);
            }
            nodes[to] = v;
        } else if (child_was.z >= FIRST_CHILD) orphan(child_was.z, times_in(child_was), true);
    }
    if (had) orphan(was.z, old, false);
    nodes[node] = uvec4(now, first != 0u ? first : LAST, looks);
}
