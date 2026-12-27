// What walk mode (WalkActivity.java) and a kosmos (KosmosActivity.java) have in common: the stick, the square keys, the window for the stone, and numbers in words.
// Places, sizes and colours of the stick and the arrows are those of Trivox. Lengths are in its units: a 360th of the shorter side of the screen.
// Only the small parts are drawn anew, so the chip stays free for the stone.
package com.brainiac.kontinuum;

import android.app.Activity;
import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.Path;
import android.graphics.Point;
import android.graphics.RectF;
import android.graphics.Typeface;
import android.os.BatteryManager;
import android.os.Build;
import android.os.PowerManager;
import android.view.Display;
import android.view.SurfaceHolder;
import android.view.SurfaceView;
import android.view.View;
import android.view.WindowManager;
import android.widget.FrameLayout;
import android.widget.TextView;

import java.util.Locale;

final class Controls {
    private Controls() {}

    static class Finger {
        final float fromX, fromY;
        final View owner;                                        // what it took hold of. null: the world
        float x, y;
        boolean moved;

        Finger(float x, float y, View owner) {
            this.x = fromX = x;
            this.y = fromY = y;
            this.owner = owner;
        }
    }

    static class Stick extends View {                            // 124 x 124 units, its middle is 62 from the left and from below
        private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
        private final float u;
        private float x, y;
        private boolean held;

        Stick(Context context, float unit) {
            super(context);
            u = unit;
            setContentDescription("Move");
        }

        void set(float toRight, float ahead, boolean now) {
            float far = Math.max(1, (float) Math.hypot(toRight, ahead));                 // the knob stops at the ring
            toRight /= far;
            ahead /= far;
            if (toRight == x && ahead == y && now == held) return;
            x = toRight;
            y = ahead;
            held = now;
            invalidate();
        }

        @Override
        protected void onDraw(Canvas canvas) {
            float middle = 62 * u, ring = 38 * u;
            paint.setStyle(Paint.Style.FILL);
            paint.setColor(Color.argb(70, 0, 0, 0));
            canvas.drawCircle(middle, middle, ring, paint);
            paint.setStyle(Paint.Style.STROKE);
            paint.setStrokeWidth(u);
            paint.setColor(Color.argb(90, 255, 255, 255));
            canvas.drawCircle(middle, middle, ring, paint);
            paint.setStyle(Paint.Style.FILL);
            paint.setColor(Color.argb(held ? 150 : 100, 255, 255, 255));
            canvas.drawCircle(middle + x * ring, middle - y * ring, ring * 0.42f, paint);
        }
    }

    static final int UP = 0, DOWN = 1, PLUS = 2, MINUS = 3, LOOK = 4, ADD = 5, CARVE = 6, SMALL = 7, MIDDLE = 8, LARGE = 9;
    private static final String[] NAMES = { "Up", "Down", "Nearer", "Farther", "Look", "Add", "Carve", "Small", "Middle", "Large" };

    static class Key extends View {                              // a square key
        private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
        private final float u;
        final int kind;
        boolean held, chosen;

        Key(Context context, float unit, int kind) {
            super(context);
            u = unit;
            this.kind = kind;
            setContentDescription(NAMES[kind]);
        }

        void set(boolean now) {
            if (now == held) return;
            held = now;
            invalidate();
        }

        void choose(boolean now) {
            if (now == chosen) return;
            chosen = now;
            setSelected(now);
            invalidate();
        }

