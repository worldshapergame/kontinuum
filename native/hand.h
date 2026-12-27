// The strokes of the hand, and how they and the eye are written into a file. A part of native/deep.cpp, which includes it near its end.
// ── Strokes ─────────────────────────────────────────────────────────────────────────────

extern "C" int32_t k_strokes(void) { return d.count; }
extern "C" void k_strokes_until(int32_t n) { d.until = n < 0 ? MOST_STROKES : n; }
extern "C" bool k_strokes_full(void) { return d.near_full || d.count == MOST_STROKES; }
static void strokes_from(int n) {                                   // stroke n and all behind it are gone, or not the same any more
    d.count = n; d.moved = true;
    if (d.looked > n) d.looked = n;
    while (d.many && d.list[d.many - 1] >= n) d.many--;
    while (known.strokes && known.stroke[known.strokes - 1].i >= n) known.strokes--;
}
extern "C" void k_strokes_clear(void) { strokes_from(0); d.reach = 0; d.meets = false; }
// A mark is a place that is kept: the start of the last stroke. Strokes are counted from it in eighths of their own radius, so what is saved is exactly what was made.
static Big mark[3];
extern "C" void k_mark_middle(void) { for (int i = 0; i < 3; i++) mark[i] = d.middle[i]; }
// A place x metres from the eye, counted from the mark in steps of 2^bit.
extern "C" double k_mark_to(int32_t axis, double x, int32_t bit) { refresh(); return ldexp(between(d.here.at[axis], mark[axis]) + steps(x), -bit); }
extern "C" double k_mark_from_eye(int32_t axis) { return ldexp(between(mark[axis], d.eye[axis]), -(UNIT + 11)); }
// The place x metres from the eye, in whole numbers of 2^bit steps from the mark: up to 1024 bits, as bytes (lowest first, two's complement, as few as possible).
extern "C" int32_t k_mark_way(int32_t axis, double x, int32_t bit, uint8_t *out, int32_t room) {
    refresh();
    Big a = d.here.at[axis];
    add(a, whole(steps(x)));
    sub(a, mark[axis]);
    if (bit > 0) add(a, power(bit - 1));                             // the nearest one
    a = shifted_down(a, bit);
    int n = LIMBS * 8;
    uint8_t *b = (uint8_t *)a.w, fill = below_zero(a) ? 255 : 0;
    while (n > 1 && b[n - 1] == fill && (b[n - 2] ^ fill) < 128) n--;
    if (n > room) return 0;
    memcpy(out, b, (size_t)n);
    return n;
}
extern "C" void k_mark_go(int32_t axis, int32_t bit, const uint8_t *from, int32_t n) {
    Big a;
    uint8_t *b = (uint8_t *)a.w;
    if (n < 1 || n > LIMBS * 8) return;
    memset(b, from[n - 1] & 128 ? 255 : 0, sizeof a);
    memcpy(b, from, (size_t)n);
    Big r = {};                                                     // shifted up
    for (int i = 0; i < LIMBS; i++) r.w[i] = bits64(a, i * 64 - bit);
    add(mark[axis], r);
}
// One piece of a stroke: a ball of radius (8 + size) / 8 * 2^bit steps goes from one place to another. Both are counted from the mark, in 2^(bit - 3) steps.
extern "C" bool k_stroke(int32_t sign, int32_t bit, int32_t size, const int32_t *from, const int32_t *to) {
    if (d.count == MOST_STROKES || bit < 8 || bit > UNIT + 40) return false;
    Stroke &s = d.strokes[d.count];
    double v[3];
    for (int i = 0; i < 3; i++) {
        s.a[i] = mark[i];
        add(s.a[i], whole(ldexp(from[i], bit - 3)));
        v[i] = (double)to[i] - from[i];
    }
    double far = sqrt(dot(v, v));
    s.far = trunc(ldexp(far, bit - 3));
    for (int i = 0; i < 3; i++) { double u = far > 0 ? v[i] / far : 0; s.w[i] = (int64_t)(u * 0x1p62); s.along[i] = (double)s.w[i] * 0x1p-62; }
    s.r = ldexp(8 + size, bit - 3);
    s.sign = sign < 0 ? -1 : 1;
    s.top = floor_log2(s.r) - 2;
    if (s.sign > 0) {                                               // The cube of the moon ends at 1.1 radii. A stroke that adds more than that sinks into the ground
        double a[3], b[3], limit = 1.09 * ldexp(RADIUS, UNIT) - s.r;
        if (limit < 0) limit = 0;
        for (int i = 0; i < 3; i++) { a[i] = between(s.a[i], d.middle[i]); b[i] = a[i] + s.along[i] * s.far; }
        double la = length(a), lb = length(b);
        if (la > limit || lb > limit) {
            for (int i = 0; i < 3; i++) { a[i] *= la > limit ? limit / la : 1; b[i] *= lb > limit ? limit / lb : 1; v[i] = b[i] - a[i]; s.a[i] = d.middle[i]; add(s.a[i], whole(a[i])); }
            s.far = trunc(length(v));
            for (int i = 0; i < 3; i++) { double u = s.far > 0 ? v[i] / length(v) : 0; s.w[i] = (int64_t)(u * 0x1p62); s.along[i] = (double)s.w[i] * 0x1p-62; }
            la = length(a); lb = length(b);
        }
        double out = ((la > lb ? la : lb) + s.r) / ldexp(RADIUS, UNIT) * 1.001 + 1e-6;
        if (out > d.reach) d.reach = out;
    }
    d.met[d.count] = 0;
    strokes_from(d.count);
    d.count++;
    d.moved = true;
    return true;
}
extern "C" void k_stroke_back(void) { if (d.count > 0) strokes_from(d.count - 1); }                       // takes the last one away: it is made again, a little longer
extern "C" uint32_t k_strokes_sum(void) {                            // one number for all of them, to compare: every bit counts
    uint32_t h = 2166136261u;
    auto mix = [&](const void *p, size_t n) { for (size_t i = 0; i < n; i++) h = (h ^ ((const uint8_t *)p)[i]) * 16777619u; };
    for (int i = 0; i < d.count; i++) { const Stroke &s = d.strokes[i]; mix(s.a, sizeof s.a); mix(s.w, sizeof s.w); mix(&s.far, 8); mix(&s.r, 8); mix(&s.sign, 4); }
    return h;
}
extern "C" void k_mark_by(int32_t axis, int32_t bit, int32_t n) { add(mark[axis], whole(ldexp(n, bit))); }
extern "C" double k_bit_of(double metres) { return log2(steps(metres)); }

