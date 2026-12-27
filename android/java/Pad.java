// The controls of walk mode. They are those of Trivox (src/game/game.cpp there, drawHUD and handleWorldPointers): the same places, sizes, colours and drag.
// The stick at the lower left moves, dragging anywhere else looks around, the two arrows go up and down. KosmosPad adds what the endless stone needs.
// Lengths are in the units of Trivox: a 360th of the shorter side of the screen. Only the small parts are drawn anew, so the chip stays free for the stone.
package com.brainiac.kontinuum;

import android.app.Activity;
import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.Path;
import android.graphics.Point;
import android.graphics.Rect;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.View;
import android.widget.FrameLayout;
import android.widget.TextView;

import java.util.Collections;
import java.util.HashMap;
import java.util.Map;

class Pad extends FrameLayout {
    static native void clear();
    private static native void pad(double right, double ahead, boolean up, boolean down);
    static native void turn(double right, double up);
    static native double speed();

    final float u;
    final TextView words;                                        // over the stick
    final Map<Integer, Finger> fingers = new HashMap<>();
    private final Stick stick;
    private final Key up, down;

    Pad(Activity owner, Point screen) {
        super(owner);
        u = Math.max(1f, Math.min(screen.x, screen.y) / 360f);
        stick = new Stick(owner);
        up = new Key(owner, Key.UP);
        down = new Key(owner, Key.DOWN);
        addView(stick, at(Gravity.BOTTOM | Gravity.LEFT, 124, 124, 0, 0));                      // its middle is 62 from the left and from below
        addView(up, at(Gravity.BOTTOM | Gravity.RIGHT, 46, 46, 12, 66));
        addView(down, at(Gravity.BOTTOM | Gravity.RIGHT, 46, 46, 12, 14));
        words = label(15);
        addView(words, at(Gravity.BOTTOM | Gravity.LEFT, 230, 24, 0, 126));
        words.setPadding(Math.round(u * 24), 0, 0, 0);
        addView(button("Back", owner::finish), top(Gravity.LEFT));
    }

    TextView label(int size) {                                   // white words that can be read over every stone
        TextView t = new TextView(getContext());
        t.setTextColor(Color.WHITE);
        t.setTextSize(size);
        t.setShadowLayer(4, 0, 0, Color.BLACK);
        return t;
    }

    TextView button(String text, Runnable then) {
        TextView t = new TextView(getContext());
        t.setText(text);
        t.setTextColor(Color.WHITE);
        t.setTextSize(15);
        t.setGravity(Gravity.CENTER);
        t.setBackgroundColor(0x5A000000);
        t.setOnClickListener(v -> then.run());
        return t;
    }

    LayoutParams top(int side) {
        LayoutParams p = at(Gravity.TOP | side, 60, 30, 0, 0);
        p.leftMargin = p.rightMargin = Math.round(u * 12);
        p.topMargin = Math.round(u * 40);
        return p;
    }

    LayoutParams at(int side, float w, float h, float fromRight, float fromBelow) {
        LayoutParams p = new LayoutParams(Math.round(u * w), Math.round(u * h), side);
        p.rightMargin = Math.round(u * fromRight);
        p.bottomMargin = Math.round(u * fromBelow);
        return p;
    }

    @Override
    protected void onLayout(boolean changed, int l, int t, int r, int b) {
        super.onLayout(changed, l, t, r, b);                     // a push of the stick to the left must not go back
        setSystemGestureExclusionRects(Collections.singletonList(new Rect(0, getHeight() - Math.round(u * 140), Math.round(u * 150), getHeight())));
    }

    void letGo() {
        fingers.clear();
        tell();
    }

    @Override
    public boolean onTouchEvent(MotionEvent e) {
        int index = e.getActionIndex(), id = e.getPointerId(index);
        switch (e.getActionMasked()) {
            case MotionEvent.ACTION_DOWN:
                fingers.clear();
                // and as every other finger
            case MotionEvent.ACTION_POINTER_DOWN:
                Finger one = new Finger(e.getX(index), e.getY(index), owner(e.getX(index), e.getY(index)));
                fingers.put(id, one);
                pressed(one);
                break;
            case MotionEvent.ACTION_MOVE:
                for (int i = 0; i < e.getPointerCount(); i++) {
                    Finger f = fingers.get(e.getPointerId(i));
                    if (f == null) continue;
                    float dx = e.getX(i) - f.x, dy = e.getY(i) - f.y;
                    f.x += dx;
                    f.y += dy;
                    if (Math.hypot(f.x - f.fromX, f.y - f.fromY) > 5 * u) f.moved = true;
                    if (dx != 0 || dy != 0) dragged(f, dx, dy);
                }
                break;
            case MotionEvent.ACTION_POINTER_UP:
                Finger gone = fingers.remove(id);
                if (gone != null) released(gone);
                break;
            case MotionEvent.ACTION_UP:
                Finger last = fingers.remove(id);
                fingers.clear();
                if (last != null) released(last);
                break;
            case MotionEvent.ACTION_CANCEL:
                letGo();
                break;
        }
        tell();
        return true;
    }

    void pressed(Finger f) {}

    void dragged(Finger f, float dx, float dy) { if (f.owner == null && f.moved) lookBy(dx, dy); }

