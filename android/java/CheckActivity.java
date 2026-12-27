// The first page of the app, and the check of the phone from Stage 0. A window for the C layer to draw into, a few words over it, and the report with its button at the end.
package com.brainiac.kontinuum;

import android.app.Activity;
import android.app.ActivityManager;
import android.app.ApplicationExitInfo;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.graphics.Color;
import android.graphics.Point;
import android.graphics.Typeface;
import android.os.BatteryManager;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.os.PowerManager;
import android.view.Choreographer;
import android.view.Display;
import android.view.Gravity;
import android.view.SurfaceHolder;
import android.view.SurfaceView;
import android.view.View;
import android.view.WindowInsets;
import android.view.WindowManager;
import android.widget.Button;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import java.io.File;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.util.List;

public class CheckActivity extends Activity implements SurfaceHolder.Callback, Choreographer.FrameCallback {
    static { System.loadLibrary("kontinuum"); }

    static native void begin(Object surface, String programs, String files);
    static native void stop();
    static native int state();
    private static native int wanted();
    static native String text(int which);
    private static native void numbers(double[] values);

    private static final int RUNNING = 1, FINISHED = 2, FAILED = 3;
    private final Handler clock = new Handler(Looper.getMainLooper());
    private FrameLayout root;
    private SurfaceView picture;
    private TextView title, words;
    private boolean running, visible, home;
    private String report = "";
    private int fulfilled;                                       // the wish that is in force
    private final double[] values = { -1, -1, -1, -1, -1, -1, -1, -1 };
    private long beats, beatsFrom;
    private static long warmthAt;

    @Override
    protected void onCreate(Bundle saved) {
        super.onCreate(saved);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        root = new FrameLayout(this);
        setContentView(root);
        SharedPreferences last = getPreferences(MODE_PRIVATE);
        report = last.getString("report", "");
        String crash = crashed();
        if (!crash.isEmpty()) {
            report = crash;
            last.edit().putString("report", report).apply();
        }
        if (crash.isEmpty()) showHome(); else showReport(true);
    }

    // Did the last check end in a crash? The C layer keeps its last step and the report so far in a small file, and empties it when all went well.
    private String crashed() {
        File file = new File(getFilesDir(), "last.txt");
        String step, part;
        try {
            byte[] all = Files.readAllBytes(file.toPath());
            step = until0(all, 0, 256);
            part = until0(all, 256, all.length);
        } catch (IOException e) {
            return "";
        }
        file.delete();
        if (step.isEmpty()) return "";
        StringBuilder why = new StringBuilder();
        if (Build.VERSION.SDK_INT >= 30) {
            List<ApplicationExitInfo> ends = ((ActivityManager) getSystemService(Context.ACTIVITY_SERVICE)).getHistoricalProcessExitReasons(null, 0, 1);
            if (!ends.isEmpty()) {
                int reason = ends.get(0).getReason();            // closed by the person, or a new version was installed (15, 16): that is no crash
                if (reason == ApplicationExitInfo.REASON_USER_REQUESTED || reason == ApplicationExitInfo.REASON_USER_STOPPED || reason == 15 || reason == 16) return "";
                why.append(ends.get(0));
            }
        }
        return "KONTINUUM CHECK\nTHE APP ENDED IN THE MIDDLE, at: " + step + "\n" + why + "\n\nSo far:\n" + part;
    }

    private static String until0(byte[] all, int from, int to) {
        int end = from;
        while (end < to && end < all.length && all[end] != 0) end++;
        return new String(all, from, end - from, StandardCharsets.UTF_8);
    }

    // ── The tests ───────────────────────────────────────────────────────────────────────

    private void showTests() {
        root.removeAllViews();
        root.setOnApplyWindowInsetsListener(null);
        root.setPadding(0, 0, 0, 0);
        running = true;
        home = false;
        picture = new SurfaceView(this);
        Point size = new Point();
        display().getRealSize(size);
        picture.getHolder().setFixedSize(960, Math.round(960f * size.y / size.x) & ~1);      // the screen stretches the rest for free, as in the plan
        picture.getHolder().addCallback(this);
        root.addView(picture, new FrameLayout.LayoutParams(-1, -1));

        LinearLayout box = new LinearLayout(this);
        box.setOrientation(LinearLayout.VERTICAL);
        box.setBackgroundColor(0xB0080B12);
        box.setPadding(dp(20), dp(16), dp(20), dp(40));
        title = words(20, true);
        words = words(16, false);
        box.addView(title);
        box.addView(words);
        root.addView(box, new FrameLayout.LayoutParams(-1, -2, Gravity.BOTTOM));
        hideBars();
        clock.removeCallbacks(tick);
        clock.post(tick);
        beats = 0;
        beatsFrom = 0;
        Choreographer.getInstance().removeFrameCallback(this);
        Choreographer.getInstance().postFrameCallback(this);
    }

    @Override
    public void surfaceCreated(SurfaceHolder holder) {}

