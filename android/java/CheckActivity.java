// The first page of the app: every kosmos with the size of its file, and what is left of Stage 0. Then the check of Stage 0 itself: a window for the C layer to draw into,
// a few words over it, and the report with its button at the end.
package com.brainiac.kontinuum;

import android.app.Activity;
import android.app.ActivityManager;
import android.app.AlertDialog;
import android.app.ApplicationExitInfo;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.graphics.Color;
import android.graphics.Typeface;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.view.Choreographer;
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
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;

public class CheckActivity extends Activity implements SurfaceHolder.Callback, Choreographer.FrameCallback {
    static { System.loadLibrary("kontinuum"); }

    static native void begin(Object surface, String programs, String files);
    static native void stop();
    static native int state();
    private static native int wanted();
    static native String text(int which);
    static native void numbers(double[] values);

    private static final int RUNNING = 1, FINISHED = 2, FAILED = 3;
    private final Handler clock = new Handler(Looper.getMainLooper());
    private FrameLayout root;
    private SurfaceView picture;
    private TextView title, words;
    private boolean running, visible;
    private String report = "";
    private int fulfilled;                                       // the wish that is in force
    private Phone phone;
    private boolean home;                                        // the first page is there
    private long beats, beatsFrom;

    @Override
    protected void onCreate(Bundle saved) {
        super.onCreate(saved);
        if (!isTaskRoot() && Intent.ACTION_MAIN.equals(getIntent().getAction()) && getIntent().hasCategory(Intent.CATEGORY_LAUNCHER)) {
            finish();                                            // the app runs already, but the installer had opened it: Android would put this page over the stone
            return;
        }
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        phone = new Phone(this);
        root = new FrameLayout(this);
        setContentView(root);
        SharedPreferences last = getPreferences(MODE_PRIVATE);
        report = last.getString("report", "");
        String crash = crashed();
        if (!crash.isEmpty()) {
            report = crash;
            last.edit().putString("report", report).apply();
            showReport(true);
        } else showHome();
    }

    // ── The first page ──────────────────────────────────────────────────────────────────

    private static final String HIGHEST = "highest";             // the number of the newest kosmos that ever was

    private List<Integer> kosmoses() {
        List<Integer> all = new ArrayList<>();
        String[] names = KosmosActivity.file(this, 0).getParentFile().list();
        if (names != null) for (String n : names) if (n.matches("[0-9]{1,9}\\.kosmos")) all.add(Integer.parseInt(n.substring(0, n.indexOf('.'))));
        Collections.sort(all);
        return all;
    }

    private void showHome() {
        home = true;
        LinearLayout page = page("Kontinuum", "The endless stone: a moon and its sun. Go in as far as you like, and out as far as you like. Carve it, or add to it. All you do is saved by itself.");
        List<Integer> all = kosmoses();
        for (int number : all) {
            LinearLayout row = new LinearLayout(this);
            row.addView(button("Kosmos " + number + "  ·  " + Phone.bytes(KosmosActivity.file(this, number).length()), () -> play(number)), new LinearLayout.LayoutParams(0, dp(60), 3));
            row.addView(button("Delete", () -> new AlertDialog.Builder(this).setMessage("Delete kosmos " + number + " for ever?")
                    .setPositiveButton("Delete", (d, w) -> { KosmosActivity.file(this, number).delete(); showHome(); }).setNegativeButton("Keep it", null).show()), new LinearLayout.LayoutParams(0, dp(60), 1));
            page.addView(row);
        }
        page.addView(button(all.isEmpty() ? "Begin" : "New kosmos, with another stone", () -> {
            SharedPreferences kept = getPreferences(MODE_PRIVATE);
            int number = kept.getInt(HIGHEST, 0) + 1;
            for (int n : all) number = Math.max(number, n + 1);
            kept.edit().putInt(HIGHEST, number).apply();
            play(number);
        }), new LinearLayout.LayoutParams(-1, dp(60)));

        String numbers = getSharedPreferences(KosmosActivity.KEPT, MODE_PRIVATE).getString(KosmosActivity.REPORT, "");
        if (!numbers.isEmpty()) {
            Button copy = button("Copy the numbers of the last time", () -> {});
            copy.setOnClickListener(v -> copy(numbers, copy, "Copied. Now paste it in the chat"));
            page.addView(copy, new LinearLayout.LayoutParams(-1, dp(60)));
        }
        TextView old = words(14, false);
        old.setText("From Stage 0:");
        old.setPadding(0, dp(24), 0, 0);
        page.addView(old);
        page.addView(walk(), new LinearLayout.LayoutParams(-1, dp(54)));
        page.addView(button("Check this phone", () -> showStart("Kontinuum check", "It measures the screen, the graphics chip and Stage 0. That takes about three minutes and has to run in one go.", "Start the check")), new LinearLayout.LayoutParams(-1, dp(54)));
        if (!report.isEmpty()) page.addView(button("Last report of the check", () -> showReport(true)), new LinearLayout.LayoutParams(-1, dp(54)));
    }

    private void play(int number) { startActivity(new Intent(this, KosmosActivity.class).putExtra(KosmosActivity.NUMBER, number)); }

    @Override
    protected void onResume() {
        super.onResume();
        if (home) showHome();                                    // the files changed while one was away
    }

