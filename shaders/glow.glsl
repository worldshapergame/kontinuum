// Light that comes from other stone, not from the sun itself. It is kept for tiles of 8 x 8 pixels, and it goes with the stone from picture to picture.
#define YOUNG_RAYS 6u           // a tile that knows next to nothing sends so many rays at once, the others one
const float SUN = 2.2;                  // how bright the sun lights stone that faces it
// A little light comes from everywhere in the sky, so that no night is quite black, and more of it from one side: as from the band of a galaxy.
const vec3 BAND = vec3(-0.36, 0.48, -0.80);
float stars(vec3 dir) { float a = 0.5 + 0.5 * dot(dir, BAND); a *= a; return 0.003 + 0.03 * a * a; }
const vec3 TINT = vec3(1.0, 0.95, 0.88);        // of the sun. All light here was once light of the sun
float stone_of(uint look) { return 0.32 + float(look >> 20 & 15u) * 0.02; }     // how much of the light the stone gives back
float light_on(vec4 light, vec3 n) { return max(0.5 * light.x + dot(light.yzw, n), 0.0); }      // on a place that faces n
// To an eye, dim light looks cooler.
vec3 tint_of(float light) { return mix(vec3(0.80, 0.90, 1.05), TINT, smoothstep(0.0, 0.25, light)); }
// 1: two depths (log2) belong to the same stone, 0: one lies far behind the other.
float same_stone(float a, float b) { return exp2(-min(abs(a - b) * 12.0, 30.0)); }
