// Stage 1: grey stone, some of it lighter, some darker. How much light it gives back:
float stone_of(uint look) { return 0.3 + float(look >> 20 & 31u) * 0.0095; }
#define STARLIGHT 0.0014        // of all stars together, compared with the sun. In truth it is less than a millionth; this is the one lie, so that the night is not black for ever
vec3 shown(vec3 light) {                                                        // as an eye sees it that got used to it
    vec3 c = light * HERE.sun.w;
    c = sqrt(c / (1.0 + 0.4 * c));
    return mix(c, c * c * (3.0 - 2.0 * c), 0.6);                                // a little more between dark and light: a screen shows less of it than the sun makes
}
