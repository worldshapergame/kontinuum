// Stage 1: the endless stone. The app opens here, right in the kosmos that was open last. src/kosmos.goose does the work, native/hands.c carries the fingers there.
// Two fingers zoom, without an end, and go around what they hold. One finger looks around, or it carves or adds stone when that is chosen. Stick and arrows are those of walk mode.
package com.brainiac.kontinuum;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.graphics.Color;
import android.graphics.Point;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import android.view.Display;
import android.view.Gravity;
import android.view.SurfaceHolder;
import android.view.SurfaceView;
import android.view.View;
import android.view.WindowManager;
import android.widget.FrameLayout;
import android.widget.TextView;

import java.io.File;
import java.util.Arrays;
import java.util.List;
import java.util.Locale;

public class KosmosActivity extends Activity implements SurfaceHolder.Callback {
    static { System.loadLibrary("kontinuum"); }

    private static native void want(String file);
    private static native void pad(double right, double ahead, double rise);
    private static native void turn(double right, double up);
    private static native void pinch(boolean down, double x, double y, double grow, double right, double up);
    private static native void tool(int which, double brush);
    private static native void stroke(int touch, boolean down, double x, double y);
    private static native void home();
    private static native double says(int what);
    private static native String report();

    private static final int VIEW = 0, SPEED = 1, BYTES = 2, SHOWN = 3, STROKES = 4, OPENED = 5, MINUTES = 6, FULL = 7, IN_TIME = 8;       // what says() knows, as in kosmos.goose
    private static final int FAILED = 3, CARVE = 1, ADD = 2, CHOSEN = 0xC04B6FA8, IDLE = 0x5A000000;
    private static final double[] BRUSHES = { 0.03, 0.08, 0.2 };  // the radius, in widths of the picture
    private final Handler clock = new Handler(Looper.getMainLooper());
    private SharedPreferences kept;
    private Hands controls;
    private boolean visible;
    private int run;                                              // what CheckActivity.begin() gave
    private final double[] values = { -1, -1, -1, -1, -1, -1, -1, -1 };
    private long warmthAt, openedAt;

    @Override
    protected void onCreate(Bundle saved) {
        super.onCreate(saved);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        kept = getSharedPreferences("kosmos", MODE_PRIVATE);
        String crash = CheckActivity.crashed(this);
        if (!crash.isEmpty()) kept.edit().putString("crash", crash).apply();
        Display display = display();
        Display.Mode is = display.getMode(), best = is;            // the fastest mode of the screen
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
        controls = new Hands(this, Math.max(1f, Math.min(size.x, size.y) / 360f));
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
        openedAt = SystemClock.uptimeMillis();
        want(file().getPath());
        controls.choose(0);
        warmthAt = CheckActivity.look(this, values, 0);
        run = CheckActivity.begin(holder.getSurface(), getApplicationInfo().nativeLibraryDir, getFilesDir().getPath());
        clock.post(tick);
    }

    @Override
    public void surfaceDestroyed(SurfaceHolder holder) {
        if (!visible) return;
        visible = false;
        clock.removeCallbacks(tick);
        controls.letGo();
        CheckActivity.stop(run);                                    // comes back when nothing draws any more, and everything is in the file
    }

    private final Runnable tick = new Runnable() {
        @Override
        public void run() {
            if (CheckActivity.state() == FAILED) {
                controls.say("The kosmos did not open.\n" + CheckActivity.text(1), "", "");
                return;
            }
            warmthAt = CheckActivity.look(KosmosActivity.this, values, warmthAt);
            double bytes = says(BYTES), strokes = says(STROKES), shown = says(SHOWN);
            String small = String.format(Locale.ROOT, "%s\n%s in the file", shown > 0 ? String.format(Locale.ROOT, "%.0f FPS, %.0f %% in time", shown, says(IN_TIME)) : "",
                    bytes < 0 ? "NOT SAVED: no room on the phone? Nothing is" : bytes < 1000 ? String.format(Locale.ROOT, "%.0f bytes", bytes) : String.format(Locale.ROOT, "%.1f KB", bytes / 1000));
            if (says(FULL) > 0) small += "\nThis kosmos is full: no more strokes";
            if (says(OPENED) < 0) small += "\nThe file was damaged. It stays as it is, this is a new kosmos beside it";
            controls.say(width(says(VIEW)), small, WalkActivity.speedWords(says(SPEED)));
            clock.postDelayed(this, 100);
        }
    };

