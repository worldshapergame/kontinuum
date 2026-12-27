// Bounced light: what the stone around throws back. It is soft, so one memory for 8 x 8 pixels is enough: how much light comes in all, and from where. Each one belongs to one
// pixel in the middle of its tile. gather.comp carries them along from picture to picture, bounce.comp adds rays, shade.comp uses them.
struct Tile { vec4 light; float deep, count; uint look, spot; };                 // x: light from the half of the world that the stone sees, middle of the rays; yzw: the same times its direction.
layout(std430, binding = 18) TILES_W buffer Tiles { Tile tiles[]; };             // deep: as in `seen`, -1: sky. count: rays so far, 64 at most. spot: which pixel, from the corner of the tile
#define TILES_AT(at) (uint(at) >= uint(pc.most) ? uint(pc.most) / 64u : 0u)      // where the tiles of a picture begin, from where its pixels begin
#define UNKNOWN 0.05                                                            // how much light to expect where no ray was yet
float light_on(vec4 light, vec3 n) { return max(light.x * 0.5 + dot(light.yzw, n), 0.0); }
// How well does what one tile knows fit to another place? Both on one flat piece of stone: 1. here: the place, one unit deep. n: its direction there.
float fits(Camera c, vec3 here, float deep, vec3 n, ivec2 tile, Tile t) {
    if (t.deep < 0.0 || t.count < 0.5) return 0.0;
    vec3 there = along(c, vec2(tile * 8 + ivec2(t.spot & 7u, t.spot >> 3)) + 0.5) * exp2(clamp(t.deep - deep, -3.0, 3.0));
    float off = dot(n, there - here) / (6.0 * c.ahead.w);
    return 1.0 / (1.0 + off * off * off * off);
}
// The light of the tiles around a pixel.
vec4 light_at(Camera c, vec2 pixel, float deep, vec3 n, uint at, out float knows) {
    vec2 q = pixel / 8.0 - 0.5;
    ivec2 corner = ivec2(floor(q)), most = ivec2(pc.width, pc.height) / 8 - 1;
    vec2 f = q - vec2(corner);
    vec3 here = along(c, pixel);
    vec4 sum = vec4(0.0);
    knows = 0.0;
    for (int k = 0; k < 4; k++) {
        ivec2 o = ivec2(k & 1, k >> 1), t = clamp(corner + o, ivec2(0), most);
        Tile l = tiles[at + uint(t.y * (pc.width >> 3) + t.x)];
        float w = (o.x == 0 ? 1.0 - f.x : f.x) * (o.y == 0 ? 1.0 - f.y : f.y) + 0.01;
        w *= fits(c, here, deep, n, t, l) * min(l.count, 8.0) * 0.125;
        sum += l.light * w;
        knows += w;
    }
    vec4 guess = vec4(UNKNOWN, 0.5 * UNKNOWN * n);
    return (sum + guess * 0.002) / (knows + 0.002);
}
