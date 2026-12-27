# What your phone measured

Real numbers from your Xiaomi 2510ERA8BG (Android 16, chip SM7635, Adreno 810). Newest first. Each run says what counts and what does not.

## Version 0.2.0, waiting for your phone

**You tried it and saw stone smear over the sky. Repaired in 0.2.1, walk mode in 0.2.2:** [causes and new numbers](14-STONE-AND-SKY.md).

Stage 1, [your kosmos](13-KOSMOS-MODE.md). **No number in this part is from your phone.** I counted the work on the test chip here and multiplied it by what your phone needed for it in run 3. The price of asking the ground's rule is not measured but counted, as in 0.1.8.

### In short

| Goal | Result here |
| --- | --- |
| 120 pictures a second | Yes in all 15 movements that I tried with a cool chip. With a chip at 60 % of its speed at most 1.8 % late. At 45 % not always |
| After ten minutes | Calculated for 0.2.0: 307 of 72,000 pictures late, 0.4 %, with a chip that falls to 60 % of its speed on the way |
| No end to the zoom | From a view of 10^-1200 m to 10^87 m, without a jump |
| No loading | The first view is there after about 0.3 s. A kosmos is never loaded, only its file is read |
| A file of a few KB | New: about 50 bytes. Each stroke: 20 to 26 more |

### The time for a picture

Each line is half a second of movement at 120 pictures a second, 60 pictures; the three kinds of walking from 0.1.8 are one second long. One late picture of 60 is 1.8 %. Late means more than 8.33 ms. "Blotches" are patches of 4 x 4 pixels with wrong brightness in the last picture, the "small ones" of 0.1.8. The width is that of the picture before it is enlarged.

| | Time for a picture | Slowest of 100 | Late | Width | Blotches |
| --- | --- | --- | --- | --- | --- |
| Looking around | 6.31 ms | 7.12 ms | 0.0 % | 384 | 1.5 % |
| Slow walk, 0.9 m/s | 5.79 ms | 6.40 ms | 0.0 % | 385 | 0.1 % |
| Jog, 2.5 m/s | 6.04 ms | 6.66 ms | 0.0 % | 384 | 0.2 % |
| Fast walk, 5 m/s | 6.07 ms | 7.14 ms | 0.0 % | 384 | 0.2 % |
| Sprint, 8 m/s | 6.42 ms | 6.95 ms | 0.0 % | 384 | 0.6 % |
| Turning fast, new land all the time | 6.33 ms | 7.50 ms | 0.0 % | 298 | 1.4 % |
| Zooming in, 4 times nearer each second | 6.58 ms | 6.99 ms | 0.0 % | 357 | 0.2 % |
| Zooming out, the same speed | 6.09 ms | 7.42 ms | 0.0 % | 262 | 2.3 % |
| Zooming in at 10^-60 m | 6.32 ms | 8.00 ms | 0.0 % | 355 | 0.1 % |
| Zooming in and turning | 6.44 ms | 7.59 ms | 0.0 % | 356 | 0.0 % |
| Holding +, 64 times nearer each second | 6.47 ms | 7.04 ms | 0.0 % | 326 | 0.8 % |
| Holding −, the same speed | 6.14 ms | 6.46 ms | 0.0 % | 256 | 18.4 % |
| Pinching as fast as the app allows, 1,000 times nearer each second | 6.31 ms | 7.00 ms | 0.0 % | 298 | 0.4 % |
| Carving and adding while turning | 6.37 ms | 7.34 ms | 0.0 % | 310 | 1.2 % |

**The fastest ways to zoom are blurry while you zoom.** Everything on the screen is new after a fraction of a second. It gets fine as soon as you stop.

| Chip at 60 % of its speed | Time for a picture | Slowest of 100 | Late | Width | Blotches |
| --- | --- | --- | --- | --- | --- |
| Looking around | 6.12 ms | 7.01 ms | 0.0 % | 259 | 2.2 % |
| Fast walk, 5 m/s | 6.01 ms | 6.57 ms | 0.0 % | 291 | 1.1 % |
| Sprint, 8 m/s | 6.25 ms | 7.71 ms | 0.0 % | 289 | 1.1 % |
| Turning fast, new land all the time | 7.11 ms | 7.44 ms | 0.0 % | 256 | 1.8 % |
| Zooming in, 4 times nearer each second | 6.30 ms | 7.22 ms | 0.0 % | 267 | 0.3 % |
| Zooming out, the same speed | 6.80 ms | 7.25 ms | 0.0 % | 256 | 6.5 % |
| Zooming in at 10^-60 m | 6.28 ms | 6.74 ms | 0.0 % | 262 | 0.2 % |
| Zooming in and turning | 6.49 ms | 7.99 ms | 1.8 % | 273 | 0.1 % |
| Holding +, 64 times nearer each second | 6.96 ms | 7.63 ms | 0.0 % | 262 | 1.1 % |
| Holding −, the same speed | 7.13 ms | 7.52 ms | 0.0 % | 256 | 16.2 % |
| Carving and adding while turning | 7.11 ms | 7.97 ms | 0.0 % | 259 | 2.0 % |

**So a hot chip should hold 120, too, but with a smaller picture.** In the tests this first failed: at 60 % of the speed, 75 % of the pictures were late while only looking around. Now the picture in your kosmos may go down to 256 x 560 when nothing else helps. You saw that size in 0.1.2. It grows again when there is time.

**At 45 %, as in run 3,** most of it still fits: looking around, walking, a fast turn (7.8 ms, 0.0 % late) and holding + (0.0 % late). Holding − does not always: 14.3 % late, the slowest 8.5 ms. And the picture is only 256 pixels wide then.

### Ten minutes of play

72,000 pictures in a row: look around, turn, zoom in, carve, walk, add, zoom out, and again at another size. In 20 seconds from a hand to the whole planet, or down to 10^-15 m. After two minutes the chip gets slower, as when a phone gets warm, and after four it stays at 60 % of its speed.

| Minute | Speed of the chip | Late | Slowest of 100 | Slowest | Width |
| --- | --- | --- | --- | --- | --- |
| 1 | full | 14 of 7,200 | 7.8 ms | 37.7 ms | 348 |
| 2 | full | 6 of 7,200 | 7.5 ms | 8.9 ms | 337 |
| 3 | full to 80 % | 14 of 7,200 | 7.7 ms | 8.8 ms | 324 |
| 4 | 80 to 60 % | 29 of 7,200 | 8.0 ms | 9.6 ms | 277 |
| 5 to 10 | 60 % | 26 to 67 of 7,200 | 8.0 to 8.3 ms | 10.5 ms | 260 |

