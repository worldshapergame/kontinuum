// Stage 0: walk mode. The controls are those of Trivox (src/game/game.cpp there, drawHUD and handleWorldPointers): the same places, sizes, colours and drag.
// The stick at the lower left moves, dragging anywhere else looks around, the two arrows go up and down. src/walk.goose does the moving.
package com.brainiac.kontinuum;

import android.app.Activity;
import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.Path;
import android.graphics.Point;
import android.graphics.Rect;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.view.Display;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.SurfaceHolder;
import android.view.SurfaceView;
import android.view.View;
import android.view.WindowManager;
import android.widget.FrameLayout;
import android.widget.TextView;

import java.util.Collections;
import java.util.HashMap;
import java.util.Locale;
import java.util.Map;

public class WalkActivity extends Activity implements SurfaceHolder.Callback {
    static { System.loadLibrary("kontinuum"); }

    private static native void want();
    private static native void pad(double right, double ahead, boolean up, boolean down);
    private static native void turn(double right, double up);
    private static native double speed();

    private static final int FAILED = 3;
    private final Handler clock = new Handler(Looper.getMainLooper());
    Pad controls;
    private TextView words;
    private boolean visible;

    // What KosmosActivity does in its own way: it has the same stick, arrows and drag.
    void begin() { want(); }
    void pushed(double right, double ahead, boolean up, boolean down) { pad(right, ahead, up, down); }
    void turned(double right, double up) { turn(right, up); }
    String fast() { return speedWords(speed()); }
    String name() { return "Walk mode"; }
    void more(Pad pad) {}                                        // more buttons
    void look() {}                                               // ten times a second
    boolean world(MotionEvent e, Map<Integer, Finger> fingers) { return false; }     // the fingers that hold nothing. True: that was all

    @Override
    protected void onCreate(Bundle saved) {
        super.onCreate(saved);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        Display display = display();
        Display.Mode is = display.getMode(), best = is;            // the fastest mode of the screen, as in the check
        for (Display.Mode m : display.getSupportedModes())
            if (m.getPhysicalWidth() == is.getPhysicalWidth() && m.getPhysicalHeight() == is.getPhysicalHeight() && m.getRefreshRate() > best.getRefreshRate()) best = m;
        WindowManager.LayoutParams how = getWindow().getAttributes();
        how.preferredDisplayModeId = best.getModeId();
        getWindow().setAttributes(how);

        Point size = new Point();
        display.getRealSize(size);
        SurfaceView picture = new SurfaceView(this);
        picture.getHolder().setFixedSize(960, Math.round(960f * size.y / size.x) & ~1);
        picture.getHolder().addCallback(this);
        FrameLayout root = new FrameLayout(this);
        root.addView(picture, new FrameLayout.LayoutParams(-1, -1));
        controls = new Pad(this, Math.max(1f, Math.min(size.x, size.y) / 360f));
        root.addView(controls, new FrameLayout.LayoutParams(-1, -1));
        setContentView(root);
    }

    @Override
    public void onWindowFocusChanged(boolean has) {
        super.onWindowFocusChanged(has);
        if (has) hideBars();
        else controls.letGo();
    }

    @Override
    public void surfaceCreated(SurfaceHolder holder) {}

    @Override
    public void surfaceChanged(SurfaceHolder holder, int format, int width, int height) {
        if (width != 960 || visible) return;                     // it also comes once before the size is right
        visible = true;
        begin();
        CheckActivity.begin(holder.getSurface(), getApplicationInfo().nativeLibraryDir, getFilesDir().getPath());
        clock.post(tick);
    }

    @Override
    public void surfaceDestroyed(SurfaceHolder holder) {
        if (!visible) return;
        visible = false;
        clock.removeCallbacks(tick);
        controls.letGo();
        CheckActivity.stop();                                    // comes back when nothing draws any more
    }

    private final Runnable tick = new Runnable() {
        @Override
        public void run() {
            String said = CheckActivity.text(1);
            boolean failed = CheckActivity.state() == FAILED;
            String now = failed ? name() + " did not work. " + said : said.isEmpty() ? fast() : said;
            if (!now.contentEquals(words.getText())) words.setText(now);
            look();
            if (!failed) clock.postDelayed(this, 100);
        }
    };

