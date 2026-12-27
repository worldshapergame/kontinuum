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

**Added in Stage 1** (0.2.0, for Play):

- **Bounced light** gets at most a fifth of the time for rays, and next to nothing while a picture is full of new places.
- **The hand** gets a fifth of a picture, and only every third picture: 40 times a second is enough for a finger. A large stroke would make some 40,000 pieces of the tree new, which takes your phone about 15 ms. So the coarse ones are made at once, and the finest ones in the next pictures, only where somebody looks.
- **The zoom buttons never go faster than the chip can follow.** They start with 45 % of their speed. If pictures take longer than 7.7 ms, the zoom gets slower, down to a quarter. If there is time, it reaches full speed in less than a second.
- **It learns how wrong its guess was.** Before each picture it guesses how long that will take. If the last ones took longer than guessed, so much time stays free.
- **New stone grows step by step.** A picture makes at most a fifth more of it than the last ones needed. A burst waits 8 ms for the next picture, and nobody sees that.
- **Voxels come to rest.** When nothing new comes into view, they shrink to one pixel and stay there. Before, their size went up and down between 2 and 3 pixels, for as long as new stone was made.
- **The memory forgets** what nobody sees, a little in each picture. So there is no moment any more when the stone has to be made anew.
- **It watches the heat now.** Android says how close the phone is to slowing down: 1 means that it does. From 0.85 on, each picture gets less work, up to a quarter less. A cooler chip that keeps its speed shows more than a hot one that lost it.

**3. Least noticed first.** Fast-moving areas, dark areas, far things and the edge of the screen lose detail first. What you hold or look at loses it last.

**4. Watches the heat.** Android can say how close the phone is to slowing down. We lower detail gently before that happens. Built in 0.2.0, see above. Your phone never got warm enough in the tests of Stage 0 to show it.

## What it may lower

| Part | Best | Lowest |
| --- | --- | --- |
| Voxel size on screen | 1 pixel | 4 pixels |
| Picture size before enlarging | 0.4 of the screen's width | 0.3. It was 0.2 until 0.1.3 |
| Old pixels that are looked at again in each picture | 4 of 100 | 4 of 1,000 |
| Light blocks | 1 pixel | 16 pixels |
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
