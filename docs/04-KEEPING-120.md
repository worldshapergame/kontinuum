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
- If a picture would come too late for the screen, a few of the newest pixels at the edge wait for the next one. Since 0.2.2 this is only so in the check.
- **Since 0.2.1, in your kosmos, it knows of a turn before the picture is drawn.** Until then it learned what a turn costs three pictures later, and stone [smeared over the sky](14-STONE-AND-SKY.md). Now it works out how much will be new and sets time aside: first for the rays in the new places and at the skyline, then for the ground between them, then for everything else. The rays at the skyline share one purse. When it is empty, the rest wait for the next picture.
- **Since 0.2.2 it always keeps some time for the skyline,** also when the last pictures did not need it. When a swipe begins, nobody knows yet how many rays the skyline will want. Without this, the first pictures of a swipe had too few. And a pixel that only guesses stone, right beside the sky, gets its ray in the next picture, however little time there is. **Since 0.2.3 this time is only kept when you turn.** In the zoom nobody needed it, and [the picture smeared](15-ZOOM-AND-BRUSH.md).

- **Since 0.2.0 the brush has a portion, too.** Before each picture the app reserves time for what your finger will change, and rays get a little less. Only the moving edge of the brush is worked out again. If even that is too much, the finest cells wait until a ray asks for them. Without this, half of all pictures while carving would have been late, and the slowest would have taken 13 ms.
- **Since 0.2.0 a hot chip gets a smaller picture in your kosmos.** 384 x 840 is the usual smallest size. If even the least work for that does not fit into the time, the picture may go down to 256 x 560, as in 0.1.2. Calculated for a chip at 60 % of its speed: without this, 75 % of the pictures came late while only looking around. With it, 0 %. After a hard moment it gets back to the usual size within half a second. Since 0.2.1 it may take one step more, to 224 x 504, but only if 256 would be late. And when three pictures in a row are too late, the next one is a step smaller, whatever the calculation says. Since 0.2.2 all this is so in walk mode, too. Only the check keeps 384 x 840.
- **In your kosmos it also sets time aside** for light that bounces, and for new detail. While you zoom, a whole new level of cells is asked for now and then, all in one picture. Without that time, 2 of 100 pictures would have been late. And it knows that a new place without a ray waits for one in the next picture. Without that, one picture took 21 ms when you came out of a small groove.
- **What nobody looks at is forgotten.** Each node knows when a ray last read it. When a quarter of the memory is full, blocks that were not read for some time make room. So there is no stop to make the stone new any more, as there was in walk mode up to 0.2.1.

**3. Least noticed first.** Fast-moving areas, dark areas, far things and the edge of the screen lose detail first. What you hold or look at loses it last.

**4. Watches the heat.** Android can say how close the phone is to slowing down. We lower detail gently before that happens.

## What it may lower

| Part | Best | Lowest |
| --- | --- | --- |
| Voxel size on screen | 1 pixel | 4 pixels |
| Picture size before enlarging | 0.4 of the screen's width | 0.3. In your kosmos 0.18, but only when nothing else is left to lower |
| Old pixels that are looked at again in each picture | 4 of 100 | 4 of 1,000 |
| Bounced light: new rays in each picture | about 1,600 | a tenth of that |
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
