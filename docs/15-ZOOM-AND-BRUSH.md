# Zoom and brush: no smear, no black

You played version 0.2.2 on your phone and said: *"theres still heavy smearing mostly with zoom and a sort of black smearing of black pixels that appear when i carve"*. This page says what was wrong, what version 0.2.3 does now, and what I measured.

**This page was not the whole truth.** Between ridges the zoom of 0.2.3 still smeared, and my tests did not look there. [0.2.4 repairs that](16-SKY-WHILE-ZOOMING.md).

**The numbers from your phone are yours. All others on this page are not from a phone.** They come from the test chip here, with the time calculated from the costs of your phone.

## What your report showed

- **The false stone in the sky was gone:** 0.00 %.
- **But the pictures came late:** 59 to 108 pictures a second, and only 34 to 91 % of them in time.
- **The picture was as small as it can get,** about 225 pixels wide.
- Your kosmos had **118 strokes with 1,353 pieces**. All my tests before had less than ten strokes.

So I made a test place with 133 strokes, half of them on the same spot. There, 0.2.2 does the same here as on your phone: it is late, small, smeared and black.

## What was wrong

**1. The black pixels: a ray gave up.** Where you add a ridge and later carve it away again, the rule still knows the ridge. A ray that came near it made its smallest steps, as if the ridge were still there. After ten rounds it gave up, and the app took that for "nothing here, so it is sky". The sky is black. And old sky is asked again least of all, so the black stayed for seconds.

**2. Black specks on the sunny side of a groove: a light ray took the box for the stone.** The app keeps the stone in cells. A cell is only a box around its stone, for light rays 4 pixels wide and more. A ray from your eye asks the rule if the stone is really there. A light ray did not: when it touched the box, there was shadow. Where the sun just grazes the wall of a groove, some light rays touched a box and the ones beside them did not. So dark specks stood all over the lit side, as soon as you carved, also with a single stroke. I found this only at the very end, in a picture of the test phone. My numbers had it, but I had called it "a little shade".

**3. Many strokes were far too expensive.** Each ray and each new cell asked nearly all strokes around it, one after the other. At the test place, a ray took 19 times as long as on bare ground, and a cell 25 times. So there was no time left for the rest.

**4. The zoom smear: new pixels were only mixed from their neighbours.** When you zoom in, about every seventh pixel of a picture is new. The rule of the ground can say exactly what is there. That is cheap. But the control kept up to half of the time for rays at the skyline that nobody needed. So there was "no time" for the rule, and new pixels became the middle between their neighbours. After a second nearly the whole picture was made of such pixels.

**5. "Not sure" was catching.** A pixel beside a bad pixel was marked as bad, too, even if the rule had given it the right value. In the zoom, four of five pixels had this mark after a second. Nobody can repair so many.

**6. In grooves every new pixel asked for its own sunlight,** each with a whole new ray. Where everything is carved, these were more rays than any picture has time for.

**7. White places when you zoom out of a deep groove.** A new place was always guessed as "in the sun". Deep in a groove that is wrong.

## What is different now

- **Below the horizon nothing can be black sky.** There the whole planet is behind the ray, so it must end at stone. If a ray does not find it, the pixel keeps what it showed, and the next picture asks again. (`only_stone` in `src/kosmos.goose`, `shaders/ray.comp`)
- **A light ray asks the rule, too.** The rule leads it away from its own stone. Farther on, when it touches a cell, it asks if stone is really there, and if not, it goes on behind it. The edge of a shadow is one clean line now. The rule also knows the stone that is not ready yet. So right after a zoom, light is no longer a guess near the ground. (`light_ray` in `shaders/sun.comp`)
- **A ridge that was carved away stops nobody.** (`shaders/kosmos/ground.glsl`)
- **A ray only asks strokes that it passes through,** the newest first. When it is deep inside a groove, all older strokes there do not matter, and it stops asking.
- **Strokes no longer make specks.** Up to six pieces of strokes counted at one place, now 32.
- **The 64 cells of a node search together** for the strokes that they need. Before, each one searched alone. (`shaders/kosmos/make.comp`)
- **The rule comes first in the zoom.** The time for the skyline is only kept when you turn. That repair of 0.2.2 is still there. (`share_out` in `src/hold.goose`)
- **The rule says "sure" or "not sure",** not the neighbours. (`shaders/fill.comp`)
- **Light in grooves:** only pixels at the edge of a shadow ask the sun themselves, and one of eight of the others. And they send only the light ray. (`shaders/fill.comp`, `shaders/settle.comp`)
- **A new place starts as bright as the edge of the picture is.** (`shaders/settle.comp`)
- **The brush has its own price now.** The control knows how long it really takes, so the picture does not get small when you carve.
- **The picture grows only when there is time for it.** Before, it grew while you carved, was late, and shrank again. Each change tore the picture for a moment.

## The numbers

The test place has 133 strokes. The chip runs at 75 % of its best speed. Your phone ran at 61 to 92 %. Per cent of the picture, and of the pictures:

