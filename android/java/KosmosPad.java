// The controls of the endless stone: those of walk mode, and two fingers or + and - to zoom, and two tools. src/kosmos.goose does what they say.
package com.brainiac.kontinuum;

import android.app.Activity;
import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.Point;
import android.view.Gravity;
import android.view.View;
import android.widget.TextView;

import java.util.ArrayList;
import java.util.List;

class KosmosPad extends Pad {
    private static final int LOOK = 0, CARVE = 1, ADD = 2;
    private static final double SMALLEST = 0.015, LARGEST = 0.35;            // half of the brush, of the width of the picture
    private final Key in, out, carve, add;
    private final Slider slider;
    private final Ring ring;
    final TextView wide, file, hint, numbers;
    boolean zoomed;                                              // the person found out how
    private int tool = LOOK;
    private double brush = 0.09;
    private Finger waiting;                                      // it touched the stone with a tool a moment ago: does it draw, or does a second finger come?
    private boolean drawing;

    KosmosPad(Activity owner, Point screen, Runnable showNumbers) {
        super(owner, screen);
        in = new Key(owner, Key.PLUS);
        out = new Key(owner, Key.MINUS);
        carve = new Key(owner, Key.WORD);
        add = new Key(owner, Key.WORD);
        carve.word = "Carve";
        add.word = "Add";
        slider = new Slider(owner);
        ring = new Ring(owner);
        addView(in, at(Gravity.BOTTOM | Gravity.RIGHT, 46, 46, 64, 66));
        addView(out, at(Gravity.BOTTOM | Gravity.RIGHT, 46, 46, 64, 14));
        addView(carve, at(Gravity.BOTTOM | Gravity.RIGHT, 46, 46, 64, 130));
        addView(add, at(Gravity.BOTTOM | Gravity.RIGHT, 46, 46, 12, 130));
        addView(slider, at(Gravity.BOTTOM | Gravity.RIGHT, 98, 34, 12, 182));
        addView(ring, new LayoutParams(-1, -1));
        slider.setVisibility(View.INVISIBLE);
        ring.setVisibility(View.INVISIBLE);
        wide = middle(17, 38, 24);
        file = middle(12, 62, 36);
        hint = middle(15, 120, 80);
        numbers = button("", showNumbers);
        addView(numbers, top(Gravity.RIGHT));
    }

    private TextView middle(int size, float from, float high) {
        TextView t = label(size);
        t.setGravity(Gravity.CENTER_HORIZONTAL);
        LayoutParams p = at(Gravity.TOP | Gravity.CENTER_HORIZONTAL, 208, high, 0, 0);
        p.topMargin = Math.round(u * from);
        addView(t, p);
        return t;
    }

    void begin() { KosmosActivity.tool(tool, brush); }

    @Override
    View owner(float x, float y) {
        if (slider.getVisibility() == VISIBLE && x >= slider.getLeft() && y >= slider.getTop() && y < slider.getBottom()) return slider;
        for (Key k : new Key[] { in, out, carve, add }) if (k.under(x, y)) return k;
        return super.owner(x, y);
    }

    private List<Finger> free() {
        List<Finger> all = new ArrayList<>();
        for (Finger f : fingers.values()) if (f.owner == null) all.add(f);
        return all;
    }

    @Override
    void pressed(Finger f) {
        if (f.owner == carve || f.owner == add) {                // a second tap puts the tool away
            int now = f.owner == carve ? CARVE : ADD;
            tool = tool == now ? LOOK : now;
            carve.set(tool == CARVE);
            add.set(tool == ADD);
            slider.setVisibility(tool == LOOK ? INVISIBLE : VISIBLE);
            begin();
        } else if (f.owner == slider) slide(f);
        else if (f.owner == null) {
            List<Finger> all = free();
            if (all.size() > 1) {                                // two fingers zoom and look, they never draw
                stopDrawing();
                for (Finger g : all) g.spent = true;
            } else if (tool != LOOK) {
                waiting = f;
                postDelayed(start, 90);
            }
        }
    }

