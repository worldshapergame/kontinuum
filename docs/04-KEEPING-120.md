# Keeping 120 FPS

You said it is essential, so this is a core part of the engine from the first build. It is not a settings menu.

## The numbers of your phone

Your model number belongs to the Redmi Note 15 Pro+ 5G (Snapdragon 7s Gen 4, Adreno 810). Agon already measured its graphics chip, so these are real:

| In one picture at 120 FPS (8.33 ms) | At most |
| --- | --- |
| Reads from scattered places in memory | 8.4 million |
| Memory moved | 130 MB |
| Simple sums | 3.6 billion |

**Memory is the limit, not maths.** Agon's paper calculations were about seven times too hopeful, because they missed this. So everything here is kept small and close together in memory.

Our own app measured less, twice the same way (battery at 7 % and at 37 %): 1.0 billion sums in 8.33 ms, 6.0 to 6.8 million reads from places all over 0.5 MB, and 0.4 to 0.7 million from all over 32 MB. It counts in another way than Agon did. [All numbers](11-PHONE-MEASUREMENTS.md).

## The plan for one picture

The plan was calculated. The last column is what version 0.1.1 needed on your phone (26 December 2026), with 512 x 1112 pixels.

| Work on the graphics chip | Plan | Measured, 0.1.1 |
| --- | --- | --- |
| Find what each pixel sees | 1.6 ms | **31.62 ms** |
| New light rays | 1.1 ms | **6.69 ms** |
| Remembered light and filter | 1.0 ms | not built yet |
| Final picture | 1.1 ms | 1.00 ms |
| Make new detail | 0.5 ms | 0.10 ms |
| Flow, air, heat | 0.6 ms | not built yet |
| **Together** | **5.9 of 8.33 ms** | **40.41 ms, so 25.1 pictures a second** |

**Two lines were far too slow: seeing and light.** Together they took 38.3 ms, and 5.6 ms are left for them. So they must become about 7 times faster.

