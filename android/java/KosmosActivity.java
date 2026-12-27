// Stage 1: a kosmos. The stick, the drag and the arrows are those of walk mode. New are zoom (two fingers, or hold + and -), the tools, the way back to your body, and words that say
// how close you are. src/kosmos.goose does what the fingers mean; this file only passes them on.
package com.brainiac.kontinuum;

import android.annotation.SuppressLint;
import android.app.Activity;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.Rect;
import android.os.BatteryManager;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.os.PowerManager;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.SurfaceHolder;
import android.view.View;
import android.widget.FrameLayout;
import android.widget.TextView;

import java.util.Arrays;
import java.util.HashMap;
import java.util.Locale;
import java.util.Map;

public class KosmosActivity extends Activity implements SurfaceHolder.Callback {
    static { System.loadLibrary("kontinuum"); }

    private static native void want(String name);
    private static native void stick(double right, double ahead, int held);
    private static native void turn(double right, double up);
    private static native void pinch(double by, double x, double y, boolean on);
    private static native void touch(int tool, int which, double x, double y);
    private static native void home();
    private static native void told(double[] to);
    private static native String report();

    static final String NAME = "name", LAST = "last", REPORT = "report";
    private static final int FAILED = 3;
    // What src/kosmos.goose tells (tell_all): these, and then five numbers for each mark: where it is in the picture, right and down, how far ahead (below 0: behind), how far away, how large
    private static final int SPEED = 0, CLEAR = 1, RATE = 2, BYTES = 4, IN_BODY = 6, EDGE = 8, LOST = 11, MARKS = 12;
    private final double[] told = new double[32];
    private final double[] phone = { -1, -1, -1, -1, -1, -1, -1, -1 };
    private final Handler clock = new Handler(Looper.getMainLooper());
    private String name = "";
    private Pad controls;
    private boolean visible;
    private long phoneAt;

    @Override
    protected void onCreate(Bundle saved) {
        super.onCreate(saved);
        name = getIntent().getStringExtra(NAME);
        if (name == null) name = "Kosmos";
        Controls.fastest(this);
        FrameLayout root = new FrameLayout(this);
        root.addView(Controls.picture(this, this), new FrameLayout.LayoutParams(-1, -1));
        android.graphics.Point size = Controls.screen(this);
        controls = new Pad(this, Math.max(1f, Math.min(size.x, size.y) / 360f));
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
        askPhone();
        want(name);
        CheckActivity.begin(holder.getSurface(), getApplicationInfo().nativeLibraryDir, getFilesDir().getPath());
        clock.post(tick);
    }

    @Override
    public void surfaceDestroyed(SurfaceHolder holder) {
        if (!visible) return;
        visible = false;
        clock.removeCallbacks(tick);
        controls.letGo();
        CheckActivity.stop();                                    // comes back when nothing draws any more and the kosmos is on the disk
        String said = report();
        if (!said.isEmpty()) getSharedPreferences(LAST, MODE_PRIVATE).edit().putString(REPORT, said).apply();
        if (HomeActivity.open != null) HomeActivity.open.show();
    }

    private final Runnable tick = new Runnable() {
        @Override
        public void run() {
            askPhone();
            told(told);
            boolean failed = CheckActivity.state() == FAILED;
            String said = CheckActivity.text(1);
            controls.show(failed ? "This kosmos could not be shown. " + said : said, failed);
            if (!failed) clock.postDelayed(this, 33);
        }
    };