// What has changed since stroke `from`: a cube and a ball around all of it, from the eye. what: 0 to 2: the middle in metres, 3: half the side of the cube, 4: the radius of the ball.
// 5 to 8: the middle and the radius in units of the picture. With it goes what only now is large enough to be seen: the tree was made without it.
extern "C" double k_changed(int32_t from, int32_t what) {
    refresh();
    if (from >= d.count && !d.meets) return 0;
    double low[3], high[3], ball = 0;
    bool any = false;
    int early = 0;
    if (d.meets) while (early < d.nears && d.near[early].i < from) early++;
    for (int go = 0; go < 2; go++) for (int j = -early; j < d.count - from; j++) {
        int i = j < 0 ? d.near[early + j].i : from + j;
        if (j < 0 && d.met[i] != 1) continue;
        const Stroke &t = d.strokes[i];
        double all = t.r * 1.2 + soft_of(t.r), one[3], two[3];            // a tenth more: its last piece may have been a little crooked before
        for (int k = 0; k < 3; k++) {
            double a = between(t.a[k], d.here.at[k]), b = a + t.along[k] * t.far, l = (a < b ? a : b) - all, h = (a > b ? a : b) + all;
            if (go) { one[k] = a - 0.5 * (low[k] + high[k]); two[k] = b - 0.5 * (low[k] + high[k]); continue; }
            if (!any || l < low[k]) low[k] = l;
            if (!any || h > high[k]) high[k] = h;
        }
        any = true;
        if (go) ball = fmax(ball, fmax(length(one), length(two)) + all);
    }
    if (!any) return 0;
    if (what < 3) return ldexp(0.5 * (low[what] + high[what]), -(UNIT + 11));
    if (what >= 5) return bounded(ldexp(what < 8 ? 0.5 * (low[what - 5] + high[what - 5]) : ball, -d.here.scale));
    if (what == 4) return ldexp(ball, -(UNIT + 11));
    double half[3] = { 0.5 * (high[0] - low[0]), 0.5 * (high[1] - low[1]), 0.5 * (high[2] - low[2]) };
    return ldexp(most(half), -(UNIT + 11));
}
extern "C" bool k_meets(void) { return d.meets; }                  // strokes have become large enough to be seen, and the tree does not know them yet
extern "C" void k_all_met(void) { for (int i = 0; i < d.nears; i++) d.met[d.near[i].i] = 2; d.meets = false; }        // now it does
// The same cube for the chip: written for the newest camera. Gives back the band that it lies in, or -1.
extern "C" int32_t k_changed_put(int32_t from) {
    if (from >= d.count && !d.meets) return -1;
    double half = steps(k_changed(from, 3)), at[3];
    for (int i = 0; i < 3; i++) at[i] = steps(k_changed(from, i));
    double far = most(at) + half;
    k_all_met();
    const Seen &s = d.seen[d.newest];
    int band = s.band;
    while (band < BANDS - 1 && (ldexp(1, band * BAND + 28) < far || ldexp(1, band * BAND + 23) < half)) band++;
    if (band > s.last) return -1;
    float out[4];
    for (int i = 0; i < 3; i++) out[i] = (float)ldexp(at[i], -band * BAND);
    out[3] = (float)ldexp(half, -band * BAND);
    put(DEEP_AT + (int64_t)d.newest * DEEP_SLOT + DEEP_CHANGED, out, sizeof out);
    return band;
}

