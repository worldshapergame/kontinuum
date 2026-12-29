// Stage 1: the endless stone. The shell around src/play.goose: a window for the picture, the controls over it, and the list of kosmos files.
// The stick is that of walk mode. Two fingers zoom, + and - too. One finger looks around, or it carves or adds stone, whichever is chosen at the right.
package com.brainiac.kontinuum;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Context;
import android.content.SharedPreferences;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.Point;
import android.graphics.Rect;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.os.PowerManager;
import android.view.Display;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.SurfaceHolder;
import android.view.SurfaceView;
import android.view.View;
import android.view.WindowManager;
import android.widget.FrameLayout;
import android.widget.TextView;

import java.io.File;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;

public class KosmosActivity extends Activity implements SurfaceHolder.Callback {
    static { System.loadLibrary("kontinuum"); }

    private static native void want(String file);
    private static native void set(int what, double value);
    private static native void add(int what, double value);
    private static native void finger(int what, double x, double y);
    private static native void numbers(double[] to);
    private static native void askReport();
    private static native String report();

    // The order is that of `asked` in play.goose.
    private static final int STICK_X = 0, STICK_Y = 1, IN = 2, OUT = 3, TURN_X = 4, TURN_Y = 5, PINCH = 6, MIDDLE_X = 7, MIDDLE_Y = 8, PAN_X = 9, PAN_Y = 10, TWO = 11, ADDS = 12, UNDO = 13;
    private static final int DOWN = 1, MOVED = 2, UP = 3, NOT_MEANT = 4;
    private static final int FAILED = 3;
    private static final String ENDING = ".kosmos";

    private final Handler clock = new Handler(Looper.getMainLooper());
    private final double[] now = new double[12];
    private SurfaceView picture;
    private SurfaceHolder window;
    private Controls controls;
    private TextView words;
    private File file;
    private boolean visible, wantsReport;
    private double[] values = { -1, -1, -1, -1, -1, -1, -1, -1 };
    private long warmthAt, begunAt;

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

