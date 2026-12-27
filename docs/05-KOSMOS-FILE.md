# The kosmos file

You create a **kosmos**, never a "world". It is one small file.

## The idea

The file does not store what the world looks like. It stores **what your hands did**, and the rules make the world again from that.

## What is inside

| Part | Size |
| --- | --- |
| Start number, rules and their versions, mods | under 1 KB |
| A stroke of your brush | about 19 bytes |
| A copy, or a million copies in rows | about 20 bytes |
| A crack, burn or melt | 10 to 30 bytes |
| A piece that fell and came to rest | about 5.5 bytes |
| A huge heap of rubble | one coarse shape and a start number |

A new kosmos is **under 1 KB**.

## What Stage 1 writes

Built in 0.2.0. All numbers are from the test here, with fingers made by a program.

| What | Bytes |
| --- | --- |
| An untouched kosmos | 50 |
| One straight piece of a stroke | about 5 |
| A whole stroke of a finger, long and curved | 100 to 160 |
| 60 long strokes at six sizes, from 10^-40 metres to 1,000 km | 8,056 |

- In the file: where your eye is, how it looks, and the pieces of all strokes in their order. No picture, no tree, no land.
- A finger gives a new place in each picture. They become few straight pieces: a piece goes on as long as all places lie within a tenth of the thickness.
- Every place is counted in eighths of the thickness, from the end of the last piece. So a stroke in a grain of dust takes as few bytes as one across the moon.
- **What you see is always made from these bytes**, also at the moment when you draw. So what you see and what is saved cannot differ. The test opens the file again and compares every bit.
- It is saved 0.3 seconds after a stroke and every 5 seconds while you move. Writing happens beside the game and never holds a picture up.
- The new file is written completely, then it takes the place of the old one. If a file is broken, it is put aside and not deleted, and a new kosmos begins.

Not built yet: the journal, finding what repeats, folding, forgetting what is gone, and several kosmoses side by side. There is one kosmos in Stage 1.

## Does it fit? I measured it

I made artificial strokes, like a trembling hand, and packed them (`evidence/strokes.py`):

| Building | Strokes a day | File grows by |
| --- | --- | --- |
| 4 busy hours a day | 4,800 | about 88 KB a day |
| 10 extreme hours a day | 18,000 | about 330 KB a day |

- **Under 1 MB:** yes, for about 11 busy days of building.
- **10 MB:** about 4 months of busy days, or 1 month of extreme days. After that, the file keeps growing.

Real hands may do better than my artificial ones. Stage 1 measures yours.

## At 10 MB it keeps growing

You decided: **keep growing**. 10 MB is a goal and not a wall.

- Nothing is rounded off, removed or refused because the file is large.
- The game does not ask and does not warn you to stop.
- A kosmos of 30 MB is exactly as detailed as one of 30 KB.

## How we keep it small anyway

1. **Smooth curves.** A stroke is kept as a few curve points, exact to 1/8 of the brush size. Finer trembling is dropped. The numbers above already include this.
2. **Forget what is gone.** A stroke that was completely carved away later is removed.
3. **Find what repeats.** Equal parts are stored once, also when they are turned or mirrored.
4. **Fold.** Where hundreds of strokes made one shape, the finished shape can be smaller than its strokes. Then we keep the shape.
5. **Rubble is kept simply.** What you **built** is kept. For a huge heap of things that only **fell**, the heap is kept, but not the exact place of every crumb inside it.

The rules in 1 and 5 are the same on the first day and at 100 MB. They never get stricter because a file is large.

Steps 2 to 5 run when the game is idle. How much they save depends on how you build. I will not promise a number before we measure it.

## The hard truth

No method can keep endless, all-different detail in 10 MB. That is a law of mathematics. So somebody who builds for ten hours every day for years gets a larger file. At the measured 330 KB a day, one such year is about 120 MB. We work on making it smaller, but never by losing what you made.

## Safety

- A new file is written completely before the old one is replaced. A crash or an empty battery cannot destroy a kosmos.
- Every change is added at once in a small journal, so at most the last moment is lost.
- Old rule versions stay in the game. So an old kosmos looks the same after an update.
