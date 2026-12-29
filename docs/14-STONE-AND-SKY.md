# Stone is stone, sky is sky

You tested version 0.2.0 on your phone and said: *"theres still tons of smearing specially smearing of the stone on top of the sky"*. Then you tested 0.2.1 and said: *"theres still blotches and smearing on the sky"*. This page says what was wrong each time, what is different now, and what I measured.

**No number on this page is from your phone.** They come from the test chip here. The time of each picture is calculated with the costs that your phone reported in run 3, as in [11](11-PHONE-MEASUREMENTS.md).

## Version 0.2.2: what was still wrong

**1. Walk mode was never repaired.** This was the large one. 0.2.1 repaired only your kosmos. Walk mode still used the old way to draw, with all four faults of 0.2.0. I wrote that down, but I had not measured how bad it was. Now I did: the test uses the real code of walk mode and a finger that swipes.

| Walk mode, a normal swipe to the side | 0.2.1 | 0.2.2 |
| --- | --- | --- |
| Stone in the sky, cool chip | 4.34 % | **0.00 %** |
| The same on a hot chip, 45 % of its speed | 5.85 % | **0.00 %** |
| A hard swipe, 600 degrees a second | 7.76 % | **0.00 %** |
| The worst single picture of 11 movements | 14.7 % | **0.1 %** |
| In the top eighth of the picture, the worst one | 45.7 % | **1.1 %** |
| Late pictures, cool chip | 58.3 % | **0.0 %** |
| Late pictures, hot chip | 100.0 % | **0.0 %** |

A late picture means that the screen shows the old one again. In a turn that looks like smearing, too.

**2. The first pictures of a swipe, in your kosmos.** When a swipe begins, the app does not know yet how many rays the skyline will want. It had set too little time aside. Some pixels at the skyline got no ray and showed a guess, and the guess was often stone. For one or two pictures a thin line of false stone stood above the hills: up to 0.6 % of the picture on a hot chip, and up to 4.6 % of its top eighth.

**3. A guess stayed too long, on a hot chip.** A pixel that only has a guess is marked: *look again soon*. On a hot chip there was no time for that, and next to the sky the guess was sometimes a hill that is not there. It stayed for many pictures. 0.2.1 had a little of this. My repair of point 2 first made it worse, up to 0.57 % in a view from space, and only the full measurement on a hot chip showed it. Now it is 0.05 %, and 0.2.1 had 0.06 %.

**4. Two pictures could touch each other.** The app works on three pictures at once. Nothing told the chip to wait with the next picture until the last one was on its way to the screen. I could not make this go wrong here, also not with a new test that has three pictures on their way at once. It is repaired anyway, because it was wrong and costs nothing.

## Version 0.2.2: what is different now