        file = lastFile();
        Point size = new Point();
        display.getRealSize(size);
        picture = new SurfaceView(this);
        picture.getHolder().setFixedSize(960, Math.round(960f * size.y / size.x) & ~1);
        picture.getHolder().addCallback(this);
        FrameLayout root = new FrameLayout(this);
        root.addView(picture, new FrameLayout.LayoutParams(-1, -1));
        controls = new Controls(this, Math.max(1f, Math.min(size.x, size.y) / 360f));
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
        window = holder;
        begin();
    }

    @Override
    public void surfaceDestroyed(SurfaceHolder holder) { end(); }

    private void begin() {
        if (CheckActivity.busy()) { CheckActivity.startAgain(this, "kosmos"); return; }                  // the last start still hangs
        visible = true;
        begunAt = System.nanoTime();
        words.setText("");
        want(file.getPath());
        set(ADDS, controls.tool == controls.addStone ? 1 : 0);
        CheckActivity.begin(window.getSurface(), getApplicationInfo().nativeLibraryDir, getFilesDir().getPath());
        clock.post(tick);
    }

    private void end() {
        if (!visible) return;
        visible = false;
        clock.removeCallbacks(tick);
        controls.letGo();
        CheckActivity.stop();                                    // comes back when the file is stored and nothing draws any more
    }

    private final Runnable tick = new Runnable() {
        @Override
        public void run() {
            boolean failed = CheckActivity.state() == FAILED;
            int hangs = CheckActivity.hangs();
            if (hangs > 0) { hung(hangs); return; }
            numbers(now);
            look();
            String text = failed ? "The kosmos could not be shown. " + CheckActivity.text(1) + "\nYour file is safe: " + file.getName() : now[0] == 0 && now[1] == 0 ? waiting() : about();
            if (!text.contentEquals(words.getText())) words.setText(text);
            if (wantsReport && !report().isEmpty()) {
                wantsReport = false;
                ((ClipboardManager) getSystemService(Context.CLIPBOARD_SERVICE)).setPrimaryClip(ClipData.newPlainText("Kontinuum report", report()));
                for (String line : report().split("\n")) android.util.Log.i("kontinuum", "report: " + line);       // tests/phone.py corner reads it there
                say("The report is copied. Now paste it in the chat.");
            }
            if (!failed) clock.postDelayed(this, 100);
        }
    };

    // The start hangs. The first time the app starts itself again and goes the careful way (docs/17-THE-START.md). If that hangs, too, the person says what to do.
    private void hung(int how) {
        String place = CheckActivity.place();
        if (how == 1) {
            words.setText("The start got stuck. The app starts again now,\nin a more careful way.");
            clock.postDelayed(() -> CheckActivity.startAgain(this, "kosmos"), 1500);
            return;
        }
        words.setText("The kosmos could not start.");
        String report = "KONTINUUM KOSMOS\nTHE START HANGS, also in the careful way, at: " + place + "\n" + Build.MANUFACTURER + " " + Build.MODEL + ", Android " + Build.VERSION.RELEASE + ", file " + file.getName() + ", " + size(file.length());
        new AlertDialog.Builder(this).setTitle("The kosmos could not start").setCancelable(false)
            .setMessage("It stops at: " + place + "\n\nYour file is safe. Please copy the report and paste it in the chat. Then try again, or begin a new kosmos: the old one stays in the list.")
            .setPositiveButton("Try again", (d, i) -> CheckActivity.startAgain(this, "kosmos"))
            .setNegativeButton("New kosmos", (d, i) -> { memory().edit().putString("last", nextFile().getName()).commit(); CheckActivity.startAgain(this, "kosmos"); })
            .setNeutralButton("Copy report", (d, i) -> {
                ((ClipboardManager) getSystemService(Context.CLIPBOARD_SERVICE)).setPrimaryClip(ClipData.newPlainText("Kontinuum report", report));
                say("The report is copied. Now paste it in the chat.");
                clock.postDelayed(() -> hung(how), 300);
            }).show();
    }

    private void look() {                                        // how warm the phone is, for the report. Android answers this only once a second
        long time = System.nanoTime();
        if (time - warmthAt < 5000000000L) return;
        warmthAt = time;
        PowerManager power = (PowerManager) getSystemService(Context.POWER_SERVICE);
        if (Build.VERSION.SDK_INT >= 30) {
            float warmth = power.getThermalHeadroom(0);
            if (!Float.isNaN(warmth)) values[1] = warmth;
        }
        values[2] = power.getCurrentThermalStatus();
        values[4] = power.isPowerSaveMode() ? 1 : 0;
        CheckActivity.numbers(values);
    }

    // ── Words ───────────────────────────────────────────────────────────────────────────

    // Only after the app was installed or the phone updated: then the driver translates the shaders for this chip, once.
    private String waiting() {
        double s = (System.nanoTime() - begunAt) * 1e-9;
        return s < 1 ? "" : "One moment. The first time, your phone\nprepares itself for your kosmos." + (s < 5 ? "" : "\n" + CheckActivity.place());       // after some seconds it says where it is
    }

    private String about() {
        int strokes = (int) now[2];
        return "This view is " + length(now[0]) + " wide\n" + size((long) now[1]) + " · " + strokes + (strokes == 1 ? " stroke · " : " strokes · ") + Math.round(now[3]) + " pictures a second"
            + (now[10] > 0 ? "\nThe graphics chip stopped. It works again. Please send the report" : "")
            + (now[9] > 0 ? "\nCareful way, because a start got stuck. Please send the report" : "") + (now[8] > 0 ? "\nNOT STORED. Is the phone full? It tries again every 5 seconds" : "");
    }

    private static String size(long bytes) { return bytes < 10000 ? bytes + " bytes" : String.format(Locale.ROOT, "%.1f KB", bytes / 1000.0); }

    // A length in metres, given as a logarithm to base 2, because no usual number can hold it.
    static String length(double log) {
        double tens = log * Math.log10(2);
        String[] units = { "nm", "µm", "mm", "cm", "m", "km" };
        double[] from = { -9, -6, -3, -2, 0, 3 };
        if (tens >= -9 && tens < 7) {
            int i = units.length - 1;
            while (i > 0 && tens < from[i]) i--;
            double v = Math.pow(10, tens - from[i]);
            return String.format(Locale.ROOT, v < 10 ? "%.1f " : "%,.0f ", v) + units[i];
        }
        double year = tens - Math.log10(9.4607e15);
        if (year >= -0.5 && year < 7) return String.format(Locale.ROOT, year < 1 ? "%.1f light-years" : "%,.0f light-years", Math.pow(10, year));
        if (tens >= 7 && year < -0.5 && tens < 12) return String.format(Locale.ROOT, "%,.0f thousand km", Math.pow(10, tens - 6));
        String unit = year >= 7 ? " light-years" : " m";
        double t = year >= 7 ? year : tens;
        int whole = (int) Math.floor(t);
        return String.format(Locale.ROOT, "%.1f x 10^%d%s", Math.pow(10, t - whole), whole, unit);
    }

    private void say(String text) { android.widget.Toast.makeText(this, text, android.widget.Toast.LENGTH_LONG).show(); }

    // ── The files ───────────────────────────────────────────────────────────────────────

    private File folder() {
        File f = new File(getFilesDir(), "kosmos");
        f.mkdirs();
        return f;
    }

    private List<File> files() {
        File[] all = folder().listFiles((d, name) -> name.endsWith(ENDING));
        List<File> list = new ArrayList<>(all == null ? Collections.emptyList() : Arrays.asList(all));
        list.sort((a, b) -> Long.compare(b.lastModified(), a.lastModified()));
        return list;
    }

    private File lastFile() {
        String name = memory().getString("last", "");
        File last = new File(folder(), name);
        if (!name.isEmpty() && (last.isFile() || last.equals(nextFile()))) return last;         // or a new one that was wished for: play.goose makes it
        List<File> all = files();
        return all.isEmpty() ? newFile() : all.get(0);
    }

    private File nextFile() {
        int n = 1;
        while (new File(folder(), "Kosmos " + n + ENDING).exists()) n++;
        return new File(folder(), "Kosmos " + n + ENDING);
    }

    private File newFile() { return remember(nextFile()); }

    private File remember(File f) {
        memory().edit().putString("last", f.getName()).apply();
        return f;
    }

    private SharedPreferences memory() { return getSharedPreferences("kosmos", MODE_PRIVATE); }

    private void open(File f) {                                  // the one that is open now is stored first
        end();
        file = remember(f);
        begin();
    }

    private static String nameOf(File f) { return f.getName().substring(0, f.getName().length() - ENDING.length()); }

    private void showMenu() {
        List<File> all = files();
        List<String> lines = new ArrayList<>();
        lines.add("Copy report");
        lines.add("New kosmos");
        for (File f : all) lines.add((f.equals(file) ? "Now: " : "Open: ") + nameOf(f) + ", " + size(f.length()));
        new AlertDialog.Builder(this).setTitle("Kosmos").setItems(lines.toArray(new String[0]), (d, i) -> {
            if (i == 0) { wantsReport = true; askReport(); }
            else if (i == 1) open(newFile());
            else if (!all.get(i - 2).equals(file)) open(all.get(i - 2));
        }).show();
    }

    // ── The controls ────────────────────────────────────────────────────────────────────

    // Lengths are a 360th of the shorter side of the screen, as in walk mode. Only the small parts are drawn anew, so the chip stays free for the stone.
    private class Controls extends FrameLayout {
        private final float u;
        private final Stick stick;
        private final Key in, out, lookAround, carve, addStone, undo;
        private final Map<Integer, Finger> fingers = new HashMap<>();
        private Key tool;
        private Finger drawing;                                  // the finger on the stone
        private boolean waits, pinches, spent;                   // waits: it may still be a pinch. spent: after a pinch, the last finger does nothing
        private double apart, middleX, middleY;

        Controls(Context context, float unit) {
            super(context);
            u = unit;
            stick = new Stick(context);
            addView(stick, at(Gravity.BOTTOM | Gravity.LEFT, 124, 124, 0, 0));
            out = key(context, "\u2212", 14);
            in = key(context, "+", 66);
            undo = key(context, "Undo", 132);
            addStone = key(context, "Add", 184);
            carve = key(context, "Carve", 236);
            lookAround = key(context, "Look", 288);
            choose(lookAround);
            words = new TextView(context);
            words.setTextColor(Color.WHITE);
            words.setTextSize(14);
            words.setShadowLayer(4, 0, 0, Color.BLACK);
            words.setGravity(Gravity.CENTER_HORIZONTAL);
            FrameLayout.LayoutParams top = at(Gravity.TOP | Gravity.CENTER_HORIZONTAL, 230, 46, 0, 0);
            top.topMargin = Math.round(u * 38);
            addView(words, top);
            button(context, "Back", Gravity.LEFT, v -> finish());
            button(context, "Menu", Gravity.RIGHT, v -> showMenu());
        }

        private void button(Context context, String text, int side, OnClickListener does) {
            TextView b = new TextView(context);
            b.setText(text);
            b.setTextColor(Color.WHITE);
            b.setTextSize(15);
            b.setGravity(Gravity.CENTER);
            b.setBackgroundColor(0x5A000000);
            b.setOnClickListener(does);
            LayoutParams where = at(Gravity.TOP | side, 52, 30, 0, 0);
            where.leftMargin = where.rightMargin = Math.round(u * 10);
            where.topMargin = Math.round(u * 40);
            addView(b, where);
        }

        private Key key(Context context, String text, float fromBelow) {
            Key k = new Key(context, text);
            addView(k, at(Gravity.BOTTOM | Gravity.RIGHT, 46, 46, 12, fromBelow));
            return k;
        }

        private LayoutParams at(int side, float w, float h, float fromRight, float fromBelow) {
            LayoutParams p = new LayoutParams(Math.round(u * w), Math.round(u * h), side);
            p.rightMargin = Math.round(u * fromRight);
            p.bottomMargin = Math.round(u * fromBelow);
            return p;
        }

        @Override
        protected void onLayout(boolean changed, int l, int t, int r, int b) {
            super.onLayout(changed, l, t, r, b);                 // a push of the stick to the left must not go back
            setSystemGestureExclusionRects(Collections.singletonList(new Rect(0, getHeight() - Math.round(u * 140), Math.round(u * 150), getHeight())));
        }

        private void choose(Key which) {
            tool = which;
            for (Key k : new Key[] { lookAround, carve, addStone }) k.set(k == which);
            set(ADDS, which == addStone ? 1 : 0);
        }

        void letGo() {
            if (drawing != null && !waits) finger(UP, 0, 0);
            drawing = null;
            waits = pinches = spent = false;
            fingers.clear();
            tell();
        }

        private List<Finger> onStone() {
            List<Finger> list = new ArrayList<>();
            for (Finger f : fingers.values()) if (f.owner == null) list.add(f);
            return list;
        }

        @Override
        public boolean onTouchEvent(MotionEvent e) {
            int index = e.getActionIndex(), id = e.getPointerId(index);
            switch (e.getActionMasked()) {
                case MotionEvent.ACTION_DOWN:
                    letGo();
                    // and as every other finger
                case MotionEvent.ACTION_POINTER_DOWN: {
                    float x = e.getX(index), y = e.getY(index);
                    Finger f = new Finger(x, y, owner(x, y));
                    fingers.put(id, f);
                    if (f.owner == undo) add(UNDO, 1);
                    else if (f.owner == lookAround || f.owner == carve || f.owner == addStone) choose((Key) f.owner);
                    else if (f.owner == null) landed(f);
                    break;
                }
                case MotionEvent.ACTION_MOVE:
                    for (int h = 0; h <= e.getHistorySize(); h++) {                              // also the places between two pictures: a stroke needs them
                        for (int i = 0; i < e.getPointerCount(); i++) {
                            Finger f = fingers.get(e.getPointerId(i));
                            if (f != null) moved(f, h < e.getHistorySize() ? e.getHistoricalX(i, h) : e.getX(i), h < e.getHistorySize() ? e.getHistoricalY(i, h) : e.getY(i));
                        }
                    }
                    if (pinches) pinch(false);
                    break;
                case MotionEvent.ACTION_POINTER_UP:
                    lifted(fingers.remove(id));
                    break;
                case MotionEvent.ACTION_CANCEL:                  // it belongs to Android now, for example as a swipe from the edge
                    if (drawing != null && !waits) finger(justBegan() ? NOT_MEANT : UP, 0, 0);
                    drawing = null;
                    letGo();
                    break;
                case MotionEvent.ACTION_UP:
                    lifted(fingers.remove(id));
                    letGo();
                    break;
            }
            tell();
            return true;
        }

        private void landed(Finger f) {
            List<Finger> all = onStone();
            if (all.size() == 1 && tool != lookAround) {         // wait a moment: maybe a second finger follows
                drawing = f;
                waits = true;
                clock.postDelayed(() -> { if (waits && drawing == f) startStroke(); }, 90);
            } else if (all.size() == 2) {
                if (drawing != null && !waits) finger(justBegan() ? NOT_MEANT : UP, 0, 0);
                drawing = null;
                waits = false;
                pinches = true;
                pinch(true);
            } else if (pinches) pinch(true);                     // another pair of fingers counts now: the picture must not jump
        }

        private boolean justBegan() { return System.nanoTime() - drawing.since < 250000000L; }

        private void startStroke() {
            waits = false;
            finger(DOWN, drawing.fromX / getWidth(), drawing.fromY / getHeight());
            if (drawing.moved) finger(MOVED, drawing.x / getWidth(), drawing.y / getHeight());
        }

        private void moved(Finger f, float x, float y) {
            float dx = x - f.x, dy = y - f.y;
            if (dx == 0 && dy == 0) return;
            f.x = x;
            f.y = y;
            if (Math.hypot(x - f.fromX, y - f.fromY) > 5 * u) f.moved = true;
            if (f.owner != null || pinches || spent) return;
            if (f == drawing) {
                if (waits && f.moved) startStroke();
                else if (!waits) finger(MOVED, x / getWidth(), y / getHeight());
            } else if (tool == lookAround && f.moved) {          // the same as in walk mode
                double sens = 0.0042 * 360 / Math.max(1, Math.min(getWidth(), getHeight())) * 2.2;
                add(TURN_X, dx * sens);
                add(TURN_Y, -dy * sens);
            }
        }

        private void lifted(Finger f) {
            if (f == null || f.owner != null) return;
            if (f == drawing) {
                if (waits) startStroke();                        // a short tap: one ball
                finger(UP, 0, 0);
                drawing = null;
            }
            int left = onStone().size();
            if (pinches && left < 2) { pinches = false; spent = left > 0; }
            else if (pinches) pinch(true);
            else if (left == 0) spent = false;
        }

        private void pinch(boolean first) {
            List<Finger> all = onStone();
            if (all.size() < 2) return;
            Finger a = all.get(0), b = all.get(1);
            double far = Math.max(Math.hypot(a.x - b.x, a.y - b.y), 24 * u), x = (a.x + b.x) / 2, y = (a.y + b.y) / 2;
            if (!first) {
                add(PINCH, Math.log(far / apart) / Math.log(2));
                add(PAN_X, (x - middleX) / getHeight());
                add(PAN_Y, (y - middleY) / getHeight());
            }
            apart = far;
            middleX = x;
            middleY = y;
            set(MIDDLE_X, Math.min(1, Math.max(0, x / getWidth())));
            set(MIDDLE_Y, Math.min(1, Math.max(0, y / getHeight())));
        }

        private View owner(float x, float y) {                   // what a finger took hold of. null: the stone
            if (x < 150 * u && y > getHeight() - 140 * u) return stick;
            for (Key a : new Key[] { in, out, undo, addStone, carve, lookAround })
                if (x >= a.getLeft() - 3 * u && y >= a.getTop() - 3 * u && y < a.getBottom() + 3 * u) return a;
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
            for (Key k : new Key[] { in, out, undo }) k.set(on(k) != null);
            KosmosActivity.set(STICK_X, x);
            KosmosActivity.set(STICK_Y, y);
            KosmosActivity.set(IN, in.held ? 1 : 0);
            KosmosActivity.set(OUT, out.held ? 1 : 0);
            KosmosActivity.set(TWO, pinches ? 1 : 0);
        }

        private class Stick extends View {                       // as in WalkActivity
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

        private class Key extends View {
            private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
            private final String text;
            private boolean held;

            Key(Context context, String text) {
                super(context);
                this.text = text;
                setContentDescription(text);
            }

            void set(boolean now) {
                if (now == held) return;
                held = now;
                invalidate();
            }

            @Override
            protected void onDraw(Canvas canvas) {
                float w = getWidth(), line = Math.max(1, u * 0.6f);
                paint.setStyle(Paint.Style.FILL);
                paint.setColor(held ? Color.argb(130, 98, 168, 84) : Color.argb(90, 0, 0, 0));
                canvas.drawRect(0, 0, w, w, paint);
                paint.setStyle(Paint.Style.STROKE);
                paint.setStrokeWidth(line);
                paint.setColor(Color.argb(held ? 220 : 90, 255, 255, 255));
                canvas.drawRect(line / 2, line / 2, w - line / 2, w - line / 2, paint);
                paint.setStyle(Paint.Style.FILL);
                paint.setColor(Color.argb(held ? 255 : 210, 255, 255, 255));
                paint.setTextAlign(Paint.Align.CENTER);
                paint.setTextSize(text.length() == 1 ? 26 * u : 13 * u);
                canvas.drawText(text, w / 2, w / 2 - (paint.ascent() + paint.descent()) / 2, paint);
            }
        }
    }

    private static class Finger {
        final float fromX, fromY;
        final View owner;
        final long since = System.nanoTime();
        float x, y;
        boolean moved;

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
