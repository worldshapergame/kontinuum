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

## Stage 1, measured

What the endless stone (version 0.2.0) really writes. These sizes are exact, they do not depend on the phone.

| | Size |
| --- | --- |
| A new kosmos: start number, rules version, where your body and your eye are | 85 to 105 bytes |
| One minute of play by the test: 149 pieces | 699 bytes |
| Five minutes: 667 pieces | 2,649 bytes |
| **Ten minutes, with carving and adding in every minute: 1,319 pieces** | **5,031 bytes** |
| One piece, on average | 2.9 bytes in long strokes, 3.8 bytes in that play |

- **A stroke of your hand becomes pieces.** Each piece is a line with a thickness. Stored is only how a piece differs from the one before, packed bit by bit. A stroke of a second is 5 to 20 pieces, so about 15 to 80 bytes.
- **Places are exact.** Each one has 256 bits per direction, but only the bits that matter for the size of the stroke are written.
- **Opening it** takes about 0.13 s for 500 pieces and 0.5 s for 2,040 on the test computer. Nearly all of that is putting the strokes in order again, not reading.
- **Saving:** the whole file is written beside the old one, flushed, and then takes its place. The one before stays as `.old`. It is so small that this happens after every stroke, so the separate journal from the plan is not needed yet.
- **A file that cannot be read is never overwritten.** It is kept under another name, and you get a new kosmos.
- **The number of the rules is in the file.** This version knows rules 1.

Not built yet: steps 2 to 5 above (forgetting what is gone, finding what repeats, folding, rubble), copies and mods.