Together 307 of 72,000 are late, 0.4 %. The 38 ms are the very first picture: then the app does not know yet what anything costs. After that the slowest one takes 10.5 ms. The late ones are mostly single pictures, because the app learns what a picture cost only three pictures later. 59 strokes were made, the file has 1,806 bytes, and at most 36 % of the memory for the stone was full. At the end 0.0 % of the pixels were in a wrong place.

### Blotches while you walk

Version 0.1.8 repaired them in walk mode. Your kosmos had the same two mistakes, so it got the same two repairs, made to work with grooves of the brush and at every size. After one second:

| | Small blotches without the repair | With it | Copied pixels without it | With it |
| --- | --- | --- | --- | --- |
| Slow, 0.9 m/s | 0.4 % | **0.1 %** | 5.9 % | **0.3 %** |
| Jog, 2.5 m/s | 0.6 % | **0.2 %** | 13.4 % | **0.7 %** |
| Sprint, 8 m/s | 3.9 % | **0.6 %** | 21.3 % | **0.9 %** |

The numbers are lower than in walk mode, because the shades of the stone here are closer to each other. So do not compare the two tables.

**One more mistake came out of this.** When a ray just missed the top of a hill, it went on and stopped in the air behind it, up to 10 pixels above the ground. In a small test picture 2 to 4 of 100 pixels had such a place. In your kosmos this is repaired: if the ray does not find the ground, it stays where it was. **Walk mode and the check still have it,** because Stage 0 was to stay as it is.

### Is it right?

The processor knows the exact rule of the stone, with all digits. So a test can ask it for the same pixel. Three questions: is the stone where it should be, does the sun shine there, and which way does the stone lean?

| View | Stone wrong | Sunlight wrong | Leans wrong |
| --- | --- | --- | --- |
| Half a metre above the ground | 1.4 % | 0.0 % | 0.0 % |
| Standing | 0.9 % | 0.0 % | 0.0 % |
| 100 m | 0.2 % | 0.0 % | 0.0 % |
| 20 km | 0.4 % | 0.0 % | 1.0 % |
| 3,000 km | 0.1 % | 0.2 % | 0.0 % |
| A millionth of a metre, 10^-15 m, 10^-60 m | 0.0 % | 0.0 % | 0.0 % |
| The end of the way out, 10^86 m | 0.0 % | 0.0 % | 0.0 % |
| Grooves and ridges, right after carving | 0.9 % | 1.4 % | 0.1 % |
| The same, opened again on a slow chip | 2.0 % | 1.1 % | 0.1 % |
| Close up in a groove, down to a view of 2 mm | 1.0 to 3.6 % | 0.0 to 2.5 % | 0.0 to 0.5 % |

**The third question is new, and it was needed.** On the virtual phone I saw a dark patch with a grid of dots in a groove. The first two questions had called that picture right. The third said: 37 to 70 % wrong. In the middle of a wide groove, the app had taken the old ground for the surface, although it was carved away there. Now it is 0.0 to 0.5 %.

The wrong ones stand at edges and on the skyline, where one pixel sees near and far stone at once.

Eight sizes from 10^-300 m to 3,000 km were also tried with the brush: six strokes, store, load, compare, take everything back. At most 0.3 % of the pixels stand in a wrong place and 0.3 % lean wrong, eight times closer 1.4 and 1.0 %. And after loading the file is the same again, byte for byte.

### Mistakes that I found and repaired on the way

| Mistake | What you would have seen |
| --- | --- |
| Light was worked out before the stone was fine | Noise all over a new kosmos for a second |
| A loop without an end in the graphics chip, when looking out from very deep | The app stops, or the whole phone |
| Every touch worked out the whole stroke again | Half of all pictures late while carving, the slowest 13 ms |
| A number that got too large beyond 10^73 m | The view jumps when you zoom out for very long |
| A stroke that began in the same picture in which another one ended | A wrong piece of stone at the end of the first one |
| The app left while your finger still drew | That stroke was gone |
| In a wide groove, the ground that was carved away still counted | Dark patches with a grid of dots when you zoom into a groove |
| After trying a larger picture, the control took a much smaller one | A slow walk got blurry for a second, without any need |
| Bounced light had no time of its own in the plan of the control | 2 of 100 pictures late |
| When you come out of a small groove, everything on the screen is new for a moment, and all of it asked at once | One picture of 21 ms: a jerk |
| The storage was full | No word about it. Now it says NOT STORED and tries again |
| The file could not be read for a moment | An empty kosmos would have taken its place. Now the file is not touched |

### Seen in the app, on the virtual phone

The app itself, on an Android 16 in a computer. Its pictures are tiny and come 5 to 20 times a second there, so it says nothing about speed.

- A new kosmos has 47 bytes. After one stroke 66, after two 80, after five and a journey through all sizes 141.
- I left the app while the finger still drew. After opening it again, that stroke was there.
- With a full storage the top line says NOT STORED. As soon as there was room, the stroke was stored, without a tap.
- With a file that the phone cannot open, the app says so and that the file is safe. Afterwards the file was the same, byte for byte.
- Two fingers zoomed from 73 cm to 13 cm, + went on to a thousandth of a millimetre, I carved there, and − went out to more than 10^11 light-years.
- The check and walk mode still work, also when you leave in the middle.

### What I do not know

- **The real price of asking the rule.** It is counted, not measured. Near strokes a ray asks for them, too, and may cost up to twice as much there. If it is dearer than I think, the app sends fewer rays and makes the picture smaller by itself.
- **Heat.** Ten minutes on your real phone.
- **How the stone looks to your eyes** when a new level of detail comes in while you zoom.

To repeat it: `python3 tests/run.py kosmos`, `python3 tests/run.py kosmos replay`, `python3 tests/run.py places` and `python3 tests/phone.py kosmos`.

## Version 0.1.8, blotches while walking

You wrote about 0.1.6: *"there still are blotchy artifacts but more related to movement than camera rotation."* You were right, and my check had not seen it.

Version 0.1.7 changed only the speed of the stick. Its picture was that of 0.1.6.

**No number in this part is from your phone.** They come from two tests here, on a computer without a graphics chip:

