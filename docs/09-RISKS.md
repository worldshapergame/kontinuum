# What is hard, and what I do not know

Ordered by how much damage it could do.

| Risk | What we know | When we find out | If it goes wrong |
| --- | --- | --- | --- |
| Rays are slower than calculated | **It happened** in 0.1.1: 29 to 35 ms outdoors on your phone, where 1.6 was the plan. **0.1.2 holds 120**, but [only with a quarter of the pixels](11-PHONE-MEASUREMENTS.md#run-3-app-012-26-december-2026-from-your-phone-all-numbers-count) | Stage 0, third part | I show you the best I have, and we decide what to give up |
| Mistakes that stay, because pixels are kept from picture to picture | **It happened** in 0.1.2: new places smear on your phone in a fast turn, because light is copied from pixel to pixel. [The cause is found](11-PHONE-MEASUREMENTS.md#why-it-smears-and-looks-like-blotches). **Repaired in 0.1.4.** Then you still saw blotches while walking in 0.1.6: [two more causes](11-PHONE-MEASUREMENTS.md#version-018-blotches-while-walking), repaired in 0.1.8, in the replay. **And again in 0.2.0:** stone smeared over the sky in fast swipes. [Four causes](14-STONE-AND-SKY.md), repaired in 0.2.1, but not in walk mode. You still saw it. Since 0.2.2 walk mode has the same repair, and your phone counts 0.00 %. **And in 0.2.2:** smear in the zoom and black pixels while carving. [The causes](15-ZOOM-AND-BRUSH.md), repaired in 0.2.3. **And in 0.2.3:** stone in the sky while you zoom between ridges. [The causes](16-SKY-WHILE-ZOOMING.md), repaired in 0.2.4. My check had not looked there. **And in 0.2.6:** black blotches that grow while you zoom into a corner. A new ray started inside the stone and found every wrong point right. [Repaired in 0.2.7](19-THE-CORNER.md) | Your next report | If you still see it, I look for the next cause |
| A test that is too gentle calls a bad picture good | **It happened** in 0.2.0: the fastest turn in my tests was 90 degrees a second. Your finger does 300 to 600 | Every stage | Tests now swipe as fast as a finger can, at many sizes, and ask the exact rule for each pixel. What you see counts more than any test. **Again in 0.2.1:** I wrote that walk mode is not repaired, but no test said how bad it was there. Now walk mode has its own swipes. **Again in 0.2.2:** my tests had less than ten strokes, you had 118. With many at one place a ray took 19 times as long. Now there is a test place with 133 strokes. **Again in 0.2.6:** my tests looked for sky in the stone. The black blotches were dark stone, so all tests were right. [Now](19-THE-CORNER.md) a test holds each picture against how it should look |
| A compiler for graphics chips translates my code wrongly | **It happened three times.** In 0.1.0 on your phone (a packed number), and twice on the test chip: a loop gave wrong light in 3 to 20 of 100 pixels, and while I made 0.2.3 the new light ray gave wrong light in 24 of 100, but only with the newer of two drivers. Both were found before you got them | Every stage | The tests run on three different compilers that must agree. And the app checks its own picture on your phone |
| My test chip has no limits that your chip has | **It happened** in 0.2.4: it did not start your kosmos on your phone. The new shaders kept lists that do not fit into your chip, so I think that they were far too slow there. The test chip has no such limit, and all tests were right | Every stage | I now ask the open compiler for Adreno chips [how much each shader needs](17-THE-START.md). And the app watches its own start: when it gets stuck, it starts again with the shaders that worked before. **Again in 0.2.5:** your chip stopped when you zoomed far in on a corner. The test chip never stops, however long a piece of work takes. Now the tests [count the steps of the longest ray](18-FAR-ZOOM.md). **Again in 0.2.6:** all rays together were too long, and I had only counted one. Now they count each piece of work of the first view, [in a corner](19-THE-CORNER.md) |
| The graphics chip stops while you play | **It happened** in 0.2.5: "Vulkan says -4". Any game can meet that | Your next report | [Since 0.2.6](18-FAR-ZOOM.md) the app opens the chip again and goes on by itself. **It happened again** in the first view of 0.2.6, deep in a corner, and there the app could not help itself. [Since 0.2.7](19-THE-CORNER.md) it can |
| The stone's memory gets full | A walk of 12 seconds filled 108 of 128 MB in Stage 0. **Solved in your kosmos:** what no ray has read for some time is forgotten. In ten minutes of play here, at most 36 % were full | Your next report | Larger voxels for a while |
| A loop without an end in the graphics chip | **It happened in a test of Stage 1**, before you had it: seen from very deep, a distance was larger than any small number, and a loop waited for it to become normal. On a phone this stops the app | Every stage | Every loop has a fixed end now, whatever the numbers are |
| Many strokes make the processor slow | 10,000 pieces of strokes (about 1,250 strokes) take 0.5 ms for a ray of the finger, 2.1 ms for a new exact place and 1.6 ms on the way to the chip, on a PC. More than 65,536 pieces do not fit on the chip | Stage 2 | A tree over the strokes, so that only those near you are asked |
| The phone gives the app less time in your kosmos than in the check | Bounced light and the brush are new work. Everything is calculated from the costs that your phone reported | Your next report | The detail control lowers more |
| Your chip does something else than the test chip here | Happened in 0.1.0: gray instead of stone. **Repaired on your phone** in 0.1.1 | Every stage | The app checks its own picture and says what is wrong. Since 0.2.2 it also does that while you play: "Copy report" says how much stone stood in the sky on your phone |
| ~~The screen stays at 60 Hz~~ | **Solved:** a true 120.1 on your phone | Done | |
| 120 does not hold on a warm phone | 40 seconds of full work did not warm it: 0.33 before and after (1 = slows down). Ten minutes are not tried | Every stage | The detail control lowers more. If that looks bad, I show you and we decide |
| Making new detail when you turn fast | **It happened** in 0.1.2: new land looks like blotches for as long as you turn. **Much better in 0.1.4, not perfect:** in the replay 16.0 % of the picture is in blotches after one second, before it was 57.2 % | Your next report | It is prepared before it comes into view now. If that is not enough for your eyes, we decide what else may get coarser for it |
| The phone's chip does not run at full speed | It ran at 51 to 69 % while the app needed more. 0.1.4 asks Android for speed, but a phone does not have to obey. **At 45 % the new picture size would not hold 120** | Your next report | The app also fills its pictures more, so that the chip has a reason. If nothing helps, the picture gets smaller again |
| Noisy or slow light | Few rays per picture. **Calm in the tests of Stage 1:** patches of the world remember it | Your next report | Larger light blocks, longer memory |
| You can see solids change their way of moving | Never done in this form | Stage 4 | Fewer ways, later changes |
| Building mods on a real phone | **A small program works on your phone.** It runs 2.8 times slower than one built on a PC. A whole game is not tried | Stage 3 | Build on the PC, use on the phone |
| Files grow past 10 MB | About 1 month of extreme building fits into 10 MB. A stroke takes 20 to 26 bytes in the first real file, 19 were planned | Stage 2 | They keep growing, as you decided. We pack better, and never lose detail for it |
| Goose is young | It changes quickly | Always | We stay on one version and change it only on purpose |

## What my measurements are, and are not

The first tests are small programs on a PC processor, with one artificial planet, a still scene and a small picture of 200 x 433 pixels. They show how much **work** there is. They do not show how fast your phone does it. The programs are in `evidence/`. They are not game code.

- **Rays** (`rays.cpp`), average steps for each ray:

| View | From zero | From the last picture |
| --- | --- | --- |
| A hand's length away | 12 | 4.5 |
| Standing, walking | 113 | 12 |
| Standing, turning fast | 113 | 15 |
| Hill top | 98 | 14 |
| Aeroplane | 58 | 12 |
| Orbit | 30 | 7.5 |
| Whole planet in view | 19 | 4.4 |

Rays that met only sky in the last picture are counted as free here. The test goes out to 20,000 km. Galaxy distances were not measured, and Stage 1 does that.

- **The real code of Stage 0** (`tests/run.py`) needs more steps than that small test. Pictures of 128 x 280 pixels, planet of 950 km radius, sky counted, average steps for each ray:

| View | From zero | Last picture, 4 x 4 | Last picture, 2 x 2 |
| --- | --- | --- | --- |
| An arm's length away | 12 | 4.5 | 4.1 |
| Standing, turning fast | 91 | 30 | 23 |
| Standing, walking fast | 89 | 29 | 21 |
| On a hill, 30 m a second | 76 | 27 | 19 |

So starting from the last picture saves two thirds to three quarters of the steps, not the nine tenths that the small test promised. The pictures are right: at most 0.006 % of the pixels differed from tracing from zero, with boxes 0.15 %.

The way with 2 x 2 pixels and the boxes are gone from the source since 0.1.2: both were slower on your phone.

- **The same in the size of your phone** (512 x 1112), also counted on the test chip here:

| View | From zero | Last picture, 4 x 4 | Last picture, 2 x 2 | Reads for one picture, 2 x 2 |
| --- | --- | --- | --- | --- |
| An arm's length away | 15 | 4.5 | 4.2 | 11.3 million |
| Standing, turning fast | 105 | 27 | 21 | 19.3 million |
| Standing, walking fast | 102 | 24 | 18 | 17.3 million |
| On a hill, 30 m a second | 88 | 22 | 17 | 14.4 million |

**Your phone needs 29 to 35 ms for it outdoors** (4 x 4), and 7 ms at an arm's length. It counted the same steps as the test chip here. With 2 x 2 blocks there are fewer steps, but it takes longer (36 to 43 ms outdoors), so carrying the last picture over costs a lot, too. [All numbers, also those of the new way](11-PHONE-MEASUREMENTS.md).

- **Strokes** (`strokes.py`): 1,500 artificial strokes, packed: 28 bytes each when exact to 1/16 of the brush, 19 at 1/8, 11 at 1/4.

Run them with:

```
g++ -O3 -march=native -std=c++17 rays.cpp -o rays && ./rays 200 433 0 7
python3 strokes.py 2
```
