// Stage 1: the endless stone. The picture, the controls of KosmosPad.java, a few words about where one is, and the numbers that were measured while one plays.
package com.brainiac.kontinuum;

import android.app.Activity;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Context;
import android.graphics.Color;
import android.graphics.Point;
import android.graphics.Typeface;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.view.Gravity;
import android.view.SurfaceHolder;
import android.view.SurfaceView;
import android.view.View;
import android.view.WindowManager;
import android.widget.Button;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import java.io.File;
import java.util.Locale;

public class KosmosActivity extends Activity implements SurfaceHolder.Callback {
    static { System.loadLibrary("kontinuum"); }

    private static native void want(String file, int number);
    static native void tool(int tool, double brush);
    static native void draw(boolean down, double x, double y);
    static native void pinch(double by, double x, double y);
    static native void held(int way);
    private static native void told(double[] to);

    static final String NUMBER = "number", KEPT = "play", REPORT = "report";
    private static final int WIDE = 0, FAST = 1, FPS = 2, IN_TIME = 3, BYTES = 4, STROKES = 5, ENDED = 6;       // as in kosmos.goose
    private static final int FAILED = 3;
    private final Handler clock = new Handler(Looper.getMainLooper());
    private final double[] told = new double[7];
    private Phone phone;
    private KosmosPad controls;
    private LinearLayout panel;
    private TextView all;
    private boolean visible;
    private int ticks;

    static File file(Context c, int number) {
        File folder = new File(c.getFilesDir(), "kosmos");
        folder.mkdirs();
        return new File(folder, number + ".kosmos");
    }

    @Override
    protected void onCreate(Bundle saved) {
        super.onCreate(saved);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        Phone.fastest(this, true);
        phone = new Phone(this);
        Point size = Phone.size(this);
        SurfaceView picture = new SurfaceView(this);
        picture.getHolder().setFixedSize(960, Phone.height(size));
        picture.getHolder().addCallback(this);
        FrameLayout root = new FrameLayout(this);
        root.addView(picture, new FrameLayout.LayoutParams(-1, -1));
        controls = new KosmosPad(this, size, this::showNumbers);
        root.addView(controls, new FrameLayout.LayoutParams(-1, -1));
        makePanel(root);
        setContentView(root);
    }

    @Override
    public void onWindowFocusChanged(boolean has) {
        super.onWindowFocusChanged(has);
        if (has) Phone.hideBars(this);
        else controls.letGo();
    }

    @Override
    public void surfaceCreated(SurfaceHolder holder) {}

    @Override
    public void surfaceChanged(SurfaceHolder holder, int format, int width, int height) {
        if (width != 960 || visible) return;                     // it also comes once before the size is right
        visible = true;
        phone.look();
        int number = getIntent().getIntExtra(NUMBER, 1);
        Pad.clear();
        want(file(this, number).getPath(), number);
        controls.begin();
        CheckActivity.begin(holder.getSurface(), getApplicationInfo().nativeLibraryDir, getFilesDir().getPath());
        clock.post(tick);
    }

    @Override
    public void surfaceDestroyed(SurfaceHolder holder) { end(); }

    @Override
    public void finish() {                                       // the file must be ready before the first page looks how large it is
        end();
        super.finish();
    }

    // The person leaves: the C layer writes the kosmos and comes back when nothing draws any more.
    private void end() {
        if (!visible) return;
        visible = false;
        clock.removeCallbacks(tick);
        controls.letGo();
        CheckActivity.stop();
        getSharedPreferences(KEPT, MODE_PRIVATE).edit().putString(REPORT, CheckActivity.text(2)).apply();
    }

    private static void say(TextView where, String what) { if (!what.contentEquals(where.getText())) where.setText(what); }

    private final Runnable tick = new Runnable() {
        @Override
        public void run() {
            if (ticks++ % 5 == 0) phone.look();
            told(told);
            String said = CheckActivity.text(1);
            if (CheckActivity.state() == FAILED) {
                say(controls.hint, "This did not work.\n" + said);
                return;
            }
            boolean ready = told[WIDE] > 0;
            say(controls.wide, ready ? Phone.length(told[WIDE]) + " wide" : said);
            say(controls.file, ready ? Phone.like(told[WIDE]) + "\nfile: " + Phone.bytes(told[BYTES]) : "");
            say(controls.numbers, told[FPS] > 0 ? String.format(Locale.ROOT, "%.0f fps", told[FPS]) : "…");
            say(controls.words, ready ? Phone.speed(told[FAST]) : "");
            say(controls.hint, !ready ? "" : told[ENDED] > 0 ? "The stone goes on here,\nbut the numbers of the game end." : told[ENDED] < 0 ? "The numbers of the game\nend out here." : controls.zoomed ? "" : "Hold + to go into the stone,\n- to go out to the stars.\nOr use two fingers.");
            if (panel.getVisibility() == View.VISIBLE && ticks % 10 == 0) say(all, numbers());
            clock.postDelayed(this, 100);
        }
    };

    // ── The numbers ─────────────────────────────────────────────────────────────────────

    private String numbers() {
        return String.format(Locale.ROOT, "now: %.1f pictures a second, %.1f %% in time\nview: %s wide\nfile: %s, %.0f stroke%s\n\n", told[FPS], told[IN_TIME], Phone.length(told[WIDE]), Phone.bytes(told[BYTES]), told[STROKES], told[STROKES] == 1 ? "" : "s")
                + CheckActivity.text(3);
    }

    private void showNumbers() {
        say(all, numbers());
        panel.setVisibility(View.VISIBLE);
    }

    private void makePanel(FrameLayout root) {                   // while it is open, the stone goes on behind it
        int gap = Math.round(controls.u * 12);
        panel = new LinearLayout(this);
        panel.setOrientation(LinearLayout.VERTICAL);
        panel.setBackgroundColor(0xE0080B12);
        panel.setPadding(gap, Math.round(controls.u * 40), gap, gap);
        panel.setClickable(true);                                // so that no touch falls through
        all = new TextView(this);
        all.setTextColor(Color.WHITE);
        all.setTextSize(12);
        all.setTypeface(Typeface.MONOSPACE);
        ScrollView scroll = new ScrollView(this);
        scroll.addView(all);
        panel.addView(scroll, new LinearLayout.LayoutParams(-1, 0, 1));
        LinearLayout row = new LinearLayout(this);
        Button copy = new Button(this), close = new Button(this);
        copy.setText("Copy");
        copy.setOnClickListener(v -> {
            ((ClipboardManager) getSystemService(Context.CLIPBOARD_SERVICE)).setPrimaryClip(ClipData.newPlainText("Kontinuum numbers", numbers()));
            copy.setText("Copied");
            clock.postDelayed(() -> copy.setText("Copy"), 1500);
        });
        close.setText("Back to the stone");
        close.setOnClickListener(v -> panel.setVisibility(View.GONE));
        row.addView(copy, new LinearLayout.LayoutParams(0, -2, 1));
        row.addView(close, new LinearLayout.LayoutParams(0, -2, 2));
        panel.addView(row);
        panel.setVisibility(View.GONE);
        root.addView(panel, new FrameLayout.LayoutParams(-1, -1, Gravity.CENTER));
    }

    @Override
    protected void onDestroy() {
        clock.removeCallbacksAndMessages(null);
        super.onDestroy();
    }
}
