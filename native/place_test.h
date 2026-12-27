// Does native/place.cpp count right? Part of that file, at its end, because it looks at things that nobody else may see.
// ── Does it count right? ────────────────────────────────────────────────────────────────
int place_test(void) {
    int wrong = 0;
#define MUST(what) if (!(what)) { wrong++; printf("  WRONG: place.cpp:%d: %s\n", __LINE__, #what); }
    prepare();
    u64 seed = 12345;
    auto dice = [&]() { seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17; return seed; };
    for (int i = 0; i < 2000; i++) {                                     // the root of a square, and one step beside it; a product divided again
        I4 a = {{dice(), dice(), dice(), dice() >> 1}};
        a = down_by(a, (int)(dice() % 250));
        if (top_of(a.d, 4) < 1) continue;
        I8 s = times(a, a);
        I4 r = root(s);
        MUST(plain(size_of(r - a), 0) <= 1);
        I4 b = down_by(I4{{dice(), dice(), dice(), dice() >> 1}}, (int)(dice() % 250));
        if (top_of(b.d, 4) < 0) continue;
        I8 m = times(a, b);
        MUST(!memcmp(divided(m, b).d, a.d, sizeof a.d));
        u64 less[8];
        memcpy(less, a.d, 32); memset(less + 4, 0, 32);
        take_from(m, *(I8 *)less);
        MUST(plain(size_of(divided(m, a) - b), 0) == (top_of(b.d, 4) >= 0 ? 1 : 0));
    }
    // The exact waves and the quick ones agree as far as the quick ones have digits.
    Place start;
    place_middle(&start, 0);
    double up[3] = {0.3, 0.8, 0.52}, n = sqrt(dot(up, up));
    Vec3 by;
    for (int i = 0; i < 3; i++) by.v[i] = up[i] / n * RADIUS;
    place_move(&start, &by, UNIT0);
    At rule = at(&start) - corner;
    for (int k = LONGEST; k > 90; k--) {
        double c[8], h = wave(rule, k, nullptr, c), e = plain(wave_exact(rule, k, c), 0);
        MUST(fabs(h - e) < ldexp(1.0, k - 45));
    }
    // The ground of Stage 0 stands 148.539 m above the smooth ball here.
    double low = -4e6, high = 4e6;
    for (int i = 0; i < 60; i++) {
        double h = (low + high) / 2;
        Place p = start;
        for (int j = 0; j < 3; j++) by.v[j] = up[j] / n * h;
        place_move(&p, &by, UNIT0);
        if (place_high(&p, UNIT0, UNIT0) > 0) high = h; else low = h;
    }
    printf("  the ground is %.3f m above the smooth ball\n", high / 2048);
    MUST(fabs(high / 2048 - 148.539) < 0.01);
    // Going down and down: the height above the ground must fit together at every size, and so must what one sees along a line.
    Place eye = start;
    for (int j = 0; j < 3; j++) by.v[j] = up[j] / n * (high + 4096);
    place_move(&eye, &by, UNIT0);
    for (int bit = UNIT0 + 12; bit >= 30; bit -= 6) {                      // half of the way to the ground each time
        int unit = bit - 12;
        unit -= unit & 1;
        Vec3 down;
        double h = place_high(&eye, unit, unit), d[3] = {-up[0] / n + 0.2, -up[1] / n, -up[2] / n + 0.1};
        for (int i = 0; i < 3; i++) down.v[i] = d[i];
        double t = exp2(place_see(&eye, unit, &down, 0.0005, unit - 4) - unit), l = sqrt(dot(d, d));
        Place there = eye;
        for (int i = 0; i < 3; i++) down.v[i] = d[i] / l * t;
        place_move(&there, &down, unit);
        double rest = place_high(&there, unit, unit);
        if (fabs(rest) > 0.002 * t + 2) { wrong++; printf("  WRONG: at 2^%d steps the line ends %g units off the ground, %g far, %g high\n", unit, rest, t, h); }
        double go = 1 - 1.0 / 64;
        for (int i = 0; i < 3; i++) down.v[i] = d[i] / l * t * go;
        place_move(&eye, &down, unit);
    }
    // Out in space, where the planet is a dot: from there the ground is as high as the smooth ball.
    for (int bit = UNIT0 + 36; bit < 252; bit += 3) {
        Place far_off = start;
        for (int j = 0; j < 3; j++) by.v[j] = up[j] / n;
        place_move(&far_off, &by, bit);
        double h = place_high(&far_off, bit - 12, bit), s = place_smooth(&far_off, bit, 0);
        MUST(fabs(h - s) < 0.01 && h > 0.9 && h < 1.1);
    }
    // A stroke: the hole is as deep as its brush, at every size, and the index finds it.
    for (int bit = 170; bit >= 60; bit -= 22) {
        pieces_clear();
        Place p = start, q;
        for (int j = 0; j < 3; j++) by.v[j] = up[j] / n * high;
        place_move(&p, &by, UNIT0);
        for (int turn = 0; turn < 80; turn++) { double h = place_high(&p, bit - 14, bit); for (int j = 0; j < 3; j++) by.v[j] = -up[j] / n * h; place_move(&p, &by, bit); }
        MUST(fabs(place_high(&p, bit - 14, bit)) < 1e-3);
        for (int j = 0; j < 3; j++) by.v[j] = up[(j + 1) % 3];
        q = p;
        place_move(&q, &by, bit);
        MUST(piece_add(2, bit, &p, &q) == 0);
        double h = place_high(&p, bit - 14, bit);                       // its middle is one radius from every stone, but for its small waves
        MUST(h > 0.93 && h < 1.07);
        MUST(piece_add(1, bit - 1, &p, &p) == 1);
        h = place_high(&p, bit - 14, bit);
        MUST(h < -0.45 && h > -0.55);
        Cell c = {at(&p) - corner, level_of(pieces[1])};
        const Entry *e = entry(c, false);
        MUST(e && e->count == 2);
        for (int i = 0; i < 30; i++) { by.v[0] = 0.1; by.v[1] = by.v[2] = 0; place_move(&p, &by, bit); MUST(piece_add(1 + i % 2, bit, &p, &p) == i + 2); }
        c = {at(&p) - corner, level_of(pieces[1])};
        e = entry(c, false);
        MUST(e && e->count > 0 && listed[e->first + e->count - 1] == (u32)many - 1);
        u32 first, count, sum = 0;
        const u32 *words;
        while (index_changes(&first, &words, &count)) sum += count;
        MUST(sum > 0);
        if (bit == 170) { int used = 0, longest = 0; for (int i = 0; i < ENTRIES; i++) if (entries[i].level) { used++; if ((int)entries[i].count > longest) longest = (int)entries[i].count; } printf("  32 strokes: %d places in the index, %u numbers in its lists, at most %d in one\n", used, listed_used, longest); }
    }
    // Many strokes of many sizes: every place finds all strokes that are there, except those that a later one covers.
    pieces_clear();
    auto roll = [&] { return (dice() >> 20 & 0xffff) / 65536.0; };
    Place base = start;
    for (int j = 0; j < 3; j++) by.v[j] = up[j] / n * high;
    place_move(&base, &by, UNIT0);
    for (int i = 0; i < 400; i++) {
        double size = 160 + 12 * roll();
        Place p = base, q;
        for (int j = 0; j < 3; j++) by.v[j] = (roll() - 0.5) * (i < 200 ? 30 : 8);
        place_move(&p, &by, 170);
        q = p;
        for (int j = 0; j < 3; j++) by.v[j] = i % 3 ? (roll() - 0.5) * 2 : 0;
        place_move(&q, &by, size);
        MUST(piece_add(1 + i % 2, size, &p, &q) == i);
    }
    int lost = 0, looked = 0, over = 0;
    for (int i = 0; i < 4000; i++) {
        const Piece &p = pieces[(int)(roll() * many)];
        double d[3];
        for (int j = 0; j < 3; j++) d[j] = (roll() - 0.5) * 2.4;
        Cell c = {p.a + steps(d, (int)p.radius_bit) - corner, (level_of(p) - 6 + 2 * (int)(roll() * 4))};
        for (int j = 0; j < 3; j++) c.at.v[j] = up_by(down_by(c.at.v[j], c.bit), c.bit);
        Cell up_there = c;
        const Entry *e = nullptr;
        while (!e && up_there.bit <= CUBE + 2) { e = entry(up_there, false); if (!e) { up_there.bit += 2; for (int j = 0; j < 3; j++) up_there.at.v[j] = up_by(down_by(up_there.at.v[j], up_there.bit), up_there.bit); } }
        if (!e || e->below_lo || e->below_hi) continue;                 // its parts know more
        if (e->count > MOST) over++;
        static float high[64][PIECES];
        u32 all[PIECES], list[64];
        for (int k = 0; k < many; k++) { all[k] = (u32)k; heights(pieces[k], c, &high[0][k], PIECES); }
        for (u32 k = 0; k < e->count && k < 64; k++) list[k] = listed[e->first + k];
        looked++;
        double most = 0;
        for (int i = 0; i < 64; i++) for (double h = -9; h < 10; h += 18) {
            float mine[64];
            for (u32 k = 0; k < e->count && k < 64; k++) mine[k] = high[i][list[k]];
            double a = pile(high[i], all, (u32)many, ~0u, h), b = pile(mine, list, e->count, ~0u, h);
            if ((a < 0) != (b < 0)) most = fmax(most, fabs(a - b));        // stone where none should be, or the other way round
        }
        if (most > 0.1) lost++;
    }
    // What one sees along a line, against the height above the stone, which is worked out in another way: the line ends at the stone, and there is none on the way.
    int seen = 0, through = 0, off = 0;
    for (int i = 0; i < 3000; i++) {
        Place eye = base;
        for (int j = 0; j < 3; j++) by.v[j] = (roll() - 0.5) * 12;
        place_move(&eye, &by, 170);
        if (i % 3 == 0) {                                               // from close to a stroke, in the middle of all of them
            const Piece &p = pieces[(int)(roll() * many)];
            for (int j = 0; j < 3; j++) by.v[j] = (roll() - 0.5) * 2;
            put(&eye, p.a); place_move(&eye, &by, p.radius_bit);
        }
        double high_bit = log2(fmax(place_high(&eye, 140, 0), 1));
        if (high_bit < 145 || high_bit > 173) continue;
        int unit = (int)high_bit - 12;
        Vec3 way;
        for (int j = 0; j < 3; j++) way.v[j] = roll() - 0.5 - up[j] / n * 0.3;
        double l = sqrt(dot(way.v, way.v)), t = place_see(&eye, unit, &way, 0.0005, high_bit - 3);
        if (t > 200) continue;
        t = exp2(t - unit); seen++;
        for (int k = 1; k <= 8; k++) {
            Place p = eye;
            for (int j = 0; j < 3; j++) by.v[j] = way.v[j] / l * t * k / 8;
            place_move(&p, &by, unit);
            double h = place_high(&p, (int)fmax(unit + log2(t * 0.0005), unit), unit);
            if (k == 8 && fabs(h) > 0.004 * t + 4) off++;
            if (k < 8 && h < -0.002 * t - 4) { through++; break; }
        }
    }
    printf("  %d lines through the 400 strokes: %d end beside the stone, %d go through stone\n", seen, off, through);
    MUST(seen > 1000 && off <= seen / 200 && through <= seen / 200);
    int used = 0, longest = 0;
    for (int i = 0; i < ENTRIES; i++) if (entries[i].level) { used++; if ((int)entries[i].count > longest) longest = (int)entries[i].count; }
    printf("  400 strokes: %d places in the index, %u numbers in its lists, at most %d in one; %d of %d places wrong, %d with too many\n", used, listed_used, longest, lost, looked, over);
    if (lost * 100 > looked || over) wrong++;
    pieces_clear();
#undef MUST
    return wrong;
}
