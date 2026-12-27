// Stage 1: does the sun reach a place? It is `at` from the eye, in units of band i, n is the way out of the stone, size a pixel there. The ray itself goes through four bands, that is
// 2^32 times as far as a grain that it starts from. Whatever stands farther away covers the sun for the whole picture or for nothing of it: far.comp knows that.
bool sun_reaches(int i, vec3 at, vec3 n, float size, out Found f) {
#ifdef THIN_SUN
    float wide = 4.0 * cameras[pc.now].ahead.w;
#else
    float wide = max(4.0 * cameras[pc.now].ahead.w, 0.0093);                     // the sun is a disc half a degree wide: far away, larger cells are fine enough
#endif
    // Off the ground, so that the ray does not meet the cell it starts from. Its cells may be 4 pixels large. Where the hand was, grooves may be narrower than that: there it looks closer,
    // or their sunny edges would be black.
    float cells = bands[band_at(i)].hand.y != 0u ? clamp(pc.fine, 1.8, 4.0) : 4.0;
    f = walk(i, at + n * (2.75 * cells * size + 3.0), SUN, 0.0, cells * size, wide, 4);
    if (found(f)) return (nodes[f.node].w & HOT_NODE) != 0u;
    return i + 4 >= int(control.sun_free_from);
}
