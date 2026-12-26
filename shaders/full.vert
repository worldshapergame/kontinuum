#version 450
// Stage 0: one triangle over the whole screen.
layout(location = 0) out vec2 at;
void main() { at = vec2(gl_VertexIndex & 1, gl_VertexIndex >> 1) * 2.0; gl_Position = vec4(at * 2.0 - 1.0, 0.0, 1.0); }
