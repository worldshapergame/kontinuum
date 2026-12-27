// Stage 1: the endless stone. The stick, the arrows and looking around are those of walk mode (WalkActivity). New: two fingers zoom and go around, one finger carves or adds stone, and the
// words at the top say how large everything is, how large the file is, and how many pictures a second there are. src/play.goose does the work.
package com.brainiac.kontinuum;

import android.app.AlertDialog;
import android.content.Context;
import android.graphics.Color;
import android.graphics.Typeface;
import android.os.Build;
import android.os.PowerManager;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.View;
import android.widget.FrameLayout;
import android.widget.TextView;

import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Map;

public class KosmosActivity extends WalkActivity {
    private static native void want();
    private static native void pad(double right, double ahead, boolean up, boolean down);
    private static native void turn(double right, double up);
    private static native double speed();
    private static native void pinch(int what, double x, double y, double ratio, double dx, double dy);
    private static native void touch(int what, double x, double y, double size, boolean carve);
    private static native void wish(int what);
    private static native void told(double[] to);

    private static final int LOOK = 0, CARVE = 1, ADD = 2;
    private static final double[] SIZES = { 0.03, 0.07, 0.16 };      // of the brush, as a part of the width of the picture
    private static final String[] SIZE_WORDS = { "small", "medium", "large" };
    private int mode = LOOK, size = 1;
    private TextView words;
    private final TextView[] modes = new TextView[3];
    private TextView sizes;
    private final double[] numbers = new double[16], phone = { -1, -1, -1, -1, -1, -1, -1, -1 };
    private long warmthAt;

    @Override
    void begin() { want(); }
    @Override
    void pushed(double right, double ahead, boolean up, boolean down) { pad(right, ahead, up, down); }
    @Override
    void turned(double right, double up) { turn(right, up); }
    @Override
    String name() { return "The kosmos"; }
    @Override
    String fast() {
        double v = speed();
        return v > 0 && v < 0.05 ? lengthWords(v) + "/s" : speedWords(v);
    }

    // ── What stands on the screen ───────────────────────────────────────────────────────

    @Override
    void more(Pad pad) {
        String[] names = { "Look", "Carve", "Add" };
        for (int i = 0; i < 3; i++) {
            int me = i;
            modes[i] = button(pad, names[i], Gravity.BOTTOM | Gravity.RIGHT, 12, 222 - 40 * i, 64, 36, v -> { mode = me; colours(); });
        }
        sizes = button(pad, "", Gravity.BOTTOM | Gravity.RIGHT, 12, 268, 64, 36, v -> { size = (size + 1) % 3; if (mode == LOOK) mode = CARVE; colours(); });
        button(pad, "Home", Gravity.TOP | Gravity.LEFT, 12, 76, 60, 30, v -> wish(0));
        button(pad, "New", Gravity.TOP | Gravity.LEFT, 12, 112, 60, 30, v -> new AlertDialog.Builder(this).setTitle("Begin a new kosmos?")
                .setMessage("The stone will be untouched again. The old kosmos is put away on the phone until you begin a new one once more.")
                .setPositiveButton("New kosmos", (d, w) -> wish(1)).setNegativeButton("Keep this one", null).show());
        words = new TextView(this);
        words.setTextColor(Color.WHITE);
        words.setTextSize(14);
        words.setGravity(Gravity.RIGHT);
        words.setShadowLayer(5, 0, 0, Color.BLACK);
        FrameLayout.LayoutParams where = pad.at(Gravity.TOP | Gravity.RIGHT, 270, 90, 12, 0);
        where.topMargin = Math.round(pad.u * 40);
        pad.addView(words, where);
        colours();
    }