- **Replay:** pictures of the size on your phone, 384 x 840, 120 steps a second. Each picture may do as much work as your phone had time for in run 3.
- **Virtual phone:** the app itself on an Android 16 in a computer, with the same rule for the work. Its picture is tiny, 96 x 216, so its numbers are worse than those of the replay.

### In short

Small blotches: patches of 4 x 4 pixels that are too bright or too dark, per cent of the picture, after one second.

| | Replay 0.1.6 | Replay 0.1.8 | Virtual phone 0.1.6 | Virtual phone 0.1.8 |
| --- | --- | --- | --- | --- |
| Slow, 0.9 m/s | 2.5 % | **2.1 %** | 15.4 % | **2.5 %** |
| Jog, 2.5 m/s | 4.3 % | **2.8 %** | 20.3 % | **3.4 %** |
| Sprint, 8 m/s | 12.0 % | **2.8 %** | 22.8 % | **4.0 %** |
| Sprint, after 2 s | 21.4 % | **3.8 %** | | |
| Standing still | 0.5 % | 0.5 % | 13.1 % | **1.7 %** |
| Looking around, after 2 s | 11.1 % | **4.9 %** | 31.3 % | **8.2 %** |
| Turning fast | 26.4 % | **5.6 %** | 36.0 % | **16.6 %** |
| The first 0.2 s of a sudden turn | 30.3 % | **11.6 %** | | |

**It never gets to 0, and that is right.** The grain of the stone is finer than a pixel. Two correct pictures that look at slightly different places inside each pixel already differ by 1.3 % (sprint) to 1.9 % (slow). So the slow walk was already close to that in the replay, and it gained little there.

**Why 0.1.6 had 13.1 % while standing still on the virtual phone:** there was time only for voxels of up to 1.6 pixels, and the old way put the ground at another place for each voxel size. On your phone's picture size voxels are finer, so the replay shows 0.5 %. The virtual phone is not exact: two runs of 0.1.6 differed by up to 3 points.

**Turning is not worse.** I also made the same turn by finger in walk mode, three times with each version. 0.1.8 showed less false stone in the sky each time.

### Why it happened

**1. The place that a pixel remembers was wrong.** A ray stopped at the front of a voxel. That is up to one and a half voxels in front of the true ground. You look at the ground at a flat angle, so on the ground this small step is many pixels long. While you only turn, all distances stay the same, and nobody can see it. When you walk, a point at the wrong distance slides over the ground. Neighbours of different age slid differently, and that tore the grain into soft spots.

**2. Copies.** When you walk, the ground spreads and new pixels open between the old ones: 3 to 4 of 100 in every picture. They showed a copy of their neighbour until a ray came. But there was time for only about 3.5 rays for 100 pixels, for everything. In the sprint 20.2 % of the picture were such copies. Now it is 0.2 %.

I tested each cause by itself first. Old colours were **not** the cause: working out all colours anew for the new distance changed almost nothing (12.0 to 11.6 % in the sprint). With the right distance as well, it fell to 0.8 %.

### What I changed

- **A ray goes on to the true ground.** It asks the rule that makes the ground, not the voxel. So the point is the same, however large the voxel was.
- **New pixels between two old ones ask the same rule.** They get their true place and colour at once, without a ray. By my count that costs about a fifth of a ray.
- **At the edge of a turning picture** every second new pixel gets a ray, and the others are filled the same way. But only while the stone there is ready.

Nothing in the steering was touched: stick, buttons and speeds are those of 0.1.7.

### What did not work

- **Every second pixel without a ray, always.** It saved time, but missing stone was asked for later. In a sudden turn a coarse, ragged hill stood on the skyline: 4,205 wrong pixels in the sky, 2,944 in 0.1.6. Now the app does it only when fewer than 12 of 100 rays miss their stone. That leaves 2,991 wrong pixels, nearly as in 0.1.6.
- **Asking the rule where the stone is still very coarse.** It found ground that is not there. So stone coarser than 8 pixels is drawn as in 0.1.6, until it gets finer.
- **Letting the rule decide between coarse stone and sky.** It tore black gaps into the stone. Taken out.

### The time for a picture, calculated

| | 0.1.6 | 0.1.8 | Slowest of 100, 0.1.8 |
| --- | --- | --- | --- |
| Slow | 6.55 ms | 6.78 ms | 7.44 ms |
| Jog | 6.50 ms | 6.57 ms | 7.78 ms |
| Sprint | 6.50 ms | 6.90 ms | 7.64 ms |
| Turning fast | 7.23 ms | 7.11 ms | 7.96 ms |

There are 8.33 ms for each picture. None was late in the replay. **What I do not know:** the price of the new step. I counted its sums (35 to 50 billionths of a second for each pixel), but your phone never ran it. If it is dearer, the app sends fewer rays by itself.

### My check was blind here

It looked at patches of 8 x 8 pixels. The soft spots were 2 to 6 pixels large, so it said 3.0 % for a sprint that had 12.0 %. Now it also counts patches of 4 x 4. And it has a new part: standing, 0.9, 2.5 and 8 m/s straight ahead, one second each. The new answer is **"Is it clean while it walks?"** YES means up to 4 %, ALMOST up to 8 %. These limits are my guess: your eyes decide.

On the virtual phone the first try showed no difference at all: at worst 2.6 % in both versions. Its picture is so small, and it got so much time, that every new pixel had its ray at once. So on such chips the check now holds the work to what your phone has time for.

### What you may still see

- Single pixels of grain that change while you walk.
- Coarse stone in the first moments of a fast turn. On the virtual phone 16.6 % of the picture was still in small blotches there.
- A low, coarse hill on the skyline for a moment when you turn suddenly. It was there in 0.1.6, too.
- Edges of shadows that are off by a pixel or two.

## Version 0.1.4, the clean picture

**No number in this part is from your phone.** They are from the test chip here, which is made of software.

- **Counts of work** and **how right a picture is** are the same on every chip.
- **Times** are calculated: the counted work, times what your phone needed for each piece of it in run 3. They hold only if the chip of your phone runs at full speed.

### In short

| The first second of a fast turn, in new land | 0.1.2 | 0.1.4 |
| --- | --- | --- |
| Picture size | 256 x 560 | **384 x 840** |
| Blotches: patches of 8 x 8 pixels with wrong brightness | 57.2 % | **16.0 %** |
| Pixels that are visibly wrong | 31.6 % | **7.3 %** |
| Not seen yet | 1.11 % (your phone, after 12 s) | **0.00 %** |
| Time for a picture, calculated | 6.90 ms (your phone, after 12 s) | 7.23 ms, slowest 7.34 |