        @Override
        protected void onDraw(Canvas canvas) {
            float w = getWidth(), line = Math.max(1, u * 0.6f), m = w * 0.25f;
            paint.setStyle(Paint.Style.FILL);
            paint.setColor(Color.argb(90, 0, 0, 0));
            canvas.drawRect(0, 0, w, w, paint);
            if (kind == UP || chosen) {                          // Trivox shows with this green what is on
                paint.setColor(Color.argb(chosen ? 150 : 90, 98, 168, 84));
                canvas.drawRect(2 * u, 2 * u, w - 2 * u, w - 2 * u, paint);
            }
            paint.setStyle(Paint.Style.STROKE);
            paint.setStrokeWidth(line);
            paint.setColor(Color.argb(held ? 200 : 90, 255, 255, 255));
            canvas.drawRect(line / 2, line / 2, w - line / 2, w - line / 2, paint);
            paint.setColor(Color.argb(held || chosen ? 240 : 170, 255, 255, 255));
            paint.setStyle(Paint.Style.FILL);
            if (kind == UP || kind == DOWN) {
                boolean up = kind == UP;
                Path p = new Path();
                p.moveTo(w / 2, up ? m : w - m);
                p.lineTo(m, up ? w - m : m);
                p.lineTo(w - m, up ? w - m : m);
                p.close();
                canvas.drawPath(p, paint);
            } else if (kind == PLUS || kind == MINUS) {
                float t = 2 * u;
                canvas.drawRect(m, w / 2 - t, w - m, w / 2 + t, paint);
                if (kind == PLUS) canvas.drawRect(w / 2 - t, m, w / 2 + t, w - m, paint);
            } else if (kind >= SMALL) {                          // how large the ball is
                canvas.drawCircle(w / 2, w / 2, (kind == SMALL ? 3 : kind == MIDDLE ? 7 : 13) * u, paint);
            } else {
                paint.setTextSize(10 * u);
                paint.setTextAlign(Paint.Align.CENTER);
                canvas.drawText(NAMES[kind], w / 2, w - 7 * u, paint);
                float y = 18 * u, x = w / 2;                     // a line of ground, with a heap on it or a hole in it. Or an eye
                paint.setStyle(Paint.Style.STROKE);
                paint.setStrokeWidth(1.6f * u);
                Path p = new Path();
                if (kind == LOOK) {
                    p.moveTo(x - 13 * u, y);
                    p.quadTo(x, y - 14 * u, x + 13 * u, y);
                    p.quadTo(x, y + 14 * u, x - 13 * u, y);
                    canvas.drawPath(p, paint);
                    paint.setStyle(Paint.Style.FILL);
                    canvas.drawCircle(x, y, 3.4f * u, paint);
                } else {
                    float ground = kind == ADD ? y + 6 * u : y - 5 * u, r = 7 * u;
                    p.moveTo(x - 15 * u, ground);
                    p.lineTo(x - r, ground);
                    p.arcTo(new RectF(x - r, ground - r, x + r, ground + r), 180, kind == ADD ? 180 : -180);
                    p.lineTo(x + 15 * u, ground);
                    canvas.drawPath(p, paint);
                }
            }
        }
    }

    static FrameLayout.LayoutParams at(float u, int side, float w, float h, float fromSide, float fromEnd) {
        FrameLayout.LayoutParams p = new FrameLayout.LayoutParams(Math.round(u * w), Math.round(u * h), side);
        p.leftMargin = p.rightMargin = Math.round(u * fromSide);
        p.topMargin = p.bottomMargin = Math.round(u * fromEnd);
        return p;
    }

    static TextView button(Context context, String words, Runnable then) {               // over the stone
        TextView b = new TextView(context);
        b.setText(words);
        b.setTextColor(Color.WHITE);
        b.setTextSize(15);
        b.setGravity(android.view.Gravity.CENTER);
        b.setBackgroundColor(0x5A000000);
        b.setOnClickListener(v -> then.run());
        return b;
    }

    static TextView words(Context context, int size, boolean strong) {                    // over the stone
        TextView t = new TextView(context);
        t.setTextColor(Color.WHITE);
        t.setTextSize(size);
        if (strong) t.setTypeface(Typeface.DEFAULT_BOLD);
        t.setShadowLayer(4, 0, 0, Color.BLACK);
        return t;
    }

    static String speed(double v) {
        if (v < 0.05) return "0 m/s";
        if (v < 10) return String.format(Locale.ROOT, "%.1f m/s", v);
        if (v < 1000) return String.format(Locale.ROOT, "%.0f m/s", v);
        if (v < 1e6) return String.format(Locale.ROOT, "%.1f km/s", v / 1000);
        if (v < 299792458.0 / 10) return String.format(Locale.ROOT, "%,.0f km/s", v / 1000);
        double light = v / 299792458.0;                          // times the speed of light
        if (light < 1e6) return String.format(Locale.ROOT, light < 10 ? "%.1f x light" : "%,.0f x light", light);
        int tens = (int) Math.floor(Math.log10(light));
        return String.format(Locale.ROOT, "%.1f x 10^%d x light", light / Math.pow(10, tens), tens);
    }

