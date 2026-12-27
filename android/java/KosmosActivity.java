// Stage 1: the kosmos. One finger looks around, or carves, or adds stone; two fingers zoom to the place between them; the stick at the lower left goes over the ground and the
// arrows go up and down, as in walk mode. src/kosmos.goose does all of it, this only says what the fingers do and shows what comes back.
package com.brainiac.kontinuum;

import android.app.Activity;
import android.content.ClipData;
import android.content.ClipboardManager;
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

import java.util.ArrayList;
import java.util.Collections;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;

public class KosmosActivity extends Activity implements SurfaceHolder.Callback {
    static { System.loadLibrary("kontinuum"); }

    private static native void want();
    private static native void pad(int what, double v, boolean more);      // more: it comes on top of what waits there
    private static native void hand(int what, double x, double y);
    private static native void told(double[] to);
    private static native String report();

    // The orders are those of src/kosmos.goose
    private static final int RIGHT = 0, AHEAD = 1, RISE = 2, ZOOM = 3, TOOL = 4, BRUSH = 5, AT_X = 6, AT_Y = 7, TURN_X = 8, TURN_Y = 9, PINCH = 10, TESTS = 11;
    private static final int NEAR = 0, RATE = 1, IN_TIME = 2, BYTES = 3, STROKES = 4, TESTING = 5, END = 6, PUT_ASIDE = 7, WIDTH = 8, READY = 10, MISSED = 11, TELLS = 24;
    private static final int DOWN = 0, MOVED = 1, UP = 2, FAILED = 3;
    private static final String[] TOOLS = { "Look", "Carve", "Add" }, SIZES = { "small", "middle", "large" };
    private static final double[] BRUSHES = { 0.03, 0.08, 0.2 };           // radius, as part of the distance to the stone