"Wrong brightness" for a patch means: more than 8 of 255 steps away from the right picture. "Visibly wrong" for a pixel means more than 12, also from the pixels around.

| | Looking around, after 2 s | Turning fast, after 1 s | Walking fast, after 1.5 s |
| --- | --- | --- | --- |
| Picture size | 384 x 840 | 384 x 840 | 384 x 840 |
| Time for a picture, calculated | 6.64 ms | 7.23 ms | 6.54 ms |
| Slowest of 100 | 7.63 ms | 7.34 ms | 6.85 ms |
| Later than 8.33 ms | 0 % | 0 % | 0 % |
| Blotches | 4.1 % (0.1.2: 8.8) | 16.0 % (0.1.2: 57.2) | 3.4 % |
| Visibly wrong | 2.9 % (0.1.2: 3.2) | 7.3 % (0.1.2: 31.6) | 2.7 % |
| Voxels, up to | 1.6 pixels | 3.9 pixels | 1.3 pixels |
| Pixels that get a ray | 3.4 % | 5.3 % | 3.6 % |
| Rays that look ahead, in each picture | 480 | 5,040 | 290 |

**The start of a sudden turn is the worst moment:**

| Turning fast, after | 0.1 s | 0.2 s | 0.3 s | 1 s | 5 s | 10 s |
| --- | --- | --- | --- | --- | --- | --- |
| Blotches | 14.0 % | 20.7 % | **23.2 %** | 16.0 % | 10.4 % | 6.8 % |
| Time for a picture, calculated | 7.00 ms | 7.01 | 7.09 | 7.23 | 7.22 | 7.17 |

The app cannot know that you will turn before you do. So in the first moment the stone at the side is not ready yet. A small bump stands on the skyline there.

**What can go wrong:** at 45 % of its speed, as in run 3, the chip would need about 14 to 15 ms for a picture of this size in the fast turn. Then it would not hold 120. So everything depends on the chip running faster now. The report shows it. At 80 % it would still just hold: 8.09 ms, 0 % late, 17.5 % in blotches.

### What changed

**1. Light is not copied any more.** Every new place asks the sun itself, one ray for 2 x 2 pixels. When its stone gets finer, it asks again. Alone, this brought the wrong light after 7 seconds of looking around from 4.14 to 0.20 %.

**2. Stone is made before you see it.** About a fifth of the rays look past the edge of the screen, to the side where you turn. They stand close together near the edge and wider farther out. A few more look at the skyline, where rays are long. If a ray misses several steps of detail, it asks for all of them at once. And making new stone takes about half as many sums as before. It is the same stone.

The slope of the stone and its small spots are now worked out for each pixel, also on voxels that are still coarse. So a coarse place looks much less like a gray block.

**3. The app asks for a fast chip.** Android has a function for games: the app says that a picture should take 6 ms, and after each picture how long it took. If one takes too long, it also says that more work is coming. Your Android 16 has all of it. Whether your phone obeys, only your phone can show. **The check measures it:** the same work four times, in turns without and with asking.

If your phone does not listen, there is a second way. While the chip runs slower than it can, a picture is filled to 94 % of its time, so that the chip has a reason to speed up. If that does not help within half a second, the chip is probably hot, and the app stops trying for 10 seconds.

**4. The picture is at least 384 x 840.** It grows up to 512 x 1112 where there is time.

**5. The check gives two answers.** "Is the stone right?" is only about the four still views. "Is it clean while it moves?" is about the moving parts, and it also looks at the first second in new land. It says YES up to 10 % in blotches, ALMOST up to 25 % and NO above. These limits are my guess: your eyes decide.

### Two old mistakes, found on the way

**The check could crash the app.** One memory block had room for two pictures, but the check of the last picture wrote a third one behind it. That was so since 0.1.2. On the test chip it stopped the program once in a while. The block is large enough now. Walk mode never did this.

**Black slits.** Thin black slits stood below the skyline, in earlier versions, too. Very flat rays gave up after 1,024 steps and were drawn as sky. Now they get twice as many, and what still has not ended then is stone.

### Seen in the app, on the virtual phone

I ran the whole check there twice and looked at 40 pictures of its last part, where it moves:

| The app's own answers | First run | Second run |
| --- | --- | --- |
| Is the stone right? | **YES** | **YES** |
| Is it clean while it moves? | **YES** | **ALMOST** |
| Blotches at worst | 4.9 % | 22.2 %, at the end of the fast turn |
| Not seen yet | 0.00 % | 0.00 % |

The test chip shows only 3 to 11 pictures a second there, so the eye jumps up to 15 degrees or more from one picture to the next. How much it gets done changes from run to run. That is the difference between the two.

39 of them show fine stone, without gray and without black holes. One, at the start of a fast turn, had gray dots all over the sky. I replayed that moment at 120 pictures a second: no dots there. If you ever see dots in the sky on your phone, tell me.

Then I turned in walk mode, the same way with 0.1.3 and with 0.1.4:

- **0.1.3:** where new land came in, huge gray blocks stood in the picture for more than a second. Some reached the top of the screen.
- **0.1.4:** fine stone at once. The skyline had small spikes for a moment.

Stick, ▲, ▼, looking around and "Back" work as before. I tried each one and looked at the pictures. No file of walk mode was changed.

### What I tried and did not keep

| Idea | Result |
| --- | --- |
| Finer voxels near the skyline | No better |
| Coarser stone for the light | Worse |
| Voxels never larger than 2.5 pixels | Worse: more places wait |
| More rays that look ahead: 28 % instead of 18 | No better |
| Twice as many rays for the skyline | No better |
| Flat rays that end as stone after 768 steps | A gray band stood over the hills. I saw it in the picture. So it is 2,048 steps |

### What is still not perfect

- **16 to 23 % blotches in the first second of a sudden fast turn.** Less than a third of before after one second, but not zero. What is left are mostly voxels of 4 pixels, because making new stone has only 0.7 to 1.4 ms of each picture.
- **The skyline is about 3 pixels too high** while you turn fast, for the same reason.

### All tests