// ── A place in a file ───────────────────────────────────────────────────────────────────

extern "C" int32_t k_eye_save(uint8_t *out, int32_t room) {          // from the middle of the moon, only as many digits as the view needs: 2^-12 of the way to the stone
    refresh();
    int cut = d.here.scale, n = 0;
    if (room < 3) return 0;
    out[n++] = (uint8_t)cut; out[n++] = (uint8_t)(cut >> 8);
    for (int i = 0; i < 3; i++) {
        Big a = d.eye[i];
        sub(a, d.middle[i]);
        a = shifted_down(a, cut);
        uint8_t *b = (uint8_t *)a.w, fill = below_zero(a) ? 255 : 0;
        int m = LIMBS * 8;
        while (m > 1 && b[m - 1] == fill && (b[m - 2] ^ fill) < 128) m--;
        if (n + m + 1 > room) return 0;
        out[n++] = (uint8_t)m;
        memcpy(out + n, b, (size_t)m);
        n += m;
    }
    return n;
}
extern "C" bool k_eye_load(const uint8_t *from, int32_t n) {
    if (n < 5) return false;
    int cut = from[0] | from[1] << 8, at = 2;
    if (cut > 1000) return false;
    Big eye[3];
    for (int i = 0; i < 3; i++) {
        if (at >= n) return false;
        int m = from[at++];
        if (m < 1 || m > LIMBS * 8 || at + m > n) return false;
        Big a;
        memset(a.w, from[at + m - 1] & 128 ? 255 : 0, sizeof a);
        memcpy(a.w, from + at, (size_t)m);
        at += m;
        for (int k = 0; k < LIMBS; k++) eye[i].w[k] = bits64(a, k * 64 - cut);
        add(eye[i], d.middle[i]);
    }
    memcpy(d.eye, eye, sizeof eye);
    d.moved = true;
    return true;
}

// The same for Goose, with its lists of bytes.
extern "C" void k_mark_out(int32_t axis, double x, int32_t bit, Out out) { uint8_t b[LIMBS * 8]; out_bytes(out, b, k_mark_way(axis, x, bit, b, sizeof b)); }
extern "C" void k_mark_in(int32_t axis, int32_t bit, Bytes from) { k_mark_go(axis, bit, from.data, (int32_t)from.len); }
extern "C" void k_eye_out(Out out) { uint8_t b[512]; out_bytes(out, b, k_eye_save(b, sizeof b)); }
extern "C" bool k_eye_in(Bytes from) { return k_eye_load(from.data, (int32_t)from.len); }