**Version 0.1.2 holds 120 on your phone:** 119.6 to 120.1 pictures a second while looking around, turning fast and walking. [All numbers](11-PHONE-MEASUREMENTS.md#run-3-app-012-26-december-2026-from-your-phone-all-numbers-count). But it pays for that with a small picture of 256 x 560 pixels, a quarter of the plan, and new places [smear at first](11-PHONE-MEASUREMENTS.md#why-it-smears-and-looks-like-blotches).

The chip ran at only 51 to 69 % of its best speed, because it seemed to have time to spare. **Version 0.1.4 asks Android for full speed** and uses it for a larger picture, at least 384 x 840 pixels. Calculated with the costs of your phone: 7.23 ms in the fast turn. [It waits for your phone](11-PHONE-MEASUREMENTS.md#version-014-the-clean-picture).

### The endless stone, 0.2.0

The same picture with everything of Stage 1. **Nothing in this table was measured on your phone.** The work was counted here, and the prices are those of your phone in run 3. Four parts are new, and their prices are my estimate (marked with *).

| Work on the graphics chip | Standing | Looking around | Carving |
| --- | --- | --- | --- |
| Carry the last picture along and check it | 2.60 ms | 1.27 ms | 1.80 ms |
| Rays for what is new | 0.92 ms | 2.21 ms | 1.21 ms |
| Sunlight | 0.24 ms | 1.06 ms | 0.35 ms |
| Bounced light * | 0.52 ms | 0.54 ms | 0.50 ms |
| Make new stone | 0.41 ms | 0.67 ms | 0.37 ms |
| What the hand and the zoom change * | 0.01 ms | 0.01 ms | 0.26 ms |
| Colour * | 0.88 ms | 0.43 ms | 0.61 ms |
| Enlarge it to the screen | 0.69 ms | 0.69 ms | 0.69 ms |
| **Together, of 8.33 ms** | **6.3 ms** | **6.9 ms** | **5.8 ms** |

- **Forgetting stone** (*) costs up to 0.5 ms while it runs, 3,000 pieces of stone in each picture.
- **The processor** needs 0.1 to 0.2 ms for a picture, for all the digits.
- **Memory:** 373 MB on the graphics chip. The two memories for the tree are the largest part, 128 MB each.

The rest is a reserve, because a warm phone gets slower. Solids run on the processor at the same time.

- The world is worked out at about 512 x 1109 and enlarged to about 960 x 2079. The screen hardware stretches the last bit for free.
- Buttons and text are drawn sharp.

## How the detail control works

**1. Fixed portions.** Each system gets a fixed amount of work per picture, most important first. When the portion is used up, it stops. The rest waits for the next picture, and the last good answer stays on screen. So one huge explosion cannot make one slow picture.

**2. Looks ahead.** Before each picture it counts what is waiting and measures what the last one cost. It lowers detail **before** a picture is late.

**This is built now, in 0.1.2** (`src/hold.goose`). It aims at 7.0 ms for a picture and keeps the rest of the 8.33 for surprises. After each picture it learns what a pixel, a ray and a piece of new detail cost on this chip at this moment. Then it chooses how many old pixels are looked at again, how large the voxels are and how large the picture is.

- If your chip gets slower, it does less in the next pictures.
- If there is time again, voxels go back to one pixel, and the picture back to full size.
- Some work it never cuts: every picture gets enough rays for the new places. So on a chip that is far too slow, pictures come late, but they are not gray or empty.
- New detail may take 0.7 to 1.4 ms of a picture. So when much new land comes into view, it starts coarse and gets fine. In a fast turn that was too slow in 0.1.2.
- **Since 0.1.4 it looks ahead:** up to 18 % of the work for rays goes past the edge of the screen, to the side where you turn. So the stone there is ready, or nearly, when you see it.
- **It keeps the chip awake.** It tells Android after each picture how long it took. While the chip runs slower than it can, a picture may fill 94 % of its time instead of 84. If the chip is hot, that cannot help, and the app stops trying after half a second.
- **Since 0.1.8 the ground's own rule fills the pixels that open while you walk.** That costs about a fifth of a ray, by my count. So rays are left for what is truly new.
- If a picture would come too late for the screen, a few of the newest pixels at the edge wait for the next one.
- **Since 0.2.0, only in a kosmos,** the picture may shrink to half its width, 256 of 512. That happens while everything on the screen is new: when you zoom, sprint or turn very fast. It grows back as soon as there is time: to 384 in 0.7 seconds after a sprint, to 512 in two. Down to 384 it shrinks early, below that only when it cannot be done otherwise.
- **One bad picture does not make it smaller.** A new size always means a moment of extra work. So it waits: only when there is too much to do three pictures in a row, the picture shrinks. If a larger one did not hold, it tries again later than before, up to half a second.
- **It keeps time free for your hand.** When a finger comes down to carve, 1.8 ms are set aside before the first stone has changed. While you carve, it sets aside a quarter more than your hand needed lately.
- **When a memory for the stone is more than 60 % full,** what matters moves to the other one. So new detail does not run out after ten minutes.

**3. Least noticed first.** Fast-moving areas, dark areas, far things and the edge of the screen lose detail first. What you hold or look at loses it last.

**4. Watches the heat.** Android can say how close the phone is to slowing down. We lower detail gently before that happens.

## What it may lower

| Part | Best | Lowest |
| --- | --- | --- |
| Voxel size on screen | 1 pixel | 4 pixels |
| Picture size before enlarging | 0.4 of the screen's width | 0.3 in walk mode, 0.2 in a kosmos while everything rushes past |
| Old pixels that are looked at again in each picture | 4 of 100 | 4 of 1,000 |
| Light blocks | 1 pixel. In 0.2.0 always 8 | 16 pixels |
| Fully worked out solids | as many as fit | about 100 nearest you |
| Water and air cells | small | 8 times larger |
| Far physics | 120 steps a second | 8 |

These numbers are starting values. Your tests decide the real ones.

**You chose the smooth look, so one pixel is the normal state** and not only the best case. Larger voxels are for hard moments, and they go back to one pixel as soon as there is time.

Larger voxels still sit on the world grid. So when detail drops, the world looks a little blockier for a moment, never blurry or broken.

## What it may never lower

- your changes to the world
- how fast your touch answers
- mass, momentum and energy
- anything you hold or stand on

## When is it "120"?

After ten minutes of play on your phone, at least 99 of 100 pictures arrive in time. Each stage has to pass this. If one cannot, I tell you the real number instead of hiding it.

There are no made-up pictures in between. Each of the 120 is a real one: it shows where everything is at that moment. What the app already knows from the picture before may be used again at its new place. What is new, or has changed, is traced.

## The Xiaomi trap: passed

**Your phone shows a true 120.1 pictures a second in our app, without touching it** (26 December 2026). An app that calls itself a game was not tried.

Xiaomi's system seems to hold unknown **games** at 60 Hz, whatever the game asks for. Several developers report this. One got 120 back by changing how the app presents itself to the phone. Stage 0 checked this first, because nothing else matters if the screen stays at 60.

- The Stage 0 app does not tell the phone that it is a game.
- It asks for 120 in two ways, and counts the pictures that truly reached the screen. The system's own number is only shown beside it.
