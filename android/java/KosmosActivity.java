// Stage 1: the endless stone. The stick, the arrows and looking around are those of walk mode (WalkActivity.java), in the same places. New: two fingers or + and - zoom, and
// a finger can carve stone away or add some. src/play.goose does all of it; here are only the fingers and the words.
package com.brainiac.kontinuum;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.Path;
import android.graphics.Point;
import android.graphics.Rect;
import android.os.BatteryManager;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.os.PowerManager;
import android.os.SystemClock;
import android.util.Log;
import android.view.Display;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.SurfaceHolder;
import android.view.SurfaceView;
import android.view.View;
import android.view.WindowManager;
import android.widget.FrameLayout;
import android.widget.TextView;

import java.util.Arrays;
import java.util.LinkedHashMap;
import java.util.Map;

public class KosmosActivity extends Activity implements SurfaceHolder.Callback {
    static { System.loadLibrary("kontinuum"); }

    private static native void want();
    private static native void set(int what, double value);
    private static native void add(int what, double value);
    private static native String told(int which);                // 0: how large the view is, 1: a small line, 2: the report

    // The numbers of play.goose.
    private static final int STICK_X = 0, STICK_Y = 1, UP = 2, DOWN = 3, TURN_X = 4, TURN_Y = 5, ZOOM = 6, ZOOM_X = 7, ZOOM_Y = 8, TOOL = 9, TOUCH = 10, TOUCH_X = 11, TOUCH_Y = 12,
            HOME = 13, NEW = 14, HOLD = 15, TEST = 16;
    private static final int FAILED = 3;
    private final Handler clock = new Handler(Looper.getMainLooper());
    private final double[] values = { -1, -1, -1, -1, -1, -1, -1, -1 };
    private Pad controls;
    private TextView size, line;
    private boolean visible;
    private long looked;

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

