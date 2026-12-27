// Stage 1: the endless stone. This file draws the controls over the picture and hands on what the fingers do; src/stone.goose does the rest.
// The stick and the arrows are those of walk mode (0.1.7). New: two fingers zoom and turn, + and - zoom while they are held, and the hand carves or adds.
package com.brainiac.kontinuum;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Context;
import android.content.Intent;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.Path;
import android.graphics.Point;
import android.graphics.Rect;
import android.graphics.drawable.GradientDrawable;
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
import android.widget.Button;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.TextView;

import java.util.Arrays;
import java.util.HashMap;
import java.util.Locale;
import java.util.Map;

public class StoneActivity extends Activity implements SurfaceHolder.Callback {
    static { System.loadLibrary("kontinuum"); }

    private static native void want();
    private static native void set(int what, double value);
    private static native void add(int what, double value);
    private static native void point(double x, double y, int hand);
    private static native void told(double[] to);
    private static native String report();

    // The order is that of `hand` and `tell_all` in src/stone.goose.
    private static final int RIGHT = 0, AHEAD = 1, UP = 2, DOWN = 3, TURN = 4, TILT = 5, ZOOM = 6, HOLD_ZOOM = 10, HOME = 12, NEW = 13;
    private static final int SPEED = 0, ACROSS = 1, IN_BODY = 2, BYTES = 3, STROKES = 4, FPS = 5, IN_TIME = 6, PLANET_X = 7, PLANET_Y = 8, PLANET_WIDE = 9, PLANET_FAR = 10, SEED = 11, FAILED_FILE = 12;
    private static final int LOOK = 0, CARVE = 1, ADD = 2, FAILED = 3;

