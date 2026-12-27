// Stage 1: the game. One finger moves the ground, two fingers zoom, turn and tilt. With a tool, one finger carves or adds. src/play.goose does the rest.
package com.brainiac.kontinuum;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.Point;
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
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.SeekBar;
import android.widget.TextView;

import java.util.Locale;

public class PlayActivity extends Activity implements SurfaceHolder.Callback {
    static { System.loadLibrary("kontinuum"); }

    // Places are parts of the screen, from 0 to 1, from the upper left.
    private static native void want();
    private static native void pull(double x, double y, double toX, double toY);
    private static native void pinch(double x, double y, double times, double turn, double right, double down, double tilt);
    private static native void stroke(double x, double y, int what);                       // 0: down, 1: moves, 2: up
    private static native void set(double zoom, double fingers, double tool, double brush);
    private static native void order(int what);                                          // 1: home, 2: a new kosmos
    private static native void told(double[] values);                                    // the order is that of `tell` in play.goose
    private static native String report();

    private static final int FAILED = 3, LOOK = 0, CARVE = 1, ADD = 2;
    private static final int SEEN = 0x8C10151F, CHOSEN = 0xE6E8B04A, LINE = 0x38FFFFFF;
    private final Handler clock = new Handler(Looper.getMainLooper());
    private final double[] values = new double[8], phone = { -1, -1, -1, -1, -1, -1, -1, -1 };
    private FrameLayout root, over;
    private LinearLayout menu, thick;
    private TextView wide, small, hint;
    private final TextView[] tools = new TextView[3];
    private Ring ring;
    private boolean visible;
    private int tool = LOOK, fingers;
    private double zoom, brush = 0.06;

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
        root = new FrameLayout(this);
        root.addView(picture, new FrameLayout.LayoutParams(-1, -1));
        root.addView(new Ground(this), new FrameLayout.LayoutParams(-1, -1));
        ring = new Ring(this);
        root.addView(ring, new FrameLayout.LayoutParams(1, 1));
        over = new FrameLayout(this);
        root.addView(over, new FrameLayout.LayoutParams(-1, -1));
        controls();
        over.setOnApplyWindowInsetsListener((v, insets) -> {      // the camera hole and round corners
            over.setPadding(0, Math.max(insets.getStableInsetTop(), dp(8)), 0, Math.max(insets.getStableInsetBottom(), dp(8)));
            return insets;
        });
        setContentView(root);
    }

    // ── The buttons ─────────────────────────────────────────────────────────────────────

    private void controls() {
        TextView back = button("Back", 15);
        back.setOnClickListener(v -> finish());
        over.addView(back, at(Gravity.TOP | Gravity.LEFT, 72, 44, 12, 4));
        TextView more = button("Menu", 15);
        more.setOnClickListener(v -> menu.setVisibility(menu.getVisibility() == View.VISIBLE ? View.GONE : View.VISIBLE));
        over.addView(more, at(Gravity.TOP | Gravity.RIGHT, 72, 44, 12, 4));

        LinearLayout says = new LinearLayout(this);
        says.setOrientation(LinearLayout.VERTICAL);
        says.setGravity(Gravity.CENTER_HORIZONTAL);
        wide = label(20, Color.WHITE);
        small = label(13, 0xFFC4CCDA);
        wide.setGravity(Gravity.CENTER_HORIZONTAL);
        wide.setSingleLine();
        small.setGravity(Gravity.CENTER_HORIZONTAL);
        says.addView(wide);
        says.addView(small);
        over.addView(says, at(Gravity.TOP | Gravity.CENTER_HORIZONTAL, 192, 60, 0, 2));

        menu = new LinearLayout(this);
        menu.setOrientation(LinearLayout.VERTICAL);
        menu.setBackground(plate(0xE610151F));
        entry("Go home", v -> order(1));
        entry("New kosmos", v -> new AlertDialog.Builder(this).setMessage("Start a new kosmos? Everything you carved and added is gone then.")
                .setPositiveButton("Start new", (d, w) -> order(2)).setNegativeButton("Keep this one", null).show());
        entry("Copy report", v -> {
            ((ClipboardManager) getSystemService(Context.CLIPBOARD_SERVICE)).setPrimaryClip(ClipData.newPlainText("Kontinuum report", report()));
            say("Copied. Now paste it in the chat.");
        });
        menu.setVisibility(View.GONE);
        over.addView(menu, at(Gravity.TOP | Gravity.RIGHT, 190, -2, 12, 54));

        // Zoom without an end: as long as one of them is held
        String[] signs = { "+", "\u2212" };
        for (int i = 0; i < 2; i++) {
            TextView b = button(signs[i], 26);
            double way = i == 0 ? 1 : -1;
            b.setContentDescription(i == 0 ? "Zoom in" : "Zoom out");
            b.setOnTouchListener((v, e) -> {
                int what = e.getActionMasked();
                if (what == MotionEvent.ACTION_DOWN) { zoom = way; v.setPressed(true); tell(); }
                if (what == MotionEvent.ACTION_UP || what == MotionEvent.ACTION_CANCEL) { zoom = 0; v.setPressed(false); tell(); }
                return true;
            });
            over.addView(b, at(Gravity.BOTTOM | Gravity.RIGHT, 56, 56, 12, i == 0 ? 142 : 78));
        }

        LinearLayout row = new LinearLayout(this);
        row.setBackground(plate(SEEN));
        String[] names = { "Look", "Carve", "Add" };
        for (int i = 0; i < 3; i++) {
            int mine = i;
            TextView b = label(16, Color.WHITE);
            b.setText(names[i]);
            b.setGravity(Gravity.CENTER);
            b.setOnClickListener(v -> choose(mine));
            tools[i] = b;
            row.addView(b, new LinearLayout.LayoutParams(0, -1, 1));
        }
        over.addView(row, at(Gravity.BOTTOM | Gravity.CENTER_HORIZONTAL, 264, 52, 0, 14));

        thick = new LinearLayout(this);
        thick.setGravity(Gravity.CENTER_VERTICAL);
        thick.setBackground(plate(SEEN));
        TextView name = label(14, Color.WHITE);
        name.setText("Size");
        name.setPadding(dp(14), 0, 0, 0);
        thick.addView(name);
        SeekBar bar = new SeekBar(this);
        bar.setMax(100);
        bar.setProgress(50);
        bar.setOnSeekBarChangeListener(new SeekBar.OnSeekBarChangeListener() {
            @Override
            public void onProgressChanged(SeekBar b, int now, boolean byHand) {
                brush = 0.015 * Math.pow(16, now / 100.0);        // from a small part of the width to a quarter of it
                tell();
                if (byHand) ring.show(root.getWidth() / 2f, root.getHeight() / 2f);
            }

            @Override
            public void onStartTrackingTouch(SeekBar b) {}

            @Override
            public void onStopTrackingTouch(SeekBar b) { ring.hide(); }
        });
        thick.addView(bar, new LinearLayout.LayoutParams(0, -2, 1));
        over.addView(thick, at(Gravity.BOTTOM | Gravity.LEFT, 240, 48, 12, 78));

        hint = label(15, Color.WHITE);
        hint.setGravity(Gravity.CENTER);
        hint.setPadding(dp(14), dp(8), dp(14), dp(8));
        hint.setBackground(plate(SEEN));
        FrameLayout.LayoutParams low = at(Gravity.BOTTOM | Gravity.LEFT, -2, -2, 12, 142);
        low.rightMargin = dp(80);
        over.addView(hint, low);
        choose(LOOK);
        say("One finger moves the ground. Two fingers zoom, turn and tilt.");
    }

    private void choose(int what) {
        tool = what;
        for (int i = 0; i < 3; i++) {
            tools[i].setBackground(i == what ? plate(CHOSEN) : null);
            tools[i].setTextColor(i == what ? 0xFF10151F : Color.WHITE);
            tools[i].setSelected(i == what);
        }
        thick.setVisibility(what == LOOK ? View.GONE : View.VISIBLE);
        if (what == LOOK) hint.setVisibility(View.GONE); else say(what == CARVE ? "One finger carves. Two fingers still move and zoom." : "One finger adds stone. Two fingers still move and zoom.");
        tell();
    }

    private final Runnable quiet = new Runnable() { @Override public void run() { hint.setVisibility(View.GONE); } };
    private void say(String text) {
        hint.setText(text);
        hint.setVisibility(View.VISIBLE);
        clock.removeCallbacks(quiet);
        clock.postDelayed(quiet, 5000);
    }

    private void entry(String text, View.OnClickListener then) {
        TextView t = label(16, Color.WHITE);
        t.setText(text);
        t.setGravity(Gravity.CENTER_VERTICAL);
        t.setPadding(dp(18), 0, dp(18), 0);
        t.setOnClickListener(v -> { menu.setVisibility(View.GONE); then.onClick(v); });
        menu.addView(t, new LinearLayout.LayoutParams(-1, dp(52)));
    }

    private TextView label(int size, int colour) {
        TextView t = new TextView(this);
        t.setTextSize(size);
        t.setTextColor(colour);
        t.setShadowLayer(4, 0, 0, Color.BLACK);
        return t;
    }

    private TextView button(String text, int size) {
        TextView t = label(size, Color.WHITE);
        t.setText(text);
        t.setGravity(Gravity.CENTER);
        t.setIncludeFontPadding(false);
        t.setBackground(plate(SEEN));
        return t;
    }

    private GradientDrawable plate(int colour) {
        GradientDrawable g = new GradientDrawable();
        g.setColor(colour);
        g.setCornerRadius(dp(14));
        if (colour != CHOSEN) g.setStroke(Math.max(1, dp(1) / 2), LINE);
        return g;
    }

    private FrameLayout.LayoutParams at(int side, int w, int h, int fromSide, int fromEdge) {
        FrameLayout.LayoutParams p = new FrameLayout.LayoutParams(w < 0 ? w : dp(w), h < 0 ? h : dp(h), side);
        p.leftMargin = p.rightMargin = dp(fromSide);
        p.topMargin = p.bottomMargin = dp(fromEdge);
        return p;
    }

    private void tell() { set(zoom, fingers, tool, brush); }

    // ── The fingers ─────────────────────────────────────────────────────────────────────

    // Everything that is not a button. A finger with a tool waits a moment before it draws: maybe a second one comes, and then it is no stroke.
    private class Ground extends View {
        private static final int NOTHING = 0, ONE = 1, WAITS = 2, DRAWS = 3, TWO = 4;
        private int doing = NOTHING, first, second;
        private float x, y, startX, startY, midX, midY, apart, angle, beganX, beganY, beganApart, beganAngle;
        private boolean tilts, decided, turns;
        private final Runnable begin = new Runnable() { @Override public void run() { if (doing == WAITS) beginDrawing(); } };

        Ground(Context context) { super(context); }

        private double w(float v) { return v / Math.max(1, getWidth()); }
        private double h(float v) { return v / Math.max(1, getHeight()); }

        private void beginDrawing() {
            clock.removeCallbacks(begin);
            doing = DRAWS;
            stroke(w(startX), h(startY), 0);
            ring.show(startX, startY);
        }

        private void stopDrawing() {
            clock.removeCallbacks(begin);
            if (doing == DRAWS) stroke(w(x), h(y), 2);
            ring.hide();
        }

        void letGo() {
            stopDrawing();
            doing = NOTHING;
            fingers = 0;
            zoom = 0;
            tell();
        }

        @Override
        public boolean onTouchEvent(MotionEvent e) {
            int index = e.getActionIndex();
            switch (e.getActionMasked()) {
                case MotionEvent.ACTION_DOWN:
                    menu.setVisibility(View.GONE);
                    first = e.getPointerId(0);
                    x = startX = e.getX();
                    y = startY = e.getY();
                    doing = tool == LOOK ? ONE : WAITS;
                    if (doing == WAITS) clock.postDelayed(begin, 70);
                    break;
                case MotionEvent.ACTION_POINTER_DOWN:
                    if (doing == TWO || doing == NOTHING) break;   // a third finger does nothing
                    stopDrawing();
                    second = e.getPointerId(index);
                    doing = TWO;
                    look(e);
                    beganX = midX; beganY = midY; beganApart = apart; beganAngle = angle;
                    tilts = decided = turns = false;
                    break;
                case MotionEvent.ACTION_MOVE:
                    if (doing == TWO) two(e); else one(e);
                    break;
                case MotionEvent.ACTION_POINTER_UP:
                    int gone = e.getPointerId(index);
                    if (doing != TWO || gone != first && gone != second) break;
                    if (tool == LOOK) {                            // the finger that stays moves the ground again
                        first = gone == first ? second : first;
                        int left = e.findPointerIndex(first);
                        x = e.getX(left);
                        y = e.getY(left);
                        doing = ONE;
                    } else doing = NOTHING;
                    break;
                case MotionEvent.ACTION_UP:
                    if (doing == WAITS) beginDrawing();             // a tap: one dot
                    x = e.getX();
                    y = e.getY();
                    // and as when it is taken away
                case MotionEvent.ACTION_CANCEL:
                    stopDrawing();
                    doing = NOTHING;
                    break;
            }
            int now = doing == NOTHING ? 0 : doing == TWO ? 2 : 1;
            if (now != fingers) {
                fingers = now;
                tell();
            }
            return true;
        }

        private void one(MotionEvent e) {
            int i = e.findPointerIndex(first);
            if (i < 0 || doing == NOTHING) return;
            if (doing == WAITS && Math.hypot(e.getX(i) - startX, e.getY(i) - startY) > dp(6)) beginDrawing();
            if (doing == DRAWS) for (int k = 0; k < e.getHistorySize(); k++) stroke(w(e.getHistoricalX(i, k)), h(e.getHistoricalY(i, k)), 1);
            float nx = e.getX(i), ny = e.getY(i);
            if (doing == DRAWS) {
                stroke(w(nx), h(ny), 1);
                ring.show(nx, ny);
            }
            if (doing == ONE) pull(w(x), h(y), w(nx), h(ny));
            x = nx;
            y = ny;
        }

        private void look(MotionEvent e) {
            int a = e.findPointerIndex(first), b = e.findPointerIndex(second);
            if (a < 0 || b < 0) return;
            float dx = e.getX(b) - e.getX(a), dy = e.getY(b) - e.getY(a);
            midX = (e.getX(a) + e.getX(b)) / 2;
            midY = (e.getY(a) + e.getY(b)) / 2;
            apart = Math.max(dp(24), (float) Math.hypot(dx, dy));
            angle = (float) Math.atan2(dy, dx);
        }

        private void two(MotionEvent e) {
            float oldX = midX, oldY = midY, oldApart = apart, oldAngle = angle;
            look(e);
            float round = turned(angle - beganAngle), wider = Math.abs(apart - beganApart), arc = Math.abs(round) * beganApart / 2, moved = Math.abs(midY - beganY);
            if (!decided) {                                        // both fingers up or down together: it tilts. Everything else zooms, turns and moves
                if (Math.max(Math.max(wider, arc), Math.hypot(midX - beganX, midY - beganY)) < dp(9)) return;
                decided = true;
                tilts = tool == LOOK && moved > 1.6f * Math.max(wider, arc) && moved > Math.abs(midX - beganX);
            }
            if (tilts) {
                pinch(w(midX), h(midY), 1, 0, 0, 0, h(midY - oldY));
                return;
            }
            float turn = 0;
            if (turns) turn = turned(angle - oldAngle);
            else if (Math.abs(round) > 0.12f) turns = true;       // a few degrees do not count, or it would always turn a little
            pinch(w(midX), h(midY), apart / oldApart, turn, w(midX - oldX), h(midY - oldY), 0);
        }

        private float turned(float a) { return (float) Math.atan2(Math.sin(a), Math.cos(a)); }
    }

    // How thick the brush is, around the finger.
    private class Ring extends View {
        private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);

        Ring(Context context) {
            super(context);
            setVisibility(GONE);
            paint.setStyle(Paint.Style.STROKE);
        }

        void show(float x, float y) {
            int side = 2 * (int) Math.ceil(brush * root.getWidth() + dp(3));
            if (getLayoutParams().width != side) setLayoutParams(new FrameLayout.LayoutParams(side, side));
            setTranslationX(x - side / 2f);
            setTranslationY(y - side / 2f);
            setVisibility(VISIBLE);
        }

        void hide() { setVisibility(GONE); }

        @Override
        protected void onDraw(Canvas canvas) {
            float m = getWidth() / 2f, r = (float) (brush * root.getWidth());
            paint.setStrokeWidth(dp(3));
            paint.setColor(0x60000000);
            canvas.drawCircle(m, m, r, paint);
            paint.setStrokeWidth(dp(1));
            paint.setColor(tool == CARVE ? 0xFFFFFFFF : CHOSEN);
            canvas.drawCircle(m, m, r, paint);
        }
    }

    // ── Words ───────────────────────────────────────────────────────────────────────────

    private final Runnable tick = new Runnable() {
        private int beat;

        @Override
        public void run() {
            if (CheckActivity.state() == FAILED) {
                wide.setText("It did not work");
                small.setText(CheckActivity.text(1));
                return;
            }
            if (beat++ % 10 == 0) CheckActivity.look(PlayActivity.this, phone);
            told(values);
            if (values[4] > 0) {
                String width = values[5] > 0 ? "The last size" : size(values[0]) + " wide";
                wide.setTextSize(width.length() < 17 ? 20 : width.length() < 21 ? 17 : 14);
                set(wide, width);
                set(small, String.format(Locale.ROOT, "%.0f pictures a second\n%s", values[1], bytes(values[2])));
            }
            else if (beat == 6) {                                  // the phone translates the programs for its chip. It keeps them, so the next start should be faster
                wide.setTextSize(20);
                set(wide, "Getting ready");
                set(small, "preparing the graphics chip");
            }
            clock.postDelayed(this, 100);
        }

        private void set(TextView t, String now) { if (!now.contentEquals(t.getText())) t.setText(now); }
    };

    private static String bytes(double n) { return n < 1000 ? String.format(Locale.ROOT, "file %.0f bytes", n) : String.format(Locale.ROOT, "file %.1f KB", n / 1000); }

    // A length as a person says it, and beyond what words can say, as a power of ten.
    private static String size(double m) {
        final double year = 9.4607e15;                             // light years
        String[] names = { "m", "mm", "\u00B5m", "nm" };
        for (int i = 0; i < names.length; i++) if (m >= Math.pow(1000, -i) * 0.9995 && m < 1000) return three(m * Math.pow(1000, i)) + " " + names[i];
        if (m >= 1000 && m < 1e6) return three(m / 1000) + " km";
        if (m >= 1e6 && m < 1e9) return String.format(Locale.ROOT, "%,.0f km", round(m / 1000));
        if (m >= 1e9 && m < 1e12) return three(m / 1e9) + " million km";
        if (m >= 1e12 && m < 0.1 * year) return three(m / 1e12) + " billion km";
        if (m >= 0.1 * year && m < 1000 * year) return three(m / year) + " light years";
        if (m >= 1000 * year && m < 1e6 * year) return String.format(Locale.ROOT, "%,.0f light years", round(m / year));
        if (m >= 1e6 * year && m < 1e9 * year) return three(m / year / 1e6) + " million light years";
        if (m >= 1e9 * year) return power(m / year) + " light years";
        return power(m) + " m";
    }

    private static double round(double v) { double step = Math.pow(10, Math.floor(Math.log10(v)) - 2); return Math.round(v / step) * step; }
    private static String three(double v) { return String.format(Locale.ROOT, v < 9.995 ? "%.2f" : v < 99.95 ? "%.1f" : "%.0f", v); }

    private static String power(double v) {
        int tens = (int) Math.floor(Math.log10(v));
        double front = v / Math.pow(10, tens);
        if (tens < -300) front = v * 1e200 / Math.pow(10, tens + 200);
        StringBuilder up = new StringBuilder();
        for (char c : Integer.toString(tens).toCharArray()) up.append(c == '-' ? '\u207B' : "\u2070\u00B9\u00B2\u00B3\u2074\u2075\u2076\u2077\u2078\u2079".charAt(c - '0'));
        return String.format(Locale.ROOT, "%.1f \u00D7 10%s", front, up);
    }

    // ── Life ────────────────────────────────────────────────────────────────────────────

    @Override
    public void onWindowFocusChanged(boolean has) {
        super.onWindowFocusChanged(has);
        if (has) hideBars();
    }

    @Override
    public void surfaceCreated(SurfaceHolder holder) {}

    @Override
    public void surfaceChanged(SurfaceHolder holder, int format, int width, int height) {
        if (width != 960 || visible) return;                     // it also comes once before the size is right
        visible = true;
        want();
        tell();
        CheckActivity.look(this, phone);
        CheckActivity.begin(holder.getSurface(), getApplicationInfo().nativeLibraryDir, getFilesDir().getPath());
        clock.post(tick);
    }

    @Override
    public void surfaceDestroyed(SurfaceHolder holder) {
        if (!visible) return;
        visible = false;
        clock.removeCallbacks(tick);
        ((Ground) root.getChildAt(1)).letGo();
        CheckActivity.stop();                                    // comes back when nothing draws any more, and the kosmos is saved
    }

    private int dp(int n) { return Math.round(n * getResources().getDisplayMetrics().density); }

    @SuppressWarnings("deprecation")
    private Display display() { return getWindowManager().getDefaultDisplay(); }

    @SuppressWarnings("deprecation")
    private void hideBars() {
        getWindow().getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY | View.SYSTEM_UI_FLAG_FULLSCREEN | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                | View.SYSTEM_UI_FLAG_LAYOUT_STABLE | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION);
    }
}
