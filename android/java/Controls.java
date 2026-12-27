// The parts of the screen that walk mode and the kosmos share: the stick and the arrows of Trivox, what a finger is doing, and small things every window here needs.
package com.brainiac.kontinuum;

import android.app.Activity;
import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.Path;
import android.graphics.Point;
import android.view.Display;
import android.view.View;
import android.view.WindowManager;

final class Controls {
    private Controls() {}

    static class Stick extends View {
        private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
        private float x, y;
        private boolean held;
        private final float u;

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

    static class Arrow extends View {
        private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
        private final boolean pointsUp;
        private final float u;
        boolean held;

        Arrow(Context context, float unit, boolean pointsUp) {
            super(context);
            u = unit;
            this.pointsUp = pointsUp;
        }

        void set(boolean now) {
            if (now == held) return;
            held = now;
            invalidate();
        }

        @Override
        protected void onDraw(Canvas canvas) {
            float w = getWidth(), line = Math.max(1, u * 0.6f), m = w * 0.25f;
            paint.setStyle(Paint.Style.FILL);
            paint.setColor(Color.argb(90, 0, 0, 0));
            canvas.drawRect(0, 0, w, w, paint);
            if (pointsUp) {                                  // Trivox shows with this green that one is flying
                paint.setColor(Color.argb(90, 98, 168, 84));
                canvas.drawRect(2 * u, 2 * u, w - 2 * u, w - 2 * u, paint);
            }
            paint.setStyle(Paint.Style.STROKE);
            paint.setStrokeWidth(line);
            paint.setColor(Color.argb(held ? 200 : 90, 255, 255, 255));
            canvas.drawRect(line / 2, line / 2, w - line / 2, w - line / 2, paint);
            Path p = new Path();
            p.moveTo(w / 2, pointsUp ? m : w - m);
            p.lineTo(m, pointsUp ? w - m : m);
            p.lineTo(w - m, pointsUp ? w - m : m);
            p.close();
            paint.setStyle(Paint.Style.FILL);
            paint.setColor(Color.argb(held ? 240 : 170, 255, 255, 255));
            canvas.drawPath(p, paint);
        }
    }

    static class Finger {
        final float fromX, fromY;
        final View owner;
        float x, y;
        boolean moved;

        Finger(float x, float y, View owner) {
            this.x = fromX = x;
            this.y = fromY = y;
            this.owner = owner;
        }
    }

    @SuppressWarnings("deprecation")
    static Display display(Activity a) { return a.getWindowManager().getDefaultDisplay(); }

    static Point size(Activity a) {
        Point size = new Point();
        display(a).getRealSize(size);
        return size;
    }

    static float unit(Activity a) {                              // the unit of Trivox: a 360th of the shorter side of the screen
        Point size = size(a);
        return Math.max(1f, Math.min(size.x, size.y) / 360f);
    }

    static void fastest(Activity a) {                            // the fastest mode of the screen that has its present size, as in the check. And the screen stays on
        a.getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        Display.Mode is = display(a).getMode(), best = is;
        for (Display.Mode m : display(a).getSupportedModes())
            if (m.getPhysicalWidth() == is.getPhysicalWidth() && m.getPhysicalHeight() == is.getPhysicalHeight() && m.getRefreshRate() > best.getRefreshRate()) best = m;
        WindowManager.LayoutParams how = a.getWindow().getAttributes();
        how.preferredDisplayModeId = best.getModeId();
        a.getWindow().setAttributes(how);
    }

    @SuppressWarnings("deprecation")
    static void hideBars(Activity a) {
        a.getWindow().getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY | View.SYSTEM_UI_FLAG_FULLSCREEN | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                | View.SYSTEM_UI_FLAG_LAYOUT_STABLE | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION);
    }
}
