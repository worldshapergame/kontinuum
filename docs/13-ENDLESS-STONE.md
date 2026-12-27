# The endless stone

Stage 1, version 0.2.0. One bare planet, one sun, and no end in either direction. This page says how to use it, how it works, what was measured, and what is not proven yet.

**Not proven yet: the speed on your phone.** Everything below was tried on a computer and on a virtual phone, whose graphics chip is made of software. How long a picture takes on your phone is **calculated** from what your phone measured in Stage 0. Only your report can show the truth.

| Standing | Carved and added | Closed and opened again | From space |
| --- | --- | --- | --- |
| ![Standing on the planet](pictures/stone-1-stand.jpg) | ![A carved line and an added one](pictures/stone-2-made.jpg) | ![The same lines after closing and opening the game](pictures/stone-3-opened-again.jpg) | ![The whole planet, half in the light of the sun](pictures/stone-4-planet.jpg) |

From the virtual phone, whose picture is only 128 pixels wide. Yours has at least 384 as long as the chip is fast enough. The carved and the added line are in a view 21 millionths of a metre wide. In the last picture the view is 3,900 km wide.

## Your test

1. Open the app. You stand on the planet at once.
2. **Zoom in** until you are tired of it: hold **+**, or pull two fingers apart.
3. **Zoom out** to space: hold **−**. When the planet is too small to be seen, a small sign shows where it is.
4. Tap **Carve** or **Add** and draw on the ground with one finger. Do it at different sizes: a scratch in a grain of sand, a trench through a mountain.
5. Close the game and open it again. Everything should be where it was.
6. Look at the size of the file. It always stands at the top.
7. Play for **ten minutes**. Then open the menu (≡), tap **Copy report** and paste it here. The report shows each minute on its own.

Please tell me about: stutter, blocks, smears, flicker, a warm phone, and if the controls feel right.

## The controls

| Touch | What it does |
| --- | --- |
| Stick, lower left, and ▲ ▼ | Move you, with the speeds of [walk mode](12-WALK-MODE.md) 0.1.7. When you are zoomed, everything is as much slower or faster as the ground is nearer or farther |
| One finger | **Look:** looks around. **Carve** and **Add:** works on the stone |
| Two fingers | Zoom at the place between them. They also turn the view |
| + and − | Zoom while you hold them, faster after a moment |
| Back to my body | Flies back to where you stand. Your body never moved and never changed its size |
| ≡ | The menu: the file, the report, a new kosmos, and the two apps of Stage 0 |

- The hand always has the same size **on the screen**. So it is a grain wide near a grain, and a mountain wide in front of a mountain.
- Near the ground you walk on it: hills carry you up and down. Hold ▲ and you fly.
- The words at the top say how wide the stone in the middle of the picture is, from side to side.

## How it works

**The planet is a rule.** It is a ball, 1,900 km wide, pushed in and out by an endless row of waves. Each wave is half as long as the one before. Every second one is not a wave but a scattering of craters and boulders. Nothing of this is stored. Any place at any size can be asked, and always gives the same answer. A boulder is 0.56 of its radius high: when they were higher, a few floated in the air.

**Below a billionth of a metre the relief gets gentler:** half as steep, then a quarter, then an eighth. The reason: all slopes add up. With the same steepness everywhere, the stone would turn into a dark sponge far down. I saw that in a test and changed the rule.

**The numbers are long enough.** A place is three whole numbers of 1,024 bits each, four times as long as I had planned. The smallest step is 10^-272 metres, and the farthest place is 6 x 10^35 metres away, some 700 million times the width of the observable universe. It is one constant in the source (`LIMBS`), so a mod can make it longer.

- Your zoom ends about 10^-267 metres above the stone. With + held all the time that takes more than two minutes, and there is nothing in physics that is so small. Outwards it stops at 10^18 light years.
- Outwards you can go on until the planet is one point and then nothing, past the size of a galaxy (10^21 metres) and of the universe (10^27).