- **Walk mode uses the same code as your kosmos.** Not a copy: the same functions, the same tests. Only the controls are its own, and they have not changed. [What else is different there](12-WALK-MODE.md#what-changed-in-022). (`src/walk.goose`)
- **Some time is always kept for the skyline,** also when the last pictures did not need it. The ground between the rays is a little smoother instead. (`share_out` in `src/hold.goose`)
- **More pixels at the skyline get a ray,** as many as fit into the time.
- **A guess of stone beside the sky goes first.** Its ray comes with the next picture, however little time there is. There are few of them, so it costs next to nothing. (`shaders/settle.comp`)
- **When a ray runs out of time above a hill, the pixel shows sky,** if one of the four rays around it sees sky. Before, it kept the guess. (`shaders/ray.comp`)
- **Your phone now checks itself while you play.** About once a second it asks the exact rule about some hundred places of one picture. **Copy report** in your kosmos shows the result under "STONE IN THE SKY", for your kosmos and for walk mode, quiet and turning fast. This is the first number about this fault that comes from your phone and not from here. (`src/witness.goose`) **It had a hole: it did not look while you zoomed.** [Since 0.2.4 it does](16-SKY-WHILE-ZOOMING.md).

## Version 0.2.2: the numbers

Measured as [below](#how-i-measured), but for walk mode at every fourth pixel. For the old walk mode the right picture is the same view, drawn from nothing with a ray for each pixel. "Worst" is the worst single picture. "Worst top" is the same for the top eighth of the picture.

| Walk mode, cool chip | 0.2.1: stone in the sky | Worst | Worst top | Late | **0.2.2:** stone in the sky | Worst | Worst top | Late |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Standing still | 0.06 % | 0.2 % | 0.0 % | 0.0 % | **0.00 %** | 0.0 % | 0.0 % | 0.0 % |
| Walk, 0.9 m/s | 0.07 % | 0.2 % | 0.0 % | 0.0 % | **0.00 %** | 0.0 % | 0.0 % | 0.0 % |
| Jog, 2.5 m/s | 0.08 % | 0.2 % | 0.0 % | 0.0 % | **0.00 %** | 0.0 % | 0.0 % | 0.0 % |
| Sprint, 8 m/s | 0.10 % | 0.2 % | 0.0 % | 0.0 % | **0.00 %** | 0.0 % | 0.0 % | 0.0 % |
| Turning, 90 degrees a second | 0.51 % | 1.0 % | 0.0 % | 0.9 % | **0.00 %** | 0.0 % | 0.0 % | 0.0 % |
| A swipe to the side, 300 degrees a second | 4.34 % | 6.5 % | 0.0 % | 58.3 % | **0.00 %** | 0.0 % | 0.0 % | 0.0 % |
| A hard swipe, 600 | 7.76 % | 14.7 % | 6.9 % | 61.1 % | **0.00 %** | 0.0 % | 0.0 % | 1.9 % |
| Across, 300 and 150 | 5.04 % | 9.2 % | 42.6 % | 60.2 % | **0.00 %** | 0.1 % | 0.9 % | 0.0 % |
| Walk and swipe, 300 | 4.88 % | 8.0 % | 0.0 % | 58.3 % | **0.00 %** | 0.0 % | 0.0 % | 0.0 % |
| Sprint and swipe, 300 | 4.78 % | 7.6 % | 0.0 % | 60.2 % | **0.00 %** | 0.0 % | 0.0 % | 0.0 % |
| Sprint and across, 300 and 150 | 4.76 % | 9.7 % | 45.7 % | 60.2 % | **0.00 %** | 0.1 % | 1.1 % | 0.0 % |

| Walk mode, hot chip | 0.2.1: stone in the sky | Worst | Worst top | Late | **0.2.2:** stone in the sky | Worst | Worst top | Late |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Sprint, 8 m/s | 0.43 % | 0.4 % | 0.0 % | 98.2 % | **0.00 %** | 0.0 % | 0.0 % | 0.0 % |
| A swipe to the side, 300 degrees a second | 5.85 % | 7.7 % | 0.0 % | 100.0 % | **0.00 %** | 0.0 % | 0.0 % | 0.0 % |
| Across, 300 and 150 | 6.09 % | 9.7 % | 46.3 % | 88.9 % | **0.01 %** | 0.3 % | 1.8 % | 0.0 % |
| Sprint and swipe, 300 | 5.29 % | 7.7 % | 0.0 % | 100.0 % | **0.00 %** | 0.0 % | 0.0 % | 0.0 % |

Speeds are those of the stick. A hot chip is one at 45 % of its speed.

**Things that no test had tried before:**

| New tests, cool chip | Stone in the sky | Sky in the stone | Worst | Late | Slowest |
| --- | --- | --- | --- | --- | --- |
| A flick, 1200 degrees a second | 0.00 % | 0.00 % | 0.0 % | 7.4 % | 9.9 ms |
| A flick, 2400 | 0.00 % | 0.07 % | 0.3 % | 7.4 % | 17.0 ms |
| A flick across, 1200 and 600 | 0.00 % | 0.02 % | 0.3 % | 1.9 % | 8.4 ms |
| A swipe with the very first picture | 0.00 % | 0.00 % | 0.0 % | 3.7 % | 54.9 ms |
| A swipe while pictures get lost | 0.00 % | 0.01 % | 0.1 % | 0.0 % | 8.1 ms |
| Sprint and flick, pictures get lost | 0.00 % | 0.00 % | 0.0 % | 5.6 % | 10.0 ms |
| Zooming out and turning, in your kosmos | 0.00 % | 0.00 % | 0.0 % | 1.9 % | 8.3 ms |
| Three pictures at once: across | 0.00 % | 0.01 % | 0.1 % | 0.0 % | 8.0 ms |
| Three pictures at once: sprint and swipe | 0.00 % | 0.00 % | 0.0 % | 0.0 % | 7.4 ms |
| Three pictures at once: at the ring and turning | 0.00 % | 0.00 % | 0.0 % | 0.0 % | 7.5 ms |

"Pictures get lost" means that every fourth or fifth picture is not shown, so the next one turns twice as far. "The very first picture" has 55 ms because the app does not know yet what a picture costs. It happens once.

**Your kosmos, before and now:** all wrong pixels, stone in the sky and sky in the stone, in the worst single picture.

| Your kosmos | 0.2.1, cool chip: worst | Late | **0.2.2:** worst | Late | 0.2.1, hot chip: worst | Late | **0.2.2:** worst | Late |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Turning, 90 degrees a second | 0.00 % | 0.0 % | **0.00 %** | 0.0 % | 0.00 % | 0.0 % | **0.00 %** | 0.0 % |
| A swipe to the side, 300 degrees a second | 0.04 % | 0.0 % | **0.00 %** | 0.0 % | 0.00 % | 0.0 % | **0.00 %** | 0.0 % |
| A hard swipe to the side, 600 | 0.09 % | 0.9 % | **0.00 %** | 0.0 % | 0.28 % | 2.8 % | **0.46 %** | 0.9 % |
| Up from the ground, 300 | 0.00 % | 4.6 % | **0.00 %** | 0.0 % | 0.57 % | 5.6 % | **0.50 %** | 3.7 % |
| Across, 300 and 150 | 0.09 % | 1.9 % | **0.18 %** | 0.0 % | 0.28 % | 0.9 % | **0.09 %** | 0.0 % |
| The view 1 cm wide, across | 0.04 % | 2.8 % | **0.09 %** | 0.9 % | 0.37 % | 0.9 % | **0.09 %** | 0.0 % |
| At 10^-6 m, across | 0.11 % | 0.0 % | **0.06 %** | 0.0 % | 0.09 % | 0.9 % | **0.19 %** | 0.0 % |
| At 10^-15 m, across | 0.11 % | 0.0 % | **0.22 %** | 0.0 % | 0.37 % | 2.8 % | **0.19 %** | 1.9 % |
| 300 m up, across | 0.00 % | 0.9 % | **0.00 %** | 0.0 % | 0.19 % | 0.0 % | **0.19 %** | 0.0 % |
| 20 km up, across | 0.00 % | 0.0 % | **0.00 %** | 0.9 % | 0.00 % | 0.9 % | **0.00 %** | 0.9 % |
| Sprint, 8 m/s | 0.00 % | 0.0 % | **0.00 %** | 0.0 % | 0.00 % | 0.0 % | **0.00 %** | 0.0 % |
| Running, 60 m/s, and turning | 0.36 % | 0.0 % | **0.07 %** | 0.0 % | 0.28 % | 5.6 % | **0.37 %** | 3.7 % |
| Zooming out at full speed | 0.00 % | 0.9 % | **0.00 %** | 0.9 % | 0.00 % | 2.8 % | **0.00 %** | 2.8 % |
| Zooming in at full speed | 0.11 % | 0.0 % | **0.05 %** | 0.0 % | 0.00 % | 3.7 % | **0.14 %** | 1.9 % |
| Round the planet, fast | 0.04 % | 0.0 % | **0.04 %** | 0.0 % | 0.28 % | 1.9 % | **0.28 %** | 1.9 % |
| Between grooves and ridges, across | 0.04 % | 1.9 % | **0.18 %** | 0.0 % | 0.28 % | 0.9 % | **0.09 %** | 0.0 % |
| Standing still after a swipe | 0.00 % | 3.3 % | **0.00 %** | 0.0 % | 0.00 % | 1.7 % | **0.00 %** | 0.0 % |

In 8 of these 34 places the worst picture is a little worse than in 0.2.1. That is mostly sky in the stone: single pixels on the edge of a hill, where the app now guesses sky and not stone. The next picture asks again.

## What is still not perfect

- **On a hot chip single pixels at the skyline can be wrong for a moment:** at most 0.06 % stone in the sky and 0.10 % sky in the stone on average, 0.8 % in the worst single picture. On a cool chip 0.01 %, 0.07 % and 0.3 %.
- **Very quick flicks still have late pictures.** At 1200 degrees a second the view turns by 10 degrees from one picture to the next: 7.4 % on a cool chip, and **24.1 % on a hot one, with 0.33 % stone in the sky**, 1.1 % in the worst picture. A large part of each picture is new then, and a hot chip has no time for all of it.
- **Fast swipes are a little blurry** at the edge for some pictures: the ground between the rays is drawn smooth when there is no time.
- **The check is as it was.** It is the test of Stage 0 and still uses the old way, so that its numbers can be compared with your earlier runs. While it runs, you can still see false stone.
- **A dark screen can smear by itself.** Your phone has a screen whose black pixels are switched off. Some screens of this kind need a moment to switch them on again. Then a bright skyline that moves over a black sky has a dark or coloured edge, also when the picture is right. I cannot see that from here. **How to find out:** record the screen while you swipe, and look at single pictures of the recording. Is the sky clean there but not on the glass? Then it is the screen.
- **Not measured again for 0.2.2:** long play, and the blotches of the 14 other movements further down. Those are numbers of 0.2.1.
- **Only your phone can show if it is gone for your eyes.** If you still see something, send me the copied report.

---

# Version 0.2.1: the first repair, in your kosmos

## What it changed

| When you swipe fast | 0.2.0 | 0.2.1 |
| --- | --- | --- |
| Stone in the sky, chip at full speed: a hard swipe to the side | 7.51 % | **0.01 %** |
| A swipe across, up to the skyline | 5.68 % | **0.01 %** |
| The worst single picture of all 17 movements | 17.0 % | **0.4 %** |
| In the top eighth of the picture, the worst one | 100.0 % | **0.9 %** |
| Standing still after a swipe | 4.40 % | **0.00 %** |
| Hot chip, 45 % of its speed: stone in the sky at most | 11.3 % | **0.1 %** |
| Hot chip: pictures that come late in a swipe across | 40 % | **1 %** |

## What was wrong

I had listed "a false line of stone at the top" as a small fault. It was not small. Four things came together:

1. **A box was taken for stone.** The app keeps the stone in a tree of boxes. A box is a little larger than the stone in it. While you move, the boxes are coarse, up to 4 pixels wide. When a ray only touched a box, the app drew stone there. So every hill had a second, false hill on top of it. This was 70 to 85 of 100 wrong pixels.
2. **The edge was copied.** When you turn, a strip of the picture is new. There was no time for a ray for each new pixel. So a new pixel showed the pixel beside it. The next picture copied that copy. This pulled long lines of stone over the sky.
3. **The control was too late.** `src/hold.goose` decides how much work a picture may do. It heard about a turn only three pictures later. By then the lines were already there. And it thought that rays are more expensive than they are, so new places sometimes got one tenth of their rays.
4. **The sun has a box, too.** Close to the sun, that box was drawn as bright stone.

**Why did my tests say "clean"?** Because the fastest turn in them was 90 degrees a second. A finger that swipes turns 300 to 600 degrees a second. Then up to a fifth of the picture is new, each time. I never tried that. Now the tests do.

## What is different now

- **A ray that touches a box asks the rule of the ground** if there is stone in it. If not, it goes on behind the box, up to ten times. So the skyline is as fine as the rule itself, also while the boxes are still coarse. A place that it finds far away is checked once more from there. (`shaders/ray.comp`, `shaders/kosmos/ground.glsl`)
- **Nothing is copied into a new place.** Every fourth new pixel in both directions gets a ray at once, whatever else there is to do. The pixels between them ask the rule. If all four rays around a pixel see the sky, it is sky. If some see stone and some see sky, the pixel gets its own ray, still in the same picture. (`shaders/settle.comp`, `shaders/fill.comp`)
- **The app knows about a turn before it draws it.** It works out how much of the next picture will be new and sets time aside for it. (`plan` in `src/kosmos.goose`)
- **All those extra rays share one purse.** When far hills come into view, a ray may suddenly take six times as long. When the purse is empty, the rest wait for the next picture. So the picture is not late.
- **The sun is asked exactly:** is this ray inside its disc, or not?
- **Light in new places:** one ray to the sun lights 4 x 4 new pixels until they get their own. If it finds a shadow, and the stone that makes the shadow is right beside it, it asks once more from a little higher up. Else a coarse box made a dark spot of 4 x 4 pixels.
- **On a very hot chip** the picture may go one step further down, to 224 x 504, but only if 256 x 560 would be late.

## How I measured

The test makes pictures while a finger swipes: 0.2 s moving, 0.1 s back, three times. In every sixth picture it looks at every fifth pixel, in both directions, and asks the processor, which knows the exact rule with all digits: **is there stone or sky?** So a wrong pixel is a wrong pixel, not a matter of taste. An edge may be off by one pixel. The test picture has half the width of the one on the phone. The widths in the tables are those that your phone would use.

`python3 tests/run.py kosmos 80 81 … 96` runs them, and 20 to 45 are those of walk mode. Add `0.45` for a hot chip.

### Wrong pixels, chip at full speed

"Stone in the sky" is what you saw. All numbers are parts of 100 of the whole picture. "Worst" is the worst single picture. "Top" is only the top eighth of the picture. The other way round, sky in the stone, was at most 0.02 % in 0.2.1.

| | 0.2.0: stone in the sky | Worst | Top | Worst top | **0.2.1:** stone in the sky | Worst | Top | Worst top |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Turning, 90 degrees a second | 1.11 % | 1.6 % | 0.0 % | 0.0 % | **0.00 %** | 0.00 % | 0.00 % | 0.00 % |
| A swipe to the side, 300 degrees a second | 3.25 % | 6.5 % | 0.0 % | 0.0 % | **0.00 %** | 0.04 % | 0.00 % | 0.00 % |
| A hard swipe to the side, 600 | 7.51 % | 11.9 % | 2.2 % | 16.6 % | **0.01 %** | 0.09 % | 0.00 % | 0.00 % |
| Up from the ground, 300 | 1.12 % | 5.5 % | 0.8 % | 16.0 % | **0.00 %** | 0.00 % | 0.00 % | 0.00 % |
| Across, 300 and 150 | 5.68 % | 11.3 % | 3.6 % | 50.3 % | **0.01 %** | 0.09 % | 0.02 % | 0.24 % |
| The view 1 cm wide, across | 4.73 % | 9.3 % | 7.4 % | 63.4 % | **0.00 %** | 0.04 % | 0.02 % | 0.29 % |
| At 10^-6 m, across | 6.85 % | 17.0 % | 19.5 % | 100.0 % | **0.01 %** | 0.11 % | 0.05 % | 0.89 % |
| At 10^-15 m, across | 4.25 % | 12.2 % | 4.3 % | 42.3 % | **0.02 %** | 0.11 % | 0.04 % | 0.69 % |
| 300 m up, across | 3.01 % | 6.5 % | 0.1 % | 1.1 % | **0.00 %** | 0.00 % | 0.00 % | 0.00 % |
| 20 km up, across | 1.15 % | 4.5 % | 0.1 % | 1.1 % | **0.00 %** | 0.00 % | 0.00 % | 0.00 % |
| Sprint, 8 m/s | 0.22 % | 0.2 % | 0.0 % | 0.0 % | **0.00 %** | 0.00 % | 0.00 % | 0.00 % |
| Running, 60 m/s, and turning | 2.37 % | 5.1 % | 0.0 % | 0.0 % | **0.02 %** | 0.36 % | 0.00 % | 0.00 % |
| Zooming out at full speed | 1.01 % | 2.6 % | 0.0 % | 0.0 % | **0.00 %** | 0.00 % | 0.00 % | 0.00 % |
| Zooming in at full speed | 0.42 % | 0.9 % | 0.0 % | 0.0 % | **0.00 %** | 0.11 % | 0.00 % | 0.00 % |
| Round the planet, fast | 3.27 % | 4.9 % | 18.7 % | 27.4 % | **0.00 %** | 0.04 % | 0.02 % | 0.29 % |
| Between grooves and ridges, across | 4.58 % | 9.5 % | 5.4 % | 59.4 % | **0.01 %** | 0.04 % | 0.02 % | 0.29 % |
| Standing still after a swipe | 4.40 % | 10.2 % | 0.0 % | 0.0 % | **0.00 %** | 0.00 % | 0.00 % | 0.00 % |

### The same on a hot chip, at 45 % of its speed

| | 0.2.0: stone in the sky | Worst | Late | **0.2.1:** stone in the sky | Worst | Late | Width |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Turning, 90 degrees a second | 1.44 % | 1.8 % | 0.0 % | **0.00 %** | 0.00 % | 0.0 % | 252 |
| A swipe to the side, 300 degrees a second | 4.21 % | 6.1 % | 75.9 % | **0.00 %** | 0.00 % | 0.0 % | 225 |
| A hard swipe to the side, 600 | 8.52 % | 12.3 % | 71.3 % | **0.04 %** | 0.28 % | 2.8 % | 224 |
| Up from the ground, 300 | 6.82 % | 27.4 % | 20.4 % | **0.06 %** | 0.57 % | 5.6 % | 234 |
| Across, 300 and 150 | 11.30 % | 26.9 % | 39.8 % | **0.03 %** | 0.28 % | 0.9 % | 224 |
| The view 1 cm wide, across | 10.42 % | 19.1 % | 49.1 % | **0.04 %** | 0.37 % | 0.9 % | 224 |
| At 10^-6 m, across | 8.91 % | 17.0 % | 62.0 % | **0.01 %** | 0.09 % | 0.9 % | 224 |
| At 10^-15 m, across | 7.59 % | 21.1 % | 70.4 % | **0.03 %** | 0.37 % | 2.8 % | 224 |
| 300 m up, across | 3.68 % | 35.6 % | 34.3 % | **0.01 %** | 0.19 % | 0.0 % | 224 |
| 20 km up, across | 2.29 % | 13.2 % | 47.2 % | **0.00 %** | 0.00 % | 0.9 % | 239 |
| Sprint, 8 m/s | 0.33 % | 0.4 % | 0.0 % | **0.00 %** | 0.00 % | 0.0 % | 288 |
| Running, 60 m/s, and turning | 3.43 % | 6.5 % | 83.3 % | **0.09 %** | 0.28 % | 5.6 % | 236 |
| Zooming out at full speed | 1.35 % | 3.3 % | 81.5 % | **0.00 %** | 0.00 % | 2.8 % | 227 |
| Zooming in at full speed | 0.75 % | 1.6 % | 2.8 % | **0.00 %** | 0.00 % | 3.7 % | 272 |
| Round the planet, fast | 6.39 % | 9.3 % | 42.6 % | **0.06 %** | 0.28 % | 1.9 % | 224 |
| Between grooves and ridges, across | 10.27 % | 18.1 % | 39.8 % | **0.03 %** | 0.28 % | 0.9 % | 224 |
| Standing still after a swipe | 11.32 % | 18.9 % | 35.0 % | **0.00 %** | 0.00 % | 1.7 % | 239 |

"Late" means that a picture took more than 8.33 ms, so the screen shows the old one again.

### At 60 % of its speed

| | 0.2.0: stone in the sky | Worst | Late | **0.2.1:** stone in the sky | Worst | Late | Width |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Turning, 90 degrees a second | 1.35 % | 1.8 % | 0.0 % | **0.00 %** | 0.00 % | 0.0 % | 321 |
| A swipe to the side, 300 degrees a second | 3.71 % | 5.5 % | 13.0 % | **0.02 %** | 0.14 % | 0.0 % | 257 |
| A hard swipe to the side, 600 | 7.47 % | 10.8 % | 55.6 % | **0.02 %** | 0.19 % | 1.9 % | 225 |
| Up from the ground, 300 | 3.16 % | 16.0 % | 0.9 % | **0.00 %** | 0.04 % | 3.7 % | 262 |
| Across, 300 and 150 | 6.18 % | 12.3 % | 10.2 % | **0.01 %** | 0.14 % | 3.7 % | 232 |
| The view 1 cm wide, across | 6.37 % | 13.7 % | 15.7 % | **0.00 %** | 0.09 % | 3.7 % | 233 |
| At 10^-6 m, across | 7.76 % | 16.9 % | 20.4 % | **0.01 %** | 0.09 % | 1.9 % | 227 |
| At 10^-15 m, across | 7.77 % | 20.6 % | 30.6 % | **0.00 %** | 0.14 % | 2.8 % | 240 |
| 300 m up, across | 5.06 % | 18.3 % | 0.0 % | **0.00 %** | 0.00 % | 0.0 % | 238 |
| 20 km up, across | 2.49 % | 6.4 % | 0.0 % | **0.00 %** | 0.00 % | 0.0 % | 260 |
| Sprint, 8 m/s | 0.51 % | 0.6 % | 0.0 % | **0.00 %** | 0.00 % | 0.0 % | 352 |
| Running, 60 m/s, and turning | 3.30 % | 6.6 % | 38.9 % | **0.04 %** | 0.28 % | 2.8 % | 252 |
| Zooming out at full speed | 1.29 % | 3.0 % | 0.9 % | **0.00 %** | 0.00 % | 2.8 % | 285 |
| Zooming in at full speed | 0.65 % | 1.4 % | 2.8 % | **0.00 %** | 0.04 % | 0.9 % | 322 |
| Round the planet, fast | 5.75 % | 9.4 % | 0.0 % | **0.00 %** | 0.09 % | 0.0 % | 235 |
| Between grooves and ridges, across | 8.30 % | 17.2 % | 11.1 % | **0.01 %** | 0.14 % | 0.0 % | 231 |
| Standing still after a swipe | 6.01 % | 6.9 % | 13.3 % | **0.00 %** | 0.00 % | 6.7 % | 247 |

### What it costs

| Chip at full speed | 0.2.0: middle | Slowest | Late | Width | **0.2.1:** middle | Slowest | Late | Width |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Turning, 90 degrees a second | 5.5 ms | 7.9 ms | 0.0 % | 299 | 5.8 ms | 6.8 ms | 0.0 % | 353 |
| A swipe to the side, 300 degrees a second | 6.2 ms | 7.0 ms | 0.0 % | 260 | 6.4 ms | 7.2 ms | 0.0 % | 352 |
| A hard swipe to the side, 600 | 6.5 ms | 7.8 ms | 0.0 % | 260 | 6.0 ms | 8.3 ms | 0.9 % | 262 |
| Up from the ground, 300 | 4.5 ms | 7.3 ms | 0.0 % | 274 | 4.7 ms | 8.6 ms | 4.6 % | 353 |
| Across, 300 and 150 | 5.8 ms | 7.8 ms | 0.0 % | 260 | 5.7 ms | 8.6 ms | 1.9 % | 307 |
| The view 1 cm wide, across | 5.8 ms | 7.8 ms | 0.0 % | 260 | 5.6 ms | 8.5 ms | 2.8 % | 295 |
| At 10^-6 m, across | 6.0 ms | 7.7 ms | 0.0 % | 260 | 5.9 ms | 8.0 ms | 0.0 % | 279 |
| At 10^-15 m, across | 6.3 ms | 7.6 ms | 0.0 % | 260 | 6.1 ms | 8.2 ms | 0.0 % | 303 |
| 300 m up, across | 5.5 ms | 7.4 ms | 0.0 % | 260 | 6.0 ms | 8.1 ms | 0.9 % | 346 |
| 20 km up, across | 5.4 ms | 7.1 ms | 0.0 % | 260 | 4.3 ms | 7.0 ms | 0.0 % | 346 |
| Sprint, 8 m/s | 6.6 ms | 7.9 ms | 0.0 % | 384 | 6.3 ms | 7.0 ms | 0.0 % | 353 |
| Running, 60 m/s, and turning | 7.3 ms | 8.6 ms | 5.6 % | 265 | 6.3 ms | 7.8 ms | 0.0 % | 307 |
| Zooming out at full speed | 6.7 ms | 7.9 ms | 0.9 % | 260 | 6.7 ms | 7.9 ms | 0.9 % | 349 |
| Zooming in at full speed | 6.5 ms | 8.0 ms | 0.0 % | 304 | 6.7 ms | 7.3 ms | 0.0 % | 409 |
| Round the planet, fast | 5.6 ms | 7.1 ms | 0.0 % | 260 | 6.0 ms | 7.1 ms | 0.0 % | 326 |
| Between grooves and ridges, across | 5.9 ms | 7.5 ms | 0.0 % | 260 | 5.6 ms | 8.5 ms | 1.9 % | 307 |
| Standing still after a swipe | 5.2 ms | 7.8 ms | 0.0 % | 271 | 5.2 ms | 8.6 ms | 3.3 % | 318 |

### The other movements

14 movements that I tried for 0.2.0, once more, with a chip at full speed. "Blotches" are patches of 4 x 4 pixels with wrong brightness in the last picture. A wider picture is sharper.

| | Blotches in 0.2.0 | **0.2.1** | Width in 0.2.0 | **0.2.1** |
| --- | --- | --- | --- | --- |
| Looking around | 1.5 % | **0.4 %** | 384 | 353 |
| Slow walk, 0.9 m/s | 0.1 % | **0.1 %** | 385 | 353 |
| Jog, 2.5 m/s | 0.2 % | **0.1 %** | 384 | 353 |
| Fast walk, 5 m/s | 0.2 % | **0.2 %** | 384 | 353 |
| Sprint, 8 m/s | 0.6 % | **0.4 %** | 384 | 399 |
| Turning fast, new land all the time | 1.4 % | **0.6 %** | 298 | 353 |
| Zooming in, 4 times nearer each second | 0.2 % | **0.2 %** | 357 | 384 |
| Zooming out, the same speed | 2.3 % | **0.8 %** | 262 | 353 |
| Zooming in at 10^-60 m | 0.1 % | **0.0 %** | 355 | 353 |
| Zooming in and turning | 0.0 % | **0.2 %** | 356 | 384 |
| Holding +, 64 times nearer each second | 0.8 % | **0.5 %** | 326 | 384 |
| Holding −, the same speed | 18.4 % | **1.0 %** | 256 | 340 |
| Pinching as fast as the app allows | 0.4 % | **0.4 %** | 298 | 384 |
| Carving and adding while turning | 1.2 % | **1.1 %** | 310 | 384 |

These are numbers of 0.2.1. No picture was late in any of them. On a hot chip, at 45 % of its speed, 5 of 11 movements had one to three late pictures, of 56 or 116. Most of them stand at the very beginning, before the app knows what the movement costs.

**Long play:** the ten-minute test of 0.2.0 takes the test chip here about two hours with this version, and I did not have them. So I ran its first minute: 40 of 7,200 pictures were late, 0.6 % (0.2.0: 14). The first ones are always late, because the app does not know yet what a picture costs. After that the slowest took 15.1 ms, at the very start of a fast zoom out (0.2.0: 10.5).

## Mistakes of my own on the way

The numbers above were measured after all of them were repaired, for both versions.

- **Saving a picture disturbed the control.** The test wrote the picture over the numbers that the control reads. From then on it gave too few rays. This made 0.2.0 look worse than it is. No number from that test is used here.
- **The yardstick gave up too early.** It looked for stone in 400 steps and then said "sky". Very far hills need more. Now it takes up to 6,000.
- **The first form of this repair put the skyline too high.** For a ray that goes along the ground to the horizon, it worked out the long hills only once, where the ray began, and went on in a straight line. Far away that was wrong by up to 9 pixels. 0.11 % of the picture in a swipe was still wrong. Now it is 0.02 %.
- **The repair broke the very first picture.** It saved time in a picture that starts from nothing, by not asking the rule. So a kosmos that you just opened showed coarse boxes: up to 20 % of that picture was wrong. My long tests with a swipe could not see it, but the older tests for single views did. Now the first picture asks the rule, too, and at most 0.2 % is wrong.
- **Grooves were a little off after opening a kosmos.** A ray on a long way looked at only six pieces of your strokes, and left out others that lay on its way. 2.7 % of such a view was wrong. Now it goes only as far as it knows all pieces: 0.1 %.
- **Long play had more late pictures.** 84 in the first minute, and in 0.2.0 only 14. Most of them were in one second: each took 8.4 ms, just over the limit, and the control thought that they fit. Now three late pictures in a row make the next one a step smaller.
