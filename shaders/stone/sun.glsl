// Stage 1: does the sun reach a place? It is `at` from the eye, in units of band i, n is the way out of the stone, size a pixel there. The ray itself goes through four bands, that is
// 2^32 times as far as a grain that it starts from. Whatever stands farther away covers the sun for the whole picture or for nothing of it: far.comp knows that.
bool sun_reaches(int i, vec3 at, vec3 n, float size, bool other, out Found f) {
#ifdef THIN_SUN
    float wide = 4.0 * cameras[pc.now].ahead.w;
#else
    float wide = max(4.0 * cameras[pc.now].ahead.w, 0.0093);                     // the sun is a disc half a degree wide: far away, larger cells are fine enough
#endif
    // 4 pixels off the ground, so that the ray does not meet the cell it starts from. Its cells may be 4 pixels large.
    f = walk(i, at + n * (11.0 * size + 3.0), SUN, 0.0, 4.0 * size, wide, 4, other);
    if (found(f)) return (nodes[f.node].w & HOT_NODE) != 0u;
    return i + 4 >= int(control.sun_free_from);
}