        Point screen = new Point();
        display.getRealSize(screen);
        SurfaceView picture = new SurfaceView(this);
        picture.getHolder().setFixedSize(960, Math.round(960f * screen.y / screen.x) & ~1);
        picture.getHolder().addCallback(this);
        FrameLayout root = new FrameLayout(this);
        root.addView(picture, new FrameLayout.LayoutParams(-1, -1));
        controls = new Pad(this, Math.max(1f, Math.min(screen.x, screen.y) / 360f));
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
        want();
        controls.tools();
        look();
        CheckActivity.begin(holder.getSurface(), getApplicationInfo().nativeLibraryDir, getFilesDir().getPath());
        clock.post(tick);
    }

    @Override
    public void surfaceDestroyed(SurfaceHolder holder) {
        if (!visible) return;
        visible = false;
        clock.removeCallbacks(tick);
        controls.letGo();
        CheckActivity.stop();                                    // comes back when nothing draws any more, and the kosmos is saved
    }

    private final Runnable tick = new Runnable() {
        @Override
        public void run() {
            boolean failed = CheckActivity.state() == FAILED;
            write(size, failed ? "This did not work" : told(0));
            write(line, failed ? CheckActivity.text(1) : told(1));
            look();
            if (!failed) clock.postDelayed(this, 100);
        }
    };

    private static void write(TextView where, String what) { if (!what.contentEquals(where.getText())) where.setText(what); }

    private void look() {                                        // how warm the phone is, and so on: the order is that of phone.goose (ASK_…)
        long now = SystemClock.elapsedRealtime();
        if (looked != 0 && now - looked < 1500) return;          // Android answers only once a second
        looked = now;
        PowerManager power = (PowerManager) getSystemService(Context.POWER_SERVICE);
        values[0] = values[6] = display().getRefreshRate();
        if (Build.VERSION.SDK_INT >= 30) {
            float warmth = power.getThermalHeadroom(0);
            if (!Float.isNaN(warmth)) values[1] = warmth;
        }
        values[2] = power.getCurrentThermalStatus();
        values[3] = ((BatteryManager) getSystemService(Context.BATTERY_SERVICE)).getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY);
        values[4] = power.isPowerSaveMode() ? 1 : 0;
        CheckActivity.numbers(values);
    }

    private void menu() {
        controls.letGo();
        String[] what = { "Back to my body", "Copy the report", told(1).startsWith("Test") ? "End the test" : "Test: ten minutes by itself", "A new kosmos" };
        new AlertDialog.Builder(this).setItems(what, (dialog, which) -> {
            if (which == 0) add(HOME, 1);
            if (which == 1) {
                ((ClipboardManager) getSystemService(Context.CLIPBOARD_SERVICE)).setPrimaryClip(ClipData.newPlainText("Kontinuum report", told(2)));
                Log.i("kontinuum", told(2));            // for tests/phone.py
            }
            if (which == 2) add(TEST, 1);
            if (which == 3) new AlertDialog.Builder(this).setMessage("Another planet begins. The one you have now is kept under another name.")
                    .setPositiveButton("New kosmos", (d, w) -> add(NEW, 1)).setNegativeButton("Stay here", null).show();
        }).show();
    }

    // ── The controls ────────────────────────────────────────────────────────────────────

    // Lengths are in the units of Trivox: a 360th of the shorter side of the screen. Only the small parts are drawn anew, so the chip stays free for the stone.
    private class Pad extends FrameLayout {
        private final float u;
        private final Stick stick;
        private final Knob up, down, nearer, farther;
        private final Knob[] knobs;
        private final TextView[] tools = new TextView[3];
        private final Map<Integer, Finger> fingers = new LinkedHashMap<>();
        private int tool;
        private boolean two;                                     // two fingers hold the world: until both are gone nobody carves

        Pad(Context context, float unit) {
            super(context);
            u = unit;
            stick = new Stick(context);
            up = new Knob(context, '^');
            down = new Knob(context, 'v');
            nearer = new Knob(context, '+');
            farther = new Knob(context, '-');
            knobs = new Knob[] { up, down, nearer, farther };
            addView(stick, at(Gravity.BOTTOM | Gravity.LEFT, 124, 124, 0, 0));                  // its middle is 62 from the left and from below
            addView(down, at(Gravity.BOTTOM | Gravity.RIGHT, 46, 46, 12, 14));
            addView(up, at(Gravity.BOTTOM | Gravity.RIGHT, 46, 46, 12, 66));
            addView(farther, at(Gravity.BOTTOM | Gravity.RIGHT, 46, 46, 12, 138));
            addView(nearer, at(Gravity.BOTTOM | Gravity.RIGHT, 46, 46, 12, 190));
            String[] names = { "Look", "Add", "Carve" };                                       // in the order of play.goose. On the screen: look, carve, add
            for (int i = 0; i < 3; i++) {
                int which = i;
                tools[i] = button(names[i], v -> { tool = which; tools(); });
                addView(tools[i], at(Gravity.BOTTOM | Gravity.RIGHT, 50, 36, i == 0 ? 178 : i == 2 ? 124 : 70, 14));
            }
            size = text(18);
            line = text(12);
            addView(size, top(260, 28, 50, 40));
            addView(line, top(300, 20, 30, 66));
            TextView back = button("Back", v -> finish()), menu = button("Menu", v -> menu());
            addView(back, top(52, 30, 12, 40));
            addView(menu, top(52, 30, 360 - 64, 40));
        }

        private TextView text(int large) {
            TextView t = new TextView(getContext());
            t.setTextColor(Color.WHITE);
            t.setTextSize(large);
            t.setGravity(Gravity.CENTER);
            t.setMaxLines(1);
            t.setShadowLayer(4, 0, 0, Color.BLACK);
            return t;
        }

        private TextView button(String name, OnClickListener does) {
            TextView t = text(15);
            t.setText(name);
            t.setBackgroundColor(0x5A000000);
            t.setOnClickListener(does);
            return t;
        }

        void tools() {
            for (int i = 0; i < 3; i++) tools[i].setBackgroundColor(i == tool ? 0xB062A854 : 0x5A000000);
            set(TOOL, tool);
        }

        private FrameLayout.LayoutParams at(int side, float w, float h, float fromRight, float fromBelow) {
            FrameLayout.LayoutParams p = new FrameLayout.LayoutParams(Math.round(u * w), Math.round(u * h), side);
            p.rightMargin = Math.round(u * fromRight);
            p.bottomMargin = Math.round(u * fromBelow);
            return p;
        }

        private FrameLayout.LayoutParams top(float w, float h, float fromLeft, float fromTop) {
            FrameLayout.LayoutParams p = new FrameLayout.LayoutParams(Math.round(u * w), Math.round(u * h), Gravity.TOP | Gravity.LEFT);
            p.leftMargin = Math.round(u * fromLeft);
            p.topMargin = Math.round(u * fromTop);
            return p;
        }

        @Override
        protected void onLayout(boolean changed, int l, int t, int r, int b) {
            super.onLayout(changed, l, t, r, b);                 // a push of the stick to the left must not go back, and neither must a finger that carves at the edge
            int h = getHeight(), high = Math.round(u * 140), w = Math.round(u * 60);
            setSystemGestureExclusionRects(Arrays.asList(new Rect(0, h - high, Math.round(u * 150), h), new Rect(getWidth() - w, h - high, getWidth(), h)));
        }

        void letGo() {
            fingers.clear();
            two = false;
            removeCallbacks(begin);
            tell();
        }

        // A finger that begins to carve waits a tenth of a second: a second one may come, and then the two zoom.
        private static final int WAIT = 100;
        private final Runnable begin = this::tell;
        private final Runnable lift = () -> set(TOUCH, 0);

        @Override
        public boolean onTouchEvent(MotionEvent e) {
            int index = e.getActionIndex(), id = e.getPointerId(index);
            switch (e.getActionMasked()) {
                case MotionEvent.ACTION_DOWN:
                    fingers.clear();
                    two = false;
                    // and as every other finger
                case MotionEvent.ACTION_POINTER_DOWN:
                    fingers.put(id, new Finger(e.getX(index), e.getY(index), owner(e.getX(index), e.getY(index))));
                    if (inWorld() >= 2) two = true;
                    removeCallbacks(begin);
                    postDelayed(begin, WAIT + 5);
                    break;
                case MotionEvent.ACTION_MOVE:
                    move(e);
                    break;
                case MotionEvent.ACTION_POINTER_UP:
                case MotionEvent.ACTION_UP:
                    Finger f = fingers.remove(id);
                    if (f != null && f.owner == null && tool > 0 && !two && !f.carves()) {      // a short tap: one dab
                        place(f);
                        set(TOUCH, 1);
                        postDelayed(lift, 50);
                        if (inWorld() == 0) two = false;
                        return true;
                    }
                    if (inWorld() == 0) two = false;
                    break;
                case MotionEvent.ACTION_CANCEL:
                    fingers.clear();
                    two = false;
                    break;
            }
            tell();
            return true;
        }

        private void move(MotionEvent e) {
            Finger a = null, b = null;                           // the first two that hold the world
            float ax = 0, ay = 0, bx = 0, by = 0;
            for (int i = 0; i < e.getPointerCount(); i++) {
                Finger f = fingers.get(e.getPointerId(i));
                if (f == null) continue;
                float wasX = f.x, wasY = f.y;
                f.x = e.getX(i);
                f.y = e.getY(i);
                if (Math.hypot(f.x - f.fromX, f.y - f.fromY) > 5 * u) f.moved = true;
                if (f.owner != null) continue;
                if (a == null) { a = f; ax = wasX; ay = wasY; } else if (b == null) { b = f; bx = wasX; by = wasY; }
            }
            double sens = 0.0042 * 360 / Math.max(1, Math.min(getWidth(), getHeight())) * 2.2;      // as in walk mode
            if (a == null) return;
            if (b == null) {
                if (tool == 0 && a.moved) turn((a.x - ax) * sens, (a.y - ay) * sens);
                return;
            }
            double was = Math.max(Math.hypot(bx - ax, by - ay), 20 * u), is = Math.max(Math.hypot(b.x - a.x, b.y - a.y), 20 * u);
            set(ZOOM_X, (a.x + b.x) / getWidth() - 1);
            set(ZOOM_Y, 1 - (a.y + b.y) / getHeight());
            add(ZOOM, Math.log(is / was));
            turn((a.x + b.x - ax - bx) * 0.5 * sens, (a.y + b.y - ay - by) * 0.5 * sens);
        }

        private void turn(double right, double down) {
            add(TURN_X, right);
            add(TURN_Y, -down);
        }

        private int inWorld() {
            int n = 0;
            for (Finger f : fingers.values()) if (f.owner == null) n++;
            return n;
        }

        private View owner(float x, float y) {                   // what a finger took hold of. null: the world
            if (x < 150 * u && y > getHeight() - 140 * u) return stick;
            for (Knob k : knobs) if (x >= k.getLeft() && x < k.getRight() && y >= k.getTop() && y < k.getBottom()) return k;
            return null;
        }

        private Finger on(View v) {
            for (Finger f : fingers.values()) if (f.owner == v) return f;
            return null;
        }

        private void place(Finger f) {
            set(TOUCH_X, 2 * f.x / getWidth() - 1);
            set(TOUCH_Y, 1 - 2 * f.y / getHeight());
        }

        private void tell() {
            Finger f = on(stick);
            float x = 0, y = 0;
            if (f != null) {
                x = (f.x - 62 * u) / (38 * u);
                y = (getHeight() - 62 * u - f.y) / (38 * u);
            }
            stick.show(x, y, f != null);
            for (Knob k : knobs) k.show(on(k) != null);
            set(STICK_X, x);
            set(STICK_Y, y);
            set(UP, up.held ? 1 : 0);
            set(DOWN, down.held ? 1 : 0);
            set(HOLD, (nearer.held ? 1 : 0) - (farther.held ? 1 : 0));
            Finger world = on(null);
            boolean touches = tool > 0 && world != null && !two && world.carves();
            if (touches) place(world);
            set(TOUCH, touches ? 1 : 0);
        }

        private class Stick extends View {
            private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
            private float x, y;
            private boolean held;

            Stick(Context context) { super(context); }

            void show(float toRight, float ahead, boolean now) {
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

        private class Knob extends View {                        // ^ v: up and down, + -: nearer and farther
            private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
            private final char sign;
            boolean held;

            Knob(Context context, char sign) {
                super(context);
                this.sign = sign;
            }

            void show(boolean now) {
                if (now == held) return;
                held = now;
                invalidate();
            }

            @Override
            protected void onDraw(Canvas canvas) {
                float w = getWidth(), line = Math.max(1, u * 0.6f), m = w * 0.25f, thick = w * 0.05f;
                paint.setStyle(Paint.Style.FILL);
                paint.setColor(Color.argb(90, 0, 0, 0));
                canvas.drawRect(0, 0, w, w, paint);
                paint.setStyle(Paint.Style.STROKE);
                paint.setStrokeWidth(line);
                paint.setColor(Color.argb(held ? 200 : 90, 255, 255, 255));
                canvas.drawRect(line / 2, line / 2, w - line / 2, w - line / 2, paint);
                paint.setStyle(Paint.Style.FILL);
                paint.setColor(Color.argb(held ? 240 : 170, 255, 255, 255));
                if (sign == '+' || sign == '-') {
                    canvas.drawRect(m, w / 2 - thick, w - m, w / 2 + thick, paint);
                    if (sign == '+') canvas.drawRect(w / 2 - thick, m, w / 2 + thick, w - m, paint);
                    return;
                }
                boolean pointsUp = sign == '^';
                Path p = new Path();
                p.moveTo(w / 2, pointsUp ? m : w - m);
                p.lineTo(m, pointsUp ? w - m : m);
                p.lineTo(w - m, pointsUp ? w - m : m);
                p.close();
                canvas.drawPath(p, paint);
            }
        }
    }

    private static class Finger {
        final float fromX, fromY;
        final View owner;
        final long since = SystemClock.uptimeMillis();
        float x, y;
        boolean moved;

        Finger(float x, float y, View owner) {
            this.x = fromX = x;
            this.y = fromY = y;
            this.owner = owner;
        }

        boolean carves() { return moved || SystemClock.uptimeMillis() - since >= Pad.WAIT; }
    }

    @SuppressWarnings("deprecation")
    private Display display() { return getWindowManager().getDefaultDisplay(); }

    @SuppressWarnings("deprecation")
    private void hideBars() {
        getWindow().getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY | View.SYSTEM_UI_FLAG_FULLSCREEN | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                | View.SYSTEM_UI_FLAG_LAYOUT_STABLE | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION);
    }
}
