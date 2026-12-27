// Is the arithmetic of native/far.cpp right? Every quick number is compared with an exact one, at all sizes from space down to 10^-1100 m, and the file is written, read, broken and
// repaired. Without a graphics chip. tests/run.py far builds and starts it.
#include "../native/far.cpp"
#include <stdarg.h>
#include <time.h>
extern "C" {
static char said[1000];
void trouble(const char *how, ...) { va_list a; va_start(a, how); vsnprintf(said, sizeof said, how, a); va_end(a); }
double k_now(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return (double)t.tv_sec + (double)t.tv_nsec * 1e-9; }
static Place seen_place;
void k_write(int32_t at, int64_t, Bytes b) { if (at == PLACES) memcpy(&seen_place, b.data, sizeof seen_place); }
void k_camera(int32_t, const void *) {}
}
static int wrong;
static void must(bool fine, const char *what) { if (!fine) { printf("WRONG: %s\n", what); wrong++; } }
static u64 dice = 88172645463325252ull;
static double luck(void) { u64 &x = dice; x ^= x << 13; x ^= x >> 7; x ^= x << 17; return (double)(x >> 11) * 0x1p-53 * 2 - 1; }
static void unit_of(double *v) { double l = length(v); for (int a = 0; a < 3; a++) v[a] /= l; }

static Stand looking(const double *ahead) {
    Stand s = {};
    memcpy(s.ahead, ahead, sizeof s.ahead);
    unit_of(s.ahead);
    s.right[0] = -s.ahead[1]; s.right[1] = s.ahead[0];
    unit_of(s.right);
    const double *r = s.right, *f = s.ahead;
    s.up[0] = r[1] * f[2] - r[2] * f[1]; s.up[1] = r[2] * f[0] - r[0] * f[2]; s.up[2] = r[0] * f[1] - r[1] * f[0];
    s.size = 8.4e-4; s.least = -4000; s.width = 512; s.height = 1112;
    return s;
}
// The gap of the eye again, with an anchor right there, so exactly.
static double exactly(int eye) {
    static Anchor keep[2];
    Anchor *a = anchor, *c = coming;
    anchor = &keep[0]; coming = &keep[1];
    keep[0].on = keep[0].ready = keep[1].on = keep[1].ready = false;
    int finest = here.finest;
    here.eye = -1;
    settle_at(eye);
    double g = ldexp(here.gap, 16 * (here.finest - finest));
    anchor = a; coming = c;
    here.eye = -1; here.finest = finest;
    return g;
}

