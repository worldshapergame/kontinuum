# The numbers of Stage 1

Version 0.2.0, "The endless stone". It waits for your phone. [How to play it, and how it works](13-THE-ENDLESS-STONE.md).

**No number in this part is from your phone.** They are from the test chip here, which is made of software, and from the virtual phone.

- **Counts of work**, **how right a picture is** and **the size of the file** are the same on every chip.
- **Times** are calculated: the counted work, times what your phone needed for each piece of it in run 3. They hold only if the chip runs at full speed. Ten minutes, warmth and how the fingers feel cannot be calculated.

## In short

| Goal of Stage 1 | Measured or calculated here |
| --- | --- |
| 120 pictures a second | Calculated: 6.0 to 7.6 ms for a picture, of 8.33. 0 to 1.1 % come later |
| ... after ten minutes | **Not known.** Ten minutes of play on the virtual phone: no crash, the app stayed at 25 to 27 MB of its own memory |
| The zoom has no end | From 10^-259 m above the stone to 10^37 m. The picture was compared at six sizes, from 10^-250 to 10^21 m |
| No loading | The place is there at once and gets finer while you look |
| The file is a few KB | 50 bytes untouched, 8,056 bytes after 60 long strokes |

## Time for a picture, calculated

The picture is 384 x 840, as in 0.1.4. 2.4 seconds of each, with bounced light.

| | A picture | Slowest of 100 | Later than 8.33 ms |
| --- | --- | --- | --- |
| Zooming in, as fast as it gets | 7.64 ms | 8.30 ms | 1.1 % |
| Zooming out, as fast as it gets | 7.62 ms | 8.24 ms | 0.4 % |
| Pulling and turning | 7.47 ms | 8.13 ms | 0 % |
| Carving | 6.05 ms | 8.32 ms | 1.1 % |
| Standing in a cave | 6.30 ms | 7.63 ms | 0 % |

This is tight. A zoom fills the whole picture with new places, so the zoom buttons slow down when pictures take too long: here to about half of their full speed. At 45 % of the chip's speed, as in run 3, 120 would not hold with this picture size.

## Is the land right at every size?

Compared with a picture where every pixel got its own ray from zero. Shape: the depth is more than 3 % off.

| The stone is so far away | Standing still, wrong shape | At the end of a zoom in | Of a zoom out |
| --- | --- | --- | --- |
| 10^-12 m | 0.03 % | 4.7 % | 1.2 % |
| 10^-90 m | 0.7 % | 2.8 % | 4.0 % |
| 10^-250 m | 0 % | 2.5 % | 0 % |
| 3,000 km | 0 % | 0 % | 0 % |
| 10^9 m | 0 % | 0 % | 0 % |
| 10^21 m | 0 % | 0 % | 0 % |

- While it moves, the wrong ones are mostly far ground that is still coarse. They get right when you stop.
- **At 10^-90 m the view needs about a second to get ready.** The sun is low there, and its rays cross hills of 90 sizes.
- Long numbers against short ones: 0.02 units beside at most. A pixel is 3 units. The slowest place took 2.3 ms on this computer, and that happens in 49 of 18,000 pictures.

## Is the hand right?

After 24 strokes the picture is compared with one where all stone was made anew with the same strokes.

| At | Wrong shape | Wrong light |
| --- | --- | --- |
| 1.7 m | 0.02 % | 0.2 % |
| 10^-20 m | 0.05 % | 0.1 % |
| 3,000 km | 0 % | 0.2 % |
| 10^-100 m | 0.4 % | 0.2 % |

- Strokes that got too small to be seen, and then came near again: 1.6 % wrong shape, right after the zoom.
- **A mistake that this found:** in the rounded edge where two strokes meet, the zoom ended at 10^-17 m, and from 10^-12 m on the picture was wrong. Now the picture lies within 2.1 pixels of the exact land in all four edges tested, down to 10^-120 m. The long numbers alone go down into 24 edges to 10^-259 m.

## Is the light right?

Compared with a slow program that follows every path to its end, up to 8 bounces. In full sun a surface gets 2.2, under a sky that is white everywhere 1. After 2 seconds, and in the deep place after 6.

| Where | Bounced light here | Right | Patches beside it, on average |
| --- | --- | --- | --- |
| On the open ground | 0.0155 | 0.0121 | 26 % |
| In a carved cave with low sun | 0.0406 | 0.0395 | 21 % |
| In a place of 10^-12 m | 0.108 | 0.106 | 2 % |
| The furnace: white stone, white sky. All must be 1 | 0.971 | 0.999 | 3 % |

**Honest:** single patches of 8 x 8 pixels are still off by a quarter where little light comes. On open ground the bounced light is 28 % too bright. It is about a hundredth of the light in the sun, so it only shows in shadows.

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

Its graphics chip is made of software and shows 6 to 15 pictures a second. So it says nothing about speed, only whether it works.

| What | Result |
| --- | --- |
| Start, zoom in, carve, add | Works |
| Force the app to stop, open it again | The same view and strokes, the file has 118 bytes both times |
| Zoom out to 0.15 light years, then Go home | Works. Out there a thin ring marks the moon |
| Two fingers: apart, together, turned, both up or down | Works |
| Two fingers while Carve is chosen | They zoom and do not draw |
| Ten minutes of 123 random moves, zooms and strokes | No crash. Memory of the app 25 to 27 MB. The file grew from 48 bytes to 1.7 KB |
| Walk around, from Stage 0 | Works: looking around, and walking with the stick |
| The check, from Stage 0 | Runs to its end |

The ten minutes ran with a version from an hour before the last one. Since then the rounded edges, the kept shaders and the push out of new stone were added.

The start took about 5 seconds there, and "Getting ready" stands on the screen meanwhile. Most of it is translating the programs for the chip. They are kept in a file now, so that a second start should be faster. The virtual phone cannot show that, because its chip does not hand out what it translated.

## What went wrong on the way

- **The zoom ended in rounded edges** at 10^-17 m, see above. All earlier tests missed it, because they went down beside the edge.
- **A large stroke cost up to 81,000 new pieces of the tree at once**, about 15 to 30 ms on your phone. Now each picture has a budget for it.
- **After a zoom, single light grains stayed in the black sky.** They are asked again now.
- **The first picture of a deep place was dark for half a second**, until light from far hills was known. Now it is worked out before the first picture.
- **Closing the app showed the crash page** at the next start. Android reports that a person closed it, and the app looks at that now.
- **The ring around the moon vanished** beyond a thousand million light years: a number was too large for the chip.

## All tests

| Command | What | Result |
| --- | --- | --- |
| `tests/run.py` | The four views of Stage 0, four pretend phones | all right |
| `tests/run.py large` | The four views in the size of the phone | all right |
| `tests/run.py large 8 9 10` | The memory of the check | not run again with this version, but with the one after it |
| `tests/run.py replay` | The check with the times of run 3 | the same |
| `tests/run.py endless` | Zoom and memory | all right |
| `tests/run.py hand` | Strokes and the file | all right |
| `tests/run.py light` | Bounced light | all right |
| `tests/run.py game` | Time for a picture, calculated | all right |
| `tests/run.py checked` | Vulkan's own checker | the same |
| `tests/run.py newer`, `swift` | Two other software chips | the same |
| `tests/phone.py play`, `fingers` | Playing on the virtual phone | all right |

## What I need from your phone

Ten minutes of play, then **Menu**, **Copy report**. [The steps](08-STAGES.md#your-part-2). I will look at: pictures a second in each minute, how many came late, the warmth, the clock of the chip, how full the memory is, and how long the first picture took.
