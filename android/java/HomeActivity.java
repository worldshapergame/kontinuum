// The first page: your kosmoses, a new one, and below them what Stage 0 brought: walk mode and the check of the phone.
package com.brainiac.kontinuum;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Context;
import android.content.Intent;
import android.graphics.Color;
import android.graphics.Typeface;
import android.os.Bundle;
import android.text.format.DateUtils;
import android.view.Gravity;
import android.view.View;
import android.widget.Button;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import java.io.File;
import java.util.Arrays;

public class HomeActivity extends Activity {
    private static final String END = ".kosmos";                 // native/files.c keeps them in the same folder
    static HomeActivity open;                                    // while this page is in front. A kosmos closes after it is there again, and then its file is new
    private FrameLayout root;

    @Override
    protected void onCreate(Bundle saved) {
        super.onCreate(saved);
        root = new FrameLayout(this);
        root.setOnApplyWindowInsetsListener((v, insets) -> {
            root.setPadding(0, insets.getSystemWindowInsetTop(), 0, insets.getSystemWindowInsetBottom());
            return insets;
        });
        setContentView(root);
    }

    @Override
    protected void onResume() {
        super.onResume();
        open = this;
        show();
    }

    @Override
    protected void onPause() {
        open = null;
        super.onPause();
    }

    private File folder() { return new File(getFilesDir(), "kosmos"); }

    void show() {
        root.removeAllViews();
        LinearLayout page = new LinearLayout(this);
        page.setOrientation(LinearLayout.VERTICAL);
        page.setPadding(dp(20), dp(24), dp(20), dp(24));
        page.addView(words("Kontinuum", 28, true));
        TextView what = words("One bare planet with a sun. Zoom without an end, carve it, add to it. Everything is kept by itself.", 16, false);
        what.setPadding(0, dp(4), 0, dp(16));
        page.addView(what);

        File[] all = folder().listFiles((d, n) -> n.endsWith(END));
        if (all == null) all = new File[0];
        Arrays.sort(all, (a, b) -> Long.compare(b.lastModified(), a.lastModified()));
        for (File f : all) {
            String name = f.getName().substring(0, f.getName().length() - END.length());
            Button open = button(name + "\n" + KosmosActivity.bytes(f.length()) + ", " + when(f.lastModified()), () -> play(name));
            open.setOnLongClickListener(v -> { forget(f, name); return true; });
            page.addView(open, new LinearLayout.LayoutParams(-1, dp(64)));
        }
        page.addView(button("New kosmos", () -> play(free())), new LinearLayout.LayoutParams(-1, dp(60)));
        if (all.length > 0) page.addView(words("Hold a kosmos to delete it.", 13, false));

        String report = getSharedPreferences(KosmosActivity.LAST, MODE_PRIVATE).getString(KosmosActivity.REPORT, "");
        if (!report.isEmpty()) {
            TextView then = words("After you played, tap “Copy report” and paste it in the chat, with a few words about how it felt.", 14, false);
            then.setPadding(0, dp(24), 0, dp(4));
            page.addView(then);
            page.addView(button("Copy report", () -> ((ClipboardManager) getSystemService(Context.CLIPBOARD_SERVICE)).setPrimaryClip(ClipData.newPlainText("Kontinuum report", report))), new LinearLayout.LayoutParams(-1, dp(54)));
        }

        TextView old = words("Stage 0", 14, false);
        old.setPadding(0, dp(24), 0, dp(4));
        page.addView(old);
        LinearLayout row = new LinearLayout(this);
        row.addView(button("Walk around", () -> startActivity(new Intent(this, WalkActivity.class))), new LinearLayout.LayoutParams(0, dp(54), 1));
        row.addView(button("The check", () -> startActivity(new Intent(this, CheckActivity.class))), new LinearLayout.LayoutParams(0, dp(54), 1));
        page.addView(row);
        ScrollView scroll = new ScrollView(this);
        scroll.addView(page);
        root.addView(scroll, new FrameLayout.LayoutParams(-1, -1));
    }

    private static CharSequence when(long time) {
        long now = System.currentTimeMillis();
        return now - time < DateUtils.MINUTE_IN_MILLIS ? "just now" : DateUtils.getRelativeTimeSpanString(time, now, DateUtils.MINUTE_IN_MILLIS);
    }

    private String free() {                                      // the first name that nobody has
        for (int i = 1; ; i++) if (!new File(folder(), "Kosmos " + i + END).exists()) return "Kosmos " + i;
    }

    private void play(String name) { startActivity(new Intent(this, KosmosActivity.class).putExtra(KosmosActivity.NAME, name)); }

    private void forget(File f, String name) {
        new AlertDialog.Builder(this).setTitle("Delete " + name + "?").setMessage("What you made in it is gone then.")
            .setPositiveButton("Delete", (d, w) -> { if (f.delete()) show(); }).setNegativeButton("Keep it", null).show();
    }

    private int dp(int n) { return Math.round(n * getResources().getDisplayMetrics().density); }

    private TextView words(String what, int size, boolean strong) {
        TextView t = new TextView(this);
        t.setText(what);
        t.setTextSize(size);
        t.setTextColor(strong ? Color.WHITE : 0xFFC4CCDA);
        if (strong) t.setTypeface(Typeface.DEFAULT_BOLD);
        return t;
    }

    private Button button(String what, Runnable then) {
        Button b = new Button(this);
        b.setText(what);
        b.setAllCaps(false);
        b.setTextSize(17);
        b.setGravity(Gravity.CENTER);
        b.setOnClickListener((View v) -> then.run());
        return b;
    }
}