- The four still views and four pretend phones: 8 of 8 right on each of three compilers. The pretend phones are: as measured, twice as slow, with a clock that goes up and down, and one that gets hot in the middle.
- The same views with 512 x 1112 pixels: 4 of 4 right.
- Vulkan's own checker found no mistake.
- **Memory:** with the costs of your phone, 9 seconds of fast turning fill 71 of 128 MB, and 9 seconds of walking 84. After that the fast turn had 6.8 % in blotches.
- On a chip that makes stone much faster than yours, the memory got full after 8 to 10 seconds. So there is a new rule: when more than half of the memory is used, new stone gets less time and voxels get larger for a while. Now the worst case ends at 119 of 128 MB after 12 seconds.

### What I will compare in your report

| Line | Run 3 | Hoped for |
| --- | --- | --- |
| Clock, of its best | 51 to 69 % | above 90 % |
| Size | 256 x 560 | 384 x 840 or more |
| Nodes in a ms, in "tree:" | 2,449 to 2,769 | more, as making them is simpler now |
| Blotches, turning fast, after 1 s | not measured on your phone | below 16 % |
| Not seen yet, turning fast | 1.11 % | 0.00 % |

To repeat it: `python3 tests/run.py replay`.

## Run 3: app 0.1.2, 26 December 2026. From your phone, all numbers count

Battery 31 %, battery saver off. You said: *"it does smear but only for the first time it sees something i think, which also i think causes everything to look like blotches when it moves"*.

### In short

- **Your phone holds 120 with the real stone:** 120.1, 120.0 and 119.6 pictures a second in the three moving parts, 99.8 to 100.0 % in time.
- **But only with a small picture.** The app chose 256 x 560 pixels all the time. The plan is 512 x 1112, four times as many.
- **The app said "Is the stone right? NO".** The four still views are right. The NO comes from the last picture of the fast turn, see below.

### Whole pictures, 12 seconds each

| | Looking around | Turning fast | Walking fast |
| --- | --- | --- | --- |
| Pictures a second | 120.1 | 120.0 | 119.6 |
| In time | 100.0 % | 99.9 % | 99.8 % |
| Longest wait | 9 ms | 17 ms | 42 ms |
| Move | 0.50 ms | 0.44 | 0.50 |
| Settle | 1.11 ms | 1.14 | 1.05 |
| Rays | 2.05 ms | 2.29 | 1.98 |
| Light | 0.42 ms | 0.54 | 0.43 |
| New detail | 0.40 ms | 0.59 | 0.48 |
| Colour | 0.25 ms | 0.28 | 0.25 |
| Enlarging | 1.43 ms | 1.63 | 1.43 |
| **Together, of 8.33** | **6.28 ms** | **6.90** | **6.16** |
| Slowest of 100 | 8.39 ms | 9.46 | 7.71 |
| Speed of the chip, of its best | 51 % | 59 % | 69 % |
| Picture size, also the smallest | 256 x 560 | 256 x 560 | 256 x 560 |
| Voxels, up to (the middle of 12 seconds) | 1.1 pixels | 1.4 | 1.4 |
| Pixels that get a ray | 5.2 % | 5.6 % | 5.9 % |
| New nodes in a picture | 457 | 643 | 460 |
| Last picture: shape wrong | 0.05 % | 1.66 % | 1.69 % |
| Last picture: light wrong | 5.25 % | 0.80 % | 2.63 % |
| Last picture: not seen yet | 0.00 % | **1.11 %** | 0.00 % |
| Last picture: still coarse | 8.07 % | **30.55 %** | 11.60 % |
| Memory at the end, of 128 MB | 55 MB | 66 MB | 67 MB |

### Each part alone, 512 x 1112 pixels

The middle value in ms, and in brackets the slowest of 20:

| | An arm's length away | Turning fast | On a hill | Walking fast |
| --- | --- | --- | --- | --- |
| Every ray from zero | 10.15 (10.17) | 69.50 (69.89) | 57.33 (57.40) | 67.68 (68.25) |
| As in 0.1.1 | 7.16 (7.21) | 34.26 (35.08) | 28.46 (29.21) | 32.13 (32.58) |
| **New way, seeing** | **4.96** | **8.37** | **5.02** | **6.58** |
| Of that: move, settle, rays | 1.43, 2.53, 1.00 | 1.14, 2.07, 5.15 | 1.13, 1.99, 1.89 | 1.16, 2.11, 3.32 |
| Light | 0.60 | 0.97 | 0.25 | 0.74 |
| New detail, colour | 0.01, 0.42 | 0.16, 0.42 | 0.03, 0.42 | 0.08, 0.42 |
| **Together, without enlarging** | **6.04** (6.24) | **9.91** (10.77) | **5.75** (5.91) | **7.82** (8.22) |
| Pixels that get a ray | 6.2 % | 7.1 % | 3.5 % | 5.5 % |
| Shape wrong, light wrong | 0.00 %, 0.12 % | 0.01 %, 0.44 % | 0.00 %, 0.31 % | 0.01 %, 0.49 % |
| Not seen yet, still coarse | 0.00 %, 0.00 % | 0.00 %, 0.07 % | 0.00 %, 0.01 % | 0.00 %, 0.10 % |
| Nodes, and per ms | 65,655, 2,449 | 1,407,113, 2,681 | 967,192, 2,769 | 1,144,184, 2,678 |
| Stone ready after | 6.1 s | 3.1 s | 1.8 s | 2.6 s |

Light is where it was hoped to be (1.1 ms). Seeing is 1.4 to 5.7 times faster than in 0.1.1, but not the 1.6 ms of the plan.

### The rest

| What | Measured |
| --- | --- |
| Screen: no wish, 120 wished, fastest mode, held for 8 s | 120.1, 119.3, 120.1 and 120.1 pictures a second, 99.7 to 100.0 % in time |
| The system wakes the app | 119.1 times a second |
| Sums, and sums in shared memory | 124 and 1.24 thousand million a second |
| Reads all over 0.5 MB, all over 32 MB, one after the other | 0.87, 0.04 and 0.22 thousand million a second |
| Copies (of empty memory) | 43.4 GB a second |
| Goose to C, C to machine code | 69 ms and 6 ms, right answer |
| Speed of code built on the phone | 43.9 ms, the same built on a PC 15.0 ms |
| A library file that the app wrote itself | loads |
| Warmth (1 = slows down) | 0.10 at the start, 0.11 before, 0.12 after. It did not slow down |
| Everything | 104 s |

### Why the app said NO

Its rule: the answer is NO when one of these is true.

