// The parts of the screen that walk mode and a kosmos share. They are those of Trivox: the same places, sizes, colours and drag.
package com.brainiac.kontinuum;

import android.annotation.SuppressLint;
import android.app.Activity;
import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.Path;
import android.graphics.Point;
import android.view.Display;
import android.view.SurfaceHolder;
import android.view.SurfaceView;
import android.view.View;
import android.view.WindowManager;

final class Controls {
    private Controls() {}

    @SuppressWarnings("deprecation")
    static Point screen(Activity a) {                            // in pixels
        Point size = new Point();
        a.getWindowManager().getDefaultDisplay().getRealSize(size);
        return size;
    }

    @SuppressWarnings("deprecation")
    static void fastest(Activity a) {                            // the fastest mode of the screen that has its present size, as in the check
        a.getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        Display display = a.getWindowManager().getDefaultDisplay();
        Display.Mode is = display.getMode(), best = is;
        for (Display.Mode m : display.getSupportedModes())
            if (m.getPhysicalWidth() == is.getPhysicalWidth() && m.getPhysicalHeight() == is.getPhysicalHeight() && m.getRefreshRate() > best.getRefreshRate()) best = m;
        WindowManager.LayoutParams how = a.getWindow().getAttributes();
        how.preferredDisplayModeId = best.getModeId();
        a.getWindow().setAttributes(how);
    }

    static SurfaceView picture(Activity a, SurfaceHolder.Callback to) {       // the screen stretches it for free
        Point size = screen(a);
        SurfaceView picture = new SurfaceView(a);
        picture.getHolder().setFixedSize(960, Math.round(960f * size.y / size.x) & ~1);
        picture.getHolder().addCallback(to);
        return picture;
    }

    @SuppressWarnings("deprecation")
    static void hideBars(Activity a) {
        a.getWindow().getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY | View.SYSTEM_UI_FLAG_FULLSCREEN | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                | View.SYSTEM_UI_FLAG_LAYOUT_STABLE | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION);
    }

    static class Finger {
        final float fromX, fromY;
        final View owner;                                        // what it took hold of. null: the world
        final long since = System.nanoTime();
        float x, y;
        boolean moved;

        Finger(float x, float y, View owner) {
            this.x = fromX = x;
            this.y = fromY = y;
            this.owner = owner;
        }
    }

    // Lengths are in the units of Trivox: a 360th of the shorter side of the screen. Its middle is 62 from the left and from below.
    @SuppressLint("ViewConstructor")
    static class Stick extends View {
        private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
        private final float u;
        private float x, y;
        private boolean held;

        Stick(Context context, float unit) { super(context); u = unit; }

        void set(float toRight, float ahead, boolean now) {
            float far = Math.max(1, (float) Math.hypot(toRight, ahead));             // the knob stops at the ring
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

    // A square that works while it is held: an arrow up or down, plus or minus.
    @SuppressLint("ViewConstructor")
    static class Held extends View {
        static final int UP = 0, DOWN = 1, PLUS = 2, MINUS = 3;
        private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
        private final float u;
        private final int sign;
        boolean held;

        Held(Context context, float unit, int sign) {
            super(context);
            u = unit;
            this.sign = sign;
        }

        void set(boolean now) {
            if (now == held) return;
            held = now;
            invalidate();
        }

        boolean at(float x, float y) { return x >= getLeft() && x < getRight() && y >= getTop() && y < getBottom(); }

        @Override
        protected void onDraw(Canvas canvas) {
            float w = getWidth(), line = Math.max(1, u * 0.6f), m = w * 0.25f;
            paint.setStyle(Paint.Style.FILL);
            paint.setColor(Color.argb(90, 0, 0, 0));
            canvas.drawRect(0, 0, w, w, paint);
            if (sign == UP) {                                    // Trivox shows with this green that one is flying
                paint.setColor(Color.argb(90, 98, 168, 84));
                canvas.drawRect(2 * u, 2 * u, w - 2 * u, w - 2 * u, paint);
            }
            paint.setStyle(Paint.Style.STROKE);
            paint.setStrokeWidth(line);
            paint.setColor(Color.argb(held ? 200 : 90, 255, 255, 255));
            canvas.drawRect(line / 2, line / 2, w - line / 2, w - line / 2, paint);
            paint.setStyle(Paint.Style.FILL);
            paint.setColor(Color.argb(held ? 240 : 170, 255, 255, 255));
            if (sign >= PLUS) {
                float half = w * 0.05f;
                canvas.drawRect(m, w / 2 - half, w - m, w / 2 + half, paint);
                if (sign == PLUS) {
                    canvas.drawRect(w / 2 - half, m, w / 2 + half, w / 2 - half, paint);
                    canvas.drawRect(w / 2 - half, w / 2 + half, w / 2 + half, w - m, paint);
                }
                return;
            }
            Path p = new Path();
            p.moveTo(w / 2, sign == UP ? m : w - m);
            p.lineTo(m, sign == UP ? w - m : m);
            p.lineTo(w - m, sign == UP ? w - m : m);
            p.close();
            canvas.drawPath(p, paint);
        }
    }
}