    // What only Java can find out. The order is that of phone.goose (ASK_…).
    private void askPhone() {
        long now = System.nanoTime();
        if (phoneAt != 0 && now - phoneAt < 1500000000L) return;  // Android answers some of it only once a second
        phoneAt = now;
        PowerManager power = (PowerManager) getSystemService(Context.POWER_SERVICE);
        if (Build.VERSION.SDK_INT >= 30) {
            float warmth = power.getThermalHeadroom(0);
            if (!Float.isNaN(warmth)) phone[1] = warmth;
        }
        phone[2] = power.getCurrentThermalStatus();
        phone[3] = ((BatteryManager) getSystemService(Context.BATTERY_SERVICE)).getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY);
        phone[4] = power.isPowerSaveMode() ? 1 : 0;
        CheckActivity.numbers(phone);
    }

    // ── Words ───────────────────────────────────────────────────────────────────────────

    private static final double UNIT = 11 * Math.log10(2), LIGHT_YEAR = Math.log10(9.4607e15);
    private static String digits(double v) { return String.format(Locale.ROOT, v < 9.95 ? "%.1f" : "%,.0f", v); }

    static String length(double log) {                           // log: how often a unit of 2^-11 m has to double
        double m = log * Math.log10(2) - UNIT;                   // 10^m metres
        if (m < -9) {
            int e = (int) Math.floor(m);
            return String.format(Locale.ROOT, "%.1f x 10%s m", Math.pow(10, m - e), high(e));
        }
        if (m < -6) return digits(Math.pow(10, m + 9)) + " nm";
        if (m < -3) return digits(Math.pow(10, m + 6)) + " µm";
        if (m < -1.3) return digits(Math.pow(10, m + 3)) + " mm";
        if (m < 0) return digits(Math.pow(10, m + 2)) + " cm";
        if (m < 3) return digits(Math.pow(10, m)) + " m";
        if (m < 9) return digits(Math.pow(10, m - 3)) + " km";
        if (m < 12) return digits(Math.pow(10, m - 9)) + " million km";
        if (m < LIGHT_YEAR - 1) return digits(Math.pow(10, m - 12)) + " billion km";
        if (m < LIGHT_YEAR + 6) return digits(Math.pow(10, m - LIGHT_YEAR)) + " light years";
        if (m < LIGHT_YEAR + 9) return digits(Math.pow(10, m - LIGHT_YEAR - 6)) + " million light years";
        return digits(Math.pow(10, m - LIGHT_YEAR - 9)) + " billion light years";
    }

    private static String high(int e) {                          // small digits above the line
        StringBuilder s = new StringBuilder();
        for (char c : Integer.toString(e).toCharArray()) s.append(c == '-' ? '⁻' : "⁰¹²³⁴⁵⁶⁷⁸⁹".charAt(c - '0'));
        return s.toString();
    }

    // Things of that size, so that a number means something. log10 of metres.
    private static final double[] SIZES = { -34.8, -18.3, -14.8, -9.9, -8.6, -7, -5.8, -5.1, -4.1, -3.1, -1.9, -0.8, 0.2, 1, 2, 2.6, 3.9, 5, 6.1, 7.1, 8.1, 9.1, 11.2, 13, 16, 18, 20.9, 22.4, 24, 26.9 };
    private static final String[] THINGS = { "the smallest length that physics can name", "a quark, or less", "the middle of an atom", "an atom", "a thread of life, DNA", "a virus", "a bacterium", "a blood cell",
        "a hair", "a grain of sand", "a fingertip", "a hand", "a person", "a house", "a football field", "a skyscraper", "a high mountain", "a large city", "a country", "the Earth", "Jupiter", "the sun",
        "the way to our sun", "our solar system", "the way to the next star", "the stars that you can see", "our galaxy", "the way to the next galaxy", "a cluster of galaxies", "all that we can see of our universe" };

    static String thing(double log) {
        double m = log * Math.log10(2) - UNIT;
        if (m < SIZES[0] - 0.7) return "smaller than all that physics has a name for";
        int best = 0;
        for (int i = 1; i < SIZES.length; i++) if (Math.abs(SIZES[i] - m) < Math.abs(SIZES[best] - m)) best = i;
        return THINGS[best];
    }

    static String speed(double log) {
        if (log < -100000) return "0 m/s";
        double m = log * Math.log10(2) - UNIT;
        if (m < 5) return length(log) + "/s";
        double light = m - Math.log10(299792458.0);
        if (light < -1) return digits(Math.pow(10, m - 3)) + " km/s";
        return light < 6 ? digits(Math.pow(10, light)) + " x light" : String.format(Locale.ROOT, "%.1f x 10%s x light", Math.pow(10, light - Math.floor(light)), high((int) Math.floor(light)));
    }

    static String bytes(double n) { return n <= 0 ? "" : n < 1000 ? String.format(Locale.ROOT, "%.0f bytes", n) : n < 1e6 ? String.format(Locale.ROOT, "%.1f KB", n / 1000) : String.format(Locale.ROOT, "%.2f MB", n / 1e6); }

    // ── The controls ────────────────────────────────────────────────────────────────────

    // Lengths are in the units of Trivox: a 360th of the shorter side of the screen.
    private class Pad extends FrameLayout {
        private static final int LOOK = 0;
        private final float u;
        private final Controls.Stick stick;
        private final Controls.Held up, down, closer, farther;
        private final TextView[] tools = new TextView[3];
        private final TextView fast, near, rate, message, body;
        private final Mark[] marks = { new Mark("planet"), new Mark("sun"), new Mark("you") };
        private final Map<Integer, Controls.Finger> fingers = new HashMap<>();
        private int tool, touches, touching = -1;                // touching: the finger that works with the tool
        private double wide;                                     // between two fingers, in the last moment. 0: there are not two

        Pad(Context context, float unit) {
            super(context);
            u = unit;
            setMotionEventSplittingEnabled(false);
            for (Mark m : marks) addView(m, new FrameLayout.LayoutParams(Math.round(120 * u), Math.round(30 * u)));
            stick = new Controls.Stick(context, u);
            up = new Controls.Held(context, u, Controls.Held.UP);
            down = new Controls.Held(context, u, Controls.Held.DOWN);
            closer = new Controls.Held(context, u, Controls.Held.PLUS);
            farther = new Controls.Held(context, u, Controls.Held.MINUS);
            addView(stick, at(Gravity.BOTTOM | Gravity.LEFT, 124, 124, 0, 0));
            addView(up, at(Gravity.BOTTOM | Gravity.RIGHT, 46, 46, 12, 66));
            addView(down, at(Gravity.BOTTOM | Gravity.RIGHT, 46, 46, 12, 14));
            addView(closer, at(Gravity.BOTTOM | Gravity.RIGHT, 46, 46, 64, 66));
            addView(farther, at(Gravity.BOTTOM | Gravity.RIGHT, 46, 46, 64, 14));
            String[] names = { "Look", "Carve", "Add" };
            for (int i = 0; i < 3; i++) {
                tools[i] = button(names[i]);
                addView(tools[i], at(Gravity.BOTTOM | Gravity.RIGHT, 52, 34, 12 + 54 * (2 - i), 124));
            }
            fast = words(15, Gravity.LEFT);
            addView(fast, at(Gravity.BOTTOM | Gravity.LEFT, 170, 24, 0, 126));
            fast.setPadding(Math.round(u * 24), 0, 0, 0);
            near = words(15, Gravity.CENTER_HORIZONTAL);
            addView(near, from(Gravity.TOP | Gravity.CENTER_HORIZONTAL, 200, 44, 40));
            rate = words(12, Gravity.RIGHT);
            FrameLayout.LayoutParams where = from(Gravity.TOP | Gravity.RIGHT, 72, 36, 74);
            where.rightMargin = Math.round(u * 12);
            addView(rate, where);
            message = words(16, Gravity.CENTER);
            addView(message, from(Gravity.CENTER, 320, 120, 0));
            TextView back = button("Back");
            back.setOnClickListener(v -> finish());
            where = from(Gravity.TOP | Gravity.LEFT, 60, 30, 40);
            where.leftMargin = Math.round(u * 12);
            addView(back, where);
            TextView copy = button("Report");
            copy.setOnClickListener(v -> {
                ((ClipboardManager) getSystemService(Context.CLIPBOARD_SERVICE)).setPrimaryClip(ClipData.newPlainText("Kontinuum report", report()));
                copy.setText("Copied");
                clock.postDelayed(() -> copy.setText("Report"), 1500);
            });
            where = from(Gravity.TOP | Gravity.RIGHT, 60, 30, 40);
            where.rightMargin = Math.round(u * 12);
            addView(copy, where);
            body = button("To my body");
            body.setOnClickListener(v -> home());
            body.setVisibility(GONE);
            where = from(Gravity.TOP | Gravity.LEFT, 84, 30, 76);
            where.leftMargin = Math.round(u * 12);
            addView(body, where);
            choose(LOOK);
        }

        private TextView words(int size, int side) {
            TextView t = new TextView(getContext());
            t.setTextColor(Color.WHITE);
            t.setTextSize(size);
            t.setGravity(side);
            t.setShadowLayer(4, 0, 0, Color.BLACK);
            return t;
        }

        private TextView button(String what) {
            TextView t = words(15, Gravity.CENTER);
            t.setText(what);
            t.setBackgroundColor(0x5A000000);
            return t;
        }

        private FrameLayout.LayoutParams at(int side, float w, float h, float fromSide, float fromBelow) {
            FrameLayout.LayoutParams p = new FrameLayout.LayoutParams(Math.round(u * w), Math.round(u * h), side);
            p.rightMargin = Math.round(u * fromSide);
            p.bottomMargin = Math.round(u * fromBelow);
            return p;
        }

        private FrameLayout.LayoutParams from(int side, float w, float h, float fromTop) {
            FrameLayout.LayoutParams p = new FrameLayout.LayoutParams(Math.round(u * w), Math.round(u * h), side);
            p.topMargin = Math.round(u * fromTop);
            return p;
        }

        private void choose(int which) {
            tool = which;
            for (int i = 0; i < 3; i++) {
                tools[i].setBackgroundColor(i == which ? 0xC8FFFFFF : 0x5A000000);
                tools[i].setTextColor(i == which ? Color.BLACK : Color.WHITE);
                tools[i].setShadowLayer(i == which ? 0 : 4, 0, 0, Color.BLACK);
                tools[i].setSelected(i == which);
            }
        }

        private void put(TextView t, String now) { if (!now.contentEquals(t.getText())) t.setText(now); }

        void show(String said, boolean failed) {
            put(message, said);
            if (failed || told[RATE] == 0 && told[BYTES] == 0 && told[CLEAR] == 0) return;
            put(fast, speed(told[SPEED]));
            put(near, length(told[CLEAR]) + "\n" + (told[EDGE] == 1 ? "here the digits end" : told[EDGE] == 2 ? "all that light has ever crossed" : thing(told[CLEAR])));
            put(rate, String.format(Locale.ROOT, "%.0f a second\n%s", told[RATE], told[LOST] > 0 ? "NOT KEPT" : bytes(told[BYTES])));
            boolean away = told[IN_BODY] == 0;
            if ((body.getVisibility() == VISIBLE) != away) body.setVisibility(away ? VISIBLE : GONE);
            marks[0].put(MARKS, told[MARKS + 4] < 0.02);          // only what is too small to see
            marks[1].put(MARKS + 5, told[MARKS + 9] < 0.004);
            marks[2].put(MARKS + 10, away && told[MARKS + 13] > told[CLEAR] - 6 && told[MARKS + 4] > 0.02);
        }

        // Where something is that is too small to see. At the edge of the screen if it is outside.
        @SuppressLint("ViewConstructor")
        private class Mark extends View {
            private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
            private final String what;
            private String words = "";
            private boolean outside;

            Mark(String what) {
                super(KosmosActivity.this);
                this.what = what;
                setVisibility(GONE);
            }

            void put(int from, boolean shown) {
                if ((getVisibility() == VISIBLE) != shown) setVisibility(shown ? VISIBLE : GONE);
                if (!shown) return;
                double x = told[from] - 0.5, y = told[from + 1] - 0.5;
                if (told[from + 2] < 0) { double s = Math.max(Math.max(Math.abs(x), Math.abs(y)), 1e-9); x /= s; y /= s; }       // behind: beyond the edge
                double over = Math.max(Math.abs(x) / 0.44, Math.max(-y / 0.3, y / 0.26));
                boolean out = over > 1;
                if (out) { x /= over; y /= over; }
                setTranslationX((float) ((x + 0.5) * Pad.this.getWidth()) - getWidth() / 2f);
                setTranslationY((float) ((y + 0.5) * Pad.this.getHeight()) - 7 * u);
                String now = what + " " + length(told[from + 3]);
                if (now.equals(words) && out == outside) return;
                words = now;
                outside = out;
                invalidate();
            }

            @Override
            protected void onDraw(Canvas canvas) {
                float middle = getWidth() / 2f;
                paint.setStyle(Paint.Style.STROKE);
                paint.setStrokeWidth(u);
                paint.setColor(Color.argb(outside ? 110 : 200, 255, 255, 255));
                canvas.drawCircle(middle, 7 * u, 5.5f * u, paint);
                paint.setStyle(Paint.Style.FILL);
                paint.setTextSize(11 * u);
                paint.setTextAlign(Paint.Align.CENTER);
                paint.setShadowLayer(4, 0, 0, Color.BLACK);
                float half = paint.measureText(words) / 2, left = Math.max(half + 4 * u, Math.min(Pad.this.getWidth() - half - 4 * u, getTranslationX() + middle)) - getTranslationX();
                canvas.drawText(words, left, 25 * u, paint);
            }
        }

        @Override
        protected void onLayout(boolean changed, int l, int t, int r, int b) {
            super.onLayout(changed, l, t, r, b);                 // a push of the stick to the left, or of an arrow to the right, must not go back
            int low = getHeight() - Math.round(u * 140);
            setSystemGestureExclusionRects(Arrays.asList(new Rect(0, low, Math.round(u * 150), getHeight()), new Rect(getWidth() - Math.round(u * 116), low, getWidth(), getHeight())));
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
                    View owner = owner(e.getX(index), e.getY(index));
                    fingers.put(id, new Controls.Finger(e.getX(index), e.getY(index), owner));
                    for (int i = 0; i < 3; i++) if (owner == tools[i]) choose(i);
                    break;
                case MotionEvent.ACTION_MOVE:
                    double sens = 0.0042 * 360 / Math.max(1, Math.min(getWidth(), getHeight())) * 2.2;
                    int free = free();
                    for (int i = 0; i < e.getPointerCount(); i++) {
                        Controls.Finger f = fingers.get(e.getPointerId(i));
                        if (f == null) continue;
                        float dx = e.getX(i) - f.x, dy = e.getY(i) - f.y;
                        f.x += dx;
                        f.y += dy;
                        if (Math.hypot(f.x - f.fromX, f.y - f.fromY) > 5 * u) f.moved = true;
                        if (f.owner == null && (f.moved || free > 1) && (tool == LOOK || free > 1)) turn(dx * sens / Math.max(1, free), -dy * sens / Math.max(1, free));       // two fingers turn together
                    }
                    break;
                case MotionEvent.ACTION_POINTER_UP:
                    tapped(fingers.get(id));
                    fingers.remove(id);
                    break;
                case MotionEvent.ACTION_UP:
                    tapped(fingers.get(id));
                    // and as when Android takes the fingers away
                case MotionEvent.ACTION_CANCEL:
                    fingers.clear();
                    break;
            }
            tell();
            return true;
        }

        // A finger leaves the world before it was clear that it works alone (tell): a quick tap. The game sees it for one picture (native/kosmos.c)
        private void tapped(Controls.Finger f) {
            if (f == null || f.owner != null || tool == LOOK || touching != -1 || free() != 1) return;
            touch(tool, ++touches, f.x / Math.max(1, getWidth()), f.y / Math.max(1, getHeight()));
        }

        private View owner(float x, float y) {                   // what a finger took hold of. null: the world
            if (x < 150 * u && y > getHeight() - 140 * u) return stick;
            for (Controls.Held a : new Controls.Held[] { up, down, closer, farther }) if (a.at(x, y)) return a;
            for (TextView t : tools) if (x >= t.getLeft() && x < t.getRight() && y >= t.getTop() - 4 * u && y < t.getBottom() + 4 * u) return t;
            return null;
        }

        private Controls.Finger on(View v) {
            for (Controls.Finger f : fingers.values()) if (f.owner == v) return f;
            return null;
        }

        private int free() {                                     // fingers on the world
            int n = 0;
            for (Controls.Finger f : fingers.values()) if (f.owner == null) n++;
            return n;
        }

        private void tell() {
            Controls.Finger f = on(stick);
            float x = 0, y = 0;
            if (f != null) {
                x = (f.x - 62 * u) / (38 * u);
                y = (getHeight() - 62 * u - f.y) / (38 * u);
            }
            stick.set(x, y, f != null);
            up.set(on(up) != null);
            down.set(on(down) != null);
            closer.set(on(closer) != null);
            farther.set(on(farther) != null);
            KosmosActivity.stick(x, y, (up.held ? 1 : 0) | (down.held ? 2 : 0) | (closer.held ? 4 : 0) | (farther.held ? 8 : 0));

            // Two fingers on the world: zoom
            Controls.Finger a = null, b = null;
            int first = -1;
            for (Map.Entry<Integer, Controls.Finger> one : fingers.entrySet()) {
                if (one.getValue().owner != null) continue;
                if (a == null) { a = one.getValue(); first = one.getKey(); }
                else if (b == null) b = one.getValue();
            }
            double w = Math.max(1, getWidth()), h = Math.max(1, getHeight());
            if (b != null) {
                double now = Math.max(Math.hypot(a.x - b.x, a.y - b.y), 24 * u);
                pinch(wide > 0 ? Math.log(now / wide) / Math.log(2) : 0, (a.x + b.x) / 2 / w, (a.y + b.y) / 2 / h, true);
                wide = now;
                touching = -2;                                   // the hand stops, and begins only with a new finger
            } else if (wide > 0) {
                wide = 0;
                pinch(0, 0.5, 0.5, false);
            }
            // One finger with a tool. It waits a moment: a second finger may follow
            if (a == null) touching = -1;
            else if (b == null && tool != LOOK && touching == -1) {
                if (a.moved || System.nanoTime() - a.since > 60000000L) { touching = first; touches++; }
                else postDelayed(this::tell, 65);
            }
            boolean works = a != null && b == null && tool != LOOK && touching == first;
            touch(tool, works ? touches : 0, works ? a.x / w : 0, works ? a.y / h : 0);
        }
    }
}