**The graphics chip never sees these numbers.** For each picture it gets up to 60 windows around the eye, each 65,536 times as wide as the one before. Inside a window, places are whole numbers. So nothing shakes, at no depth.

**Memory forgets.** The tree of Stage 0 only grew until it was full. Now stone that nobody has seen for some seconds is given back, a small part in each picture. When the memory gets full, it forgets sooner.

**Light comes from the stone, too.** Each patch of the world remembers the light that reaches it from all around. In every picture, 384 rays go out from random pixels, in any direction. Where one lands, it asks the sun, and adds what that place remembers. So light goes on from stone to stone, as often as it likes. That is why a crater is not black in its shadow.

**The eye gets used to the dark,** as yours does. A night is dark, but you can see. All stars together are brighter here than in truth: otherwise the night side would be black for ever. That is the only lie in the light, and it is one number in `colour.glsl`.

**Each pixel remembers its true place on the ground.** A ray meets a voxel first, up to a voxel and a half before the ground itself. So it goes on and asks the rule where the ground is. That matters when you walk: a point at the wrong distance slides over the ground, and that made the [blotches in version 0.1.6](11-PHONE-MEASUREMENTS.md#version-018-blotches-while-walking). New pixels that open between two old ones ask the rule, too, without a ray. Both ideas come from version 0.1.8. The one exception is stone near your carvings: there the point still stays at the front of its voxel.

**What the hand did is a list.** A stroke is a row of points with a size. The surface of what you make gets its own small waves and craters, so you can zoom into it without end, too. In the picture after a touch, only the nodes that the touch reaches are made anew. If a picture comes late and your finger is already gone, the stroke still gets its end.

**The file** holds the start number of the planet, your strokes, and where you are.

- A point takes about **2 bytes**, because only the step from the last one is kept. A short stroke takes 15 to 35 bytes.
- It is written after every stroke, completely, and only then replaces the old one. The one before is kept, too. If a file is damaged, the app notices and takes the one before.
- If a file is from a newer version, it is put aside and never deleted.

**No waiting, no holes.** What is not ready yet is shown coarser, never empty and never black. When you fall from space to the ground, all that was seen from far away is asked again at once.

**When there is no time for all new pixels,** in a fast turn on a hot chip, whole tiles of 8 x 8 pixels take their turn. In them every second pixel gets a ray, and the others are filled from the two beside them. Before, new pixels waited one by one, and half of the picture was old.

## What was measured

Three kinds of numbers. Please do not mix them up:

- **Counted:** how much work a picture is, and how right it is. That is the same on every chip.
- **Calculated:** the time on your phone. It is the counted work, times what your phone needed for each piece of it in [run 3](11-PHONE-MEASUREMENTS.md). This holds only if the chip runs at full speed.
- **Not known:** the true speed on your phone, and how it does after ten minutes.

### Is it fast enough? (calculated)

The goal is 8.33 ms for a picture, for 99 of 100 pictures. This table has the size of your phone, after 0.75 seconds. That is the hard moment, because the stone around you is not ready yet:

| Journey | A picture takes | Slowest of 100 | In time | Picture width | Visibly wrong |
| --- | --- | --- | --- | --- | --- |
| Looking around | 6.97 ms | 7.29 ms | 100 % | 384 | 1.7 % |
| Turning fast, 90 degrees a second | 6.81 ms | 7.27 ms | 100 % | 321 | 1.7 % |
| The same, after 2.5 s | 6.93 ms | 7.65 ms | 100 % | 343 | 1.5 % |
| Walking, 5 m/s | 6.50 ms | 7.71 ms | 100 % | 384 | 0.4 % |
| Zooming in, ten times nearer each second | 6.53 ms | 7.35 ms | 100 % | 325 | 1.6 % |
| Zooming out, ten times farther each second | 6.48 ms | 7.20 ms | 100 % | 275 | 4.7 % |
| Carving and adding | 5.23 ms | 6.78 ms | 100 % | 384 | 0.0 % |
| Flying low, twice as fast each second | 6.40 ms | 7.30 ms | 100 % | 335 | 2.2 % |
| 10^17 metres out into space and home again, all in 1.45 s | 3.91 ms | 7.39 ms | 99.4 % (1 of 163 late) | 303 | 1.2 % |

**If the chip gets hot.** In run 3 the chip of your phone ran at 45 to 69 % of its best speed. So I pretended that:

| Journey, after 1.2 s | A picture takes | Slowest of 100 | In time | Picture width | Visibly wrong |
| --- | --- | --- | --- | --- | --- |
| Turning fast, chip at 60 % | 6.87 ms | 7.77 ms | 100 % | 257 | 1.7 % |
| Turning fast, chip at 45 % | 7.59 ms | 7.96 ms | 100 % | 256 | 4.2 % |
| Walking, chip at 45 % | 7.17 ms | 8.17 ms | 99.2 % | 260 | 1.1 % |

So 120 should hold even then. The price is a softer picture. At 45 %, 1.5 % of the pixels in a fast turn are not seen yet, and while walking one picture of 133 comes late.

The same journeys in a small picture, 3 seconds each. Here you see how much stays wrong when the first moment is over:

| Journey | Visibly wrong | Largest voxels, on average |
| --- | --- | --- |
| Looking around | 0.2 % | 1.0 pixel |
| Turning fast | 0.2 % | 1.0 |
| Walking | 0.5 % | 1.0 |
| Zooming in | 0.2 % | 1.0 |
| Zooming out | 0.2 % | 1.0 |
| Carving and adding | 0.0 % | 1.0 |
| Flying low, twice as fast each second | 1.0 % | 1.2 |
| Out into space and home | 0.0 % | 1.4 |

- **Visibly wrong:** more than 12 of 255 steps too bright or too dark, also against the pixels around. Stage 0 had 7.3 % in the first second of a fast turn.
- **Flying low, faster and faster, stays the hardest case.** New land comes faster than the chip can make it, so it is coarse.

**Does the memory hold?** These ran for longer. Before I repaired the forgetting, the memory was full after 10 seconds of walking. Now it goes up and down and never fills:

| Journey | How long | Most memory used |
| --- | --- | --- |
| Walking | 60 s | 45 % |
| Turning fast | 40 s | 60 % |
| Zooming in, ten times nearer each second | 30 s | 60 % |

**Seven minutes of play** (calculated, in a small picture of 128 x 280 pixels). Again and again: walk, turn fast, zoom in, carve and add, look, zoom out, far out into space, home, sprint. Of 50,389 pictures, 0 came late:

| Minute | A picture takes | Slowest of 100 | Late | Most memory used | Strokes | File |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 2.33 ms | 5.31 ms | 0 of 7,189 | 60 % | 16 | 970 bytes |
| 2 | 2.31 ms | 5.00 ms | 0 of 7,200 | 60 % | 22 | 1,303 bytes |
| 4 | 2.41 ms | 5.00 ms | 0 of 7,200 | 60 % | 48 | 2,610 bytes |
| 6 | 2.42 ms | 4.88 ms | 0 of 7,200 | 58 % | 62 | 3,327 bytes |
| 7 | 2.47 ms | 4.49 ms | 0 of 7,200 | 60 % | 77 | 3,972 bytes |

So nothing gets slower or fuller in this time. I wanted ten minutes, but one minute of play takes up to ten minutes here, so I stopped after seven. And this says nothing about heat: only your phone can show that.

**What if you carve a lot in one place?** That was slow until 27 December, and my table above did not show it, because it does not count the strokes. Here is what the computer really needed, with 62 strokes and 1,922 points close before the eye:

| | Before | Now | With one stroke |
| --- | --- | --- | --- |
| How far is the stone? The main program asks that several times for each picture | 1.07 ms | 0.12 ms | 0.02 ms |
| Making new stone, for each picture | 28 to 36 ms | 5.5 ms | 2.6 ms |
| The whole picture | 130 ms | 56 ms | 39 ms |

- These times are from a computer without a graphics chip, so only compare them with each other. The picture is the same as before, pixel by pixel.
- **A view full of strokes still costs more:** the rays take 2.4 times as long, making stone 2.1 times, light 1.2 times (measured on the same computer).
- **What does that mean on your phone?** I put these numbers into the calculation (an estimate). A picture would take 6.8 ms, the slowest of 100 would take 7.5 ms, and 100 % would come in time. The price is a softer picture: 321 pixels wide in place of 384, and voxels of 3 pixels in the first second and a half. In the first moment 10 % of the pixels are visibly wrong. That is worse than the hardest moment of Stage 0 (7.3 %).

**And what if you go on carving, without a break?** Until 27 December there was room for 8,192 pieces of strokes in one view, and often each piece needs two places. So after 130 to 260 long strokes the oldest ones would have vanished before your eyes, and the sun from the sky. My tests did not see that, because they had at most 77 strokes. Now:

- There is room for 32,768 pieces. That is enough for 500 to 1,000 long strokes in one view. Strokes that are too far away to be seen need none.
- If even that is not enough, the oldest ones are still left out, but the sun stays. They are not lost: they stay in the file, and come back when you look at another place.
- A new test has 400 strokes with 12,336 points before the eye. In the old version 177 of 913 points were not on the stone of the rule, in the new one 0. With fewer strokes the picture is the same as before, pixel by pixel.
- With 400 strokes the main program needs about 0.5 ms to say how far the stone is (measured on this computer), and it asks that several times for each picture.

**Can you get lost far out in space?** Yes, you could, until 27 December. I found three mistakes and repaired them. Each now has its own test:

| What went wrong | Why | Now |
| --- | --- | --- |
| After some seconds far out, the planet was gone for good. At home it was black. | The app forgets stone that nobody sees. It made the largest cells anew from far away, with numbers too large to be exact, and they came out empty | Those cells are counted from the middle of the planet. Nothing is made while the planet is too small to be seen |
| With added stone as small as a grain, **Back to my body** did not arrive. | From far out, the distance to such a tiny stroke did not fit into the long numbers. The app believed that stone was near | From farther away than two times its size, normal numbers are used. They are exact enough there |
| Back in the body, you sometimes looked to another side. | "Forward" turned while the eye flew around the planet | The direction belongs to the place of the body |

### Is it clean while you walk? (counted)

You saw blotches while walking in version 0.1.6, and 0.1.8 repaired them in Stage 0. The endless stone had both causes, too, and now has both repairs. Small blotches are patches of 4 x 4 pixels that are too bright or too dark, per cent of the picture, in the size of your phone:

| Straight ahead, after 1 s | Endless stone, before | **Endless stone, now** | Stage 0, version 0.1.8 |
| --- | --- | --- | --- |
| Standing still | 0.0 % | **0.0 %** | 0.5 % |
| Slow, 0.9 m/s | 0.6 % | **0.6 %** | 2.1 % |
| Jog, 2.5 m/s | 1.2 % | **0.9 %** | 2.8 % |
| Sprint, 8 m/s | 3.9 % | **2.2 %** | 2.8 % |
| Sprint, after 2 s | 6.5 % | **4.3 %** | 3.8 % |
| Turning fast | 18.2 % | **7.5 %** | 5.6 % |

- **It never gets to 0 while you move, and that is right:** two correct pictures already differ by 1 to 2 %, because the grain is finer than a pixel.
- **The two columns at the right do not compare exactly.** The stone of Stage 0 is another one.
- **What stays:** in a sprint the finest grain comes a moment late, and behind an edge the new ground is ragged at first.

### Is it right? (counted)

- **Nine still views**, from 10^-30 metres above the stone to 500,000 km away. The picture is compared with one where every ray starts from zero: at most 0.003 % of the pixels differ visibly.
- **The rule itself** was asked for up to 1,500 points of each view, with all 1,024 bits. No point was wrong, also in the last picture of each of the fifteen journeys. Only in the first moment after opening the app, 14 of 1,500 points were up to 9 pixels off. After half a second there was none. Typically a point is 0.02 to 0.3 pixels beside the true stone. That was 0.5 to 1 before the rays went on to the ground itself.
- **Three translators for shaders** give the same picture: two versions of lavapipe, and SwiftShader. In 0.1.2 one of them had shown a mistake that the others hid.
- **Vulkan's own checker** finds no mistake.
- **Coming home** was tried from 30 places, each with small and with large steps and with a tiny added stroke: from 10^-200 metres above the ground, from 10^30 metres away, and from behind the planet. It takes 1 to 2 seconds. You always arrive, and look to where you looked before.

### How large is the file? (measured)

| Kosmos | Size |
| --- | --- |
| New, nothing done | about 315 bytes |
| One stroke | 15 to 60 bytes more |
| 62 strokes with 828 points | 1,654 bytes |
| 77 strokes with 2,290 points, after seven minutes of play | 3,972 bytes |
| 400 strokes with 12,336 points | 14,837 bytes |

3,000 broken files were tried, too. None made the app crash.

### No loading?

- The app works for **about a third of a second** (calculated) before it shows the first picture: at least 4 rounds, because after one round nearly everything is still noise. Then it goes on making the ground finer while you look. In the first pictures 5 % of the pixels are visibly wrong, after half a second 1.8 %, after one second 1.0 %.
- From nothing, a whole view is ready after 6 to 21 rounds. It was up to 211 before I let the tree grow straight down to the eye.
- **The very first start** after an installation takes longer, because the phone has to translate the shaders once. Then it keeps them. How long that is I cannot measure here.

### On the virtual phone (Android 16, chip made of software)

The whole test from above was played there: stand, zoom in, carve, add, close, open again, zoom out, fly home. The view and the file were the same after opening. It runs at 5 to 7 pictures a second there. That says nothing about your phone.

## What is not good yet

- **A sprint, or a sudden turn,** still has soft or ragged spots in new places for a moment.
- **The first second** of a sudden turn, or of a fast zoom into new land, is coarse.
- **Where you carved very much,** the picture is softer, and rough in the first moment. The rays have to ask about each stroke that is near.
- **If the chip gets hot** and falls to half its speed, 120 should still hold, but with a softer picture of 256 x 560 pixels. Since 0.1.4 the app asks Android for a fast chip. Whether your phone listens, the report shows.
- **A few pixels keep a wrong shadow** for up to 4 seconds, most of all where you have just carved. Each pixel asks the sun again only that often.
- **Faint light needs time.** Where no sun shines, light comes only from the stone around, and a patch gets about 9 rays a second for it. So for some seconds a night or a deep shadow looks blotchy.
- **Now and then a small dark spot has no stone above it.** It is the shadow of a boulder that the rule nearly made. Light rays use larger voxels than your eye, and there such a place counts as stone. In one tested view I saw one, 10 pixels wide. While new land is still coarse, for the first moment of a turn, you may even see such a boulder itself. Then it is gone.
- **At great depth it is often dark.** Down in a crevice no sun arrives. Zoom out a bit and look for a lit slope.
- **Stars are not drawn.** They only give a little light. They belong to a later stage.
- **The planet does not turn,** so the sun stands still. Zoom out and walk around the planet to find the night.
- **No undo yet.** It comes in Stage 2.

## What you may want to decide

Nothing here blocks the work. I chose what seemed best, and each is a small change.

1. **Small and in time, or large and late?** When the chip is too slow, the picture gets smaller than 384 pixels, so that 120 holds. You said that 120 is essential, so I chose this. In Stage 0 it never got smaller.
2. **How bright is the night?** Now you can see in it. True would be nearly black.
3. **Gentle stone at depth.** Below a billionth of a metre the relief is flatter, so that light still gets there. The other choice is a wild sponge, mostly dark.
4. **How large is the hand?** Now it is a small part of the screen, always the same. A slider could follow in Stage 2.
5. **Where does the zoom end?** Inwards at 10^-267 metres, far below everything in physics. Outwards at 10^34 metres. That is 10^18 light years, ten million times as wide as all we can see of the universe. More digits cost a little time in each picture.
