// Fingers for the virtual phone (tests/phone.py): `adb shell input` has only one, but zooming needs two. Each line of the input is one movement:
//   seconds  x0 y0 x1 y1  [X0 Y0 X1 Y1]      one finger from (x0, y0) to (x1, y1), and perhaps a second one, in parts of the screen
// Goes to the first input device that knows several fingers.
#include <fcntl.h>
#include <linux/input.h>
#include <stdio.h>
#include <string.h>
#include <sys/ioctl.h>
#include <time.h>
#include <unistd.h>

static int out;
static void send(int type, int code, int value) {
    struct input_event e;
    memset(&e, 0, sizeof e);
    e.type = (unsigned short)type; e.code = (unsigned short)code; e.value = value;
    if (write(out, &e, sizeof e) != sizeof e) perror("write");
}
int main(void) {
    struct input_absinfo wide = { 0 }, high = { 0 };
    for (int i = 0; i < 32 && !wide.maximum; i++) {
        char path[40];
        snprintf(path, sizeof path, "/dev/input/event%d", i);
        out = open(path, O_RDWR);
        if (out >= 0 && (ioctl(out, EVIOCGABS(ABS_MT_POSITION_X), &wide) || ioctl(out, EVIOCGABS(ABS_MT_POSITION_Y), &high) || !wide.maximum)) { close(out); wide.maximum = 0; }
    }
    if (!wide.maximum) { puts("no screen that knows several fingers"); return 1; }
    char line[300];
    int id = 100;
    while (fgets(line, sizeof line, stdin)) {
        double s, v[8];
        int n = sscanf(line, "%lf %lf %lf %lf %lf %lf %lf %lf %lf", &s, v, v + 1, v + 2, v + 3, v + 4, v + 5, v + 6, v + 7), fingers = n >= 9 ? 2 : n >= 5 ? 1 : 0;
        if (!fingers) { if (n == 1) usleep((useconds_t)(s * 1e6)); continue; }       // only a number: a pause
        int steps = (int)(s * 60) + 1;
        for (int k = 0; k <= steps; k++) {
            double t = (double)k / steps;
            for (int f = 0; f < fingers; f++) {
                double *p = v + 4 * f;
                send(EV_ABS, ABS_MT_SLOT, f);
                if (k == 0) send(EV_ABS, ABS_MT_TRACKING_ID, id++);
                send(EV_ABS, ABS_MT_POSITION_X, (int)((p[0] + (p[2] - p[0]) * t) * wide.maximum));
                send(EV_ABS, ABS_MT_POSITION_Y, (int)((p[1] + (p[3] - p[1]) * t) * high.maximum));
                send(EV_ABS, ABS_MT_PRESSURE, 800);
            }
            if (k == 0) send(EV_KEY, BTN_TOUCH, 1);
            send(EV_SYN, SYN_REPORT, 0);
            usleep(16667);
        }
        for (int f = 0; f < fingers; f++) { send(EV_ABS, ABS_MT_SLOT, f); send(EV_ABS, ABS_MT_TRACKING_ID, -1); }
        send(EV_KEY, BTN_TOUCH, 0);
        send(EV_SYN, SYN_REPORT, 0);
        usleep(60000);
    }
    return 0;
}