    private final Handler clock = new Handler(Looper.getMainLooper());
    private final double[] tells = new double[TELLS];
    private Pad controls;
    private boolean visible, finished;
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
        finished = false;
        CheckActivity.look(this);
        want();
        controls.letGo();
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
        CheckActivity.stop();                                    // comes back when the file is written and nothing draws any more
    }

    private final Runnable tick = new Runnable() {
        @Override
        public void run() {
            CheckActivity.look(KosmosActivity.this);
            told(tells);
            boolean failed = CheckActivity.state() == FAILED;
            if (tells[TESTING] < 0 && !finished) {
                finished = true;
                getPreferences(MODE_PRIVATE).edit().putString("report", report()).apply();
            }
            if (tells[TESTING] > 0) finished = false;
            controls.show(failed);
            if (!failed) clock.postDelayed(this, 100);
        }
    };

    // ── In words ────────────────────────────────────────────────────────────────────────

    private static final double LIGHT_YEAR = 15.976;             // as a power of ten, metres
    private static String far(double l) {                        // l: the power of ten, metres
        if (l > LIGHT_YEAR + 6) return power(l - LIGHT_YEAR) + " light years";
        if (l > LIGHT_YEAR) return String.format(Locale.ROOT, "%,.0f light years", Math.pow(10, l - LIGHT_YEAR));
        if (l >= 9) return power(l - 3) + " km";
        if (l >= 3) return String.format(Locale.ROOT, l < 4 ? "%,.1f km" : "%,.0f km", Math.pow(10, l - 3));
        if (l >= 0) return String.format(Locale.ROOT, l < 1 ? "%.1f m" : "%.0f m", Math.pow(10, l));
        if (l >= -2) return String.format(Locale.ROOT, "%.0f cm", Math.pow(10, l + 2));
        if (l >= -3) return String.format(Locale.ROOT, "%.1f mm", Math.pow(10, l + 3));
        if (l >= -6) return String.format(Locale.ROOT, "%.0f thousandths of a mm", Math.max(1, Math.pow(10, l + 6)));
        return power(l) + " m";
    }
    private static String power(double l) {                      // 3 x 10^-35
        int tens = (int) Math.floor(l);
        return String.format(Locale.ROOT, "%.0f x 10^%d", Math.floor(Math.pow(10, l - tens)), tens);
    }

    private static final Object[][] LIKE = {                     // what is about as large as that
        { -1000.0, "no words for this" }, { -45.0, "smaller than anything known" }, { -35.5, "where space itself may end" }, { -33.0, "far below an electron's trace" }, { -17.0, "inside a proton" },
        { -15.5, "like a proton" }, { -13.5, "inside an atom" }, { -10.7, "like an atom" }, { -9.3, "like a molecule" }, { -7.8, "like a virus" }, { -6.3, "like a bacterium" }, { -5.0, "like dust" },
        { -3.7, "like a grain of sand" }, { -2.5, "like a pebble" }, { -1.2, "like a hand" }, { -0.2, "like a person" }, { 0.9, "like a house" }, { 2.0, "like a hill" }, { 3.4, "like a mountain" },
        { 4.6, "like a country" }, { 5.8, "like the planet" }, { 7.5, "like a giant planet" }, { 8.8, "like the sun" }, { 10.0, "like the way to the sun" }, { 11.7, "like a solar system" },
        { 14.5, "like the way to the next star" }, { 17.5, "like a cloud of stars" }, { 20.0, "like a galaxy" }, { 22.0, "like the way to the next galaxy" }, { 25.0, "like all that can be seen" },
        { 27.5, "farther than anything known" } };
    private static String like(double l) {
        String said = "";
        for (Object[] one : LIKE) if (l >= (Double) one[0]) said = (String) one[1];
        return said;
    }
    private static String bytes(double n) { return n < 10000 ? String.format(Locale.ROOT, "%,.0f bytes", n) : String.format(Locale.ROOT, "%.1f KB", n / 1000); }

    // ── The controls ────────────────────────────────────────────────────────────────────

    private class Pad extends FrameLayout {
        private final float u;
        private final Stick stick;
        private final Arrow up, down;
        private final TextView nearer, farther, brush, words, more, test, copy;
        private final TextView[] tools = new TextView[3];
        private final Map<Integer, Finger> fingers = new HashMap<>();
        private int tool, size = 1;
        private boolean working;                                 // a finger is making a stroke
        private double apart = 0, midX, midY;                    // of the two fingers that zoom

        Pad(Context context, float unit) {
            super(context);
            u = unit;
            stick = new Stick(context, u);
            up = new Arrow(context, u, true);
            down = new Arrow(context, u, false);
            addView(stick, at(Gravity.BOTTOM | Gravity.LEFT, 124, 124, 0, 0));
            addView(up, at(Gravity.BOTTOM | Gravity.RIGHT, 46, 46, 12, 66));
            addView(down, at(Gravity.BOTTOM | Gravity.RIGHT, 46, 46, 12, 14));
            nearer = button("+", 26);
            farther = button("\u2212", 26);
            addView(nearer, at(Gravity.BOTTOM | Gravity.RIGHT, 46, 46, 12, 184));
            addView(farther, at(Gravity.BOTTOM | Gravity.RIGHT, 46, 46, 12, 132));
            for (int i = 0; i < 3; i++) {
                tools[i] = button(TOOLS[i], 14);
                addView(tools[i], at(Gravity.BOTTOM | Gravity.RIGHT, 50, 40, 70 + 54 * (2 - i), 14));
            }
            brush = button("", 13);
            addView(brush, at(Gravity.BOTTOM | Gravity.RIGHT, 158, 34, 70, 60));
            TextView back = button("Back", 15);
            back.setOnClickListener(v -> finish());
            addView(back, top(60, 30, 12, 40, Gravity.LEFT));
            test = button("Test", 15);
            addView(test, top(92, 30, 12, 40, Gravity.RIGHT));
            copy = button("Copy report", 15);
            addView(copy, top(92, 30, 12, 76, Gravity.RIGHT));
            copy.setVisibility(GONE);                            // only when there is a report
            words = line(16);
            more = line(13);
            addView(words, top(336, 24, 12, 112, Gravity.LEFT));
            addView(more, top(336, 60, 12, 134, Gravity.LEFT));
            test.setOnClickListener(v -> pad(TESTS, 1, true));
            copy.setOnClickListener(v -> {
                ((ClipboardManager) getSystemService(Context.CLIPBOARD_SERVICE)).setPrimaryClip(ClipData.newPlainText("Kontinuum report", getPreferences(MODE_PRIVATE).getString("report", "")));
                copy.setText("Copied");
            });
            nearer.setContentDescription("nearer");
            farther.setContentDescription("farther");
            choose(0);
        }

        private TextView line(int large) {
            TextView t = new TextView(getContext());
            t.setTextColor(Color.WHITE);
            t.setTextSize(large);
            t.setShadowLayer(4, 0, 0, Color.BLACK);
            return t;
        }
        private TextView button(String what, int large) {
            TextView t = new TextView(getContext());
            t.setText(what);
            t.setTextColor(Color.WHITE);
            t.setTextSize(large);
            t.setGravity(Gravity.CENTER);
            t.setBackgroundColor(0x5A000000);
            return t;
        }
        private FrameLayout.LayoutParams at(int side, float w, float h, float fromRight, float fromBelow) {
            FrameLayout.LayoutParams p = new FrameLayout.LayoutParams(Math.round(u * w), Math.round(u * h), side);
            p.rightMargin = Math.round(u * fromRight);
            p.bottomMargin = Math.round(u * fromBelow);
            return p;
        }
        private FrameLayout.LayoutParams top(float w, float h, float fromSide, float fromTop, int side) {
            FrameLayout.LayoutParams p = new FrameLayout.LayoutParams(Math.round(u * w), Math.round(u * h), Gravity.TOP | side);
            if (side == Gravity.LEFT) p.leftMargin = Math.round(u * fromSide);
            else p.rightMargin = Math.round(u * fromSide);
            p.topMargin = Math.round(u * fromTop);
            return p;
        }

        private void choose(int which) {
            tool = which;
            for (int i = 0; i < 3; i++) tools[i].setBackgroundColor(i == which ? 0xA05A8A46 : 0x5A000000);
            brush.setVisibility(which == 0 ? GONE : VISIBLE);
            brush.setText("Brush: " + SIZES[size]);
            pad(TOOL, tool, false);
            pad(BRUSH, BRUSHES[size], false);
        }

        void show(boolean failed) {
            if (failed) { set(words, "The kosmos did not open."); set(more, CheckActivity.text(1)); return; }
            if (tells[READY] <= 0) {                             // the first picture is not there yet
                if (SystemClock.uptimeMillis() - since > 1000) set(more, CheckActivity.text(1));
                return;
            }
            double l = tells[NEAR] * Math.log10(2);
            set(words, far(l) + (tells[END] > 0 ? ", the deepest place" : tells[END] < 0 ? ", the farthest place" : ""));
            StringBuilder s = new StringBuilder(like(l));
            if (tells[RATE] > 0) s.append(String.format(Locale.ROOT, "\n%.0f a second, %.0f %% in time", tells[RATE], tells[IN_TIME]));
            s.append(String.format(Locale.ROOT, "\nfile: %s, %.0f %s", bytes(tells[BYTES]), tells[STROKES], tells[STROKES] == 1 ? "stroke" : "strokes"));
            if (tells[MISSED] > 0 && tool > 0) s.append("\nThere is no stone to touch.");
            if (tells[PUT_ASIDE] > 0) s.append("\nThe old file was damaged. It lies beside a new one.");
            set(more, s.toString());
            set(test, tells[TESTING] > 0 ? String.format(Locale.ROOT, "Stop (%d:%02d)", (int) tells[TESTING] / 60, (int) tells[TESTING] % 60) : "Test");
            boolean any = !getPreferences(MODE_PRIVATE).getString("report", "").isEmpty() && tells[TESTING] <= 0;
            copy.setVisibility(any ? VISIBLE : GONE);
            if (!any) set(copy, "Copy report");
        }
        private void set(TextView t, String s) { if (!s.contentEquals(t.getText())) t.setText(s); }

        @Override
        protected void onLayout(boolean changed, int l, int t, int r, int b) {
            super.onLayout(changed, l, t, r, b);                 // a push of the stick to the left must not go back
            setSystemGestureExclusionRects(Collections.singletonList(new Rect(0, getHeight() - Math.round(u * 140), Math.round(u * 150), getHeight())));
        }

        void letGo() {
            fingers.clear();
            endStroke();
            tell();
        }

        private double x(float x) { return 2.0 * x / Math.max(1, getWidth()) - 1; }           // -1 to 1, from the middle to the right and up
        private double y(float y) { return 1 - 2.0 * y / Math.max(1, getHeight()); }
        private void endStroke() { if (working) hand(UP, 0, 0); working = false; }
        private List<Finger> free() {                            // the fingers on the world, and not on a button
            List<Finger> list = new ArrayList<>();
            for (Finger f : fingers.values()) if (f.owner == null) list.add(f);
            return list;
        }

        @Override
        public boolean onTouchEvent(MotionEvent e) {
            int index = e.getActionIndex(), id = e.getPointerId(index);
            switch (e.getActionMasked()) {
                case MotionEvent.ACTION_DOWN:
                    fingers.clear();
                    endStroke();
                    // and as every other finger
                case MotionEvent.ACTION_POINTER_DOWN: {
                    Finger f = new Finger(e.getX(index), e.getY(index), owner(e.getX(index), e.getY(index)));
                    fingers.put(id, f);
                    for (int i = 0; i < 3; i++) if (f.owner == tools[i]) { endStroke(); choose(i); }
                    if (f.owner == brush) { size = (size + 1) % 3; choose(tool); }
                    if (f.owner == null) {
                        if (free().size() == 1 && tool > 0) { hand(DOWN, x(f.x), y(f.y)); working = true; }
                        else endStroke();                        // two fingers zoom, whatever the tool is
                    }
                    apart = 0;
                    break;
                }
                case MotionEvent.ACTION_MOVE: {
                    double sens = 0.0042 * 360 / Math.max(1, Math.min(getWidth(), getHeight())) * 2.2;
                    boolean alone = free().size() == 1;
                    for (int i = 0; i < e.getPointerCount(); i++) {
                        Finger f = fingers.get(e.getPointerId(i));
                        if (f == null) continue;
                        float dx = e.getX(i) - f.x, dy = e.getY(i) - f.y;
                        if (dx == 0 && dy == 0) continue;
                        f.x += dx;
                        f.y += dy;
                        if (Math.hypot(f.x - f.fromX, f.y - f.fromY) > 5 * u) f.moved = true;
                        if (f.owner != null || !alone) continue;
                        if (working) {
                            for (int k = 0; k < e.getHistorySize(); k++) hand(MOVED, x(e.getHistoricalX(i, k)), y(e.getHistoricalY(i, k)));
                            hand(MOVED, x(f.x), y(f.y));
                        } else if (tool == 0 && f.moved) { pad(TURN_X, dx * sens, true); pad(TURN_Y, -dy * sens, true); }
                    }
                    pinch(sens);
                    break;
                }
                case MotionEvent.ACTION_POINTER_UP:
                    fingers.remove(id);
                    endStroke();
                    apart = 0;
                    break;
                case MotionEvent.ACTION_UP:
                case MotionEvent.ACTION_CANCEL:
                    fingers.clear();
                    endStroke();
                    break;
            }
            tell();
            return true;
        }

        private void pinch(double sens) {                        // two fingers: apart is nearer, to the place between them. Both together to a side: looks around
            List<Finger> two = free();
            if (two.size() < 2) return;
            Finger a = two.get(0), b = two.get(1);
            double now = Math.max(Math.hypot(a.x - b.x, a.y - b.y), 20 * u), x = (a.x + b.x) / 2, y = (a.y + b.y) / 2;
            if (apart > 0) {
                pad(AT_X, x((float) x), false);
                pad(AT_Y, y((float) y), false);
                pad(PINCH, 1.6 * Math.log(now / apart) / Math.log(2), true);
                pad(TURN_X, (midX - x) * sens * 0.5, true);      // the ground stays under the fingers
                pad(TURN_Y, (y - midY) * sens * 0.5, true);
            }
            apart = now;
            midX = x;
            midY = y;
        }

        private View owner(float x, float y) {                   // what a finger took hold of. null: the world
            if (x < 128 * u && y > getHeight() - 128 * u) return stick;
            for (View v : new View[] { up, down, nearer, farther, tools[0], tools[1], tools[2], brush })
                if (v.getVisibility() == VISIBLE && x >= v.getLeft() - 3 * u && x < v.getRight() + 3 * u && y >= v.getTop() - 3 * u && y < v.getBottom() + 3 * u) return v;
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
            boolean in = on(nearer) != null, out = on(farther) != null;
            nearer.setBackgroundColor(in ? 0xA05A8A46 : 0x5A000000);
            farther.setBackgroundColor(out ? 0xA05A8A46 : 0x5A000000);
            pad(RIGHT, x, false);
            pad(AHEAD, y, false);
            pad(RISE, (up.held ? 1 : 0) - (down.held ? 1 : 0), false);
            pad(ZOOM, (in ? 1 : 0) - (out ? 1 : 0), false);
        }
    }
}