    void released(Finger f) {}

    void lookBy(float dx, float dy) {
        double sens = 0.0042 * 360 / Math.max(1, Math.min(getWidth(), getHeight())) * 2.2;
        turn(dx * sens, -dy * sens);
    }

    View owner(float x, float y) {                               // what a finger took hold of. null: the world, it looks around
        if (x < 150 * u && y > getHeight() - 140 * u) return stick;
        for (Key a : new Key[] { up, down }) if (a.under(x, y)) return a;
        return null;
    }

    Finger on(View v) {
        for (Finger f : fingers.values()) if (f.owner == v) return f;
        return null;
    }

    void tell() {
        Finger f = on(stick);
        float x = 0, y = 0;
        if (f != null) {
            x = (f.x - 62 * u) / (38 * u);
            y = (getHeight() - 62 * u - f.y) / (38 * u);
        }
        stick.set(x, y, f != null);
        up.set(on(up) != null);
        down.set(on(down) != null);
        pad(x, y, up.held, down.held);
    }

    class Stick extends View {
        private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
        private float x, y;
        private boolean held;

        Stick(Context context) { super(context); }

        void set(float toRight, float ahead, boolean now) {
            float far = Math.max(1, (float) Math.hypot(toRight, ahead));                 // the knob stops at the ring
            toRight /= far;
            ahead /= far;
            if (toRight == x && ahead == y && now == held) return;
            x = toRight;
            y = ahead;
            held = now;
            invalidate();
        }

        @Override
        protected void onDraw(Canvas canvas) {
            float middle = 62 * u, ring = 38 * u;
            paint.setStyle(Paint.Style.FILL);
            paint.setColor(Color.argb(70, 0, 0, 0));
            canvas.drawCircle(middle, middle, ring, paint);
            paint.setStyle(Paint.Style.STROKE);
            paint.setStrokeWidth(u);
            paint.setColor(Color.argb(90, 255, 255, 255));
            canvas.drawCircle(middle, middle, ring, paint);
            paint.setStyle(Paint.Style.FILL);
            paint.setColor(Color.argb(held ? 150 : 100, 255, 255, 255));
            canvas.drawCircle(middle + x * ring, middle - y * ring, ring * 0.42f, paint);
        }
    }

    // A square to hold down: an arrow, plus, minus, or a word.
    class Key extends View {
        static final int UP = 0, DOWN = 1, PLUS = 2, MINUS = 3, WORD = 4;
        private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
        private final int kind;
        String word = "";
        boolean held;

        Key(Context context, int kind) {
            super(context);
            this.kind = kind;
        }

        boolean under(float x, float y) { return x >= getLeft() && x < getRight() && y >= getTop() && y < getBottom(); }

        void set(boolean now) {
            if (now == held) return;
            held = now;
            invalidate();
        }

        @Override
        protected void onDraw(Canvas canvas) {
            float w = getWidth(), line = Math.max(1, u * 0.6f), m = w * 0.25f;
            paint.setStyle(Paint.Style.FILL);
            paint.setColor(Color.argb(90, 0, 0, 0));
            canvas.drawRect(0, 0, w, w, paint);
            if (kind == UP || kind == WORD && held) {            // Trivox shows with this green that one is flying. Here it also marks the tool in the hand
                paint.setColor(Color.argb(kind == UP ? 90 : 170, 98, 168, 84));
                canvas.drawRect(2 * u, 2 * u, w - 2 * u, w - 2 * u, paint);
            }
            paint.setStyle(Paint.Style.STROKE);
            paint.setStrokeWidth(line);
            paint.setColor(Color.argb(held ? 200 : 90, 255, 255, 255));
            canvas.drawRect(line / 2, line / 2, w - line / 2, w - line / 2, paint);
            paint.setStyle(Paint.Style.FILL);
            paint.setColor(Color.argb(held ? 240 : 170, 255, 255, 255));
            if (kind == WORD) {
                paint.setTextSize(13 * u);
                paint.setTextAlign(Paint.Align.CENTER);
                canvas.drawText(word, w / 2, w / 2 + 4.5f * u, paint);
                return;
            }
            if (kind == PLUS || kind == MINUS) {
                float half = 1.6f * u;
                canvas.drawRect(m, w / 2 - half, w - m, w / 2 + half, paint);
                if (kind == PLUS) {
                    canvas.drawRect(w / 2 - half, m, w / 2 + half, w / 2 - half, paint);
                    canvas.drawRect(w / 2 - half, w / 2 + half, w / 2 + half, w - m, paint);
                }
                return;
            }
            Path p = new Path();
            p.moveTo(w / 2, kind == UP ? m : w - m);
            p.lineTo(m, kind == UP ? w - m : m);
            p.lineTo(w - m, kind == UP ? w - m : m);
            p.close();
            canvas.drawPath(p, paint);
        }
    }

    static class Finger {
        final float fromX, fromY;
        final View owner;
        float x, y;
        boolean moved;
        boolean spent;                                           // it zoomed with another finger. When that one is gone, it must not draw

        Finger(float x, float y, View owner) {
            this.x = fromX = x;
            this.y = fromY = y;
            this.owner = owner;
        }
    }
}