- In a still view, more than 2 % of the shape or 5 % of the light is wrong. Your highest: 0.01 % and 0.49 %. **Passed.**
- In a still view, more than 0.5 % of the pixels was never seen by a ray. Yours: 0.00 %. **Passed.**
- In the last picture of a moving part, more than 0.5 % was never seen by a ray. Yours in the fast turn: **1.11 %. Not passed.**

So the stone itself is right, and its times do count. The words "see RAYS" were my mistake: they send you to the wrong part of the report.

### Why it smears and looks like blotches

**You were right: it is the first time that something is seen.** I replayed your three moving parts on the test chip, with the same picture of 256 x 560 pixels and with the costs that your phone reported. The replay came close to your phone: 6.5 to 6.8 ms for a picture, rays for 6 to 7 % of the pixels. **The percentages in this part are from the replay, not from your phone.**

The fast turn, at the same place of the way:

| | Waiting for finer stone | Visibly wrong brightness |
| --- | --- | --- |
| First time, after 1 second | 70.9 % | **30.9 %** |
| Second time, 2.7 seconds later | 15.6 % | **3.6 %** |

"Visibly wrong" means: more than 12 of 255 steps of brightness away from the right picture, also from the pixels around.

**1. The blotches are a queue.** New stone starts as coarse blocks. Each pixel needs a new ray for every step finer. When you turn 90 degrees a second, a place is on the screen for only about 25 pictures, and your phone has time for about 6 rays for 100 pixels in each. So most pixels leave the screen before their turn comes. Until then you see the coarse block.

**2. The smear is light that is copied.** A new pixel takes its light from the pixel beside it, and the next one copies that. So shadows are pulled along in the direction of the turn. The wrong places were 37 pixels long across and 23 down.

**3. The small picture makes both larger.** Each of its pixels covers 3.75 x 3.75 points of the picture on the screen.

What I tested, one change at a time, always the first second of the fast turn:

| Change | Visibly wrong |
| --- | --- |
| None, as in 0.1.2 | 30.9 % |
| The old order of new detail, before I changed it | 30.9 % |
| Voxels never larger than 1.4 pixels | 32.0 % |
| Each new place asks the sun itself | 31.2 % |
| Several steps finer in one picture | 27.6 % |
| One ray for 4 x 4 waiting pixels | 25.2 % |
| The chip twice as fast | **12.1 %** |

**So my change of the order is not the cause**, and larger voxels are not either. They are larger at the start than your report shows: up to 4 pixels in the first second of the replay. The 1.4 of your report is the middle of 12 seconds. After half a second the old order was even worse (21.3 % instead of 18.8 %).

### The numbers that looked bad

- **Still coarse, 30.55 % in the fast turn:** the queue from above. These pixels show stone that is less fine than it should be.
- **Not seen yet, 1.11 % in the fast turn:** new pixels that got no ray in that picture, because its time was used up. They show a copy of what is beside them. In the replay, too, some pictures had no time for all of them: in the worst one, 94 of 100 new pixels got their ray.
- **Light wrong, 5.25 % while looking around:** the copied light again. Once it is wrong, it stays for seconds, because old pixels ask the sun only rarely. In the replay after 7 seconds:

| Looking around | Light wrong | Whole picture, calculated |
| --- | --- | --- |
| As in 0.1.2 | 7.75 % | 6.54 ms |
| Each fourth check asks the sun: now every one | 1.74 % | 6.64 ms |
| **Each new place asks the sun itself** | **0.39 %** | 6.67 ms |

### Why the picture was so small

The chip ran at only 51 to 69 % of its best speed. It lowers its speed when it has time to spare, and the app then believed that a larger picture would not fit. So the app and the chip held each other down.

## Version 0.1.2 before your phone had it

**No number in this part is from your phone.** They are from the test chips here, which are made of software. Counts of work are the same on every chip: in run 2 your phone and the test chip counted the same steps. Times are not.

### Was 120 reached on the virtual phone? No

It cannot be reached there. Its screen shows 60 pictures a second at most, and a normal processor plays the graphics chip. This is a full check while this computer was quiet (26 December 2026):

| ms for 128 x 280 pixels | From zero | As in 0.1.1 | New way | With light, new detail and colour |
| --- | --- | --- | --- | --- |
| An arm's length away | 4.35 | 3.38 | **1.82** | 2.42 |
| Standing, turning fast | 39.19 | 19.69 | **3.12** | 3.92 |
| On a hill, 30 m a second | 35.55 | 17.13 | **1.86** | 2.28 |
| Standing, walking fast | 37.81 | 19.83 | **3.58** | 4.31 |

So on the same chip, finding what each pixel sees is 2 to 9 times faster than in 0.1.1.

Whole pictures there, at 8.33 ms for 120:

| | Pictures a second | Whole picture | Of that, enlarging | Shape wrong in the last picture | Not seen yet |
| --- | --- | --- | --- | --- | --- |
| Looking around | 16.1 | 43.14 ms | 17.49 ms | 0.59 % | 0.00 % |
| Turning fast | 14.9 | 48.16 ms | 15.91 ms | 2.74 % | 0.00 % |
| Walking fast | 18.0 | 35.19 ms | 15.52 ms | 1.31 % | 0.00 % |

Enlarging the picture to the screen alone takes about twice as long there as a whole picture may take. On your phone it took 0.57 ms.

**These times change a lot with what else this computer does.** After that run I only changed the order in which new detail is made. The two full checks of the final version ran while other work took up to a quarter of this computer's time: 5 to 7 pictures a second, 79 to 119 ms for a whole picture. Seeing took 7.34 and 10.38 ms at most, and the way of 0.1.1 took 52.88 and 65.78 ms. In every check the stone was right, and 0.00 % was not seen yet.

### The work, counted at the size of your phone

512 x 1112 pixels. Reads of the stone's tree for one picture:

| View | 0.1.1, seeing | 0.1.2, seeing | 0.1.2, light | Pixels that get a ray | Pixels that ask the sun |
| --- | --- | --- | --- | --- | --- |
| An arm's length away | 11.5 million | 0.3 to 0.4 million | 0.6 million | 5 to 7 % | 0.5 % |
| Standing, turning fast | 23.2 million | 2.6 to 2.7 million | 1.1 to 1.4 million | 8 to 9 % | 1.1 to 1.5 % |
| On a hill, 30 m a second | not counted | 0.5 to 0.6 million | 0.2 to 0.3 million | 3 to 4 % | 0.3 to 0.4 % |
| Standing, walking fast | 21.1 million | 1.1 to 1.2 million | 0.5 to 0.8 million | 6 to 7 % | 0.5 to 0.8 % |

