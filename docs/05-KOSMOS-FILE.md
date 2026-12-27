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

**Measured in Stage 1:** a new kosmos has 54 bytes. 100 strokes with a trembling hand have 1,446 bytes, so 14 for each. With 42 more strokes on the way down to 10^-1177 m it has 3,372 bytes. Most of that is one address: down there a place has 1,177 digits in each direction, and that alone is about 1,460 bytes.

## Does it fit? I measured it

I made artificial strokes, like a trembling hand, and packed them (`evidence/strokes.py`):

| Building | Strokes a day | File grows by |
| --- | --- | --- |
| 4 busy hours a day | 4,800 | about 88 KB a day |
| 10 extreme hours a day | 18,000 | about 330 KB a day |

- **Under 1 MB:** yes, for about 11 busy days of building.
- **10 MB:** about 4 months of busy days, or 1 month of extreme days. After that, the file keeps growing.

Real hands may do better than my artificial ones. Stage 1 shows the size of the file on the screen while you work.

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

Step 1 is built, 2 to 5 are not (Stage 2 and later). They will run when the game is idle. How much they save depends on how you build. I will not promise a number before we measure it.

## The hard truth

No method can keep endless, all-different detail in 10 MB. That is a law of mathematics. So somebody who builds for ten hours every day for years gets a larger file. At the measured 330 KB a day, one such year is about 120 MB. We work on making it smaller, but never by losing what you made.

## Safety

- A new file is written completely before the old one is replaced. A crash or an empty battery cannot destroy a kosmos.
- Every change is added at once in a small journal, so at most the last moment is lost.
- Both are built and tested in Stage 1, also with cut, damaged and changed files and with a full memory (`tests/file.cpp`). A damaged file is kept beside the new one and not thrown away.
- The file is written by a thread of its own. No picture waits for it.
- Old rule versions stay in the game. So an old kosmos looks the same after an update.