int main() {
    double start = k_now(), up[3] = { 0.3, 0.8, 0.52 }, at[3];
    unit_of(up);
    k_world(1);
    for (int a = 0; a < 3; a++) at[a] = up[a] * PLANET;
    double ground = k_ground(at, up);
    printf("the ground is %.6f m above the smooth ball\n", ground);
    Stand s = looking(up);
    for (int a = 0; a < 3; a++) { s.at[a] = up[a] * (PLANET + ground + 1.7); s.ahead[a] = -s.ahead[a]; }
    k_stand(0, &s);
    Aim aim;
    k_aim(0, 0, &aim);
    must(fabs(aim.height - 1.443486) < 0.01, "the height of the eye");

    // Down and down, with a little step aside each time, and back.
    double worst = 0, slowest = 0, sum = 0, apart_most = 0;
    int eye = 0, steps = 0;
    for (int way = 0; way < 2; way++) for (int k = 0; k < 30000; k++) {
        Touch t;
        double before = k_now();
        if (!way) {
            k_touch(eye, s.ahead, &t);
            if (!t.hit) { printf("step %d, 2^%.1f m\n", k, aim.near); must(false, "the ground is lost"); break; }
            for (int a = 0; a < 3; a++) s.at[a] = t.far * (s.ahead[a] * 0.2 + luck() * 0.05);
        } else { t.deep = (int)ceil(aim.near); for (int a = 0; a < 3; a++) s.at[a] = -s.ahead[a] * 0.3 + luck() * 0.1; }
        int next = (eye + 1) & 63;
        k_go(next, eye, &s, t.deep);
        k_aim(next, eye, &aim);
        double ms = (k_now() - before) * 1e3;
        eye = next; steps++; sum += ms;
        slowest = fmax(slowest, ms);
        if (k % 97 == 0) {
            double g = here.gap, e = exactly(eye), off = fabs(g - e) / fabs(e);
            if (off > worst) worst = off;
            must(off < 1e-3, "the quick distance");
            // and the quick rule for places around: against an eye that stands there
            double r[3];
            for (int a = 0; a < 3; a++) r[a] = luck() * fabs(e);
            settle_at(eye);
            double quick = stone(r, 1, part_count, NULL, NULL, 16 * here.finest);
            Stand to = s;
            memcpy(to.at, r, sizeof to.at);
            int finest = here.finest;
            k_go(63 - eye, eye, &to, 16 * finest);
            here.eye = -1;
            settle_at(63 - eye);
            double there = ldexp(here.gap, 16 * (here.finest - finest));
            apart_most = fmax(apart_most, fabs(quick - there) / fabs(e));
            here.eye = -1;
            settle_at(eye);
        }
        if (!way ? aim.near < -3700 : aim.near > 75) break;
    }
    printf("down to 10^%.0f m and out to a galaxy's size: %d steps, %.3f ms each, the slowest %.1f ms. Off by %.1e of the distance at most, places around by %.1e\n", -3700 * log10(2), steps, sum / steps, slowest, worst, apart_most);
    must(aim.near > 70 && seen_place.windows >= 1, "the way out");
    must(apart_most < 2e-3, "the stone at places around the eye");

    // Straight from 10^-750 m up to 1,000 km above the ground in one go, and back: is the ground still where it was?
    Stand to = looking(up);
    for (int a = 0; a < 3; a++) { to.at[a] = up[a] * (PLANET + ground + 1.7); to.ahead[a] = -to.ahead[a]; }
    k_stand(0, &to);
    eye = 0;
    for (int k = 0; k < 9000; k++) {
        Touch t;
        k_touch(eye, to.ahead, &t);
        k_aim(eye, eye, &aim);
        if (!t.hit || aim.near < -2500) break;
        for (int a = 0; a < 3; a++) to.at[a] = to.ahead[a] * t.far * 0.5;
        k_go((eye + 1) & 31, eye, &to, t.deep);
        eye = (eye + 1) & 31;
    }
    Touch here_first, away_there, home_again;
    k_touch(eye, to.ahead, &here_first);
    for (int a = 0; a < 3; a++) to.at[a] = up[a] * 1e6;
    k_go(40, eye, &to, 0);
    k_touch(40, to.ahead, &away_there);
    k_touch(eye, to.ahead, &home_again);
    must(aim.near < -2490 && here_first.hit && away_there.hit && log2(away_there.far) + away_there.deep > 19 && log2(away_there.far) + away_there.deep < 21, "a jump out to space");
    must(home_again.hit && here_first.deep == home_again.deep && fabs(home_again.far / here_first.far - 1) < 1e-6, "the ground after a jump there and back");

    // Strokes at many sizes, like those of a trembling hand, and the file.
    dice = 5 * 0x9E3779B97F4A7C15ull;                                // always the same strokes, however many steps the way in took. Other dice: 4.9 to 7.0 KB
    const char *name = "test.kosmos", *journal = "test.kosmos.new";
    unlink(name); unlink(journal);
    Bytes path = { (uint8_t *)name, (i64)strlen(name) };
    must(k_kosmos_open(path), "a new kosmos");
    s = looking(up);
    for (int a = 0; a < 3; a++) { s.at[a] = up[a] * (PLANET + ground + 1.7); s.ahead[a] = -s.ahead[a]; }
    k_stand(0, &s);
    k_aim(0, 0, &aim);
    i64 empty = k_kosmos_save(0);
    int points = 0;
    double hand_ms = 0;
    eye = 0;
    for (int k = 0; k < 200; k++) {
        double x = luck() * 0.25, y = luck() * 0.25, vx = luck(), vy = luck();
        int next = (eye + 1) & 63, samples = 10 + (int)(40 * fabs(luck()));
        for (int i = 0; i < samples; i++) {
            double ray[3], before = k_now();
            for (int a = 0; a < 3; a++) ray[a] = s.ahead[a] + s.right[a] * (x + luck() * 0.001) + s.up[a] * (y + luck() * 0.001);
            if (!i) { if (!k_hand_down(eye, k & 1, ray, 0.04)) break; } else k_hand_move(eye, ray);
            hand_ms = fmax(hand_ms, (k_now() - before) * 1e3);
            vx += luck() * 0.3; vy += luck() * 0.3; x += vx * 0.01; y += vy * 0.01;
        }
        k_hand_up();
        points += strokes.list[strokes.count - 1].points;
        if (k % 10 == 9) {                                            // closer to it, or away
            Touch t;
            k_touch(eye, s.ahead, &t);
            must(t.hit, "the ground under a stroke");
            for (int a = 0; a < 3; a++) s.at[a] = s.ahead[a] * t.far * (k < 100 ? 0.99 : -3.0);
            k_go(next, eye, &s, t.deep);
            k_aim(next, eye, &aim);
            eye = next;
        }
    }
    i64 with_journal = k_kosmos_size(), size = k_kosmos_save(eye);
    printf("empty kosmos %d bytes. %d strokes with %d points, %d parts: %d bytes, %.1f for each stroke (journal and file before that: %d). The slowest move of the hand %.2f ms\n", (int)empty, strokes.count, points, part_count - 2, (int)size,
           (double)(size - empty) / strokes.count, (int)with_journal, hand_ms);
    must(size == k_kosmos_size() && strokes.count == 200, "the size of the file");
    // read again: every part the same?
    int many = part_count;
    Part *old = (Part *)malloc(sizeof(Part) * (size_t)many);
    for (int i = 0; i < many; i++) { old[i] = parts[i]; old[i].at = (u64 *)malloc(sizeof(u64) * 3 * (size_t)parts[i].words); memcpy(old[i].at, parts[i].at, sizeof(u64) * 3 * (size_t)parts[i].words); }
    Long stood[3];
    memcpy(stood, eyes[eye].at, sizeof stood);
    double gap = here.gap; int finest = here.finest;
    auto same = [&](const char *what) {
        bool fine = part_count == many;
        for (int i = 0; i < many && fine; i++) fine = old[i].words == parts[i].words && !memcmp(old[i].at, parts[i].at, sizeof(u64) * 3 * (size_t)old[i].words) && old[i].unit == parts[i].unit && old[i].kind == parts[i].kind &&
            old[i].size == parts[i].size && old[i].waves == parts[i].waves && !memcmp(old[i].way, parts[i].way, sizeof old[i].way);
        must(fine, what);
    };
    must(k_kosmos_open(path), "reading the kosmos");
    same("the strokes after reading");
    Stand back;
    must(k_kosmos_view(&back) && fabs(dot(back.ahead, s.ahead) - 1) < 1e-6, "the view");
    back.size = s.size; back.least = s.least; back.width = 512; back.height = 1112;
    must(k_kosmos_return(5, &back), "the place");
    k_aim(5, 5, &aim);
    must(fabs(ldexp(here.gap, 16 * (here.finest - finest)) - gap) < 0.02 * fabs(gap), "the place of the eye after reading");
    must(k_kosmos_save(5) <= size + 2, "writing the same again");
    // a stroke that was only written to the journal, then a crash
    double ray[3] = { back.ahead[0], back.ahead[1], back.ahead[2] };
    must(k_hand_down(5, 0, ray, 0.05), "one more stroke");
    k_hand_up();
    many = part_count;
    must(k_kosmos_open(path) && part_count == many && strokes.count == 201, "the journal after a crash");
    FILE *f = fopen(journal, "ab");                                   // a stroke that was cut off in the middle
    fwrite("\x40\0\0\0abc", 1, 7, f);
    fclose(f);
    must(k_kosmos_open(path) && strokes.count == 201, "half a stroke in the journal");
    must(k_kosmos_save(-1) > 0 && access(journal, F_OK) != 0, "the journal is gone after saving");
    f = fopen(name, "r+b");
    fseek(f, 100, SEEK_SET); fputc(fgetc(f) ^ 1, f); fclose(f);
    said[0] = 0;
    must(!k_kosmos_open(path) && said[0], "a damaged file is refused");
    unlink(name);
    printf("%s, %.1f s\n", wrong ? "NOT RIGHT" : "all right", k_now() - start);
    return wrong != 0;
}