    static String speedWords(double v) {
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

    // ── The controls ────────────────────────────────────────────────────────────────────

    // Lengths are in the units of Trivox: a 360th of the shorter side of the screen. Only the small parts are drawn anew, so the chip stays free for the stone.
    class Pad extends FrameLayout {
        final float u;
        private final Stick stick;
        private final Arrow up, down;
        private final Map<Integer, Finger> fingers = new HashMap<>();
        private boolean own;                                     // `world` does what the free fingers want

        Pad(Context context, float unit) {
            super(context);
            u = unit;
            stick = new Stick(context);
            up = new Arrow(context, true);
            down = new Arrow(context, false);
            addView(stick, at(Gravity.BOTTOM | Gravity.LEFT, 124, 124, 0, 0));                  // its middle is 62 from the left and from below
            addView(up, at(Gravity.BOTTOM | Gravity.RIGHT, 46, 46, 12, 66));
            addView(down, at(Gravity.BOTTOM | Gravity.RIGHT, 46, 46, 12, 14));
            words = new TextView(context);
            words.setTextColor(Color.WHITE);
            words.setTextSize(15);
            words.setShadowLayer(4, 0, 0, Color.BLACK);
            addView(words, at(Gravity.BOTTOM | Gravity.LEFT, 230, 24, 0, 126));
            words.setPadding(Math.round(u * 24), 0, 0, 0);
            TextView back = new TextView(context);
            back.setText("Back");
            back.setTextColor(Color.WHITE);
            back.setTextSize(15);
            back.setGravity(Gravity.CENTER);
            back.setBackgroundColor(0x5A000000);
            back.setOnClickListener(v -> finish());
            FrameLayout.LayoutParams where = at(Gravity.TOP | Gravity.LEFT, 60, 30, 0, 0);
            where.leftMargin = Math.round(u * 12);
            where.topMargin = Math.round(u * 40);
            addView(back, where);
            more(this);
        }

        FrameLayout.LayoutParams at(int side, float w, float h, float fromRight, float fromBelow) {
            FrameLayout.LayoutParams p = new FrameLayout.LayoutParams(Math.round(u * w), Math.round(u * h), side);
            p.rightMargin = Math.round(u * fromRight);
            p.bottomMargin = Math.round(u * fromBelow);
            return p;
        }

        @Override
        protected void onLayout(boolean changed, int l, int t, int r, int b) {
            super.onLayout(changed, l, t, r, b);                 // a push of the stick to the left must not go back
            setSystemGestureExclusionRects(Collections.singletonList(new Rect(0, getHeight() - Math.round(u * 140), Math.round(u * 150), getHeight())));
        }

        void letGo() {
            fingers.clear();
            own = world(null, fingers);
            tell();
        }

        @Override
        public boolean onTouchEvent(MotionEvent e) {
            int index = e.getActionIndex(), id = e.getPointerId(index);
            switch (e.getActionMasked()) {
                case MotionEvent.ACTION_DOWN:
                    fingers.clear();
                    // and as every other finger
                case MotionEvent.ACTION_POINTER_DOWN:
                    fingers.put(id, new Finger(e.getX(index), e.getY(index), owner(e.getX(index), e.getY(index))));
                    break;
                case MotionEvent.ACTION_MOVE:
                    double sens = 0.0042 * 360 / Math.max(1, Math.min(getWidth(), getHeight())) * 2.2;
                    for (int i = 0; i < e.getPointerCount(); i++) {
                        Finger f = fingers.get(e.getPointerId(i));
                        if (f == null) continue;
                        float dx = e.getX(i) - f.x, dy = e.getY(i) - f.y;
                        f.x += dx;
                        f.y += dy;
                        if (Math.hypot(f.x - f.fromX, f.y - f.fromY) > 5 * u) f.moved = true;
                        if (f.owner == null && f.moved && !own) turned(dx * sens, -dy * sens);
                    }
                    break;
                case MotionEvent.ACTION_POINTER_UP:
                    fingers.remove(id);
                    break;
                case MotionEvent.ACTION_UP:
                case MotionEvent.ACTION_CANCEL:
                    fingers.clear();
                    break;
            }
            own = world(e, fingers);
            tell();
            return true;
        }

        View owner(float x, float y) {                   // what a finger took hold of. null: the world, it looks around
            if (x < 150 * u && y > getHeight() - 140 * u) return stick;
            for (Arrow a : new Arrow[] { up, down })
                if (x >= a.getLeft() && x < a.getRight() && y >= a.getTop() && y < a.getBottom()) return a;
            return null;
        }

        private Finger on(View v) {
            for (Finger f : fingers.values()) if (f.owner == v) return f;
            return null;
        }

        private void tell() {
            Finger f = on(stick);
            float x = 0, y = 0;
            if (f != null) {
                x = (f.x - 62 * u) / (38 * u);
                y = (getHeight() - 62 * u - f.y) / (38 * u);
            }
            stick.set(x, y, f != null);
            up.set(on(up) != null);
            down.set(on(down) != null);
            pushed(x, y, up.held, down.held);
        }

        private class Stick extends View {
            private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
            private float x, y;
            private boolean held;

            Stick(Context context) { super(context); }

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

        private class Arrow extends View {
            private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
            private final boolean pointsUp;
            private boolean held;

            Arrow(Context context, boolean pointsUp) {
                super(context);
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
    }

    static class Finger {
        final float fromX, fromY;
        final View owner;
        float x, y;
        boolean moved, over;                                     // over: it had its part, what it does until it leaves does not count

        Finger(float x, float y, View owner) {
            this.x = fromX = x;
            this.y = fromY = y;
            this.owner = owner;
        }
    }

    @SuppressWarnings("deprecation")
    private Display display() { return getWindowManager().getDefaultDisplay(); }

    @SuppressWarnings("deprecation")
    private void hideBars() {
        getWindow().getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY | View.SYSTEM_UI_FLAG_FULLSCREEN | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                | View.SYSTEM_UI_FLAG_LAYOUT_STABLE | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION);
    }
}
