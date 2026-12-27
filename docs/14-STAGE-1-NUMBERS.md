# The numbers of Stage 1

Version 0.2.0, "The endless stone". It waits for your phone. [How to play it, and how it works](13-THE-ENDLESS-STONE.md).

**No number in this part is from your phone.** They are from the test chip here, which is made of software, and from the virtual phone.

- **Counts of work**, **how right a picture is** and **the size of the file** are the same on every chip.
- **Times** are calculated: the counted work, times what your phone needed for each piece of it in run 3. They hold only if the chip runs at full speed. Ten minutes, warmth and how the fingers feel cannot be calculated.

## In short

| Goal of Stage 1 | Measured or calculated here |
| --- | --- |
| 120 pictures a second | Calculated: 6.4 to 7.5 ms for a picture, of 8.33. None came later, except when you zoom out right after the start: there 1.4 % |
| ... after ten minutes | **Not known.** Ten minutes of play on the virtual phone: no crash, the app stayed at 38 to 41 MB of its own memory |
| The zoom has no end | From 10^-259 m above the stone to 10^37 m. The picture was compared at six sizes, from 10^-250 to 10^21 m |
| No loading | None while you play: a place is there at once and gets finer while you look. Only the start shows "Getting ready" for some seconds |
| The file is a few KB | 50 bytes untouched, 8,056 bytes after 60 long strokes |

## Time for a picture, calculated

The picture is 384 x 840, as in 0.1.4. 2.4 seconds of each, with bounced light.

| | A picture | Slowest of 100 | Later than 8.33 ms |
| --- | --- | --- | --- |
| Zooming in, as fast as it gets | 7.42 ms | 8.04 ms | 0 % |
| Zooming out, as fast as it gets | 7.38 ms | 8.13 ms | 0 % |
| The same for 6 seconds | 7.39 ms | 8.06 ms | 0 % |
| Pulling and turning | 7.50 ms | 8.15 ms | 0 % |
| Carving | 6.63 ms | 8.01 ms | 0 % |
| Standing in a cave | 6.43 ms | 7.40 ms | 0 % |

**This is tight.** A zoom fills the whole picture with new places, so the zoom buttons slow down when pictures take too long: here to about half of their full speed on the way in and 30 % on the way out. So it cannot be faster at this picture size.

If you zoom at once after the start, while the stone is still being made: none late on the way in, 1.4 % on the way out. That is about four pictures, right at the beginning.

At 45 % of the chip's speed, as in run 3, 120 would not hold with this picture size.

## Is the land right at every size?

Compared with a picture where every pixel got its own ray from zero. Shape: the depth is more than 3 % off.

| The stone is so far away | Standing still, wrong shape | At the end of a zoom in | Of a zoom out |
| --- | --- | --- | --- |
| 10^-12 m | 0 % | 2.1 % | 0.7 % |
| 10^-90 m | 0.3 % | 0.7 % | 2.0 % |
| 10^-250 m | 0 % | 0.03 % | 0 % |
| 3,000 km | 0 % | 0 % | 0.1 % |
| 10^9 m | 0 % | 0 % | 0 % |
| 10^21 m | 0 % | 0 % | 0 % |

- While it moves, the wrong ones are mostly far ground that is still coarse. They get right when you stop.
- **At 10^-90 m the view needs about a second to get ready.** The sun is low there, and its rays cross hills of 90 sizes.
- Long numbers against short ones: 0.02 units beside at most. A pixel is 3 units. The slowest place took 3.2 ms on this computer, and that happens in 49 of 18,000 pictures.

## How right is the picture while it moves?

The last picture after 2.4 seconds of moving, compared with the right one. Wrong shape, and patches of 8 x 8 pixels that are too bright or too dark. "First" is how Stage 1 was before the repair of 0.1.8, "with 0.1.8" is with that repair, "now" is this version:

| | Shape, first | with 0.1.8 | now | Patches, first | with 0.1.8 | now |
| --- | --- | --- | --- | --- | --- | --- |
| Zooming in | 56 % | 5.4 % | **3.0 %** | 40 % | 3.4 % | **1.2 %** |
| Zooming out | 29 % | 7.6 % | **3.2 %** | 11 % | 4.9 % | **0.3 %** |
| Zooming out for 6 seconds | | | **4.1 %** | | | **1.9 %** |
| Pulling and turning | 22 % | 4.7 % | **2.4 %** | 18 % | 7.1 % | **4.0 %** |
| Carving | 11 % | 5.2 % | **3.3 %** | 13 % | 14 % | **7.7 %** |
| Half a second after carving | | | **2.3 %** | | | **4.3 %** |
| Standing in a cave | | 0.4 % | **0.04 %** | | 2.5 % | **1.9 %** |