    private final Handler clock = new Handler(Looper.getMainLooper());
    private final double[] now = new double[16];
    private Pad controls;
    private boolean visible;
    private int run;                                             // the number of what the native part does for this screen
    private int looks;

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
        root.setBackgroundColor(Color.BLACK);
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
        want();
        run = CheckActivity.begin(holder.getSurface(), getApplicationInfo().nativeLibraryDir, getFilesDir().getPath());
        clock.post(tick);
    }

    @Override
    public void surfaceDestroyed(SurfaceHolder holder) {
        if (!visible) return;
        visible = false;
        clock.removeCallbacks(tick);
        controls.letGo();
        CheckActivity.stop(run);                                    // comes back when nothing draws any more, and the file is written
    }

    private final Runnable tick = new Runnable() {
        @Override
        public void run() {
            boolean failed = CheckActivity.state() == FAILED;
            if (looks++ % 15 == 0) CheckActivity.feel(StoneActivity.this);
            told(now);
            controls.show(failed ? "This did not work: " + CheckActivity.text(1) : null);
            if (!failed) clock.postDelayed(this, 100);
        }
    };

    @Override
    public void onBackPressed() {
        if (controls.menuOpen()) controls.closeMenu();
        else super.onBackPressed();
    }

    // ── Words ───────────────────────────────────────────────────────────────────────────

    // Any length a person can look at: from far below an atom to far beyond the galaxies.
    static String length(double m) {
        if (!(m > 0)) return "0 m";
        if (m >= 9.4607e14) {                                    // a tenth of a light year
            double years = m / 9.4607e15;
            return years < 1e4 ? three(years) + " light years" : years < 1e7 ? three(years / 1e3) + " thousand light years" : years < 1e10 ? three(years / 1e6) + " million light years" : power(years) + " light years";
        }
        if (m >= 1e9) return three(m / 1e9) + " million km";
        if (m >= 1000) return three(m / 1000) + " km";
        if (m >= 1) return three(m) + " m";
        if (m >= 0.01) return three(m * 100) + " cm";
        if (m >= 0.001) return three(m * 1000) + " mm";
        if (m >= 1e-6) return three(m * 1e6) + " µm";
        if (m >= 1e-9) return three(m * 1e9) + " nm";
        return power(m) + " m";
    }
    private static String three(double v) { return v < 10 ? String.format(Locale.ROOT, "%.1f", v) : String.format(Locale.ROOT, "%,.0f", v); }
    private static String power(double v) {
        int tens = (int) Math.floor(Math.log10(v));
        StringBuilder up = new StringBuilder();
        for (char c : Integer.toString(tens).toCharArray()) up.append(c == '-' ? '⁻' : "⁰¹²³⁴⁵⁶⁷⁸⁹".charAt(c - '0'));
        return String.format(Locale.ROOT, "%.1f · 10%s", v / Math.pow(10, tens), up);
    }
    private static String speedWords(double v, double across) {
        if (v < across * 0.0005 || v <= 0) return "";
        if (v < 299792458.0 / 10) return length(v) + "/s";
        double light = v / 299792458.0;
        return light < 1e6 ? three(light) + " × light" : power(light) + " × light";
    }

    // ── The controls ────────────────────────────────────────────────────────────────────

    // Lengths are in the units of walk mode: a 360th of the shorter side of the screen. Only small parts are drawn anew, so the chip stays free for the stone.
    private class Pad extends FrameLayout {
        private final float u;
        private final Stick stick;
        private final Sign up, down, nearer, farther;
        private final TextView speed, scale, file, body, wrong, planet;
        private final TextView[] tools = new TextView[3];
        private final Map<Integer, Finger> fingers = new HashMap<>();
        private final Finger[] pair = new Finger[2];
        private double apart, angle, middleX, middleY;
        private int tool = LOOK, hand;
        private View menu;

        Pad(Context context, float unit) {
            super(context);
            u = unit;
            stick = new Stick(context);
            up = new Sign(context, 0); down = new Sign(context, 1); nearer = new Sign(context, 2); farther = new Sign(context, 3);
            addView(stick, at(Gravity.BOTTOM | Gravity.LEFT, 124, 124, 0, 0));                  // its middle is 62 from the left and from below
            addView(up, at(Gravity.BOTTOM | Gravity.RIGHT, 46, 46, 12, 66));
            addView(down, at(Gravity.BOTTOM | Gravity.RIGHT, 46, 46, 12, 14));
            addView(nearer, at(Gravity.BOTTOM | Gravity.RIGHT, 46, 46, 12, 186));
            addView(farther, at(Gravity.BOTTOM | Gravity.RIGHT, 46, 46, 12, 134));
            speed = words(15, Gravity.LEFT);
            addView(speed, at(Gravity.BOTTOM | Gravity.LEFT, 230, 24, 0, 126));
            speed.setPadding(Math.round(u * 24), 0, 0, 0);
            scale = words(15, Gravity.CENTER);
            addView(scale, top(Gravity.CENTER_HORIZONTAL, 240, 22, 0, 78));
            file = words(12, Gravity.CENTER);
            file.setTextColor(0xCCFFFFFF);
            addView(file, top(Gravity.CENTER_HORIZONTAL, 300, 18, 0, 98));
            wrong = words(14, Gravity.CENTER);
            addView(wrong, new LayoutParams(-1, -2, Gravity.CENTER));
            planet = words(12, Gravity.CENTER);
            planet.setVisibility(GONE);
            addView(planet, new LayoutParams(Math.round(u * 160), Math.round(u * 44), Gravity.TOP | Gravity.LEFT));

            TextView more = words(20, Gravity.CENTER);
            more.setText("≡");
            more.setBackground(plate(false));
            more.setContentDescription("Menu");
            more.setOnClickListener(v -> openMenu());
            addView(more, top(Gravity.LEFT, 42, 34, 12, 38));
            String[] names = { "Look", "Carve", "Add" };
            LinearLayout row = new LinearLayout(context);
            for (int i = 0; i < 3; i++) {
                final int which = i;
                tools[i] = words(15, Gravity.CENTER);
                tools[i].setText(names[i]);
                tools[i].setOnClickListener(v -> choose(which));
                LinearLayout.LayoutParams p = new LinearLayout.LayoutParams(Math.round(u * 58), Math.round(u * 34));
                p.leftMargin = i == 0 ? 0 : Math.round(u * 4);
                row.addView(tools[i], p);
            }
            addView(row, top(Gravity.RIGHT, 182, 34, 12, 38));
            body = words(15, Gravity.CENTER);
            body.setText("Back to my body");
            body.setBackground(plate(true));
            body.setVisibility(GONE);
            body.setOnClickListener(v -> add(HOME, 1));
            addView(body, top(Gravity.CENTER_HORIZONTAL, 140, 34, 0, 122));
            choose(LOOK);
        }

        private TextView words(int size, int side) {
            TextView t = new TextView(StoneActivity.this);
            t.setTextColor(Color.WHITE);
            t.setTextSize(size);
            t.setGravity(side);
            t.setShadowLayer(4, 0, 0, Color.BLACK);
            return t;
        }
        private GradientDrawable plate(boolean on) {
            GradientDrawable d = new GradientDrawable();
            d.setColor(on ? 0xAA3E6E9E : 0x5A000000);
            d.setCornerRadius(u * 6);
            d.setStroke(Math.max(1, Math.round(u * 0.6f)), on ? 0xCCFFFFFF : 0x5AFFFFFF);
            return d;
        }
        private FrameLayout.LayoutParams at(int side, float w, float h, float fromRight, float fromBelow) {
            FrameLayout.LayoutParams p = new FrameLayout.LayoutParams(Math.round(u * w), Math.round(u * h), side);
            p.rightMargin = Math.round(u * fromRight);
            p.bottomMargin = Math.round(u * fromBelow);
            return p;
        }
        private FrameLayout.LayoutParams top(int side, float w, float h, float fromSide, float fromAbove) {
            FrameLayout.LayoutParams p = new FrameLayout.LayoutParams(Math.round(u * w), Math.round(u * h), Gravity.TOP | side);
            if (side == Gravity.LEFT) p.leftMargin = Math.round(u * fromSide);
            if (side == Gravity.RIGHT) p.rightMargin = Math.round(u * fromSide);
            p.topMargin = Math.round(u * fromAbove);
            return p;
        }

        private void choose(int which) {
            tool = which;
            for (int i = 0; i < 3; i++) tools[i].setBackground(plate(i == which));
        }

        void show(String trouble) {                              // ten times a second
            put(wrong, trouble == null ? "" : trouble);
            if (trouble != null) return;
            put(speed, speedWords(now[SPEED], now[ACROSS]));
            if (now[ACROSS] > 0) put(scale, "view " + length(now[ACROSS]) + " wide");
            put(file, String.format(Locale.ROOT, "file %,.0f bytes%s · %.0f pictures a second", now[BYTES], now[FAILED_FILE] > 0 ? " (NOT SAVED)" : "", now[FPS]));
            int see = now[IN_BODY] > 0 || now[ACROSS] == 0 ? GONE : VISIBLE;
            if (body.getVisibility() != see) body.setVisibility(see);
            boolean small = now[PLANET_WIDE] > 0 && now[PLANET_WIDE] < 6 && now[PLANET_X] > 0 && now[PLANET_X] < 1 && now[PLANET_Y] > 0 && now[PLANET_Y] < 1;
            if (planet.getVisibility() != (small ? VISIBLE : GONE)) planet.setVisibility(small ? VISIBLE : GONE);
            if (small) {                                         // a sign for what is too small to be seen. It is no part of the world
                put(planet, "○\nyour planet, " + length(now[PLANET_FAR]));
                planet.setTranslationX((float) (now[PLANET_X] * getWidth() - planet.getWidth() / 2.0));
                planet.setTranslationY((float) (now[PLANET_Y] * getHeight() - u * 9));
            }
        }
        private void put(TextView v, String text) { if (!text.contentEquals(v.getText())) v.setText(text); }

        @Override
        protected void onLayout(boolean changed, int l, int t, int r, int b) {
            super.onLayout(changed, l, t, r, b);                 // a push of the stick to the left must not go back, and a hold at the right edge neither
            int h = getHeight(), w = getWidth();
            setSystemGestureExclusionRects(Arrays.asList(new Rect(0, h - Math.round(u * 140), Math.round(u * 150), h), new Rect(w - Math.round(u * 60), h - Math.round(u * 60), w, h)));
        }

        void letGo() {
            fingers.clear();
            rest();
            tell();
        }

        // ── Fingers ──

        @Override
        public boolean onTouchEvent(MotionEvent e) {
            if (menu != null) return true;
            int index = e.getActionIndex(), id = e.getPointerId(index);
            switch (e.getActionMasked()) {
                case MotionEvent.ACTION_DOWN:
                    fingers.clear();
                    rest();
                    // and as every other finger
                case MotionEvent.ACTION_POINTER_DOWN:
                    fingers.put(id, new Finger(e.getX(index), e.getY(index), owner(e.getX(index), e.getY(index))));
                    count();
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
                        if (f.owner != null || pair[0] != null || f.spent) continue;
                        if (tool == LOOK) { if (f.moved) { add(TURN, dx * sens); add(TILT, -dy * sens); } }
                        else if (f.moved || hand != 0) work(f);
                    }
                    if (pair[0] != null) both(sens);
                    break;
                case MotionEvent.ACTION_POINTER_UP: {
                    Finger f = fingers.remove(id);
                    lifted(f);
                    count();
                    break;
                }
                case MotionEvent.ACTION_UP:
                    lifted(fingers.get(id));
                    // and as when the system takes the fingers away
                case MotionEvent.ACTION_CANCEL:
                    fingers.clear();
                    count();
                    break;
            }
            tell();
            return true;
        }

        private View owner(float x, float y) {                   // what a finger took hold of. null: the world
            if (x < 150 * u && y > getHeight() - 140 * u) return stick;
            for (Sign a : new Sign[] { up, down, nearer, farther })
                if (x >= a.getLeft() - 3 * u && x < a.getRight() + 3 * u && y >= a.getTop() - 3 * u && y < a.getBottom() + 3 * u) return a;
            return null;
        }

        // Which fingers are on the world? Two of them zoom. One of them looks around, or works.
        private void count() {
            Finger one = null, two = null;
            for (Finger f : fingers.values()) if (f.owner == null) { if (one == null) one = f; else if (two == null) two = f; }
            if (two != null) {
                rest();
                if (pair[0] != one && pair[0] != two || pair[1] != one && pair[1] != two) {
                    pair[0] = one; pair[1] = two;
                    apart = Math.max(Math.hypot(two.x - one.x, two.y - one.y), 20 * u);
                    angle = Math.atan2(two.y - one.y, two.x - one.x);
                    middleX = (one.x + two.x) / 2; middleY = (one.y + two.y) / 2;
                }
                one.spent = two.spent = true;                    // the one that stays longer must not begin to work or to jump
                return;
            }
            pair[0] = pair[1] = null;
            if (one == null) { rest(); return; }
            if (one.spent) { one.spent = tool != LOOK; one.fromX = one.x; one.fromY = one.y; one.moved = false; return; }
            if (tool != LOOK && hand == 0) { final Finger f = one; clock.postDelayed(() -> { if (fingers.containsValue(f) && pair[0] == null && !f.spent && tool != LOOK) work(f); }, 110); }      // so long a second finger may still come
        }
        private void both(double sens) {
            double x = pair[1].x - pair[0].x, y = pair[1].y - pair[0].y, far = Math.max(Math.hypot(x, y), 20 * u), a = Math.atan2(y, x), mx = (pair[0].x + pair[1].x) / 2, my = (pair[0].y + pair[1].y) / 2;
            double turned = a - angle;
            if (turned > Math.PI) turned -= 2 * Math.PI;
            if (turned < -Math.PI) turned += 2 * Math.PI;
            point(mx / getWidth(), my / getHeight(), 0);
            add(ZOOM, 1.35 * Math.log(far / apart));
            add(TURN, (mx - middleX) * sens * 0.6 - turned * 0.8);
            add(TILT, -(my - middleY) * sens * 0.6);
            apart = far; angle = a; middleX = mx; middleY = my;
        }
        private void work(Finger f) {
            hand = tool;
            point(f.x / getWidth(), f.y / getHeight(), hand);
        }
        private void rest() {
            if (hand != 0) { hand = 0; set(9, 0); }
        }
        private void lifted(Finger f) {                          // a short tap works, too: for as long as the picture needs to see it
            if (f == null || f.owner != null || f.spent || tool == LOOK || hand != 0 || pair[0] != null) return;
            point(f.x / getWidth(), f.y / getHeight(), tool);
            clock.postDelayed(() -> { if (hand == 0) set(9, 0); }, 120);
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
            stick.show(x, y, f != null);
            up.show(on(up) != null); down.show(on(down) != null); nearer.show(on(nearer) != null); farther.show(on(farther) != null);
            set(RIGHT, x); set(AHEAD, y); set(UP, up.held ? 1 : 0); set(DOWN, down.held ? 1 : 0);
            boolean zooms = nearer.held || farther.held;
            if (zooms && pair[0] == null && hand == 0) point(0.5, 0.5, 0);
            set(HOLD_ZOOM, nearer.held ? 1 : farther.held ? -1 : 0);
        }

        // ── The menu ──

        boolean menuOpen() { return menu != null; }
        void closeMenu() { removeView(menu); menu = null; }
        private void openMenu() {
            letGo();
            LinearLayout page = new LinearLayout(StoneActivity.this);
            page.setOrientation(LinearLayout.VERTICAL);
            page.setBackgroundColor(0xE6080B12);
            int edge = Math.round(u * 20);
            page.setPadding(edge, Math.round(u * 50), edge, edge);
            TextView head = words(22, Gravity.LEFT);
            head.setText("Kontinuum");
            page.addView(head);
            TextView about = words(15, Gravity.LEFT);
            about.setText(String.format(Locale.ROOT, "This kosmos: %,.0f bytes on the disk, %,.0f %s of your hand, seed %.0f.\nIt saves itself after every stroke.\n\nOne finger looks around, or works with Carve and Add. Two fingers zoom. "
                    + "The stick moves you, farther out is faster.", now[BYTES], now[STROKES], now[STROKES] == 1 ? "stroke" : "strokes", now[SEED]));
            about.setPadding(0, Math.round(u * 6), 0, Math.round(u * 12));
            page.addView(about);
            Button copy = entry(page, "Copy report", null);
            copy.setOnClickListener(v -> {
                ((ClipboardManager) getSystemService(Context.CLIPBOARD_SERVICE)).setPrimaryClip(ClipData.newPlainText("Kontinuum report", report()));
                copy.setText("Copied. Now paste it in the chat");
            });
            entry(page, "New kosmos", v -> new AlertDialog.Builder(StoneActivity.this).setTitle("A new kosmos?").setMessage("You get another planet. What you made here is put aside in one file; the one put aside before that is lost.")
                    .setPositiveButton("New kosmos", (d, w) -> { add(NEW, 1); closeMenu(); }).setNegativeButton("Stay here", null).show());
            entry(page, "Check of the phone (Stage 0)", v -> { closeMenu(); startActivity(new Intent(StoneActivity.this, CheckActivity.class)); });
            entry(page, "Walk mode (Stage 0)", v -> { closeMenu(); startActivity(new Intent(StoneActivity.this, WalkActivity.class)); });
            entry(page, "Close", v -> closeMenu());
            page.setClickable(true);
            menu = page;
            addView(page, new LayoutParams(-1, -1));
        }
        private Button entry(LinearLayout page, String name, View.OnClickListener then) {
            Button b = new Button(StoneActivity.this);
            b.setText(name);
            b.setTextSize(17);
            b.setAllCaps(false);
            b.setOnClickListener(then);
            page.addView(b, new LinearLayout.LayoutParams(-1, Math.round(u * 50)));
            return b;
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

        private class Sign extends View {                        // 0: up, 1: down, 2: nearer, 3: farther
            private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
            private final int kind;
            private boolean held;

            Sign(Context context, int kind) {
                super(context);
                this.kind = kind;
                setContentDescription(new String[] { "Up", "Down", "Zoom in", "Zoom out" }[kind]);
            }

            void show(boolean now) {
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
                if (kind == 0) {                                 // Trivox shows with this green that one is flying
                    paint.setColor(Color.argb(90, 98, 168, 84));
                    canvas.drawRect(2 * u, 2 * u, w - 2 * u, w - 2 * u, paint);
                }
                paint.setStyle(Paint.Style.STROKE);
                paint.setStrokeWidth(line);
                paint.setColor(Color.argb(held ? 200 : 90, 255, 255, 255));
                canvas.drawRect(line / 2, line / 2, w - line / 2, w - line / 2, paint);
                paint.setStyle(Paint.Style.FILL);
                paint.setColor(Color.argb(held ? 240 : 170, 255, 255, 255));
                if (kind < 2) {
                    boolean pointsUp = kind == 0;
                    Path p = new Path();
                    p.moveTo(w / 2, pointsUp ? m : w - m);
                    p.lineTo(m, pointsUp ? w - m : m);
                    p.lineTo(w - m, pointsUp ? w - m : m);
                    p.close();
                    canvas.drawPath(p, paint);
                } else {
                    float half = 1.6f * u;
                    canvas.drawRect(m, w / 2 - half, w - m, w / 2 + half, paint);
                    if (kind == 2) canvas.drawRect(w / 2 - half, m, w / 2 + half, w - m, paint);
                }
            }
        }
    }

    private static class Finger {
        final View owner;
        float fromX, fromY, x, y;
        boolean moved, spent;                                    // spent: it was one of two that zoomed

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