    // ── Words ───────────────────────────────────────────────────────────────────────────

    // How wide the picture is there where one looks. From smaller than anything known to larger than everything that can be seen, and on.
    private static String width(double log2) {
        double lg = log2 * Math.log10(2), m = Math.pow(10, lg), year = lg - 15.9759;
        String s;
        if (lg < -10) s = ten(lg) + " m";
        else if (lg < -6) s = three(m * 1e9) + " nm";
        else if (lg < -3) s = three(m * 1e6) + " µm";
        else if (lg < -2) s = three(m * 1e3) + " mm";
        else if (lg < 0) s = three(m * 1e2) + " cm";
        else if (lg < 3) s = three(m) + " m";
        else if (lg < 9) s = three(m / 1e3) + " km";
        else if (lg < 13) s = three(m / 1e9) + " million km";
        else if (year < 6) s = three(Math.pow(10, year)) + " light-years";
        else if (year < 12) s = three(Math.pow(10, year - 6)) + " million light-years";
        else s = ten(year) + " light-years";
        double[] ends = { -34.8, -14.8, -13.5, -10.5, -9, -7.5, -6, -4.7, -3.7, -2.7, -1, 0.8, 2.2, 3.6, 5.5, 7, 8.5, 10, 12.5, 14.5, 17, 19.5, 21.7, 24, 27, 400 };
        String[] names = { "smaller than anything has a size", "smaller than anything known", "an atomic nucleus", "deep inside an atom", "atoms", "molecules", "a virus", "a bacterium", "dust", "a grain of sand", "a hand",
                "your own size", "a house", "a hill", "a mountain range", "a large island", "a planet", "the sun", "from planet to planet", "beyond all planets", "from star to star", "a cloud of stars", "a galaxy", "many galaxies", "everything that can be seen", "larger than everything that can be seen" };
        int i = 0;
        while (i < ends.length - 1 && lg > ends[i]) i++;
        return s + "\n" + names[i];
    }
    private static String three(double v) { return String.format(Locale.ROOT, v < 10 ? "%.1f" : "%,.0f", v); }
    private static String ten(double lg) {
        int e = (int) Math.floor(lg);
        StringBuilder up = new StringBuilder();
        for (char c : Integer.toString(e).toCharArray()) up.append(c == '-' ? '⁻' : "⁰¹²³⁴⁵⁶⁷⁸⁹".charAt(c - '0'));
        return String.format(Locale.ROOT, "%.1f × 10%s", Math.pow(10, lg - e), up);
    }
    private static final String HELP = "Two fingers: open them to zoom in, close them to zoom out. There is no end.\nMove both to go around.\n\nOne finger: look around.\nThe stick: go. The arrows: up and down.\n\n"
            + "Carve or Add: now one finger draws in the stone. Tap the dots for the size.\n\n1:1 takes you back to your own size.\n\nEverything is saved by itself.";

    // ── The menu ────────────────────────────────────────────────────────────────────────

    private void menu() {
        String crash = kept.getString("crash", "");
        String[] what = { "How it works", "New kosmos", "My kosmos files", crash.isEmpty() ? "Copy report" : "Copy report (the app ended in the middle last time)", "Walk mode of Stage 0", "Check of the phone, Stage 0" };
        new AlertDialog.Builder(this).setTitle(name(file())).setItems(what, (d, i) -> {
            if (i == 0) new AlertDialog.Builder(this).setMessage(HELP).setPositiveButton("OK", null).show();
            if (i == 1) {
                int n = 1;
                while (new File(folder(), "Kosmos " + n + ".kos").exists()) n++;
                go(new File(folder(), "Kosmos " + n + ".kos"));
            }
            if (i == 2) files();
            if (i == 3) {
                ((ClipboardManager) getSystemService(Context.CLIPBOARD_SERVICE)).setPrimaryClip(ClipData.newPlainText("Kontinuum report", report() + before() + (crash.isEmpty() ? "" : "\n" + crash)));
                kept.edit().remove("crash").apply();
            }
            if (i == 4) startActivity(new Intent(this, WalkActivity.class));
            if (i == 5) startActivity(new Intent(this, CheckActivity.class));
        }).show();
    }