- **What 0.1.8 brought:** a ray goes on to the true ground, and small gaps are filled by the rule that makes the ground. Each ray does more work for that, so the zoom buttons slow down more.
- **What came on top:** copies are never carried on, a ray goes on over the crest of a hill, and carved stone is asked again until it is fine. [Why](#what-went-wrong-on-the-way).
- Where the hand has changed the ground, the rule does not know the ground. There a ray still ends at the voxel. So the edge of a fresh groove is jagged for a moment.
- Two runs differ a little, by up to 2 in the columns for patches. One patch is 0.3 %.

**Walk mode is as clean as in 0.1.8.** Replay with the times of your phone from run 3, small blotches of 4 x 4 pixels:

| | 0.1.8 | 0.2.0 | A picture, 0.2.0 | Slowest of 100 |
| --- | --- | --- | --- | --- |
| Standing still | 0.5 % | 0.02 % | 6.56 ms | 7.22 ms |
| Slow, 0.9 m/s | 2.1 % | 2.1 % | 6.67 ms | 7.34 ms |
| Jog, 2.5 m/s | 2.8 % | 2.7 % | 6.84 ms | 7.34 ms |
| Sprint, 8 m/s | 2.8 % | 2.4 % | 6.93 ms | 7.53 ms |
| Looking around, after 2 s | 4.9 % | 4.6 % | 6.80 ms | 7.47 ms |
| Turning fast | 5.6 % | 5.0 % | 7.58 ms | 8.05 ms |

No picture was later than 8.33 ms there. A picture takes up to half a millisecond longer than before the last repairs, because a ray does more work.

## Is the hand right?

After 24 strokes the picture is compared with one where all stone was made anew with the same strokes.

| At | Wrong shape | Wrong light |
| --- | --- | --- |
| 1.7 m | 0.04 % | 0.1 % |
| 10^-20 m | 0.06 % | 0.06 % |
| 3,000 km | 0 % | 0.01 % |
| 10^-100 m | 0.4 % | 0.1 % |

- Strokes that got too small to be seen, and then came near again: 0.6 % wrong shape, right after the zoom.
- **A mistake that this found:** in the rounded edge where two strokes meet, the zoom ended at 10^-17 m, and from 10^-12 m on the picture was wrong. Now the picture lies within 2.1 pixels of the exact land in all four edges tested, down to 10^-120 m. The long numbers alone go down into 24 edges to 10^-259 m.

## Is the light right?

Compared with a slow program that follows every path to its end, up to 8 bounces. In full sun a surface gets 2.2, under a sky that is white everywhere 1. After 2 seconds, and in the deep place after 6.

| Where | Bounced light here | Right | Patches beside it, on average |
| --- | --- | --- | --- |
| On the open ground | 0.0151 | 0.0120 | 26 % |
| In a carved cave with low sun | 0.0391 | 0.0399 | 21 % |
| In a place of 10^-12 m | 0.103 | 0.103 | 1 % |
| The furnace: white stone, white sky. All must be 1 | 0.971 | 0.999 | 3 % |

**Honest:** single patches of 8 x 8 pixels are still off by a quarter where little light comes. On open ground the bounced light is 26 % too bright. It is about a hundredth of the light in the sun, so it only shows in shadows.

## The kosmos file

| After | Bytes |
| --- | --- |
| Nothing | 50 |
| 10 finger strokes, 1.7 m away | 1,756 |
| 10 more, 4 mm away | 3,373 |
| 10 more, 10^-9 m away | 4,489 |
| 10 more, 10^-40 m away | 5,740 |
| 10 more, 200 m away | 7,187 |
| 10 more, 1,000 km away | 8,056 |

Opened again, all 1,830 pieces are the same to the last bit. Every broken file in the test was refused: each byte changed once, and the file cut off at 40 places.

## Played on the virtual phone

Its graphics chip is made of software and shows 4 to 15 pictures a second. So it says nothing about speed, only whether it works.

| What | Result |
| --- | --- |
| Start, zoom in, carve, add | Works |
| Force the app to stop, open it again | The same view and strokes, the file has 104 bytes both times |
| Zoom out to 23 million km, then Go home | Works. Out there a thin ring marks the moon. The version before was taken out to 0.9 light years |
| Two fingers: apart, together, turned, both up or down | Works |
| Two fingers while Carve is chosen | They zoom and do not draw |
| Ten minutes of 108 random moves, zooms and strokes, while this computer was busy with other tests, too | No crash. Memory of the app 38 to 41 MB. The file grew from 48 bytes to 1.3 KB. In the version before, the same went down to 10^-32 m |
| Walk around, from Stage 0 | Works: looking around, and walking with the stick |
| The check, from Stage 0 | Works to its end. The stone is right, and walking is clean: small blotches at worst 3.5 %, with the work held to what your phone has time for |
| Leave the check in the middle, come back, start again | Works |

**While zooming out** the lower edge is clean now. In the version before, a coarse or bright patch grew there. The skyline is a little uneven while it moves, and now and then a single grain hangs above it for some pictures. That was seen at 5 pictures a second. At 120 it should be gone in a small part of a second. Please look at it on your phone.

The start took about 5 seconds there, and "Getting ready" stands on the screen meanwhile. Most of it is translating the programs for the chip. They are kept in a file now, so that a second start should be faster. The virtual phone cannot show that, because its chip does not hand out what it translated.

## What went wrong on the way

- **The zoom ended in rounded edges** at 10^-17 m, see above. All earlier tests missed it, because they went down beside the edge.
- **A large stroke cost up to 81,000 new pieces of the tree at once**, about 15 to 30 ms on your phone. Now each picture has a budget for it.
- **After a zoom, single light grains stayed in the black sky.** They are asked again now.
- **The first picture of a deep place was dark for half a second**, until light from far hills was known. Now it is worked out before the first picture.
- **A smooth bright patch that grew from the lower edge while zooming out.** After 4.8 seconds it covered 13 % of the picture, and its points lay far below the ground. Two mistakes together: new pixels in the lowest row asked the pixel below for the ground, and that one is outside of the picture. And where no ground was found, the copy of a neighbour was carried on like a true point, and then copied again. Both came from 0.1.8. **They are still in it, also on `main`.** Here both are repaired (`across` and `GUESS` in `shaders/settle.comp`, `GUESS` in `shaders/fill.comp`). With the first mistake put back on purpose, 7 to 44 wrong pixels are left instead of 3,442.
- **Thin streaks above hills, and a skyline 2 to 4 pixels too high.** Nine of ten came from rays that ended in the air, at a coarse voxel above a crest. Now such a ray goes on (`shaders/see.glsl`). And single points climbed half a pixel in each picture. Now they may not do that at a crest.
- **A fresh groove stayed coarse for more than a second.** While a finger draws, voxels are up to 4 pixels large. Pixels in the groove counted as done, so nobody looked again. Now they do. Half a second after the finger was lifted, 8.3 % of the patches were wrong, and now 4.3 %.
- **Closing the app showed the crash page** at the next start. Android reports that a person closed it, and the app looks at that now.
- **The ring around the moon vanished** beyond a thousand million light years: a number was too large for the chip.

## All tests

| Command | What | Result |
| --- | --- | --- |
| `tests/run.py` | The four views of Stage 0, four pretend phones | all right |
| `tests/run.py large` | The four views in the size of the phone | all right |
| `tests/run.py large 8 9 10` | The memory of the check | all right |
| `tests/run.py replay`, also with 410 510 610 710 | The check with the times of run 3, and walking | all right |
| `tests/run.py endless` | Zoom and memory | all right |
| `tests/run.py hand` | Strokes and the file | all right |
| `tests/run.py light` | Bounced light | all right |
| `tests/run.py game` | Time for a picture, calculated, and how right the last one is. New: 6 seconds of zooming out, half a second after carving, and points that hang above or lie below the ground | all right |
| `tests/run.py checked` | Vulkan's own checker | all right, not one complaint |
| `tests/run.py newer`, `swift` | Two other software chips | all right |
| `tests/phone.py play`, `fingers`, `check`, `leave` | On the virtual phone | all right |

## What I need from your phone

Ten minutes of play, then **Menu**, **Copy report**. [The steps](08-STAGES.md#your-part-2). I will look at: pictures a second in each minute, how many came late, the warmth, the clock of the chip, how full the memory is, and how long the first picture took.
