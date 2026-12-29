# The light

## The problem

- The phone's graphics chip (Adreno 810) has **no ray tracing hardware**. The source of Mesa's driver says so.
- I found no published path tracer that runs at 120 FPS on a phone.
- So this is our own, and it must waste nothing.

## How it works

**1. Find what each pixel sees.**
A ray walks through the tree and stops at the first full cell that is not larger than a pixel.

- Starting from zero is too slow: about 113 steps for each ray when you stand on the ground.
- Starting each ray from what the last picture knew was not enough: 29 to 35 ms outdoors on your phone (version 0.1.1), and 1.6 was the plan.
- **So since 0.1.2 most pixels get no ray at all.** When you turn fast, 97 of 100 were already there in the picture before.

A picture is made in these steps now:

1. **Move.** Every place that the last picture saw goes to the pixel where it is now. If two want the same pixel, the nearer one wins.
2. **Settle.** Each pixel looks at what it got. If two places landed on one pixel, the one that lost goes back beside it. Real holes and edges get a ray. So do a few old pixels in turn: every pixel is looked at again about once a second.
3. **Look ahead**, since 0.1.4. Some rays go past the edge of the screen, to the side where you turn, and ask for the stone and the light there.
4. **Rays.** Each starts close to its target, at the depth of its neighbours, and deep in the tree instead of at its root. Where a whole area is new, four thick rays for 8 x 8 pixels go first and find the empty space. **Since 0.1.8 a ray does not end at the front of a voxel,** but goes on to the true ground behind it.
5. **Fill**, since 0.1.8. When you walk, the ground in front of you spreads, and new pixels open between the old ones: about 4 of 100 in each picture. The rule that makes the ground also says what lies there. That needs no ray. Where a whole strip is new, every second pixel gets a ray and the others are filled this way.
6. **Light.** Only where it is not known yet.

**Why the last two matter:** until 0.1.6 a pixel remembered a place slightly in front of the ground, and opened pixels showed a copy of their neighbour. While you turn, nobody sees that. While you walk, both slide over the ground and tear its grain into [soft spots](11-PHONE-MEASUREMENTS.md#version-018-blotches-while-walking).

How right the picture is, was compared pixel by pixel with one where every pixel got its own ray from zero: [the numbers](11-PHONE-MEASUREMENTS.md#run-3-app-012-26-december-2026-from-your-phone-all-numbers-count).

**2. Light lives in the world, not in the picture.**
Every visible patch of the world remembers the light that reaches it. When you turn around, the light is already there.

**Built in Stage 1.** A patch is about 12 pixels wide on the screen and a cube of the world grid. It remembers how much light comes, and from which side. There is room for 65,536 patches in 1 MB. What nobody has used for the longest time makes room for new ones.

**3. A few new light rays in each picture.**
In 0.1.1 it was one ray for every 8 pixels, about 70,000 in each picture. On your phone they took 6.7 ms, and 1.1 was the plan.

**Since 0.1.2 only new places ask for light**, 1 to 2 pixels in 100 even when you turn fast. One ray lights four new pixels side by side.

**In 0.1.2 new pixels borrowed light from the pixel beside them. That was a mistake:** on your phone it [pulled shadows along](11-PHONE-MEASUREMENTS.md#why-it-smears-and-looks-like-blotches) when you turned. **Since 0.1.4 nothing borrows light.** Each new place asks the sun itself, and once more when its stone has become fine. **Since 0.2.1, in your kosmos,** one ray to the sun lights a new place of 4 x 4 pixels for a moment, until its pixels ask themselves. It is never pulled along, because each new place has its own. **Since 0.2.3 a light ray asks the rule if stone is really there,** as a ray from the eye does. Before, the box around the stone was enough for a shadow, and that made [black specks in grooves](15-ZOOM-AND-BRUSH.md).

**Since 0.2.0, in your kosmos, light bounces** (`shaders/kosmos/bounce.comp`). Since 0.2.2 also in walk mode. The check still has only the direct light of the sun.

- About 1,600 patches in each picture send one ray to anywhere. That is 8 % of the time.
- The directions of one patch follow a pattern that spreads them evenly. With dice it needed several times as many rays to look calm.
- What a ray brings also goes to a patch that is four times as large. So a new place knows a little about its light at once, and never starts black.
- **Since 0.2.4 a new patch takes over the light that the last picture showed there.** The size of the patches follows the zoom. After each doubling all of them are new, and before that they were flat grey for a moment.
- Direct light and shadows are still exact for each pixel. Only the soft rest comes from the patches.

- Some go to the sun or a lamp. That gives real shadows.
- Some bounce. Where they land, they read the remembered light. So light bounces on and on, over several pictures, without extra rays.
- They go first where the light is least certain.

**4. It splits like everything else.**
Light starts in blocks of 8 x 8 pixels. A block splits only where the light changes: at edges and shadow borders. An even wall stays in large blocks.

**5. Clean and enlarge.**
A small filter and an upscaler make the final picture. Qualcomm gives one away as open source (Game Super Resolution 2, BSD licence).

## From a hand's length to a galaxy

- A ray gets wider with distance and stops at larger cells. So a galaxy costs no more per pixel than a stone.
- Most of space is empty. A short list says which size levels hold anything, so a ray jumps over the empty ones.
- Every node knows how much light comes from everything inside it. A far galaxy is one light. Come closer and it splits into arms, then stars, then a sun with planets.
- Step lengths are counted in cells of the current size, not in metres. In metres, the phone's numbers would overflow at such distances.

## What we take from Specter

Specter is MIT, so its code and numbers may be reused:

- light in real units, the sky model and measured metals
- the start of its picture filter
- its test scenes with known answers, for example a white room that must come out at exactly 1

**Not there:** a Nanite-like system. I looked through the whole public source, and there is none. We build that part new.

Specter follows eight colours of light. On the phone we use three wide ones, because memory speed is the limit. The PC can use eight.

## Honest limits

- After a sudden change (an explosion, a lamp switched on) the light needs some pictures to settle. It starts soft and gets sharp.
- Mirrors and clear glass need extra rays. On the phone they will be less sharp than on the PC.
- Trivox is not used as a reference.
