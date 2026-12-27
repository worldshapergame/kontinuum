// Stage 1: the light that a place gets from the stone and the sky around it: everything but the straight light of the sun.
// Each node of the tree remembers what the rays that began in it have seen so far (known): x: the mean of it (16 bits, half), and of how many rays (6 bits, up to 63). y: from where most
// of it came: the mean way of the light, 10 bits for each side. So one node knows roughly how bright each side of a small stone in it is.
// It belongs to the place, not to the picture: when the eye moves on and comes back, the light is still there, and nothing swims over the ground.
const float SUN = 2.2, STONE = 0.5, STARS = 0.02;                                 // the light of the sun on stone that faces it; how much light stone gives back; the light of all the stars together
// The sky is black, but not quite: there are the stars, and most of them stand on one side, in the bright middle of the galaxy. The eye gets used to that where no sun shines.
float sky(vec3 way) { float a = max(dot(way, world.glow.xyz), 0.0); return STARS * (0.35 + 3.2 * a * a * a); }
float mean_of(uvec2 k) { return unpackHalf2x16(k.x & 0xffffu).x; }
uint rays_of(uvec2 k) { return k.x >> 16 & 63u; }
vec3 way_of(uvec2 k) { return vec3(k.y & 1023u, k.y >> 10 & 1023u, k.y >> 20 & 1023u) / 511.5 - 1.0; }
uvec2 pack_known(float mean, uint rays, vec3 way) {
    uvec3 q = uvec3(clamp(way * 0.5 + 0.5, 0.0, 1.0) * 1023.0 + 0.5);
    return uvec2(packHalf2x16(vec2(clamp(mean, 0.0, 60000.0), 0.0)) & 0xffffu | min(rays, 63u) << 16, q.x | q.y << 10 | q.z << 20);
}
// One more ray came back with `light` from `way`. A place remembers `most` rays: the mean slowly forgets the older ones.
uvec2 learn(uvec2 k, float light, vec3 way, uint most) {
    float mean = mean_of(k), part = 1.0 / float(min(rays_of(k), most - 1u) + 1u), now = mix(mean, light, part);
    vec3 sum = mix(way_of(k) * mean, way * light, part);
    return pack_known(now, min(rays_of(k), most - 1u) + 1u, sum / max(now, 1e-6));
}