    // An empty page with a title, that can be scrolled.
    private LinearLayout page(String title, String text) {
        running = false;
        root.removeAllViews();                                   // the window of the tests goes, too
        showBars();
        LinearLayout page = new LinearLayout(this);
        page.setOrientation(LinearLayout.VERTICAL);
        page.setPadding(dp(20), dp(20), dp(20), dp(20));
        TextView head = words(24, true), then = words(16, false);
        head.setText(title);
        then.setText(text);
        then.setPadding(0, dp(8), 0, dp(16));
        page.addView(head);
        page.addView(then);
        ScrollView scroll = new ScrollView(this);
        scroll.addView(page);
        root.addView(scroll, new FrameLayout.LayoutParams(-1, -1));
        return page;
    }

    private Button button(String text, Runnable then) {
        Button b = new Button(this);
        b.setText(text);
        b.setTextSize(16);
        b.setAllCaps(false);
        b.setOnClickListener(v -> then.run());
        return b;
    }

    private Button toHome() { return button("To the first page", this::showHome); }

    private void copy(String text, Button by, String done) {
        ((ClipboardManager) getSystemService(Context.CLIPBOARD_SERVICE)).setPrimaryClip(ClipData.newPlainText("Kontinuum", text));
        by.setText(done);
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
            if (!ends.isEmpty()) why.append(ends.get(0));
        }
        return "KONTINUUM\nTHE APP ENDED IN THE MIDDLE, at: " + step + "\n" + why + "\n\nSo far:\n" + part;
    }

    private static String until0(byte[] all, int from, int to) {
        int end = from;
        while (end < to && end < all.length && all[end] != 0) end++;
        return new String(all, from, end - from, StandardCharsets.UTF_8);
    }

    // ── The tests ───────────────────────────────────────────────────────────────────────

    private void showTests() {
        home = false;
        root.removeAllViews();
        root.setOnApplyWindowInsetsListener(null);
        root.setPadding(0, 0, 0, 0);
        running = true;
        picture = new SurfaceView(this);
        picture.getHolder().setFixedSize(960, Phone.height(Phone.size(this)));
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
        Phone.hideBars(this);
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
            phone.look();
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
            phone.look();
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

    @Override
    public void doFrame(long time) {                             // how often the system wakes the app, over two seconds each
        if (!running) return;
        if (beatsFrom == 0) beatsFrom = time;
        else beats++;
        if (time - beatsFrom > 2000000000L) {
            phone.values[5] = beats * 1e9 / (time - beatsFrom);
            beats = 0;
            beatsFrom = time;
        }
        Choreographer.getInstance().postFrameCallback(this);
    }

    private void fulfil(int wish) {
        if (wish == fulfilled) return;
        fulfilled = wish;                                        // 2: the fastest mode of the screen that has its present size
        Phone.fastest(this, wish == 2);
    }

    // ── The report ──────────────────────────────────────────────────────────────────────

    private void showReport(boolean old) {
        home = false;
        boolean worked = report.contains("\nANSWERS\n");
        LinearLayout page = page(old ? "Your last report" : worked ? "Finished. Thank you!" : "Something did not work",
                "1. Tap “Copy report”.\n2. Paste it in the chat.\n3. Add a few words: did the upper bar look smoother? Did anything look or feel odd?");
        Button copy = button("Copy report", () -> {});
        copy.setOnClickListener(v -> copy(report, copy, "Copied. Now paste it in the chat"));
        page.addView(copy, new LinearLayout.LayoutParams(-1, dp(60)));
        page.addView(toHome(), new LinearLayout.LayoutParams(-1, dp(60)));
        LinearLayout row = new LinearLayout(this);
        row.addView(button("Share", () -> startActivity(Intent.createChooser(new Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, report), null))), new LinearLayout.LayoutParams(0, dp(54), 1));
        row.addView(button("Check again", this::showTests), new LinearLayout.LayoutParams(0, dp(54), 1));
        page.addView(row);

        TextView all = words(12, false);
        all.setTypeface(Typeface.MONOSPACE);
        all.setText(report);
        all.setTextIsSelectable(true);
        all.setPadding(0, dp(16), 0, dp(32));
        page.addView(all);
    }

    private Button walk() { return button("Walk around", () -> startActivity(new Intent(this, WalkActivity.class))); }      // walk mode, without any test

    private void showInterrupted() {                             // a call came, or the person left: the numbers would be wrong
        showStart("The check was interrupted", "It has to run in one go, about three minutes. Please start it again.", "Start again");
    }

    private void showStart(String what, String why, String start) {
        home = false;
        LinearLayout page = page(what, why);
        page.addView(button(start, this::showTests), new LinearLayout.LayoutParams(-1, dp(60)));
        page.addView(toHome(), new LinearLayout.LayoutParams(-1, dp(60)));
    }

    @Override
    protected void onStop() {
        super.onStop();
        if (running) showInterrupted();
    }

    @Override
    protected void onDestroy() {
        clock.removeCallbacks(tick);
        super.onDestroy();
    }

    // ── Small things ────────────────────────────────────────────────────────────────────

    private int dp(int n) { return Math.round(n * getResources().getDisplayMetrics().density); }

    private TextView words(int size, boolean strong) {
        TextView t = new TextView(this);
        t.setTextSize(size);
        t.setTextColor(strong ? Color.WHITE : 0xFFC4CCDA);
        if (strong) t.setTypeface(Typeface.DEFAULT_BOLD);
        return t;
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
