// Stage 1: how bright is what a pixel sees? Light is counted in units where a white stone that faces the sun has 1.
// The stone of this planet: grey, a little warm. It gives back about a seventh to a fifth of the light, as the stone of our own moon and of deserts does.
vec3 stone_of(uint l) { return vec3(0.30, 0.285, 0.265) + float(l >> 22 & 7u) * vec3(0.011, 0.0105, 0.010); }
const vec3 SUNLIGHT = vec3(1.0, 0.95, 0.88);
const vec3 STARLIGHT = vec3(0.0016, 0.0019, 0.0025);        // what comes from an empty sky. Truly it is a million times less than the sun, but an eye that waits in the dark sees it
// Bright light presses the film together, dark light passes nearly as it is. The screen itself shows about the square of what it gets.
vec3 shown(vec3 light) { return sqrt(light / (1.0 + 0.4 * light)); }