Two numbers stand for new land and for land that was seen before. In 0.1.1 the light came on top, too: one ray for 8 pixels.

Not in this table: moving and settling. They do a fixed small job for every pixel. On your phone they took 3.1 to 4.0 ms at this size, as run 3 shows.

### Is the picture right?

Compared with a picture where every pixel gets its own ray from zero. "Wrong" means: more than one pixel away from where it should be. Land that was seen before, 512 x 1112 pixels:

| View | Shape wrong | Light wrong |
| --- | --- | --- |
| An arm's length away | 0.00 % | 0.06 % |
| Standing, turning fast | 0.02 % | 0.26 % |
| On a hill, 30 m a second | 0.00 % | 0.15 % |
| Standing, walking fast | 0.01 % | 0.27 % |

- **When you turn fast into land that was never seen**, the edge where it comes in is coarser for a moment. Counted with the speed of your phone, 90 degrees a second, voxels of 4 pixels:

| After | Shape wrong at first | Now |
| --- | --- | --- |
| 0.2 seconds | 16.9 % | 7.7 % |
| 0.45 seconds | 5.1 % | 4.2 % |
| 0.7 seconds | 5.9 % | 5.9 % |
| 0.9 seconds | 7.5 % | 7.5 % |

Two changes halved the first moment: the coarsest places get their new detail first, and voxels get larger at once when too much is asked for.

- In no view was a pixel gray or empty.
- All tests give the right picture on three different compilers, and Vulkan's own checker found no mistake.

### New detail and memory

New detail may take 0.8 ms of a picture. With the speed of your phone (up to 2,829 nodes in a millisecond) the test chip counted for 12 seconds of each part:

| | Voxels, on average | Memory at the end |
| --- | --- | --- |
| Looking around | 1.2 pixels | 86 of 128 MB |
| Turning fast | 2.2 pixels, in the first 2 seconds 3.2 | 103 of 128 MB |
| Walking fast | 2.2 pixels | 108 of 128 MB |

So while you walk or turn fast into new land, the stone is a little blockier than one pixel. If the memory should get full earlier on your phone, the app ends that part before, and the report says so. The check of the last picture makes its own new stone, so it always has room. It needed 6 to 33 MB for that.

### What went wrong on the way

- **A compiler trap.** One loop in the new light was translated wrongly for the test chip: 3 to 20 of 100 pixels had wrong light. The same source was right on another compiler. It is written without a loop now, and all three agree.
- **The control took too much away.** On a chip that is far too slow it cut the rays so much that most of the picture was not seen yet. Now the rays for new places come first, whatever it costs.
- **Going several levels deeper in one picture** where new land comes in helped only a little (7.3 % instead of 7.7 % after 0.2 seconds, 4.3 instead of 7.5 after 0.9) and took about 15 % more memory. Taken out again.
- **The memory could get full** in the middle of a test. Then one large gray block covers the view. Each part starts with an empty memory now, and ends before it is full.

## Run 2: app 0.1.1, 26 December 2026. All numbers count

Battery 37 %, battery saver off. Installed over 0.1.0. The report: *"Is the stone on the picture right? YES"*.

### In short

- **The gray picture is repaired on your phone.** All four views show the right stone.
- **The screen shows a true 120.1** again, 100.0 % in time.
- **The rays are far too slow.** The best way takes up to 34.88 ms. The plan hoped for 1.6 ms.
- **A whole picture takes 40.41 ms** instead of 8.33. So you saw 25.1 pictures a second, and none came in time for 120.

### The cause of the gray, found

The app tried the old ways again on your phone and counted the nodes of the tree after six rounds. 7 or more is right:

| Way | Nodes |
| --- | --- |
| Now (0.1.1) | 7 |
| As in 0.1.0 | **2** |
| Only the size in the top bits | **2** |
| Only the two names for one memory | 7 |

**It was the packed number.** 0.1.0 stored the size of a node in the top 4 bits of a number, beside its address. On your chip that alone stops the tree at its second node. The two names were innocent. The size now lies in the low 4 bits.

Why the chip's driver gets it wrong, the report does not show. The same happens here when the top bit is read as a minus sign, so that is my best guess.

### Rays, in ms for 512 x 1112 pixels

The middle value, and in brackets the slowest of 20:

| View | From zero | Last picture, 4 x 4 | Last picture, 2 x 2 | Boxes |
| --- | --- | --- | --- | --- |
| An arm's length away | 10.11 (10.12) | **7.08** (7.16) | 9.30 (9.34) | 10.99 (11.23) |
| Standing, turning fast | 69.30 (69.74) | **34.88** (38.84) | 43.03 (44.25) | 79.16 (81.36) |
| On a hill, 30 m a second | 57.46 (57.67) | **29.28** (29.96) | 35.62 (36.51) | 60.24 (60.99) |
| Standing, walking fast | 67.63 (68.09) | **32.73** (33.30) | 41.32 (42.23) | 73.63 (76.70) |

| View | Steps from zero | Steps, 4 x 4 | Steps, 2 x 2 | Pixels that differ, at most | Sky |
| --- | --- | --- | --- | --- | --- |
| An arm's length away | 15.4 | 4.5 | 4.2 | 0.000 % | 0 % |
| Standing, turning fast | 105.5 | 27.4 | 21.3 | 0.004 %, boxes 0.108 % | 32 % |
| On a hill, 30 m a second | 88.4 | 22.4 | 16.7 | 0.051 %, boxes 0.060 % | 37 % |
| Standing, walking fast | 103.5 | 24.5 | 18.6 | 0.005 %, boxes 0.076 % | 32 % |

### Making the stone

| View | Nodes | Time on the chip | Memory | Ready after |
| --- | --- | --- | --- | --- |
| An arm's length away | 65,656 | 25.2 ms | 2 MB | 2.0 s |
| Standing, turning fast | 1,409,344 | 512.5 ms | 46 MB | 13.9 s |
| On a hill, 30 m a second | 968,778 | 342.4 ms | 33 MB | 11.2 s |
| Standing, walking fast | 1,144,474 | 416.4 ms | 37 MB | 11.3 s |

That is 2,611 to 2,829 nodes in a millisecond. **Making new detail is fast enough:** 0.10 ms in each picture, where the plan allowed 0.5.

### A whole picture, 40 seconds long

