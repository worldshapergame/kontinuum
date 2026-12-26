#version 450
// Stage 0: the small picture, enlarged to the screen, with a gentle sharpening. Five reads for each pixel, as a simple upscaler needs.
layout(location = 0) in vec2 at;
layout(location = 0) out vec4 colour;
layout(binding = 12) uniform sampler2D picture;
void main() {
    vec2 one = 1.0 / vec2(textureSize(picture, 0));
    vec3 m = texture(picture, at).rgb, a = texture(picture, at + vec2(one.x, 0.0)).rgb, b = texture(picture, at - vec2(one.x, 0.0)).rgb,
         c = texture(picture, at + vec2(0.0, one.y)).rgb, d = texture(picture, at - vec2(0.0, one.y)).rgb;
    vec3 low = min(m, min(min(a, b), min(c, d))), high = max(m, max(max(a, b), max(c, d)));
    colour = vec4(clamp(m + (4.0 * m - a - b - c - d) * 0.12, low, high), 1.0);
}
