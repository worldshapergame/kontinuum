// Stage 0: walk mode. The controls are those of Trivox (src/game/game.cpp there, drawHUD and handleWorldPointers): the same places, sizes, colours and drag.
// The stick at the lower left moves, dragging anywhere else looks around, the two arrows go up and down. src/walk.goose does the moving.
package com.brainiac.kontinuum;

import android.app.Activity;
import android.content.Context;
import android.graphics.Color;
import android.graphics.Point;
import android.graphics.Rect;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.SurfaceHolder;
import android.view.SurfaceView;
import android.view.View;
import android.widget.FrameLayout;
import android.widget.TextView;

import com.brainiac.kontinuum.Controls.Arrow;
import com.brainiac.kontinuum.Controls.Finger;
import com.brainiac.kontinuum.Controls.Stick;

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
    private Pad controls;
    private TextView words;
    private boolean visible;
    private long since;

    @Override
    protected void onCreate(Bundle saved) {
        super.onCreate(saved);
        Controls.fastest(this);
        Point size = Controls.size(this);
        SurfaceView picture = new SurfaceView(this);
        picture.getHolder().setFixedSize(960, Math.round(960f * size.y / size.x) & ~1);
        picture.getHolder().addCallback(this);
        FrameLayout root = new FrameLayout(this);
        root.addView(picture, new FrameLayout.LayoutParams(-1, -1));
        controls = new Pad(this, Controls.unit(this));
        root.addView(controls, new FrameLayout.LayoutParams(-1, -1));
        setContentView(root);
    }

    @Override
    public void onWindowFocusChanged(boolean has) {
        super.onWindowFocusChanged(has);
        if (has) Controls.hideBars(this);
        else controls.letGo();
    }

    @Override
    public void surfaceCreated(SurfaceHolder holder) {}

    @Override
    public void surfaceChanged(SurfaceHolder holder, int format, int width, int height) {
        if (width != 960 || visible) return;                     // it also comes once before the size is right
        visible = true;
        want();
        CheckActivity.begin(holder.getSurface(), getApplicationInfo().nativeLibraryDir, getFilesDir().getPath());
        since = SystemClock.uptimeMillis();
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
            CheckActivity.look(WalkActivity.this);
            String said = CheckActivity.text(1);
            boolean failed = CheckActivity.state() == FAILED;
            String now = failed ? "Walk mode did not work. " + said : said.isEmpty() ? speedWords(speed()) : SystemClock.uptimeMillis() - since < 1000 ? "" : said;
            if (!now.contentEquals(words.getText())) words.setText(now);
            if (!failed) clock.postDelayed(this, 100);
        }
    };

    private static String speedWords(double v) {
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
    private class Pad extends FrameLayout {
        private final float u;
        private final Stick stick;
        private final Arrow up, down;
        private final Map<Integer, Finger> fingers = new HashMap<>();

        Pad(Context context, float unit) {
            super(context);
            u = unit;
            stick = new Stick(context, u);
            up = new Arrow(context, u, true);
            down = new Arrow(context, u, false);
            addView(stick, at(Gravity.BOTTOM | Gravity.LEFT, 124, 124, 0, 0));                  // its middle is 62 from the left and from below
            addView(up, at(Gravity.BOTTOM | Gravity.RIGHT, 46, 46, 12, 66));
            addView(down, at(Gravity.BOTTOM | Gravity.RIGHT, 46, 46, 12, 14));
            words = new TextView(context);
            words.setTextColor(Color.WHITE);
            words.setTextSize(15);
            words.setShadowLayer(4, 0, 0, Color.BLACK);
            words.setGravity(Gravity.BOTTOM);                    // the speed is one line, but what went wrong or what it waits for can be five
            addView(words, at(Gravity.BOTTOM | Gravity.LEFT, 230, 120, 0, 130));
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
        }

        private FrameLayout.LayoutParams at(int side, float w, float h, float fromRight, float fromBelow) {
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
                        if (f.owner == null && f.moved) turn(dx * sens, -dy * sens);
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
            tell();
            return true;
        }

        private View owner(float x, float y) {                   // what a finger took hold of. null: the world, it looks around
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
            pad(x, y, up.held, down.held);
        }
    }
}
