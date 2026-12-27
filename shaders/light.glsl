// The light that comes from the stone around. For each tile of 8 x 8 pixels two numbers are kept: how much light comes from everywhere (one number), and from where (an arrow).
// From them follows how much of it falls on a place that looks in any direction. x, y: the four numbers. z: how deep the tile is. w: which way it looks, and how many rays its
// light is made of. All of it moves along with the picture (light.comp), so a few rays in each picture are enough.
struct Tile { vec4 light; float deep; vec3 n; float count; };       // light: xyz the arrow, w the number. count 0: nothing is known, below 0: no stone here
Tile tile_of(uvec4 t) {
    Tile r;
    r.light = vec4(unpackHalf2x16(t.x), unpackHalf2x16(t.y));
    r.deep = uintBitsToFloat(t.z);
    r.n = direction(t.w & 0x3fffffu);
    r.count = float(t.w >> 22 & 255u) - 1.0;
    return r;
}
uvec4 pack_tile(Tile t) {
    return uvec4(packHalf2x16(t.light.xy), packHalf2x16(t.light.zw), floatBitsToUint(t.deep), pack_look(t.n, 0u) & 0x3fffffu | uint(clamp(t.count + 1.0, 0.0, 200.0) + 0.5) << 22);
}
int tiles_at(bool now) { return ((now ? pc.at_now : pc.at_before) == 0 ? 0 : 1) * (pc.most >> 6); }     // where the tiles of this picture and of the one before begin
// So much light falls on a place that looks to n, seen by a surface that sends all of it back. With rays from half a sphere, all equally likely: half of the number, and the arrow.
float falls(vec4 light, vec3 n) { return max(0.5 * light.w + dot(light.xyz, n), 0.15 * light.w); }
// Does a tile know something about a place? d, deep, n: the place, seen from the eye. at: where the tile is, the same way. Not if it lies on another surface.
float fits_tile(vec3 d, float deep, vec3 n, vec3 at, Tile t) {
    if (t.count < 0.5) return 0.0;
    vec3 gone = d - at * exp2(clamp(t.deep - deep, -6.0, 6.0));
    float off = dot(gone, t.n) * 25.0, same = max(dot(n, t.n), 0.0);
    return (0.05 + same * same) / (1.0 + off * off) * min(t.count, 8.0);
}
#define SUNLIGHT 2.2            // of a white wall that looks into the sun
#define SUN_FACE 1.0e5          // of the sun itself
#define STONE 0.5               // so much of the light the stone sends back
