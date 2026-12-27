// What a pixel sees: a ray through the tree, and from the voxel that it meets on to the ground itself.
#include "walk.glsl"
#include "relief.glsl"

// A voxel is up to 4 pixels large while something moves, and it is full as soon as the ground comes near it. So at the crest of a hill, voxels stand higher than the hill. A ray
// that passes there above the ground met such a voxel and ended in the air, in the first version of 0.2.0. Those points then hung in front of all that lies behind the hill: thin
// streaks, and a skyline some pixels too high. The rule knows better: a ray that stayed above the ground goes on, over so many crests at most:
#define CRESTS 5
bool coarse = false;            // it ended at a voxel that is larger than a pixel, and nobody knows the ground behind it better: to be looked at again when voxels are small
Found see(vec3 d, float start, float size0, float size1, bool whole, bool looks) {     // size1: how large a voxel may be, for each unit of the way. looks: also the look of coarse stone
    float pixel = cameras[pc.now].ahead.w, off = 0.0;
    int steps = 0, reads = 0;
    Found f = Found(SKY, 0u, false, 0, 0, 0, 0);
    for (int go = 0; go <= CRESTS; go++) {
        f = walk_from_eye(d, start, size0, size1, whole);
        steps += f.steps; reads += f.reads;
        if (f.t > 1e29) break;
        float cell = float(1u << f.shift);
        // Still very coarse: the true ground is too far away to be found from here. Or the hand has changed it, and the rule knows nothing of that
        if (cell >= 8.0 * pixel * f.t || (f.look & TOUCHED) != 0u || !rule_counts(f.band, pixel * f.t)) {
            coarse = cell > 1.5 * pixel * f.t;
            if (looks) f.look = fine_look(f.band, EYE_IN(f.band).xyz + uvec3(ivec3(floor(d * f.t))), f.look, f.shift, 2.0 * pixel * f.t);
            break;
        }
        f.look = on_ground(f.band, d, f.t, go == 0 ? f.t - 2.0 * cell : f.t, f.t + 24.0 * cell, 24.0 * cell, 2.0 * pixel, RAY_TRIES, off);
        if (off < 8.0) break;                                                   // it is there. Else it is over the crest
        start = to_picture(f.t, f.band);
    }
    f.steps = steps; f.reads = reads;
    return f;
}