| Part | Measured | The plan |
| --- | --- | --- |
| Find what each pixel sees | 31.62 ms | 1.6 |
| Make new detail | 0.10 ms | 0.5 |
| Light rays, one for 8 pixels | 6.69 ms | 1.1 |
| Colour and enlarging | 0.43 + 0.57 ms | 1.1 |
| **Together** | **40.41 ms** | 8.33 for everything |

- First 5 seconds 40.27 ms, last 5 seconds 39.45 ms, slowest of 100 pictures 46.01 ms.
- 25.1 pictures a second from the beginning to the end, 0.0 % in time. Longest wait 50 ms.
- 2,262,210 new nodes on the way.
- Warmth 0.34 at the start, 0.33 before, 0.33 after (1 = slows down). It did not slow down.
- Alone, the light rays took 7.29 ms.

### The rest

| What | Measured |
| --- | --- |
| Screen: no wish, 120 wished, fastest mode, held for 8 s | each 120.1 pictures a second, 100.0 % in time |
| The system wakes the app | 119.6 times a second |
| Sums, and sums in shared memory | 124 and 3.15 thousand million a second |
| Reads all over 0.5 MB, all over 32 MB, one after the other | 0.72, 0.05 and 0.21 thousand million a second |
| Copies (of empty memory) | 43.4 GB a second |
| Goose to C, C to machine code | 72 ms and 6 ms, right answer |
| Speed of code built on the phone | 58.1 ms, the same built on a PC 21.0 ms. So 2.8 times slower, as in run 1 |
| A library file that the app wrote itself | loads |
| Everything | 128 s |

### What it means

**The rays read too much memory.** In the outdoor views one ray needs 32 to 41 reads (4 x 4). That is 18 to 23 million for a picture. Your chip did 0.6 to 1.8 thousand million in a second, depending on the view and the way. So in 1.6 ms there is room for 2 to 5 reads for each pixel.

The way out is not faster code for the same work. It is **less work**. These counts were made on the test chip here, with the same views:

| Count | An arm's length away | Turning fast | Walking fast |
| --- | --- | --- | --- |
| Pixels that were already visible in the picture before | 99.7 % | 96.7 % | 99.9 % |
| Reads for each ray, 4 x 4 | 20.2 | 40.8 | 37.1 |
| Of these, only for the way down from the root | 15.2 | 9.3 | 9.3 |
| Reads for one picture | 11.5 million | 23.2 million | 21.1 million |
| The same with voxels of 4 pixels | 9.7 million | 16.6 million | 14.7 million |
| The same, and a picture of 288 x 624: the lowest setting | not counted | 5.4 million | 4.8 million |

"Already visible" means: the same place, to 3 %, was in one of the 3 x 3 pixels around it, 1/120 second before.

What follows from this: [Stage 0, second part](08-STAGES.md#stage-0-second-part-speed).

To count again, in the source of version 0.1.1: `patch -p1 < evidence/counts.patch` in a copy of the source, then `python3 tests/run.py 512 1`. The first number is the width of the picture (512 or 288), the second one the view (0 to 3).

## Run 1: app 0.1.0, 26 December 2026. Only some numbers count

Battery 7 %, battery saver off. You said: *"yes it looked smoother, but at the parts where it was making rays or the image i only saw gray no image"*.

### In short

- **The screen shows a true 120.** That was the largest risk of the whole plan.
- **Your phone builds and runs its own code.** Mods can work.
- **The rays were not measured.** The gray picture was a mistake in my app. There was no stone, so the rays had nothing to do.

### These numbers count

| What | Measured |
| --- | --- |
| Screen, 120 wished, held for 8 s without touching | 120.1 pictures a second, 100.0 % in time |
| Screen without any wish | 119.7 pictures a second, 99.7 % in time |
| The system wakes the app | 119.6 times a second |
| Goose to C, on the phone | 120 ms |
| C to machine code, on the phone | 13 ms, and the answer was right |
| Speed of code built on the phone | 46.3 ms. The same code built on a PC: 16.7 ms on the same phone. So 2.8 times slower |
| A library file that the app wrote itself | loads |
| Sums | 124 thousand million a second |
| Sums in shared memory | 3.15 thousand million a second |
| Reads from places all over 0.5 MB, all over 32 MB, one after the other | 0.82, 0.08 and 0.22 thousand million a second |
| Copies (of empty memory) | 43.4 GB a second |
| Colour and enlarging, chip busy | 0.42 and 0.56 ms |
| The same while the whole picture ran at 120 | 1.34 and 1.75 ms |
| Warmth before and after 40 s (1 = slows down) | 0.29 and 0.28 |

The two lines about colour and enlarging do the same work at different speeds. My reading: the phone lets the chip run slower when it has time to spare. Run 2 fits to that: with a busy chip they took 0.43 and 0.57 ms again.

### These numbers do not count

| What the report said | Why it says nothing |
| --- | --- |
| Tracing from zero 0.42 ms, from the last picture 0.78 to 0.84 (4 x 4) and 0.67 to 0.74 (2 x 2), boxes 1.25 to 1.29 | The rays made 0.0 steps. The right number is 15 to 102 |
| One light ray for 8 pixels 0.16 ms, seeing 2.37 ms, new detail 0.02 ms | The same: there was no stone |
| A whole picture 5.73 ms of 8.33, slowest of 100 13.72 | Most of its parts had nothing to do |
| 88.5 pictures a second in the whole picture | A counting mistake, see below. The last 1,200 pictures came at 119.5 a second |

**Why gray?** The tree of the stone ended after 2 nodes. The right one has 65,656 and more. Every ray stopped at once at the same huge cell, so every pixel got the same gray.

- On this computer the same app makes the whole stone. When I put a fault into the making of the second node on purpose, I get the numbers of your report exactly: 2 nodes, 0.0 steps, 0 % sky, in all four views. On the virtual phone the whole picture is then one single gray. Without the fault it has 172 different brightnesses, and a third of it is black sky.
- Two things in my code could do this on your chip: a packed number that uses its top bits, and one memory with two names. Version 0.1.1 has neither. **Run 2 showed that it was the packed number.**
- The report should have noticed it, and it praised an empty picture instead. Version 0.1.1 compares each view with what is right, and says so.

**Why 88.5?** The phone tells the app a little later when a picture was shown. The app counted five old pictures, the oldest from about 14 seconds before this part began. That pulled the average down. It was not the low battery: 99.6 % of the pictures came in time, which cannot be true at 88.5 a second.
