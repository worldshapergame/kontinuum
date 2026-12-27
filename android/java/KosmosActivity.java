// Stage 1: a kosmos on the screen. One finger looks around, or adds and carves stone; two fingers take hold of the stone: apart is nearer, together is farther away.
// The stick and the arrows are those of walk mode (Controls.java). src/kosmos.goose does all the moving; this only says where the fingers are (native/play.c).
package com.brainiac.kontinuum;

import android.app.Activity;
import android.content.Context;
import android.content.SharedPreferences;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.Rect;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.SurfaceHolder;
import android.view.View;
import android.view.WindowManager;
import android.widget.FrameLayout;
import android.widget.TextView;

import java.util.Collections;
import java.util.HashMap;
import java.util.Locale;
import java.util.Map;

public class KosmosActivity extends Activity implements SurfaceHolder.Callback {
    static { System.loadLibrary("kontinuum"); }

    private static native void want(String path);
    private static native void set(int what, double v);
    private static native void hold(double count, boolean held, double x0, double y0, double x1, double y1, double scale);
    private static native void hand(double what, double x, double y);
    private static native void told(double[] out);
    private static native String report();

    static final String FILE = "file", REPORT = "report", CRASH = "crash report", PLAYED = "played";       // the last three in notes()
    private static final int FAILED = 3;
    private static final int RIGHT = 0, AHEAD = 1, UP = 2, DOWN = 3, TURN_X = 4, TURN_Y = 5, FINGERS = 6, BUTTON = 14, TOOL = 15, BRUSH = 16, HOME = 17;       // places in Touch of kosmos.goose
    private static final int T_SPEED = 0, T_WIDTH = 1, T_FPS = 2, T_BYTES = 3, T_STROKES = 4, T_END = 5, T_TROUBLE = 6, T_FULL = 7;                           // TELL_… there
    private static final int COMES = 0, MOVES = 1, LEAVES = 2;   // what a finger does that adds or carves
    private final Handler clock = new Handler(Looper.getMainLooper());
    private final Controls.Phone phone = new Controls.Phone();
    private final double[] numbers = new double[8];
    private Pad controls;
    private TextView wide, small, speed;
    private String file = "";
    private boolean visible;

    @Override
    protected void onCreate(Bundle saved) {
        super.onCreate(saved);
        StartActivity.look(this);
        file = getIntent().getStringExtra(FILE);
        if (file == null) { finish(); return; }
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        Controls.fastest(this);
        FrameLayout root = new FrameLayout(this);
        root.addView(Controls.stone(this, this), new FrameLayout.LayoutParams(-1, -1));
        controls = new Pad(this, Controls.unit(this));
        root.addView(controls, new FrameLayout.LayoutParams(-1, -1));
        setContentView(root);
    }

    @Override
    public void onWindowFocusChanged(boolean has) {
        super.onWindowFocusChanged(has);
        if (has) Controls.hideBars(this);
        else if (controls != null) controls.letGo();
    }

    @Override
    public void surfaceCreated(SurfaceHolder holder) {}

    @Override
    public void surfaceChanged(SurfaceHolder holder, int format, int width, int height) {
        if (width != 960 || visible) return;                     // it also comes once before the size is right
        visible = true;
        phone.look(this);
        want(file);
        controls.tellChoice();
        CheckActivity.begin(holder.getSurface(), getApplicationInfo().nativeLibraryDir, getFilesDir().getPath());
        clock.post(tick);
    }

    @Override
    public void surfaceDestroyed(SurfaceHolder holder) {
        if (!visible) return;
        visible = false;
        clock.removeCallbacks(tick);
        controls.letGo();
        CheckActivity.stop();                                    // comes back when nothing draws any more, and all is saved
        String said = report();
        SharedPreferences.Editor kept = notes(this).edit();
        if (!said.isEmpty()) kept.putString(REPORT, said);
        kept.apply();
        notes(this).edit().putLong(PLAYED, System.currentTimeMillis()).apply();   // the first screen is there before the last stroke is in the file: it looks again now
        if (isFinishing() && !said.isEmpty()) Log.i("kontinuum", said);             // tests/phone.py reads it here
    }

    static SharedPreferences notes(Context context) { return context.getSharedPreferences("play", MODE_PRIVATE); }