| One second of | Black: 0.2.2 | **0.2.3** | Blotches: 0.2.2 | **0.2.3** | ms for a picture: 0.2.2 | **0.2.3** | Late: 0.2.2 | **0.2.3** |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Zoom in, 4 times nearer | 0.0 | **0.0** | 5.4 | **0.1** | 14.3 | **6.0** | 100 | **1.7** |
| Zoom in, 64 times nearer | 0.0 | **0.0** | 34.0 | **0.0** | 17.5 | **6.2** | 100 | **3.3** |
| Zoom out, 4 times farther | 0.2 | **0.0** | 35.2 | **0.1** | 16.4 | **6.6** | 100 | **0.0** |
| Zoom out, 64 times farther | 26.5 | **0.0** | 54.5 | **6.3** | 31.1 | **6.7** | 100 | **2.5** |
| Zoom back and forth, very fast | 0.1 | **0.0** | 28.5 | **13.4** | 20.9 | **6.7** | 100 | **3.3** |
| Carve | 8.1 | **0.0** | 23.2 | **3.1** | 14.4 | **5.6** | 100 | **3.3** |
| Add | 0.2 | **0.0** | 13.0 | **4.5** | 12.4 | **6.0** | 100 | **6.7** |

A picture has 8.3 ms. Your phone needed 7.8 to 16.8 ms with 0.2.2, so the test place is about as hard as your kosmos.

**Dark specks:** so much of the sunny side of a new groove was dark.

| | 0.2.2 | **0.2.3** |
| --- | --- | --- |
| One groove on bare ground | 19.2 % | **0.1 %** |
| One more groove at the test place | 17.4 % | **0.4 %** |

**Bare ground with a low sun,** where each small wave throws a long shadow, 256 times nearer or farther in one second. Blotches at the end:

| | 0.2.2 | **0.2.3** |
| --- | --- | --- |
| Zoom in | 13.4 % | **7.5 %** |
| Zoom out | 3.7 % | **1.3 %** |

**On a hot chip,** at 45 % of its best speed, with 0.2.3:

| One second of | Black | Blotches | ms for a picture | Late |
| --- | --- | --- | --- | --- |
| Zoom in, 4 times nearer | 0.0 | 0.2 | 7.5 | 3.3 |
| Zoom out, 64 times farther | 0.0 | 7.5 | 8.5 | 50.8 |
| Carve | 0.0 | 3.3 | 6.7 | 6.7 |
| Zoom in on bare ground, 64 times nearer | 0.0 | 0.1 | 7.1 | 0.0 |

**The sky stays clean.** I ran 13 swipes, runs and flicks of [14](14-STONE-AND-SKY.md) again on a hot chip: at most 0.02 % false stone, as in 0.2.2. Eleven of them have no late picture, one has one, and one has four. The seven swipes in the usual tests on a cool chip have 0.00 % and no late picture.

## What is still not perfect

- **Zooming in and out very fast, back and forth:** 13.4 % of the picture is still too bright or too dark. In 0.2.2 it was twice as much. It is right shortly after you stop. My own limit is 5, so this test still says WRONG.
- **Out of a deep groove and 64 times farther in one second:** 6.3 %. On a hot chip about half of these pictures come 0.2 ms too late as well.
- **While you carve or add,** 3 to 5 % of the picture are a bit too bright or too dark. Light that bounces needs about a second to find its way into the new groove. And when you add stone, about 7 of 100 pictures come too late.
- **On a hot chip, while you carve among many strokes,** about 5 % of the sunny side of the grooves is dark for a moment, because there is less time for light rays. At 75 % speed it is 0.1 %.
- **On a hot phone the picture stays small:** 224 pixels wide in the test. It is clean, but not as sharp as it could be. Bare ground gets a larger one.
- **Your phone may count otherwise.** I know what it needs for a ray on bare ground. What many strokes cost there, I only know from the test chip.
- **Single white dots** in deep shade while you carve or zoom. There a light ray met stone that is not ready yet. They were there before, and go away when you stop.
- **Right after a fast zoom, or after a kosmos opens,** there are single light dots in the shade, until each pixel has its own light. The test phone makes only 7 pictures a second. There they were nearly gone after some seconds, that is about 40 pictures. Your phone needs less than half a second for so many.
- **Only your eyes can say if it is gone.**

## How to test it

1. Open your old kosmos, the one with the many strokes.
2. Zoom in and out at the place where you carved most, slowly and fast. Does it smear?
3. Carve there, and carve through a ridge that you added before. Do you see black pixels?
4. Carve one long groove on fresh ground, so that the sun shines on one wall. Are there dark specks on that wall?
5. Then **Menu**, **Copy report**, and send it to me.

## How I measured

`src/busy_pc.goose` makes the place with 133 strokes and then moves for one second: 120 pictures. Every twelfth or 24th picture is held against the exact rule: is it black, or in the shade, where the sun shines on stone? At the end, the last picture is held against the same view, drawn from nothing with a ray for each pixel. A blotch is a place of 8 x 8 pixels that is too bright or too dark. A small one has 4 x 4 pixels.

For the dark specks, one groove is carved, and every third pixel in it is asked: does the sun shine here, by the rule, and is it dark in the picture?

The price of a ray and of a cell at such a place was measured on the test chip, for both versions: 19 and 25 times that of bare ground in 0.2.2, 3 and 2.5 times now. A light ray takes 1.4 times as long as before, because it asks the rule. That is counted, too. The size of the picture is that of your phone.

**Two drivers must agree.** My first light ray for 0.2.3 was right with one driver of the test chip, and wrong with the newer one: 24 of 100 pixels in a groove had wrong light right after a zoom. I wrote it in another way, and now both say the same. So the usual tests ran with both drivers.

`python3 tests/run.py kosmos 2001 2006 2012` runs three of the 16: zoom, carve, and dark specks. Add `0.45` for a hot chip. These three are in the usual choice now, so smear and black pixels cannot come back unseen.
