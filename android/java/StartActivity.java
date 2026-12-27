// Stage 1: the first screen. Your kosmoses, each a small file, and below them what is left of Stage 0: walk mode and the check of the phone.
package com.brainiac.kontinuum;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.graphics.drawable.RippleDrawable;
import android.content.res.ColorStateList;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import java.io.File;
import java.util.Arrays;
import java.util.Locale;

public class StartActivity extends Activity {
    private static final String END = ".kosmos";
    private LinearLayout page;

    @Override
    protected void onCreate(Bundle saved) {
        super.onCreate(saved);
        page = new LinearLayout(this);
        page.setOrientation(LinearLayout.VERTICAL);
        ScrollView scroll = new ScrollView(this);
        scroll.addView(page);
        scroll.setOnApplyWindowInsetsListener((v, insets) -> {
            page.setPadding(dp(20), insets.getSystemWindowInsetTop() + dp(24), dp(20), insets.getSystemWindowInsetBottom() + dp(24));
            return insets;
        });
        setContentView(scroll);
        look(this);
    }

    // Did the app end by itself last time? Then the report of that is kept until somebody has copied it.
    static void look(Context context) {
        String crash = CheckActivity.crashed(context);
        if (!crash.isEmpty()) KosmosActivity.notes(context).edit().putString(KosmosActivity.CRASH, crash).apply();
    }

    private final SharedPreferences.OnSharedPreferenceChangeListener played = (notes, key) -> { if (KosmosActivity.PLAYED.equals(key)) show(); };

    @Override
    protected void onResume() {
        super.onResume();
        KosmosActivity.notes(this).registerOnSharedPreferenceChangeListener(played);
        show();
    }

    @Override
    protected void onPause() {
        super.onPause();
        KosmosActivity.notes(this).unregisterOnSharedPreferenceChangeListener(played);
    }

    private File folder() {
        File folder = new File(getFilesDir(), "kosmoses");
        folder.mkdirs();
        return folder;
    }

    private void show() {
        page.removeAllViews();
        page.addView(words("Kontinuum", 30, true));
        String ended = KosmosActivity.notes(this).getString(KosmosActivity.CRASH, "");
        boolean crash = !ended.isEmpty();
        String report = crash ? ended : KosmosActivity.notes(this).getString(KosmosActivity.REPORT, "");
        if (crash) add(words("The app ended by itself last time. Your kosmoses are kept. Please copy the report and paste it in the chat.", 15, false), 8);
        add(button("New kosmos", true, v -> open(fresh())), 20);

        File[] files = folder().listFiles((dir, name) -> name.endsWith(END));
        if (files == null) files = new File[0];
        Arrays.sort(files, (a, b) -> Long.compare(b.lastModified(), a.lastModified()));        // the newest first
        for (File f : files) {
            String name = f.getName().substring(0, f.getName().length() - END.length());
            long bytes = f.length() + new File(f.getPath() + ".journal").length();
            LinearLayout row = new LinearLayout(this);
            TextView one = button(name + "\n" + String.format(Locale.ROOT, "%,d bytes", bytes), false, v -> open(f));
            one.setGravity(Gravity.CENTER_VERTICAL | Gravity.START);
            TextView away = button("Delete", false, v -> new AlertDialog.Builder(this).setTitle("Delete " + name + "?").setMessage("It cannot be brought back.")
                    .setNegativeButton("Keep it", null).setPositiveButton("Delete", (d, w) -> { delete(f); show(); }).show());
            away.setTextColor(0xFFC4CCDA);
            row.addView(one, new LinearLayout.LayoutParams(0, -1, 1));
            LinearLayout.LayoutParams p = new LinearLayout.LayoutParams(dp(84), -1);
            p.leftMargin = dp(8);
            row.addView(away, p);
            LinearLayout.LayoutParams r = new LinearLayout.LayoutParams(-1, dp(64));
            r.topMargin = dp(10);
            page.addView(row, r);
        }

        if (!report.isEmpty()) {
            TextView copy = button("Copy report", crash, null);
            copy.setOnClickListener(v -> {
                ((ClipboardManager) getSystemService(Context.CLIPBOARD_SERVICE)).setPrimaryClip(ClipData.newPlainText("Kontinuum report", report));
                KosmosActivity.notes(this).edit().remove(KosmosActivity.CRASH).apply();
                copy.setText("Copied. Now paste it in the chat");
            });
            add(copy, 36);
        }
        add(button("Walk around", false, v -> startActivity(new Intent(this, WalkActivity.class))), report.isEmpty() ? 36 : 10);
        add(button("Check this phone", false, v -> startActivity(new Intent(this, CheckActivity.class))), 10);
        add(words("One finger looks around. Two fingers on the stone: apart goes nearer, together goes farther away, without an end. Choose Add or Carve, and one finger works the stone.\n\n"
                + "Everything is saved by itself.", 14, false), 24);
    }

    private File fresh() {                                       // the first free name
        for (int i = 1; ; i++) {
            File f = new File(folder(), "Kosmos " + i + END);
            if (!f.exists()) return f;
        }
    }

    private void open(File f) { startActivity(new Intent(this, KosmosActivity.class).putExtra(KosmosActivity.FILE, f.getPath())); }

    private static void delete(File f) {
        for (String more : new String[] { "", ".journal", ".new", ".broken", ".journal.broken" }) new File(f.getPath() + more).delete();
    }

    private void add(View v, int above) {
        LinearLayout.LayoutParams p = new LinearLayout.LayoutParams(-1, v.isClickable() ? dp(56) : -2);
        p.topMargin = dp(above);
        page.addView(v, p);
    }

    private TextView words(String text, int size, boolean strong) {
        TextView t = new TextView(this);
        t.setText(text);
        t.setTextSize(size);
        t.setTextColor(strong ? Color.WHITE : 0xFFC4CCDA);
        if (strong) t.setTypeface(Typeface.DEFAULT_BOLD);
        return t;
    }

    private TextView button(String text, boolean strong, View.OnClickListener then) {
        TextView t = words(text, 17, true);
        t.setTypeface(Typeface.DEFAULT);
        t.setGravity(Gravity.CENTER);
        t.setPadding(dp(16), 0, dp(16), 0);
        GradientDrawable back = new GradientDrawable();
        back.setColor(strong ? 0xFF3F6B36 : 0xFF1A2130);
        back.setCornerRadius(dp(8));
        t.setBackground(new RippleDrawable(ColorStateList.valueOf(0x40FFFFFF), back, null));
        t.setClickable(true);
        t.setFocusable(true);
        if (then != null) t.setOnClickListener(then);
        return t;
    }

    private int dp(int n) { return Math.round(n * getResources().getDisplayMetrics().density); }
}
