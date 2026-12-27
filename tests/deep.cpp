// Tests native/deep.cpp alone, without a graphics chip: the long numbers, the land at any depth, strokes, and places in a file. tests/run.py deep builds and runs it.
#include "../native/deep.cpp"
#include <stdio.h>
#include <time.h>
static uint8_t memory[1 << 26], shapes_memory[1 << 23];
extern "C" void k_write(int32_t at, int64_t offset, Bytes from) { memcpy((at == DEEP ? memory : shapes_memory) + offset, from.data, (size_t)from.len); }
static int bad;
#define SHOULD(what, ...) do { bool good_ = (what); printf("%s ", good_ ? "  right:" : "  WRONG:"); printf(__VA_ARGS__); printf("\n"); bad += !good_; } while (0)
static double now(void) { timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return (double)t.tv_sec + 1e-9 * (double)t.tv_nsec; }
static uint64_t seed = 1;
static double any(void) { seed = seed * 6364136223846793005ull + 1442695040888963407ull; return (double)(seed >> 33) * 0x1p-31; }

int main(void) {
    SHOULD(k_deep_open(), "%d nodes from the cosmos to the moon and the sun", d.stills);

    // The ground where Stage 0 begins. Its graphics chip found 148.539291 m
    double up[3] = { 0.3, 0.8, 0.52 }, l = length(up), low = -6000, high = 6000;
    for (double &x : up) x /= l;
    for (int i = 0; i < 50; i++) {
        double h = 0.5 * (low + high), r = RADIUS + h * 2048;
        k_eye_units(r * up[0], r * up[1], r * up[2]);
        k_eye_put(0);
        if (k_eye_info(0, 12) > 0) high = h; else low = h;
    }
    SHOULD(fabs(high - 148.539291) < 0.01, "the ground is %.6f m above the smooth ball", high);

    // Down: always half way to the stone, along the same line. At each depth the long way and the short way must agree.
    double worst = 0, sizes[3] = { 0, 0, 0 }, slowest = 0, steepest = 0, all = 0;
    k_eye_units((RADIUS + (high + 2) * 2048) * up[0], (RADIUS + (high + 2) * 2048) * up[1], (RADIUS + (high + 2) * 2048) * up[2]);
    k_eye_put(1);
    int depth = 0, lost = 0;
    double look_down[3] = { -up[0], -up[1], -up[2] };
    for (; depth < 5000; depth++) {
        double way = k_pick(look_down[0], look_down[1], look_down[2], 0.0011), far = k_eye_info(1, 3);
        if (way < 0) { lost++; break; }
        if (d.seen[1].scale < 24) break;                            // the last steps of the numbers
        double from[3];
        for (int i = 0; i < 3; i++) from[i] = way * 0.6 * look_down[i];
        double guess = k_land(from[0], from[1], from[2], way * 1e-7);
        Big was[3] = { d.eye[0], d.eye[1], d.eye[2] };
        k_eye_move(from[0], from[1], from[2]);
        double t = now();
        k_eye_put(1);
        t = now() - t;
        all += t;
        if (t > slowest) slowest = t;
        if (getenv("TIMES") && depth % 40 == 0) printf("%d: %.2g m %.3f ms, least %d\n", depth, k_eye_info(1, 3), t * 1000, d.least);
        double is = k_eye_info(1, 12), off = fabs(is - guess) / far;
        if (off > worst) worst = off;
        if (is <= 0) lost++;
        double lean = 0;
        for (int i = 0; i < 3; i++) { double v = d.lean[d.least][i]; lean += v * v; }
        if (lean > steepest) steepest = lean;
        // turn a little, so that the way is not always the same
        for (int i = 0; i < 3; i++) look_down[i] = 0.7 * (any() - 0.5) - up[i];
        double m = length(look_down);
        for (double &x : look_down) x /= m;
        (void)was;
        if (depth < 3) sizes[depth] = is;
    }
    SHOULD(d.seen[1].scale < 24 && !lost, "zoomed in %d times, down to %.2g m, %d times without stone", depth, k_eye_info(1, 3), lost);
    SHOULD(worst < 2e-3, "land from the camera before and from the new one differ by %.2g of the way at most", worst);
    SHOULD(steepest < 9, "all slopes together: %.2f at most", sqrt(steepest));
    SHOULD(slowest < 0.02, "one camera: %.3f ms on average, %.3f ms at the deepest or slowest", all / depth * 1000, slowest * 1000);
    (void)sizes;

    // A place in a file, from down there
    uint8_t file[512];
    int n = k_eye_save(file, sizeof file);
    Big deep[3] = { d.eye[0], d.eye[1], d.eye[2] };
    double before = k_eye_info(1, 12);
    k_eye_units(0, RADIUS + 1000, 0); k_eye_put(1);
    bool fine = k_eye_load(file, n);
    k_eye_put(1);
    double off = 0;
    for (int i = 0; i < 3; i++) off = fmax(off, fabs(between(deep[i], d.eye[i])));
    SHOULD(fine && off <= ldexp(1, d.seen[1].scale + 2) && fabs(k_eye_info(1, 12) - before) < 0.01 * before, "a place at the bottom takes %d bytes and is found again", n);

    // Strokes: carve a hole into the ground, look at it, then go down into it
    k_eye_units((RADIUS + (high + 2) * 2048) * up[0], (RADIUS + (high + 2) * 2048) * up[1], (RADIUS + (high + 2) * 2048) * up[2]);
    k_eye_put(2);
    double way = k_pick(-up[0], -up[1], -up[2], 0.0011);
    int bit = UNIT + 11 - 2;                                        // a quarter of a metre
    uint8_t place[3][128];
    k_mark_middle();
    int bytes = 0;
    for (int i = 0; i < 3; i++) { int m = k_mark_way(i, -up[i] * way, bit - 3, place[i], 128); bytes += m; }
    for (int i = 0; i < 3; i++) k_mark_go(i, bit - 3, place[i], (int)sizeof place[i] < 0 ? 0 : (place[i][0], 0) + (int)({ int m = k_mark_way(i, -up[i] * way, bit - 3, place[i], 128); m; }));
    double miss = 0;
    for (int i = 0; i < 3; i++) miss = fmax(miss, fabs(k_mark_from_eye(i) + up[i] * way));
    SHOULD(miss < 0.04, "a mark on the ground takes %d bytes, %.3f m beside the finger", bytes, miss);
    int from[3] = { 0, 0, 0 }, to[3] = { 24, 0, 8 };
    SHOULD(k_stroke(-1, bit, 0, from, to), "one stroke carves");
    k_eye_put(2);
    double now_way = k_pick(-up[0], -up[1], -up[2], 0.0011);
    SHOULD(now_way > way + 0.15 && now_way < way + 0.35, "the ground is %.3f m deeper there (radius 0.25)", now_way - way);
    double deepest = 0;
    lost = 0; worst = 0;
    for (double &x : look_down) x = 0;
    for (int i = 0; i < 3; i++) look_down[i] = -up[i];
    for (depth = 0; depth < 5000; depth++) {
        double w = k_pick(look_down[0], look_down[1], look_down[2], 0.0011), far = k_eye_info(2, 3);
        if (w < 0) { lost++; break; }
        if (d.seen[2].scale < 24) break;
        double g = k_land(w * 0.6 * look_down[0], w * 0.6 * look_down[1], w * 0.6 * look_down[2], w * 1e-7);
        k_eye_move(w * 0.6 * look_down[0], w * 0.6 * look_down[1], w * 0.6 * look_down[2]);
        k_eye_put(2);
        double o = fabs(k_eye_info(2, 12) - g) / far;
        if (o > worst) worst = o;
        deepest = k_eye_info(2, 3);
        for (int i = 0; i < 3; i++) look_down[i] = 0.7 * (any() - 0.5) - up[i];
        double m = length(look_down);
        for (double &x : look_down) x /= m;
    }
    SHOULD(!lost && d.seen[2].scale < 24 && worst < 2e-3, "into the carved place: down to %.2g m, differs by %.2g at most", deepest, worst);

    // From the known place to the next one, and all anew with long numbers: is it the same? Down as the button + goes, 3.4 % nearer each time, a little to the side, then up again.
    double off_most = 0, times[2] = { 0, 0 }, slow = 0;
    int long_ones = 0, all_of_them = 0;
    for (int way_ = 0; way_ < 2; way_++) {
        k_strokes_clear();
        k_eye_units((RADIUS + (high + 2) * 2048) * up[0], (RADIUS + (high + 2) * 2048) * up[1], (RADIUS + (high + 2) * 2048) * up[2]);
        k_eye_put(2);
        if (way_) for (int k = 0; k < 40; k++) {                    // the same through carved and added stone
            int a[3] = { k % 5 * 9 - 20, k % 7 * 8 - 24, k % 3 * 8 }, b[3] = { a[0] + 9, a[1] - 5, a[2] + 3 };
            k_mark_middle();
            uint8_t place_[128];
            for (int i = 0; i < 3; i++) { int m = k_mark_way(i, -up[i] * k_pick(-up[0], -up[1], -up[2], 0.0011), UNIT + 11 - 4, place_, 128); k_mark_go(i, UNIT + 11 - 4, place_, m); }
            k_stroke(k % 3 ? -1 : 1, UNIT + 11 - 1 - k % 4, k % 8, a, b);
        }
        for (int k = 0; k < 9000; k++) {
            for (int i = 0; i < 3; i++) look_down[i] = 0.4 * sin(k * 0.013 + i) - up[i];
            double m = length(look_down);
            for (double &x : look_down) x /= m;
            double w = k < 6000 ? k_pick(look_down[0], look_down[1], look_down[2], 0.0011) * 0.034 : -fabs(k_land_here()) * 0.07;
            k_eye_move(w * look_down[0], w * look_down[1], w * look_down[2]);
            int unit_was = known.unit;
            Big was = known.at[0];
            double t = now();
            k_eye_put(2);
            t = now() - t;
            times[way_] += t; if (t > slow) slow = t;
            all_of_them++; long_ones += known.unit != unit_was || memcmp(&was, &known.at[0], sizeof was) != 0;
            if (k % 7 == 0) {
                Seen first = d.here;
                static decltype(known) keep;
                keep = known;
                known.fine = false; d.looked = -1; d.moved = true;
                k_land_here();
                known = keep;
                double o = fabs(d.here.f - first.f) / ldexp(1, first.scale);
                if (o > off_most) off_most = o;
                if (d.here.scale < 24) break;
            }
        }
    }
    SHOULD(off_most < 0.1, "short numbers instead of long ones: %.3g of a unit beside at most (a pixel is 3 units)", off_most);
    SHOULD(long_ones < all_of_them / 5, "one picture: %.3f ms, with 40 strokes %.3f ms, %.2f ms at most; %d of %d with long numbers", times[0] / all_of_them * 2000, times[1] / all_of_them * 2000, slow * 1000, long_ones, all_of_them);

    // Where two or more strokes meet, the edge between them is round, and the land is made of all of them together. Down into 24 such places, to the bottom.
    {
        int places = 0, meeting = 0, tried = 0, stuck = 0;
        double beside = 0, wrong_way = 0, end = 0;
        for (; places < 24 && tried < 4000; tried++) {
            k_eye_units((RADIUS + (high + 2) * 2048) * up[0], (RADIUS + (high + 2) * 2048) * up[1], (RADIUS + (high + 2) * 2048) * up[2]);
            k_eye_put(2);
            for (int i = 0; i < 3; i++) look_down[i] = 1.2 * (any() - 0.5) - up[i];
            double m = length(look_down);
            for (double &x : look_down) x /= m;
            double w = k_pick(look_down[0], look_down[1], look_down[2], 0.0011) * 0.99999;
            k_eye_move(w * look_down[0], w * look_down[1], w * look_down[2]);
            k_eye_put(2);
            int round = 0;
            for (int i = 0; i < d.nears; i++) if (d.near[i].shows && fabs(d.near[i].gap) < 0.8 * soft_of(d.strokes[d.near[i].i].r)) round++;
            if (!round || k_eye_info(2, 12) <= 0) continue;
            places++;
            if (round > meeting) meeting = round;
            for (int k = 0; k < 2000 && d.seen[2].scale >= 24; k++) {
                for (int i = 0; i < 3; i++) look_down[i] = 0.7 * (any() - 0.5) - up[i];
                m = length(look_down);
                for (double &x : look_down) x /= m;
                w = k_pick(look_down[0], look_down[1], look_down[2], 0.0011);
                double far = k_eye_info(2, 3);
                if (w < 0) w = far;                                 // it looks along a wall: straight on, as far as the stone is
                double g = k_land(w * 0.6 * look_down[0], w * 0.6 * look_down[1], w * 0.6 * look_down[2], w * 1e-7);
                k_eye_move(w * 0.6 * look_down[0], w * 0.6 * look_down[1], w * 0.6 * look_down[2]);
                k_eye_put(2);
                double o = fabs(k_eye_info(2, 12) - g) / w;
                if (o > wrong_way) wrong_way = o;
                if (k_eye_info(2, 12) <= 0) { stuck++; break; }
                if (k % 9 == 0) {
                    Seen first = d.here;
                    static decltype(known) keep;
                    keep = known;
                    known.fine = false; d.looked = -1; d.moved = true;
                    k_land_here();
                    known = keep;
                    o = fabs(d.here.f - first.f) / ldexp(1, first.scale);
                    if (o > beside) beside = o;
                }
            }
            if (k_eye_info(2, 3) > end) end = k_eye_info(2, 3);
        }
        SHOULD(places == 24 && !stuck && end < 1e-250 && wrong_way < 2e-3 && beside < 0.1, "down into %d rounded edges, up to %d in one point: all to %.2g m, %d times into the stone, differs by %.2g at most, short numbers %.2g of a unit beside", places, meeting + 1, end, stuck, wrong_way, beside);
    }

    // From far away
    k_strokes_clear();
    k_eye_units(RADIUS * 3 * up[0], RADIUS * 3 * up[1], RADIUS * 3 * up[2]); k_eye_put(3);
    double from_space = k_pick(-up[0], -up[1], -up[2], 0.0011);
    SHOULD(fabs(from_space - 1.9e6) < 2000, "from space the ground is %.0f m away", from_space);
    k_eye_move(1e27 * up[0], 1e27 * up[1], 1e27 * up[2]); k_eye_put(3);
    SHOULD(fabs(k_eye_info(3, 3) / 1e27 - 1) < 1e-6 && k_pick(-up[0], -up[1], -up[2], 0.0011) < 0, "from %.3g m nothing is larger than a pixel", k_eye_info(3, 3));
    printf("%d wrong\n", bad);
    return bad != 0;
}
