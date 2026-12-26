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

Your phone measured less in the first run of our own app: 6.8 million reads from places all over 0.5 MB, 0.7 million from all over 32 MB, and 1.0 billion sums in 8.33 ms. The battery was at 7 %, and the chip may have run slower than it can. [All numbers](11-PHONE-MEASUREMENTS.md).

## The plan for one picture

Calculated from the phone's real speeds. **Our own code has not confirmed it yet**, because the first run had no stone to look at:

| Work on the graphics chip | Time |
| --- | --- |
| Find what each pixel sees | 1.6 ms |
| New light rays | 1.1 ms |
| Remembered light and filter | 1.0 ms |
| Final picture | 1.1 ms |
| Make new detail | 0.5 ms |
| Flow, air, heat | 0.6 ms |
| **Together** | **5.9 of 8.33 ms** |

The rest is a reserve, because a warm phone gets slower. Solids run on the processor at the same time.

- The world is worked out at about 512 x 1109 and enlarged to about 960 x 2079. The screen hardware stretches the last bit for free.
- Buttons and text are drawn sharp.

## How the detail control works

**1. Fixed portions.** Each system gets a fixed amount of work per picture, most important first. When the portion is used up, it stops. The rest waits for the next picture, and the last good answer stays on screen. So one huge explosion cannot make one slow picture.

**2. Looks ahead.** Before each picture it counts what is waiting and measures what the last one cost. It lowers detail **before** a picture is late.

**3. Least noticed first.** Fast-moving areas, dark areas, far things and the edge of the screen lose detail first. What you hold or look at loses it last.

**4. Watches the heat.** Android can say how close the phone is to slowing down. We lower detail gently before that happens.

## What it may lower

| Part | Best | Lowest |
| --- | --- | --- |
| Voxel size on screen | 1 pixel | 4 pixels |
| Picture size before enlarging | 0.5 of the screen | 0.3 |
| New light rays | 1 for each 4 pixels | 1 for each 32 |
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

There are no made-up pictures in between. Each of the 120 is a real one.

## The Xiaomi trap: passed

**Your phone shows a true 120.1 pictures a second in our app, without touching it** (26 December 2026). An app that calls itself a game was not tried.

Xiaomi's system seems to hold unknown **games** at 60 Hz, whatever the game asks for. Several developers report this. One got 120 back by changing how the app presents itself to the phone. Stage 0 checked this first, because nothing else matters if the screen stays at 60.

- The Stage 0 app does not tell the phone that it is a game.
- It asks for 120 in two ways, and counts the pictures that truly reached the screen. The system's own number is only shown beside it.
