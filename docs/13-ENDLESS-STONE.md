# The endless stone

Stage 1, version 0.2.0. One bare moon and its sun. You go from a grain of the ground out to where the sun is one star, and back. You carve stone away and put stone there. Nothing ever loads.

**State: built. It waits for your phone.** All times on this page are calculated or from the virtual phone. Only your phone can say whether 120 holds.

## Start it

Open the app and tap **Begin**. The first page also lists your kosmoses with the size of each file. A kosmos opens where you left it.

- **New kosmos, with another stone:** each kosmos has its own number, and so its own hills and grains.
- **Delete** asks once more before it deletes.
- Walk mode and the check of Stage 0 are still there, at the bottom of the page.

## The controls

The left side is the same as in [walk mode](12-WALK-MODE.md): the same stick, the same speeds, the same drag.

| Touch | What it does |
| --- | --- |
| Stick, lower left | Moves you where the camera looks |
| Drag anywhere else | Looks around |
| ▲ and ▼ | Up and down |
| **+** and **-** | Go into the stone and out of it. Hold it: ten times larger or smaller each second, and nearly twice as fast after four seconds |
| **Two fingers** | The same, around the place between them. They also look around |
| **Carve** and **Add** | Now a finger on the stone takes stone away, or puts it there. Tap the button again to put the tool away |
| The slider under them | How large the brush is on the screen, with a ring that shows it |

**Your hand and your speed zoom with you**, your place in the world does not jump. So the same finger carves a hole in a grain of sand or in a mountain.

**+ goes to the place in the middle of the picture.** If you look at the horizon, that place is far away. So after **+** and then **-** you stand higher above the stone than before. Your hand grows to fit the new height, or you would hang in the sky and hardly move.

At the top you see how wide the picture is, in metres and in words ("about as wide as a hair"), and how large the file is. At the top right are the **pictures in a second**. Tap them for all numbers, minute by minute, with a button to copy them.

## How far it goes

| | |
| --- | --- |
| Finest place | 10^-274 metres |
| Farthest place | 10^77 metres. All that people can see of the universe is 10^27 wide |
| From one to the other | 1,170 doublings |

**Honestly: this is very far, but it is not endless.** From where you stand, holding **+** takes about two and a half minutes to the end of the numbers. The stone would go on there, but the numbers of the game end, and the app says so. The plan was 10^-49 metres, so it is 225 zeros more than planned. For more, the numbers must become able to grow, and that is a larger change. I ask you below.

## How it works

**1. The stone is a rule.** A ball with waves on it, each half as long as the one before, without a last one. So there is nothing to load and nothing to store. Small stone is speckled: each size has its own grain, and you see only the grains that are wide enough for a pixel.

**2. Numbers of 1,408 bits** for the place of your eye (`native/big.h`). The graphics chip never sees them. It gets up to 64 windows around the eye, each 65,536 times larger than the one before (`native/deep.cpp`).

**3. Rays do not wait for detail.** In Stage 0, a ray that came to unfinished stone saw a large block. Now it asks the rule itself and finds the true surface at once (`shaders/closer.glsl`). The tree becomes finer in the background, and that makes the next rays cheaper. **That is why nothing loads.**

**4. Light from the stone around.** Every patch of 8 x 8 pixels remembers the light that comes from the stone around it. A few patches in each picture send a new ray. So a shadow is not black: it gets light from the sunny slope beside it. A patch that knows little yet does not believe a single very bright ray, or bright spots would flicker while you zoom. Your eye also gets used to dark and bright.

**5. What the hand did** is a ball that moves along a curve. The rule does not know it, so there the tree has to become as fine as a pixel. Coarse places come first: half a second after a fast zoom into a groove, 0.1 % of the pixels are visibly wrong. The surface of a carving has its own small waves, so it looks like broken stone and stays rough however near you go. When a kosmos opens, the game first makes the stone near your strokes fine, and only then shows the first picture. So it is right from the first moment. Its light, too: every patch asks 16 times before you see it, and the edges of shadows are looked at again. Or the first picture would be full of dots.

If the phone hangs for a moment, all that your finger did meanwhile waits in its order. So no stroke gets lost, and two never become one.

**6. The file** holds the number of the stone, your strokes and where you stood. [How large it is](05-KOSMOS-FILE.md#what-stage-1-really-writes).

## How it holds 120

The detail control of [Stage 0](04-KEEPING-120.md) stays, and five things are new:

| New | Why |
| --- | --- |
| **One ray for up to four new pixels** when time is short. Each gets its own ray as soon as there is time | When you run and turn at once, 7 to 11 of 100 pixels are new in every picture. With one ray each, 46 of 100 pictures came late. Now 0 |
| **The picture may shrink to 320 x 704** while you run fast. It was at least 384 x 840. It grows back within some seconds after you stop. Only when more than half of the picture is new each time, as when you race at 1,000 km/h close over the ground, it may be 256 x 560 | Fewer visible mistakes in motion than with the larger picture: 2.3 instead of 4.3 % of the pixels |
| **The ground lifts you at once** when you run. Before, it pushed softly | At 500 km/h and more one ran into the next hill, and every picture was completely new: 2.3 % came late |
| **It feels the warmth.** When Android says the phone is close to slowing down, each picture gets less work, 5.5 ms instead of 7 | So the phone cools before it has to slow down |
| **Ready programs for the chip are kept.** The first start prepares them, all later ones only read them | On the virtual phone the second start took 1.8 seconds |

**Calculated for ten minutes of play:** 99.8 % of the pictures in time in the worst minute, 100 % in the last, and the memory never more than 51 % full. The real shaders did the work here, and the times come from what your phone needed for each piece of work in run 3. [Minute by minute](11-PHONE-MEASUREMENTS.md#ten-minutes-minute-by-minute).

## What is not perfect

- **While you run at 14 m/s and turn,** the newest places at the edge are coarse for some hundredths of a second.
- **The numbers end** at 10^-274 metres, see above.
- **From far out there is only one sun and one moon.** Other suns and galaxies come in Stage 9. So "galaxy distance" is there, but the galaxy is not.
- **The rock has one colour family.** Materials come in Stage 2, and undo, too.
- **You go through stone while you hold ▼.** There is no body yet.

## Your part

1. Install it and tap **Begin**.
2. **Hold +** until you are tired of it. Then hold **-** until you see the moon, and on until the sun is a star.
3. **Carve** something, add something, go back with the back button. Look at the file size on the first page, and open the kosmos again. Is everything there?
4. **Play for ten minutes.** Then tap the number at the top right, **Copy**, and paste it here. The report says for each minute how many pictures were in time and how warm the phone was.
5. Tell me about: stutter, flicker, places that look wrong, and whether the controls feel right.

**Good when:** at least 99 of 100 pictures are in time after ten minutes, the zoom feels endless to you, nothing loads, and the file is a few KB.

## Decisions for you

- **Is 10^-274 metres deep enough?** If not, I make the numbers grow while you zoom. Then the end is only the patience of your phone.
- **Is ten times a second the right speed for + and -?**

The code: `src/kosmos.goose`, `native/deep.cpp`, `native/kosmos.cpp`, `native/play.c`, `android/java/KosmosActivity.java`, `android/java/KosmosPad.java`. The tests: [06](06-MULTIPLAYER-AND-BUILDS.md#building-it-yourself).
