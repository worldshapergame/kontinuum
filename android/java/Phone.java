// What only Java can find out about the phone, and what every screen of the app does in the same way.
package com.brainiac.kontinuum;

import android.app.Activity;
import android.content.Context;
import android.graphics.Point;
import android.os.BatteryManager;
import android.os.Build;
import android.os.PowerManager;
import android.view.Display;
import android.view.View;
import android.view.WindowManager;

import java.util.Locale;

final class Phone {
    private final Activity owner;
    final double[] values = { -1, -1, -1, -1, -1, -1, -1, -1 };          // the order is that of phone.goose (ASK_…)
    private long warmthAt;

    Phone(Activity owner) { this.owner = owner; }

    void look() {
        Display display = display(owner);
        values[0] = display.getRefreshRate();
        PowerManager power = (PowerManager) owner.getSystemService(Context.POWER_SERVICE);
        long now = System.nanoTime();
        if (now - warmthAt > 1500000000L) {                      // Android answers this one only once a second
            warmthAt = now;
            if (Build.VERSION.SDK_INT >= 30) {
                float warmth = power.getThermalHeadroom(0);
                if (!Float.isNaN(warmth)) values[1] = warmth;
            }
            values[2] = power.getCurrentThermalStatus();
            values[3] = ((BatteryManager) owner.getSystemService(Context.BATTERY_SERVICE)).getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY);
            values[4] = power.isPowerSaveMode() ? 1 : 0;
        }
        double best = 0;
        for (Display.Mode m : display.getSupportedModes()) best = Math.max(best, m.getRefreshRate());
        values[6] = best;
        CheckActivity.numbers(values);
    }

    @SuppressWarnings("deprecation")
    static Display display(Activity a) { return a.getWindowManager().getDefaultDisplay(); }

    static Point size(Activity a) {
        Point size = new Point();
        display(a).getRealSize(size);
        return size;
    }

    static int height(Point screen) { return Math.round(960f * screen.y / screen.x) & ~1; }       // of a picture that is 960 wide. The screen stretches the rest for free, as in the plan

    static void fastest(Activity a, boolean yes) {               // the fastest mode of the screen that has its present size
        WindowManager.LayoutParams how = a.getWindow().getAttributes();
        how.preferredDisplayModeId = 0;
        if (yes) {
            Display.Mode is = display(a).getMode(), best = is;
            for (Display.Mode m : display(a).getSupportedModes())
                if (m.getPhysicalWidth() == is.getPhysicalWidth() && m.getPhysicalHeight() == is.getPhysicalHeight() && m.getRefreshRate() > best.getRefreshRate()) best = m;
            how.preferredDisplayModeId = best.getModeId();
        }
        a.getWindow().setAttributes(how);
    }

    @SuppressWarnings("deprecation")
    static void hideBars(Activity a) {
        a.getWindow().getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY | View.SYSTEM_UI_FLAG_FULLSCREEN | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                | View.SYSTEM_UI_FLAG_LAYOUT_STABLE | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION);
    }

    // ── Words ───────────────────────────────────────────────────────────────────────────

    private static String with(String how, double v) { return String.format(Locale.ROOT, how, v); }

    static String speed(double v) {
        if (v < 0.05) return "0 m/s";
        if (v < 10) return with("%.1f m/s", v);
        if (v < 1000) return with("%.0f m/s", v);
        if (v < 1e6) return with("%.1f km/s", v / 1000);
        if (v < 299792458.0 / 10) return with("%,.0f km/s", v / 1000);
        double light = v / 299792458.0;                          // times the speed of light
        if (light < 1e6) return with(light < 10 ? "%.1f x light" : "%,.0f x light", light);
        return power(light) + " x light";
    }

    private static String power(double v) {
        int tens = (int) Math.floor(Math.log10(v));
        return String.format(Locale.ROOT, "%.1f x 10^%d", v / Math.pow(10, tens), tens);
    }

    private static String short3(double v) { return with(v < 10 ? "%.1f" : "%,.0f", v); }

    static String length(double metres) {
        if (metres < 1e-12) return power(Math.max(metres, 1e-300)) + " m";
        if (metres < 1e-6) return short3(metres * 1e9) + " nm";
        if (metres < 1e-3) return short3(metres * 1e6) + " µm";
        if (metres < 1e-2) return short3(metres * 1e3) + " mm";
        if (metres < 1) return short3(metres * 1e2) + " cm";
        if (metres < 1000) return short3(metres) + " m";
        if (metres < 1e9) return short3(metres / 1000) + " km";
        if (metres < 9.46e14) return short3(metres / 1e9) + " million km";
        double years = metres / 9.4607e15;                       // light years
        if (years < 10) return with("%.1f light years", years);
        if (years < 1e6) return with("%,.0f light years", years);
        if (years < 1e12) return short3(years / 1e6) + " million light years";
        return power(years) + " light years";
    }

    private static final double[] SIZES = { 1.7e-15, 1e-14, 1e-10, 1e-9, 1e-7, 1e-6, 8e-6, 8e-5, 1e-3, 1.2e-2, 0.1, 1, 3, 10, 30, 100, 1e3, 1e4, 1e5, 1e6, 1.9e6, 1.27e7, 1.4e8, 1.4e9, 1.5e11, 9e12, 9.5e15, 4e16, 1e18, 1e21, 2.4e22,
        1e24, 8.8e26 };
    private static final String[] NAMES = { "a proton", "the core of an atom", "an atom", "a molecule of sugar", "a virus", "a bacterium", "a blood cell", "a hair is thick", "a grain of sand", "a fingernail", "a hand", "a table", "a room", "a house",
        "a tennis court", "a football field", "a village", "a town", "a large city", "a large country", "this whole moon", "the Earth", "Jupiter", "the sun", "the way from the Earth to the sun", "all planets of the sun", "a light year", "the way to the next star",
        "a cloud of stars", "the Milky Way", "the way to the next galaxy", "a crowd of galaxies", "all that people can see" };

    static String like(double metres) {
        if (metres < 1.6e-35) return "smaller than the smallest length in physics";
        if (metres < 2e-16) return "smaller than anything ever measured";
        if (metres > 4e27) return "larger than all that people can see";
        int best = 0;
        for (int i = 1; i < SIZES.length; i++) if (Math.abs(Math.log(SIZES[i] / metres)) < Math.abs(Math.log(SIZES[best] / metres))) best = i;
        return "about as wide as " + NAMES[best];
    }

    static String bytes(double n) { return n < 0 ? "NOT SAVED" : n < 10000 ? with("%,.0f bytes", n) : with("%,.1f KB", n / 1000); }
}