    // The report begins anew each time a kosmos opens. So the last one with whole minutes stays here, or ten minutes of play would be lost by a look at another app.
    private long keptOf;
    @Override
    protected void onPause() {
        super.onPause();
        if (!visible || says(MINUTES) < 1) return;
        keptOf = openedAt;
        kept.edit().putString("last", report()).apply();
    }
    private String before() {
        String last = kept.getString("last", "");
        return last.isEmpty() || keptOf == openedAt ? "" : "\nTHE TIME BEFORE THAT, with whole minutes\n" + last;
    }

    private void files() {
        File[] all = folder().listFiles((f, name) -> name.endsWith(".kos"));
        if (all == null) all = new File[0];
        Arrays.sort(all, (a, b) -> Long.compare(b.lastModified(), a.lastModified()));
        File[] these = all;
        String[] names = new String[all.length];
        for (int i = 0; i < all.length; i++) names[i] = name(all[i]) + (all[i].equals(file()) ? " (this one)" : "") + String.format(Locale.ROOT, ": %,d bytes", all[i].length());
        new AlertDialog.Builder(this).setTitle(all.length == 0 ? "Nothing is saved yet" : "My kosmos files").setItems(names, (d, i) -> {
            if (these[i].equals(file())) return;
            new AlertDialog.Builder(this).setTitle(name(these[i])).setPositiveButton("Open", (e, j) -> go(these[i])).setNeutralButton("Delete", (e, j) ->
                    new AlertDialog.Builder(this).setMessage("Delete " + name(these[i]) + "? It cannot come back.").setPositiveButton("Delete", (g, k) -> these[i].delete()).setNegativeButton("Keep", null).show()
            ).setNegativeButton("Back", null).show();
        }).setNegativeButton("Back", null).show();
    }

    private void go(File f) {                                    // to another kosmos
        kept.edit().putString("file", f.getName()).apply();
        recreate();
    }
    private File folder() {
        File f = new File(getFilesDir(), "kosmos");
        f.mkdirs();
        return f;
    }
    private File file() { return new File(folder(), kept.getString("file", "Kosmos 1.kos")); }
    private static String name(File f) { return f.getName().replace(".kos", ""); }

    // ── The fingers ─────────────────────────────────────────────────────────────────────

    private class Hands extends Pad {
        private final TextView wide, small, help;
        private final TextView[] tools = new TextView[2], sizes = new TextView[3];
        private int chosen, brush = 1, touch;
        private Finger one, two, drawer;                         // the two that zoom; the one that draws
        private boolean drawing, after;                          // after: one finger is left of two, and it does nothing
        private float fromX, fromY, lastX, lastY, lastFar;

        Hands(Context context, float unit) {
            super(context, unit);
            wide = label(17, 300, 48, 30, 40);
            small = label(12, 300, 70, 30, 90);
            FrameLayout.LayoutParams p = at(Gravity.TOP | Gravity.RIGHT, 60, 30, 12, 0);
            p.topMargin = Math.round(u * 40);
            addView(button("1:1", v -> home()), p);
            addView(button("Menu", v -> menu()), corner(12, 40, 60, 30));
            for (int i = 0; i < 2; i++) {
                int which = i + 1;
                tools[i] = button(i == 0 ? "Carve" : "Add", v -> choose(chosen == which ? 0 : which));
                addView(tools[i], at(Gravity.BOTTOM | Gravity.RIGHT, 60, 40, 12, 172 - 48 * i));
            }
            String[] dots = { "·", "•", "●" };
            for (int i = 0; i < 3; i++) {
                int which = i;
                sizes[i] = button(dots[i], v -> { brush = which; choose(chosen); });
                sizes[i].setTextSize(20);
                addView(sizes[i], at(Gravity.BOTTOM | Gravity.RIGHT, 40, 40, 80 + 44 * (2 - i), 148));
            }
            help = label(15, 300, 300, 30, 200);
            help.setText(HELP);
            help.setBackgroundColor(0x90000000);
            help.setPadding(Math.round(12 * u), Math.round(12 * u), Math.round(12 * u), Math.round(12 * u));
            help.getLayoutParams().height = -2;
            help.setVisibility(kept.getBoolean("helped", false) ? GONE : VISIBLE);
            choose(0);
        }