    private TextView button(Pad pad, String text, int side, float fromSide, float fromEnd, float w, float h, View.OnClickListener then) {
        TextView b = new TextView(this);
        b.setText(text);
        b.setTextColor(Color.WHITE);
        b.setTextSize(15);
        b.setGravity(Gravity.CENTER);
        b.setBackgroundColor(0x5A000000);
        b.setOnClickListener(then);
        FrameLayout.LayoutParams where = pad.at(side, w, h, 0, 0);
        if ((side & Gravity.BOTTOM) == Gravity.BOTTOM) { where.rightMargin = Math.round(pad.u * fromSide); where.bottomMargin = Math.round(pad.u * fromEnd); }
        else { where.leftMargin = Math.round(pad.u * fromSide); where.topMargin = Math.round(pad.u * fromEnd); }
        pad.addView(b, where);
        return b;
    }

    private void colours() {
        for (int i = 0; i < 3; i++) {
            modes[i].setBackgroundColor(i == mode ? 0xC03A6FB0 : 0x5A000000);
            modes[i].setTypeface(i == mode ? Typeface.DEFAULT_BOLD : Typeface.DEFAULT);
        }
        sizes.setText(SIZE_WORDS[size]);
        sizes.setAlpha(mode == LOOK ? 0.6f : 1);
    }

    @Override
    void look() {
        long now = System.nanoTime();
        if (now - warmthAt > 2000000000L) {                      // Android answers this one only once a second
            warmthAt = now;
            if (Build.VERSION.SDK_INT >= 30) {
                float warmth = ((PowerManager) getSystemService(Context.POWER_SERVICE)).getThermalHeadroom(0);
                if (!Float.isNaN(warmth)) phone[1] = warmth;
            }
            CheckActivity.numbers(phone);
        }
        told(numbers);
        if (numbers[8] <= 0) return;
        double wide = numbers[1] * numbers[12];
        String like = like(wide);
        String text = "This picture is " + lengthWords(wide) + " wide" + (like.isEmpty() ? "" : "\n" + like)
                + "\n" + Math.round(numbers[4]) + (numbers[4] == 1 ? " stroke" : " strokes") + ", the file has " + bytes(numbers[5]) + (numbers[11] > 0 ? "" : ", NOT SAVED")
                + String.format(Locale.ROOT, "\n%.1f pictures a second, %.1f %% in time, %s", numbers[6], numbers[7], time(numbers[8]));
        if (!text.contentEquals(words.getText())) words.setText(text);
    }

    private static String time(double s) { return s < 60 ? Math.round(s) + " s" : (int) (s / 60) + " min"; }
    private static String bytes(double n) { return n < 1000 ? Math.round(n) + " bytes" : String.format(Locale.ROOT, n < 1e6 ? "%.1f KB" : "%.1f MB", n < 1e6 ? n / 1000 : n / 1e6); }

    static String lengthWords(double m) {
        double year = 9.4607e15;                                 // metres of a light year
        Object[][] units = { { 1e9 * year, "billion light years" }, { 1e6 * year, "million light years" }, { 1000 * year, "thousand light years" }, { year, "light years" }, { 1e9, "million km" }, { 1000.0, "km" },
                { 1.0, "m" }, { 0.01, "cm" }, { 0.001, "mm" }, { 1e-6, "µm" }, { 1e-9, "nm" }, { 1e-12, "pm" } };
        for (Object[] u : units) {
            double v = m / (Double) u[0];
            if (v >= 1) return String.format(Locale.ROOT, v < 10 ? "%.1f " : "%,.0f ", v) + u[1];
        }
        if (!(m > 0)) return "0 m";
        int tens = (int) Math.floor(Math.log10(m));
        StringBuilder power = new StringBuilder("⁻");
        for (char c : Integer.toString(-tens).toCharArray()) power.append("⁰¹²³⁴⁵⁶⁷⁸⁹".charAt(c - '0'));
        return String.format(Locale.ROOT, "%.1f × 10", m / Math.pow(10, tens)) + power + " m";
    }