    // A length in words. log: its logarithm to the base 10, in metres. It may be far smaller than any ordinary number.
    static String length(double log) {
        if (log < -15 || log > 26.98) {
            StringBuilder s = new StringBuilder("10");
            for (char c : Long.toString(Math.round(log)).toCharArray()) s.append(c == '-' ? '\u207b' : "\u2070\u00b9\u00b2\u00b3\u2074\u2075\u2076\u2077\u2078\u2079".charAt(c - '0'));
            return s.append(" m").toString();
        }
        double m = Math.pow(10, log), light = m / 9.4607e15;
        if (light >= 0.1) return light < 1e6 ? some(light) + " light years" : light < 1e9 ? some(light / 1e6) + " million light years" : some(light / 1e9) + " billion light years";
        if (m >= 1e9) return m < 1e12 ? some(m / 1e9) + " million km" : some(m / 1e12) + " billion km";
        if (m >= 1000) return some(m / 1000) + " km";
        if (m >= 1) return some(m) + " m";
        String[] names = { " mm", " \u00b5m", " nm", " pm", " fm" };
        int i = 0;
        for (m *= 1000; m < 0.9995 && i < 4; i++) m *= 1000;
        return some(m) + names[i];
    }
    private static String some(double v) { return String.format(Locale.ROOT, v < 9.95 ? "%.1f" : "%,.0f", v); }

    // ── The window ──────────────────────────────────────────────────────────────────────

    static SurfaceView stone(Activity activity, SurfaceHolder.Callback then) {             // the screen stretches the rest for free, as in the plan
        Point size = size(activity);
        SurfaceView picture = new SurfaceView(activity);
        picture.getHolder().setFixedSize(960, Math.round(960f * size.y / size.x) & ~1);
        picture.getHolder().addCallback(then);
        return picture;
    }

    static Point size(Activity activity) {
        Point size = new Point();
        display(activity).getRealSize(size);
        return size;
    }

    static float unit(Activity activity) {
        Point size = size(activity);
        return Math.max(1f, Math.min(size.x, size.y) / 360f);
    }

    static void fastest(Activity activity) {                     // the fastest mode of the screen that has its present size
        Display display = display(activity);
        Display.Mode is = display.getMode(), best = is;
        for (Display.Mode m : display.getSupportedModes())
            if (m.getPhysicalWidth() == is.getPhysicalWidth() && m.getPhysicalHeight() == is.getPhysicalHeight() && m.getRefreshRate() > best.getRefreshRate()) best = m;
        WindowManager.LayoutParams how = activity.getWindow().getAttributes();
        how.preferredDisplayModeId = best.getModeId();
        activity.getWindow().setAttributes(how);
    }

    @SuppressWarnings("deprecation")
    static Display display(Activity activity) { return activity.getWindowManager().getDefaultDisplay(); }

    @SuppressWarnings("deprecation")
    static void hideBars(Activity activity) {
        activity.getWindow().getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY | View.SYSTEM_UI_FLAG_FULLSCREEN | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                | View.SYSTEM_UI_FLAG_LAYOUT_STABLE | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION);
    }

    // What only Java can find out about the phone. The order is that of phone.goose (ASK_…).
    static class Phone {
        final double[] values = { -1, -1, -1, -1, -1, -1, -1, -1 };
        private long warmthAt;

        void look(Activity activity) {
            Display display = display(activity);
            values[0] = display.getRefreshRate();
            PowerManager power = (PowerManager) activity.getSystemService(Context.POWER_SERVICE);
            long now = System.nanoTime();
            if (now - warmthAt > 1500000000L) {                  // Android answers this one only once a second
                warmthAt = now;
                if (Build.VERSION.SDK_INT >= 30) {
                    float warmth = power.getThermalHeadroom(0);
                    if (!Float.isNaN(warmth)) values[1] = warmth;
                }
                values[2] = power.getCurrentThermalStatus();
                values[3] = ((BatteryManager) activity.getSystemService(Context.BATTERY_SERVICE)).getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY);
                values[4] = power.isPowerSaveMode() ? 1 : 0;
            }
            double best = 0;
            for (Display.Mode m : display.getSupportedModes()) best = Math.max(best, m.getRefreshRate());
            values[6] = best;
            CheckActivity.numbers(values);
        }
    }
}