    private final Runnable start = () -> { if (waiting != null) draw(waiting); };

    private void draw(Finger f) {
        waiting = null;
        drawing = true;
        KosmosActivity.draw(true, f.x / getWidth(), f.y / getHeight());
    }

    private void stopDrawing() {
        waiting = null;
        removeCallbacks(start);
        if (drawing) KosmosActivity.draw(false, 0, 0);
        drawing = false;
    }

    @Override
    void dragged(Finger f, float dx, float dy) {
        if (f.owner == slider) { slide(f); return; }
        if (f.owner != null) return;
        List<Finger> all = free();
        if (all.size() > 1) {
            Finger other = all.get(all.get(0) == f ? 1 : 0);
            double now = Math.hypot(f.x - other.x, f.y - other.y), before = Math.hypot(f.x - dx - other.x, f.y - dy - other.y);
            if (now > 20 * u && before > 20 * u) {
                KosmosActivity.pinch(Math.log(now / before) / Math.log(2), (f.x + other.x) / 2 / getWidth(), (f.y + other.y) / 2 / getHeight());
                if (Math.abs(now - before) > u) zoomed = true;
            }
            lookBy(dx / 2, dy / 2);
        } else if (tool == LOOK) super.dragged(f, dx, dy);
        else if (!f.spent && (drawing || f.moved)) draw(f);
    }

    @Override
    void released(Finger f) {
        if (f.owner == slider) ring.setVisibility(INVISIBLE);
        if (f.owner != null) return;
        if (waiting == f) draw(f);                               // a short tap makes one dent, or one lump
        if (drawing) stopDrawing();
    }

    @Override
    void letGo() {
        stopDrawing();
        ring.setVisibility(INVISIBLE);
        super.letGo();
    }

    @Override
    void tell() {
        super.tell();
        in.set(on(in) != null);
        out.set(on(out) != null);
        if (in.held || out.held) zoomed = true;
        KosmosActivity.held((in.held ? 1 : 0) - (out.held ? 1 : 0));
    }

    private void slide(Finger f) {
        float room = slider.getWidth() - 28 * u;
        double at = Math.max(0, Math.min(1, (f.x - slider.getLeft() - 14 * u) / room));
        brush = SMALLEST * Math.pow(LARGEST / SMALLEST, at);
        begin();
        slider.invalidate();
        ring.setVisibility(VISIBLE);
        ring.invalidate();
    }

    // How large the brush is, from small to large.
    private class Slider extends View {
        private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);

        Slider(Context context) { super(context); }

        @Override
        protected void onDraw(Canvas canvas) {
            float w = getWidth(), h = getHeight(), from = 14 * u, to = w - 14 * u;
            paint.setStyle(Paint.Style.FILL);
            paint.setColor(Color.argb(90, 0, 0, 0));
            canvas.drawRect(0, 0, w, h, paint);
            paint.setColor(Color.argb(110, 255, 255, 255));
            canvas.drawRect(from, h / 2 - u, to, h / 2 + u, paint);
            float at = (float) (Math.log(brush / SMALLEST) / Math.log(LARGEST / SMALLEST));
            paint.setColor(Color.argb(220, 255, 255, 255));
            canvas.drawCircle(from + (to - from) * at, h / 2, (4 + 7 * at) * u, paint);
        }
    }

    // While one chooses: this large it will be on the stone in the middle.
    private class Ring extends View {
        private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);

        Ring(Context context) { super(context); }

        @Override
        protected void onDraw(Canvas canvas) {
            paint.setStyle(Paint.Style.STROKE);
            paint.setStrokeWidth(1.5f * u);
            paint.setColor(Color.argb(200, 255, 255, 255));
            canvas.drawCircle(getWidth() / 2f, getHeight() / 2f, (float) brush * getWidth(), paint);
        }
    }
}