    // So large are things that people know.
    private static final Object[][] KNOWN = { { 8.8e26, "all that telescopes can see" }, { 1e21, "our galaxy" }, { 4e16, "from star to star" }, { 3e11, "the Earth's way around the sun" }, { 1.4e9, "the sun" },
            { 1.27e7, "the Earth" }, { 1.7e6, "a small moon" }, { 1e4, "a city" }, { 100.0, "a football field" }, { 0.18, "a hand" }, { 1e-3, "a grain of sand" }, { 7e-5, "a hair" }, { 1.5e-6, "a bacterium" },
            { 1e-7, "a virus" }, { 2.4e-9, "the thread of life, DNA" }, { 2e-10, "an atom" }, { 1.7e-15, "the core of an atom" }, { 1.6e-35, "the smallest length that physics knows" } };
    private static String like(double m) {
        for (Object[] k : KNOWN) if (m > (Double) k[0] / 2.5 && m < (Double) k[0] * 2.5) return "about as " + k[1];
        return "";
    }

    // ── The fingers ─────────────────────────────────────────────────────────────────────

    private boolean pinching, drawing;
    private double middleX, middleY, apart;

    @Override
    boolean world(MotionEvent e, Map<Integer, Finger> fingers) {
        List<Finger> free = new ArrayList<>();
        for (Finger f : fingers.values()) if (f.owner == null && !f.over) free.add(f);
        double w = Math.max(1, controls.getWidth()), h = Math.max(1, controls.getHeight());
        if (drawing && free.size() > 1) for (Finger f : free) if (f != pen) f.over = true;      // the hand touches the glass while it draws
        if (drawing && !free.contains(pen)) { drawing = false; touch(2, 0, 0, 0, false); }
        if (!drawing && free.size() >= 2) {
            Finger a = free.get(0), b = free.get(1);
            double x = (a.x + b.x) / 2 / w, y = (a.y + b.y) / 2 / h, far = Math.max(20 * controls.u, Math.hypot(a.x - b.x, a.y - b.y));
            if (!pinching) pinch(0, x, y, 1, 0, 0); else pinch(1, x, y, apart / far, x - middleX, y - middleY);
            pinching = true;
            middleX = x; middleY = y; apart = far;
            return true;
        }
        if (pinching) {                                          // the finger that stays does nothing more until it leaves, too
            pinching = false;
            pinch(2, 0, 0, 1, 0, 0);
            for (Finger f : free) f.over = true;
            return true;
        }
        int action = e == null ? MotionEvent.ACTION_CANCEL : e.getActionMasked();
        if (mode == LOOK || e == null) { waits = null; return anyOver(fingers); }
        // The brush. It begins when the finger has moved a little: until then it could be the first of two.
        if (action == MotionEvent.ACTION_DOWN || action == MotionEvent.ACTION_POINTER_DOWN) waits = free.isEmpty() ? null : free.get(0);
        if (!drawing && waits != null && free.contains(waits) && waits.moved) {
            pen = waits;
            waits = null;                                        // else it would leave a dab where it goes up, too
            drawing = true;
            touch(0, pen.fromX / w, pen.fromY / h, SIZES[size], mode == CARVE);
        }
        if (drawing && action == MotionEvent.ACTION_MOVE) {
            for (Map.Entry<Integer, Finger> f : fingers.entrySet()) {
                if (f.getValue() != pen) continue;
                int i = e.findPointerIndex(f.getKey());
                for (int k = 0; k < e.getHistorySize(); k++) touch(1, e.getHistoricalX(i, k) / w, e.getHistoricalY(i, k) / h, SIZES[size], mode == CARVE);
                touch(1, e.getX(i) / w, e.getY(i) / h, SIZES[size], mode == CARVE);
            }
        } else if (!drawing && waits != null && !fingers.containsValue(waits) && (action == MotionEvent.ACTION_UP || action == MotionEvent.ACTION_POINTER_UP)) {      // only touched: one dab
            touch(0, waits.x / w, waits.y / h, SIZES[size], mode == CARVE);
            touch(2, 0, 0, 0, false);
            waits = null;
        }
        return true;
    }
    private Finger pen, waits;                                   // the finger that draws, and the one that may begin to
    private static boolean anyOver(Map<Integer, Finger> fingers) { for (Finger f : fingers.values()) if (f.over) return true; return false; }
}
