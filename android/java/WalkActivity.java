// Stage 0: walk mode. The controls are those of Trivox (src/game/game.cpp there, drawHUD and handleWorldPointers): the same places, sizes, colours and drag.
// The stick at the lower left moves, dragging anywhere else looks around, the two arrows go up and down (Pad.java). src/walk.goose does the moving.
package com.brainiac.kontinuum;

import android.app.Activity;
import android.graphics.Point;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.view.Display;
import android.view.SurfaceHolder;
import android.view.SurfaceView;
import android.view.View;
import android.view.WindowManager;
import android.widget.FrameLayout;
import android.widget.TextView;

import java.util.List;
import java.util.Locale;

public class WalkActivity extends Activity implements SurfaceHolder.Callback {
    static { System.loadLibrary("kontinuum"); }

    private static native void want();
    private static native void pad(double right, double ahead, boolean up, boolean down);
    private static native void turn(double right, double up);
    private static native double speed();

    private static final int FAILED = 3;
    private final Handler clock = new Handler(Looper.getMainLooper());
    private Pad controls;
    private TextView words;
    private boolean visible;
    private int run;                                              // what CheckActivity.begin() gave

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
        root.addView(picture, new FrameLayout.LayoutParams(-1, -1));
        controls = new Pad(this, Math.max(1f, Math.min(size.x, size.y) / 360f)) {
            @Override
            void pushed(double right, double ahead, boolean up, boolean down) { pad(right, ahead, up, down); }

            @Override
            void world(List<Finger> free) { for (Finger f : free) if (f.moved) turn(f.dx * looks(), -f.dy * looks()); }
        };
        words = controls.words;
        controls.addView(controls.button("Back", v -> finish()), controls.corner(12, 40, 60, 30));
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
        CheckActivity.stop(run);                                    // comes back when nothing draws any more
    }

    private final Runnable tick = new Runnable() {
        @Override
        public void run() {
            String said = CheckActivity.text(1);
            boolean failed = CheckActivity.state() == FAILED;
            String now = failed ? "Walk mode did not work. " + said : said.isEmpty() ? speedWords(speed()) : said;
            if (!now.contentEquals(words.getText())) words.setText(now);
            if (!failed) clock.postDelayed(this, 100);
        }
    };

    static String speedWords(double v) {
        if (v < 0.05) return "0 m/s";
        if (v < 10) return String.format(Locale.ROOT, "%.1f m/s", v);
        if (v < 1000) return String.format(Locale.ROOT, "%.0f m/s", v);
        if (v < 1e6) return String.format(Locale.ROOT, "%.1f km/s", v / 1000);
        if (v < 299792458.0 / 10) return String.format(Locale.ROOT, "%,.0f km/s", v / 1000);
        double light = v / 299792458.0;                          // times the speed of light
        if (light < 1e6) return String.format(Locale.ROOT, light < 10 ? "%.1f x light" : "%,.0f x light", light);
        int tens = (int) Math.floor(Math.log10(light));
        return String.format(Locale.ROOT, "%.1f x 10^%d x light", light / Math.pow(10, tens), tens);
    }

    @SuppressWarnings("deprecation")
    private Display display() { return getWindowManager().getDefaultDisplay(); }

    @SuppressWarnings("deprecation")
    private void hideBars() {
        getWindow().getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY | View.SYSTEM_UI_FLAG_FULLSCREEN | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                | View.SYSTEM_UI_FLAG_LAYOUT_STABLE | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION);
    }
}