    private final Runnable tick = new Runnable() {
        @Override
        public void run() {
            phone.look(KosmosActivity.this);
            String said = CheckActivity.text(1);
            boolean failed = CheckActivity.state() == FAILED;
            told(numbers);
            if (failed) said = "This did not work. " + said;
            else if (numbers[T_TROUBLE] != 0) said = "The kosmos cannot be saved: error " + (int) numbers[T_TROUBLE] + ". Is the memory of the phone full?";
            else if (numbers[T_FULL] != 0) said = "This kosmos is full: no more strokes fit into it.";
            else if (numbers[T_END] > 0) said = "Farther away there is nothing more to see.";
            else if (numbers[T_END] == 0 && numbers[T_FPS] > 0) said = "Nearer than this the numbers of this version do not reach.";
            show(wide, numbers[T_FPS] > 0 ? Controls.length(numbers[T_WIDTH]) + " wide" : "");
            show(small, !said.isEmpty() ? said : numbers[T_FPS] > 0 ? String.format(Locale.ROOT, "%.0f pictures a second, file: %,.0f bytes", numbers[T_FPS], numbers[T_BYTES]) : "");
            show(speed, controls.moves() ? numbers[T_SPEED] > 300 ? "" : Controls.speed(Math.pow(10, numbers[T_SPEED])) : "");
            if (!failed) clock.postDelayed(this, 100);
        }
    };

    private static void show(TextView view, String words) { if (!words.contentEquals(view.getText())) view.setText(words); }

    // ── The controls ────────────────────────────────────────────────────────────────────

    // What the fingers on the stone do together. WAITS: a finger that wants to add or carve has just come: if a second one follows at once, they take hold.
    // HOLDS: two fingers. NOTHING: one of the two has left; the other one does nothing any more, so that no stroke begins by mistake.
    private enum Does { NOTHING, TURNS, WAITS, DRAWS, HOLDS }

    private class Pad extends FrameLayout {
        private static final int LOOK = 0, ADD = 1, CARVE = 2;
        private static final long WAIT = 90;                     // milliseconds
        private final float u;
        private final Controls.Stick stick;
        private final Controls.Key up, down, plus, minus;
        private final Controls.Key[] tools = new Controls.Key[3], sizes = new Controls.Key[3];
        private final Ring ring;
        private final Map<Integer, Controls.Finger> fingers = new HashMap<>();
        private Does does = Does.NOTHING;
        private Controls.Finger first, second;                   // on the stone
        private double grabs, fromX, fromY, apart;
        private int tool = LOOK, brush = 1;
        private int homes;

        Pad(Context context, float unit) {
            super(context);
            u = unit;
            stick = new Controls.Stick(context, u);
            addView(stick, Controls.at(u, Gravity.BOTTOM | Gravity.LEFT, 124, 124, 0, 0));
            down = key(Controls.DOWN, 12, 14);
            up = key(Controls.UP, 12, 66);
            minus = key(Controls.MINUS, 12, 134);
            plus = key(Controls.PLUS, 12, 186);
            for (int i = 0; i < 3; i++) {
                tools[i] = key(Controls.LOOK + i, 66 + 50 * (2 - i), 14);
                sizes[i] = key(Controls.SMALL + i, 66 + 50 * (2 - i), 66);
            }
            ring = new Ring(context);
            addView(ring, new LayoutParams(-1, -1));
            speed = Controls.words(context, 15, false);
            speed.setPadding(Math.round(u * 24), 0, 0, 0);
            addView(speed, Controls.at(u, Gravity.BOTTOM | Gravity.LEFT, 180, 24, 0, 126));
            wide = Controls.words(context, 20, true);
            wide.setGravity(Gravity.CENTER);
            wide.setMaxLines(1);
            wide.setAutoSizeTextTypeUniformWithConfiguration(12, 20, 1, TypedValue.COMPLEX_UNIT_SP);   // "1.9 billion light years wide" is long
            addView(wide, Controls.at(u, Gravity.TOP | Gravity.CENTER_HORIZONTAL, 200, 30, 0, 40));
            small = Controls.words(context, 13, false);
            small.setGravity(Gravity.CENTER_HORIZONTAL);
            addView(small, Controls.at(u, Gravity.TOP | Gravity.CENTER_HORIZONTAL, 320, 60, 0, 72));
            addView(Controls.button(context, "Back", KosmosActivity.this::finish), Controls.at(u, Gravity.TOP | Gravity.LEFT, 60, 30, 12, 40));
            addView(Controls.button(context, "Home", () -> set(HOME, ++homes)), Controls.at(u, Gravity.TOP | Gravity.RIGHT, 60, 30, 12, 40));
            choose(LOOK, brush);
        }