        private TextView label(int size, float w, float h, float left, float top) {
            TextView t = new TextView(getContext());
            t.setTextColor(Color.WHITE);
            t.setTextSize(size);
            t.setShadowLayer(4, 0, 0, Color.BLACK);
            t.setGravity(Gravity.CENTER_HORIZONTAL);
            addView(t, corner(left, top, w, h));
            return t;
        }

        void say(String view, String rest, String speed) {
            set(wide, view);
            set(small, rest);
            set(words, speed);
        }
        private void set(TextView t, String s) { if (!s.contentEquals(t.getText())) t.setText(s); }

        void choose(int which) {
            chosen = which;
            for (int i = 0; i < 2; i++) tools[i].setBackgroundColor(chosen == i + 1 ? CHOSEN : IDLE);
            for (int i = 0; i < 3; i++) {
                sizes[i].setVisibility(chosen == 0 ? GONE : VISIBLE);
                sizes[i].setBackgroundColor(brush == i ? CHOSEN : IDLE);
            }
            tool(chosen, BRUSHES[brush]);
        }

        @Override
        void pushed(double right, double ahead, boolean up, boolean down) { pad(right, ahead, (up ? 1 : 0) - (down ? 1 : 0)); }

        @Override
        void world(List<Finger> free) {
            float w = Math.max(1, getWidth()), h = Math.max(1, getHeight());
            if (!free.isEmpty() && help.getVisibility() == VISIBLE) {
                help.setVisibility(GONE);
                kept.edit().putBoolean("helped", true).apply();
            }
            if (free.size() >= 2) {
                Finger a = free.get(0), b = free.get(1);
                float x = (a.x + b.x) / 2, y = (a.y + b.y) / 2, far = Math.max((float) Math.hypot(a.x - b.x, a.y - b.y), 12 * u);
                if (a != one || b != two) {                      // they just came
                    stop();
                    if (one != null) pinch(false, fromX, fromY, 1, 0, 0);
                    one = a;
                    two = b;
                    fromX = x / w;
                    fromY = y / h;
                    pinch(true, fromX, fromY, 1, 0, 0);
                } else pinch(true, fromX, fromY, far / lastFar, (x - lastX) * looks(), (y - lastY) * looks());
                lastX = x;
                lastY = y;
                lastFar = far;
                after = true;
                return;
            }
            if (one != null) {
                pinch(false, fromX, fromY, 1, 0, 0);
                one = two = null;
            }
            if (free.isEmpty()) {
                after = false;
                if (drawer != null && !drawing) start();         // a short tap: one touch of the tool
                stop();
                return;
            }
            Finger f = free.get(0);
            if (after) return;
            if (chosen == 0) {
                if (f.moved) turn(f.dx * looks(), -f.dy * looks());
                return;
            }
            // Perhaps a second finger comes and it is a zoom. So the tool waits a moment, or until the finger moves.
            if (drawer != f) {
                drawer = f;
                drawing = false;
                postDelayed(begin, 80);
            } else if (!drawing && f.moved) start();
            if (drawing) stroke(touch, true, f.x / w, f.y / h);
        }

        private final Runnable begin = () -> { if (drawer != null && !drawing) start(); };
        private void start() {
            removeCallbacks(begin);
            drawing = true;
            touch++;
            stroke(touch, true, drawer.x / Math.max(1, getWidth()), drawer.y / Math.max(1, getHeight()));
        }
        private void stop() {
            removeCallbacks(begin);
            if (drawing) stroke(touch, false, drawer.x / Math.max(1, getWidth()), drawer.y / Math.max(1, getHeight()));
            drawer = null;
            drawing = false;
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
