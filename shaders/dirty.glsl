// The newest pieces of strokes, which the tree does not know yet: a ball that went from dirty[2 k] to dirty[2 k + 1]. In steps of the first window, seen from the eye.
float to_dirty(int k, vec3 p) {                 // how far is p outside of it? Below 0: inside
    vec4 a = HERE.dirty[k * 2];
    vec3 d = HERE.dirty[k * 2 + 1].xyz - a.xyz, q = p - a.xyz;
    float l = dot(d, d);
    return length(q - d * (l > 0.0 ? clamp(dot(q, d) / l, 0.0, 1.0) : 0.0)) - a.w;
}
// Does it reach a cell, 2 h wide, with its middle at r? In steps of this window.
bool near_new(int window, vec3 r, float h) {
    float s = exp2(16.0 * float(min(window, 6)));
    for (int k = 0; k < HERE.strokes.x; k++) if (to_dirty(k, r * s) < 0.04 * HERE.dirty[k * 2].w + 1.8 * h * s + 1.0) return true;
    return false;
}