        private Controls.Key key(int kind, float fromRight, float fromBelow) {
            Controls.Key k = new Controls.Key(getContext(), u, kind);
            addView(k, Controls.at(u, Gravity.BOTTOM | Gravity.RIGHT, 46, 46, fromRight, fromBelow));
            return k;
        }

        @Override
        protected void onLayout(boolean changed, int l, int t, int r, int b) {
            super.onLayout(changed, l, t, r, b);                 // a push of the stick to the left must not go back
            setSystemGestureExclusionRects(Collections.singletonList(new Rect(0, getHeight() - Math.round(u * 140), Math.round(u * 150), getHeight())));
        }

        void choose(int newTool, int newBrush) {
            tool = newTool;
            brush = newBrush;
            for (int i = 0; i < 3; i++) {
                tools[i].choose(i == tool);
                sizes[i].choose(i == brush);
                sizes[i].setVisibility(tool == LOOK ? INVISIBLE : VISIBLE);
            }
            tellChoice();
        }

        void tellChoice() {                                      // also after the kosmos was opened again
            set(TOOL, tool);
            set(BRUSH, brush);
            set(HOME, homes);
        }

        boolean moves() { return on(stick) != null || on(up) != null || on(down) != null; }

        void letGo() {
            leave();
            fingers.clear();
            tell();
        }

        @Override
        public boolean onTouchEvent(MotionEvent e) {
            int index = e.getActionIndex(), id = e.getPointerId(index);
            switch (e.getActionMasked()) {
                case MotionEvent.ACTION_DOWN:
                    leave();
                    fingers.clear();
                    requestUnbufferedDispatch(e);                // the newest place of the finger, not the one of the last beat of the screen
                    // and as every other finger
                case MotionEvent.ACTION_POINTER_DOWN:
                    comes(id, new Controls.Finger(e.getX(index), e.getY(index), owner(e.getX(index), e.getY(index))));
                    break;
                case MotionEvent.ACTION_MOVE:
                    double sens = 0.0042 * 360 / Math.max(1, Math.min(getWidth(), getHeight())) * 2.2;
                    for (int i = 0; i < e.getPointerCount(); i++) {
                        Controls.Finger f = fingers.get(e.getPointerId(i));
                        if (f == null) continue;
                        float dx = e.getX(i) - f.x, dy = e.getY(i) - f.y;
                        f.x += dx;
                        f.y += dy;
                        if (Math.hypot(f.x - f.fromX, f.y - f.fromY) > 5 * u) f.moved = true;
                        if (f != first || !f.moved) continue;
                        if (does == Does.TURNS) { set(TURN_X, dx * sens); set(TURN_Y, -dy * sens); }
                        if (does == Does.WAITS) begins.run();
                        if (does == Does.DRAWS && (dx != 0 || dy != 0)) hand(MOVES, f.x / getWidth(), f.y / getHeight());
                    }
                    if (does == Does.HOLDS) {
                        double now = Math.max(Math.hypot(first.x - second.x, first.y - second.y), 20 * u);
                        hold(grabs, true, fromX, fromY, (first.x + second.x) / 2 / getWidth(), (first.y + second.y) / 2 / getHeight(), now / apart);
                        apart = now;
                    }
                    break;
                case MotionEvent.ACTION_POINTER_UP:
                    leaves(id);
                    break;
                case MotionEvent.ACTION_UP:
                    leaves(id);
                    fingers.clear();
                    break;
                case MotionEvent.ACTION_CANCEL:
                    leave();
                    fingers.clear();
                    break;
            }
            tell();
            return true;
        }

        private void comes(int id, Controls.Finger f) {
            fingers.put(id, f);
            for (int i = 0; i < 3; i++) {
                if (f.owner == tools[i]) choose(i, brush);
                if (f.owner == sizes[i]) { choose(tool, i); ring.shows(i); }
            }
            if (f.owner != null) return;
            if (first == null) {
                first = f;
                does = tool == LOOK ? Does.TURNS : Does.WAITS;
                if (does == Does.WAITS) postDelayed(begins, WAIT);
            } else if (second == null) {
                removeCallbacks(begins);
                if (does == Does.DRAWS) hand(LEAVES, first.x / getWidth(), first.y / getHeight());
                second = f;
                does = Does.HOLDS;
                fromX = (first.x + second.x) / 2 / getWidth();
                fromY = (first.y + second.y) / 2 / getHeight();
                apart = Math.max(Math.hypot(first.x - second.x, first.y - second.y), 20 * u);
                hold(++grabs, true, fromX, fromY, fromX, fromY, 1);
            }
        }

