// Stage 0: walk mode. Only the picture and the controls of Pad.java; src/walk.goose does the moving.
package com.brainiac.kontinuum;

import android.app.Activity;
import android.graphics.Point;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.view.SurfaceHolder;
import android.view.SurfaceView;
import android.view.WindowManager;
import android.widget.FrameLayout;

public class WalkActivity extends Activity implements SurfaceHolder.Callback {
    static { System.loadLibrary("kontinuum"); }

    private static native void want();

    private static final int FAILED = 3;
    private final Handler clock = new Handler(Looper.getMainLooper());
    private Pad controls;
    private boolean visible;

    @Override
    protected void onCreate(Bundle saved) {
        super.onCreate(saved);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        Phone.fastest(this, true);
        Point size = Phone.size(this);
        SurfaceView picture = new SurfaceView(this);
        picture.getHolder().setFixedSize(960, Phone.height(size));
        picture.getHolder().addCallback(this);
        FrameLayout root = new FrameLayout(this);
        root.addView(picture, new FrameLayout.LayoutParams(-1, -1));
        controls = new Pad(this, size);
        root.addView(controls, new FrameLayout.LayoutParams(-1, -1));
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
        want();
        CheckActivity.begin(holder.getSurface(), getApplicationInfo().nativeLibraryDir, getFilesDir().getPath());
        clock.post(tick);
    }

    @Override
    public void surfaceDestroyed(SurfaceHolder holder) {
        if (!visible) return;
        visible = false;
        clock.removeCallbacks(tick);
        controls.letGo();
        CheckActivity.stop();                                    // comes back when nothing draws any more
    }

    private final Runnable tick = new Runnable() {
        @Override
        public void run() {
            String said = CheckActivity.text(1);
            boolean failed = CheckActivity.state() == FAILED;
            String now = failed ? "Walk mode did not work. " + said : said.isEmpty() ? Phone.speed(Pad.speed()) : said;
            if (!now.contentEquals(controls.words.getText())) controls.words.setText(now);
            if (!failed) clock.postDelayed(this, 100);
        }
    };
}