    @Override
    public void surfaceChanged(SurfaceHolder holder, int format, int width, int height) {
        if (width == 960 && running && !visible) {               // it also comes once before the size is right
            visible = true;
            look();
            begin(holder.getSurface(), getApplicationInfo().nativeLibraryDir, getFilesDir().getPath());
        }
    }

    @Override
    public void surfaceDestroyed(SurfaceHolder holder) {
        if (!visible) return;
        visible = false;
        stop();                                                  // comes back when nothing draws any more
    }

    private final Runnable tick = new Runnable() {
        @Override
        public void run() {
            if (!running) return;
            look();
            title.setText(text(0));
            words.setText(text(1));
            fulfil(wanted());
            int now = state();
            if (now == FINISHED || now == FAILED) {
                report = text(2);
                getPreferences(MODE_PRIVATE).edit().putString("report", report).apply();
                fulfil(0);
                running = false;
                showReport(false);
                return;
            }
            clock.postDelayed(this, 200);
        }
    };

    // What only Java can find out. The order is that of phone.goose (ASK_…).
    private void look() { look(this, values); }

    @SuppressWarnings("deprecation")
    static void look(Activity a, double[] values) {
        Display display = a.getWindowManager().getDefaultDisplay();
        values[0] = display.getRefreshRate();
        PowerManager power = (PowerManager) a.getSystemService(Context.POWER_SERVICE);
        long now = System.nanoTime();
        if (now - warmthAt > 1500000000L) {                      // Android answers this one only once a second
            warmthAt = now;
            if (Build.VERSION.SDK_INT >= 30) {
                float warmth = power.getThermalHeadroom(0);
                if (!Float.isNaN(warmth)) values[1] = warmth;
            }
            values[2] = power.getCurrentThermalStatus();
            values[3] = ((BatteryManager) a.getSystemService(Context.BATTERY_SERVICE)).getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY);
            values[4] = power.isPowerSaveMode() ? 1 : 0;
        }
        double best = 0;
        for (Display.Mode m : display.getSupportedModes()) best = Math.max(best, m.getRefreshRate());
        values[6] = best;
        numbers(values);
    }

    @Override
    public void doFrame(long time) {                             // how often the system wakes the app, over two seconds each
        if (!running) return;
        if (beatsFrom == 0) beatsFrom = time;
        else beats++;
        if (time - beatsFrom > 2000000000L) {
            values[5] = beats * 1e9 / (time - beatsFrom);
            beats = 0;
            beatsFrom = time;
        }
        Choreographer.getInstance().postFrameCallback(this);
    }

    private void fulfil(int wish) {                              // 2: the fastest mode of the screen that has its present size
        if (wish == fulfilled) return;
        fulfilled = wish;
        WindowManager.LayoutParams how = getWindow().getAttributes();
        how.preferredDisplayModeId = 0;
        if (wish == 2) {
            Display.Mode is = display().getMode(), best = is;
            for (Display.Mode m : display().getSupportedModes())
                if (m.getPhysicalWidth() == is.getPhysicalWidth() && m.getPhysicalHeight() == is.getPhysicalHeight() && m.getRefreshRate() > best.getRefreshRate()) best = m;
            how.preferredDisplayModeId = best.getModeId();
        }
        getWindow().setAttributes(how);
    }

    // ── The report ──────────────────────────────────────────────────────────────────────

    private void showReport(boolean old) {
        running = home = false;
        root.removeAllViews();                                   // the window of the tests goes, too
        showBars();
        LinearLayout page = new LinearLayout(this);
        page.setOrientation(LinearLayout.VERTICAL);
        page.setPadding(dp(16), dp(16), dp(16), dp(16));
        boolean worked = report.contains("\nANSWERS\n");
        TextView head = words(24, true);
        head.setText(old ? "Your last report" : worked ? "Finished. Thank you!" : "Something did not work");
        page.addView(head);
        TextView then = words(16, false);
        then.setText("1. Tap “Copy report”.\n2. Paste it in the chat.\n3. Add a few words: did the upper bar look smoother? Did anything look or feel odd?");
        then.setPadding(0, dp(8), 0, dp(12));
        page.addView(then);

        Button copy = new Button(this);
        copy.setText("Copy report");
        copy.setTextSize(18);
        copy.setOnClickListener(v -> {
            ((ClipboardManager) getSystemService(Context.CLIPBOARD_SERVICE)).setPrimaryClip(ClipData.newPlainText("Kontinuum report", report));
            copy.setText("Copied. Now paste it in the chat");
        });
        page.addView(copy, new LinearLayout.LayoutParams(-1, dp(60)));
        page.addView(walk(), new LinearLayout.LayoutParams(-1, dp(60)));
        LinearLayout row = new LinearLayout(this);
        Button share = new Button(this), again = new Button(this);
        share.setText("Share");
        share.setOnClickListener(v -> startActivity(Intent.createChooser(new Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, report), null)));
        again.setText("Check again");
        again.setOnClickListener(v -> showTests());
        row.addView(share, new LinearLayout.LayoutParams(0, dp(54), 1));
        row.addView(again, new LinearLayout.LayoutParams(0, dp(54), 1));
        page.addView(row);

        TextView all = words(12, false);
        all.setTypeface(Typeface.MONOSPACE);
        all.setText(report);
        all.setTextIsSelectable(true);
        all.setPadding(0, dp(16), 0, dp(32));
        page.addView(all);
        ScrollView scroll = new ScrollView(this);
        scroll.addView(page);
        root.addView(scroll, new FrameLayout.LayoutParams(-1, -1));
    }

    // The first page. "Play" is the game; the other two are from Stage 0 and stay useful: the check measures the phone.
    private void showHome() {
        running = false;
        home = true;
        root.removeAllViews();
        showBars();
        LinearLayout page = new LinearLayout(this);
        page.setOrientation(LinearLayout.VERTICAL);
        page.setGravity(Gravity.CENTER);
        page.setPadding(dp(24), dp(24), dp(24), dp(24));
        TextView head = words(30, true), then = words(16, false);
        head.setText("Kontinuum");
        then.setText("One bare planet and a sun. Zoom in or out for as long as you like, carve, and add stone. Your kosmos is saved by itself.");
        then.setPadding(0, dp(8), 0, dp(20));
        page.addView(head);
        page.addView(then);
        page.addView(open("Play", 20, () -> startActivity(new Intent(this, PlayActivity.class))), new LinearLayout.LayoutParams(-1, dp(72)));
        page.addView(walk(), new LinearLayout.LayoutParams(-1, dp(56)));
        page.addView(open("Check this phone (3 minutes)", 16, this::showTests), new LinearLayout.LayoutParams(-1, dp(56)));
        if (!report.isEmpty()) page.addView(open("Last check report", 16, () -> showReport(true)), new LinearLayout.LayoutParams(-1, dp(56)));
        root.addView(page, new FrameLayout.LayoutParams(-1, -1));
    }

    private Button open(String text, int size, Runnable then) {
        Button b = new Button(this);
        b.setText(text);
        b.setTextSize(size);
        b.setAllCaps(false);
        b.setOnClickListener(v -> then.run());
        return b;
    }

    private Button walk() {                                      // walk mode, without any test (WalkActivity.java)
        Button walk = new Button(this);
        walk.setText("Walk around");
        walk.setTextSize(18);
        walk.setOnClickListener(v -> startActivity(new Intent(this, WalkActivity.class)));
        return walk;
    }

    private void showInterrupted() {                             // a call came, or the person left: the numbers would be wrong
        showStart("The check was interrupted", "It has to run in one go, about three minutes. Please start it again.", "Start again");
    }

    private void showStart(String what, String why, String start) {
        running = home = false;
        root.removeAllViews();
        showBars();
        LinearLayout page = new LinearLayout(this);
        page.setOrientation(LinearLayout.VERTICAL);
        page.setGravity(Gravity.CENTER);
        page.setPadding(dp(24), dp(24), dp(24), dp(24));
        TextView head = words(22, true);
        head.setText(what);
        TextView then = words(16, false);
        then.setText(why);
        then.setPadding(0, dp(8), 0, dp(16));
        Button again = new Button(this);
        again.setText(start);
        again.setTextSize(18);
        again.setOnClickListener(v -> showTests());
        page.addView(head);
        page.addView(then);
        page.addView(again, new LinearLayout.LayoutParams(-1, dp(60)));
        page.addView(walk(), new LinearLayout.LayoutParams(-1, dp(60)));
        root.addView(page, new FrameLayout.LayoutParams(-1, -1));
    }

    @Override
    protected void onStop() {
        super.onStop();
        if (running) showInterrupted();
    }

    @Override
    @SuppressWarnings("deprecation")
    public void onBackPressed() {                                // from a report or the check back to the first page
        if (home) super.onBackPressed(); else showHome();
    }

    @Override
    protected void onDestroy() {
        clock.removeCallbacks(tick);
        super.onDestroy();
    }

    // ── Small things ────────────────────────────────────────────────────────────────────

    @SuppressWarnings("deprecation")
    private Display display() { return getWindowManager().getDefaultDisplay(); }

    private int dp(int n) { return Math.round(n * getResources().getDisplayMetrics().density); }

    private TextView words(int size, boolean strong) {
        TextView t = new TextView(this);
        t.setTextSize(size);
        t.setTextColor(strong ? Color.WHITE : 0xFFC4CCDA);
        if (strong) t.setTypeface(Typeface.DEFAULT_BOLD);
        return t;
    }

    @SuppressWarnings("deprecation")
    private void hideBars() {
        getWindow().getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY | View.SYSTEM_UI_FLAG_FULLSCREEN | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                | View.SYSTEM_UI_FLAG_LAYOUT_STABLE | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION);
    }

    @SuppressWarnings("deprecation")
    private void showBars() {
        getWindow().getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_LAYOUT_STABLE | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION);
        root.setOnApplyWindowInsetsListener((v, insets) -> {
            if (!running) root.setPadding(0, insets.getSystemWindowInsetTop(), 0, insets.getSystemWindowInsetBottom());
            return insets;
        });
        root.requestApplyInsets();
    }
}
