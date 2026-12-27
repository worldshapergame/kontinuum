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

## Measured in Stage 1

The real file of version 0.2.0 (`src/kept.goose`), written by the real hand code:

| Kosmos | Size |
| --- | --- |
| New, nothing done | 41 to 56 bytes |
| New, but you stand at 10^-60 metres | 127 bytes, because your place has more digits |
| Six long curved strokes, at normal size | 202 bytes: 26 for each stroke |
| The same six at 300 metres, 20 km, 3,000 km | 171, 177 and 159 bytes: 20 to 22 for each |
| The same six at a millionth of a metre | 195 bytes: 23 for each |
| On the virtual phone: one stroke with 14 touch points, then a second | 68, then 84 bytes |

So a stroke takes **20 to 26 bytes** where 19 were planned. These strokes are long, across most of the screen, with 8 points each. Short ones take less. **How many bytes your own hand needs, only your phone can show:** the size stands at the top of the screen.

How it is packed:

- For each stroke: carve or add, how large the brush is, where the stroke begins (seen from the one before), and its points (seen from where a straight line would go on).
- Then the start number of this kosmos, and where you are and look.
- For each kind of bit the file learns how often it is 1, and what is easy to guess costs less than one bit.
- Four bytes at the beginning say what it is and which version of the rules made it. Four more are a check sum. **If a file is damaged, the app does not guess.** It puts it aside under the name "….damaged1" (the next one "….damaged2") and begins a new one. If the phone just cannot read the file at that moment, the app says so and touches nothing.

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
- Every change is added at once in a small journal, so at most the last moment is lost. In Stage 1 the whole file is written after each stroke instead, by a thread of its own. It is so small that this costs nothing. The journal comes when files are large.
- Old rule versions stay in the game. So an old kosmos looks the same after an update.
