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

## Does it fit? I measured it

I made artificial strokes, like a trembling hand, and packed them (`evidence/strokes.py`):

| Building | Strokes a day | File grows by |
| --- | --- | --- |
| 4 busy hours a day | 4,800 | about 88 KB a day |
| 10 extreme hours a day | 18,000 | about 330 KB a day |

- **Under 1 MB:** yes, for about 11 busy days of building.
- **10 MB:** about 4 months of busy days, or 1 month of extreme days. After that, the file keeps growing.

Real hands may do better than my artificial ones. Stage 1 measures yours.

## What Stage 1 really writes

Measured with version 0.2.0, on the virtual phone and in the tests:

| Kosmos | File |
| --- | --- |
| New | 82 bytes |
| 1 groove and 1 bar, drawn with a finger | about 150 bytes |
| 5 strokes | 220 bytes after you close it. If they are long and tremble, 350 to 500 |
| 50 long, trembling strokes, after ten minutes of play | about 4 KB while you play, 2.5 KB after you close it |

So a stroke takes about 35 to 80 bytes here, and not 19. These strokes are long, and a small file cannot be packed as well as a large one. **Your real strokes decide it:** the numbers panel in the app shows bytes and strokes.

- The file ends with `.kosmos`. Its first bytes say `KOSMOS` and the version, so that later versions can read it (`native/kosmos.cpp`).
- While you play, each finished stroke is added at the end of the file at once. Nothing that is already written is touched. So a crash or an empty battery costs at most the stroke that you were just drawing.
- When you leave, everything is packed anew into a second file, and only when that is complete it takes the place of the first one.
- Where you stand and how large your hand is, is kept as well.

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
