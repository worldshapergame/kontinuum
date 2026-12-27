// Stage 1: rays and the strokes of the brush, without the tree.
// How near does the ray from r along d (length 1), up to `far`, come to the axis of a line? In sizes of the line.
float beside(Line l, vec3 r, vec3 d, float far) {
    float s = abs(l.to.w), run = min(far / s, 1e6);
    if (any(greaterThan(abs(l.to.xyz + r), vec3(1e6 * s)))) return 1e6;          // smaller than any pixel
    vec3 v = (l.to.xyz + r) / s, a = l.along.xyz;                                // from the place on the line that is nearest to the eye
    float low = l.how.z / s, most = l.how.w / s, along_it = dot(a, d), across = max(1.0 - along_it * along_it, 1e-6);
    float t = clamp((along_it * dot(v, a) - dot(v, d)) / across, 0.0, run), on = clamp(dot(v + d * t, a), low, most);
    t = clamp(dot(a * on - v, d), 0.0, run);
    on = clamp(dot(v + d * t, a), low, most);
    return length(v + d * t - a * on);
}
#define IN_IT 0.86                                                              // nearer than this: inside, whatever its waves do