        private void leaves(int id) {
            Controls.Finger f = fingers.remove(id);
            if (f == null || f != first && f != second) return;
            if (does == Does.WAITS) begins.run();                // a short tap: one ball
            if (does == Does.DRAWS) hand(LEAVES, f.x / getWidth(), f.y / getHeight());
            if (does == Does.HOLDS) hold(grabs, false, fromX, fromY, (first.x + second.x) / 2 / getWidth(), (first.y + second.y) / 2 / getHeight(), 1);
            first = f == first ? second : first;                 // the one that is still there
            second = null;
            does = first != null && tool == LOOK ? Does.TURNS : Does.NOTHING;
        }

        private void leave() {                                   // all of them at once, and not because the person wanted it: a finger that has only just come adds nothing
            if (does == Does.WAITS) does = Does.NOTHING;
            for (Integer id : new java.util.ArrayList<>(fingers.keySet())) leaves(id);
            removeCallbacks(begins);
            first = second = null;
            does = Does.NOTHING;
        }

        private final Runnable begins = new Runnable() {
            @Override
            public void run() {
                removeCallbacks(this);
                if (does != Does.WAITS || first == null) return;
                does = Does.DRAWS;
                hand(COMES, first.fromX / getWidth(), first.fromY / getHeight());
            }
        };

        private View owner(float x, float y) {                   // what a finger took hold of. null: the stone
            if (x < 124 * u && y > getHeight() - 140 * u) return stick;
            for (int i = 0; i < getChildCount(); i++) {
                View a = getChildAt(i);
                if (a instanceof Controls.Key && a.getVisibility() == VISIBLE && x >= a.getLeft() - 2 * u && x < a.getRight() + 2 * u && y >= a.getTop() - 2 * u && y < a.getBottom() + 2 * u) return a;
            }
            return null;
        }

        private Controls.Finger on(View v) {
            for (Controls.Finger f : fingers.values()) if (f.owner == v) return f;
            return null;
        }

        private void tell() {
            Controls.Finger f = on(stick);
            float x = 0, y = 0;
            if (f != null) {
                x = (f.x - 62 * u) / (38 * u);
                y = (getHeight() - 62 * u - f.y) / (38 * u);
            }
            stick.set(x, y, f != null);
            for (Controls.Key k : new Controls.Key[] { up, down, plus, minus }) k.set(on(k) != null);
            set(RIGHT, x);
            set(AHEAD, y);
            set(UP, up.held ? 1 : 0);
            set(DOWN, down.held ? 1 : 0);
            set(BUTTON, (plus.held ? 1 : 0) - (minus.held ? 1 : 0));
            set(FINGERS, (first != null ? 1 : 0) + (second != null ? 1 : 0));
        }

        // Shows for a moment how large the ball is that adds or carves: the same on the screen at every size of the world.
        private class Ring extends View {
            private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
            private final float[] wide = { 0.016f, 0.05f, 0.15f };                       // BRUSHES in kosmos.goose
            private int which;

            Ring(Context context) {
                super(context);
                setVisibility(INVISIBLE);
            }

            void shows(int size) {
                which = size;
                setVisibility(VISIBLE);
                invalidate();
                removeCallbacks(away);
                postDelayed(away, 900);
            }

            private final Runnable away = () -> setVisibility(INVISIBLE);

            @Override
            protected void onDraw(Canvas canvas) {
                float r = wide[which] / 0.9326f * getHeight(), x = getWidth() / 2f, y = getHeight() / 2f;
                paint.setStyle(Paint.Style.FILL);
                paint.setColor(Color.argb(50, 255, 255, 255));
                canvas.drawCircle(x, y, r, paint);
                paint.setStyle(Paint.Style.STROKE);
                paint.setStrokeWidth(1.5f * u);
                paint.setColor(Color.argb(200, 255, 255, 255));
                canvas.drawCircle(x, y, r, paint);
            }
        }
    }
}
