// The controls that walk mode and kosmos mode share. They are those of Trivox (src/game/game.cpp there, drawHUD and handleWorldPointers): the same places, sizes, colours and drag.
package com.brainiac.kontinuum;

import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.Path;
import android.graphics.Rect;
import android.os.SystemClock;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.View;
import android.widget.FrameLayout;
import android.widget.TextView;

import java.util.ArrayList;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

// Lengths are in the units of Trivox: a 360th of the shorter side of the screen. Only the small parts are drawn anew, so the chip stays free for the stone.
abstract class Pad extends FrameLayout {
    final float u;
    final TextView words;
    private final Stick stick;
    private final Arrow up, down;
    private final Map<Integer, Finger> fingers = new LinkedHashMap<>();

    Pad(Context context, float unit) {
        super(context);
        u = unit;
        stick = new Stick(context);
        up = new Arrow(context, true);
        down = new Arrow(context, false);
        addView(stick, at(Gravity.BOTTOM | Gravity.LEFT, 124, 124, 0, 0));                  // its middle is 62 from the left and from below
        addView(up, at(Gravity.BOTTOM | Gravity.RIGHT, 46, 46, 12, 66));
        addView(down, at(Gravity.BOTTOM | Gravity.RIGHT, 46, 46, 12, 14));
        words = new TextView(context);
        words.setTextColor(Color.WHITE);
        words.setTextSize(15);
        words.setShadowLayer(4, 0, 0, Color.BLACK);
        addView(words, at(Gravity.BOTTOM | Gravity.LEFT, 230, 24, 0, 126));
        words.setPadding(Math.round(u * 24), 0, 0, 0);
    }

    // What the controls say, for each change: the stick (1 is its ring) and the two arrows; and the fingers that hold none of them, oldest first, with how far they just went.
    abstract void pushed(double right, double ahead, boolean up, boolean down);
    abstract void world(List<Finger> free);
    double looks() { return 0.0042 * 360 / Math.max(1, Math.min(getWidth(), getHeight())) * 2.2; }         // radians for each pixel that a finger goes, as in Trivox

    TextView button(String what, OnClickListener then) {
        TextView b = new TextView(getContext());
        b.setText(what);
        b.setTextColor(Color.WHITE);
        b.setTextSize(15);
        b.setGravity(Gravity.CENTER);
        b.setBackgroundColor(0x5A000000);
        b.setOnClickListener(then);
        return b;
    }

    FrameLayout.LayoutParams corner(float left, float top, float w, float h) {
        FrameLayout.LayoutParams p = at(Gravity.TOP | Gravity.LEFT, w, h, 0, 0);
        p.leftMargin = Math.round(u * left);
        p.topMargin = Math.round(u * top);
        return p;
    }

    FrameLayout.LayoutParams at(int side, float w, float h, float fromRight, float fromBelow) {
        FrameLayout.LayoutParams p = new FrameLayout.LayoutParams(Math.round(u * w), Math.round(u * h), side);
        p.rightMargin = Math.round(u * fromRight);
        p.bottomMargin = Math.round(u * fromBelow);
        return p;
    }

    @Override
    protected void onLayout(boolean changed, int l, int t, int r, int b) {
        super.onLayout(changed, l, t, r, b);                 // a push of the stick to the left must not go back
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
                fingers.put(id, new Finger(e.getX(index), e.getY(index), owner(e.getX(index), e.getY(index))));
                break;
            case MotionEvent.ACTION_MOVE:
                for (int i = 0; i < e.getPointerCount(); i++) {
                    Finger f = fingers.get(e.getPointerId(i));
                    if (f == null) continue;
                    f.dx = e.getX(i) - f.x;
                    f.dy = e.getY(i) - f.y;
                    f.x += f.dx;
                    f.y += f.dy;
                    if (Math.hypot(f.x - f.fromX, f.y - f.fromY) > 5 * u) f.moved = true;
                }
                break;
            case MotionEvent.ACTION_POINTER_UP:
                fingers.remove(id);
                break;
            case MotionEvent.ACTION_UP:
            case MotionEvent.ACTION_CANCEL:
                fingers.clear();
                break;
        }
        tell();
        return true;
    }

    private View owner(float x, float y) {                   // what a finger took hold of. null: the world, it looks around
        if (x < 150 * u && y > getHeight() - 140 * u) return stick;
        for (Arrow a : new Arrow[] { up, down })
            if (x >= a.getLeft() && x < a.getRight() && y >= a.getTop() && y < a.getBottom()) return a;
        return null;
    }

    private Finger on(View v) {
        for (Finger f : fingers.values()) if (f.owner == v) return f;
        return null;
    }

    private void tell() {
        Finger f = on(stick);
        float x = 0, y = 0;
        if (f != null) {
            x = (f.x - 62 * u) / (38 * u);
            y = (getHeight() - 62 * u - f.y) / (38 * u);
        }
        stick.set(x, y, f != null);
        up.set(on(up) != null);
        down.set(on(down) != null);
        pushed(x, y, up.held, down.held);
        List<Finger> free = new ArrayList<>();
        for (Finger g : fingers.values()) if (g.owner == null) free.add(g);
        world(free);
        for (Finger g : free) g.dx = g.dy = 0;
    }

    private class Stick extends View {
        private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
        private float x, y;
        private boolean held;

        Stick(Context context) { super(context); }

        void set(float toRight, float ahead, boolean now) {
            float far = Math.max(1, (float) Math.hypot(toRight, ahead));             // the knob stops at the ring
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

    private class Arrow extends View {
        private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
        private final boolean pointsUp;
        private boolean held;

        Arrow(Context context, boolean pointsUp) {
            super(context);
            this.pointsUp = pointsUp;
        }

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
            if (pointsUp) {                                  // Trivox shows with this green that one is flying
                paint.setColor(Color.argb(90, 98, 168, 84));
                canvas.drawRect(2 * u, 2 * u, w - 2 * u, w - 2 * u, paint);
            }
            paint.setStyle(Paint.Style.STROKE);
            paint.setStrokeWidth(line);
            paint.setColor(Color.argb(held ? 200 : 90, 255, 255, 255));
            canvas.drawRect(line / 2, line / 2, w - line / 2, w - line / 2, paint);
            Path p = new Path();
            p.moveTo(w / 2, pointsUp ? m : w - m);
            p.lineTo(m, pointsUp ? w - m : m);
            p.lineTo(w - m, pointsUp ? w - m : m);
            p.close();
            paint.setStyle(Paint.Style.FILL);
            paint.setColor(Color.argb(held ? 240 : 170, 255, 255, 255));
            canvas.drawPath(p, paint);
        }
    }

    static class Finger {
        final float fromX, fromY;
        final View owner;
        float x, y, dx, dy;                                           // dx, dy: how far it went since the last time
        final long since = SystemClock.uptimeMillis();
        boolean moved;

        Finger(float x, float y, View owner) {
            this.x = fromX = x;
            this.y = fromY = y;
            this.owner = owner;
        }
    }
}
