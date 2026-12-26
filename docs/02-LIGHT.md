# The light

## The problem

- The phone's graphics chip (Adreno 810) has **no ray tracing hardware**. The source of Mesa's driver says so.
- I found no published path tracer that runs at 120 FPS on a phone.
- So this is our own, and it must waste nothing.

## How it works

**1. Find what each pixel sees.**
A ray walks through the tree and stops at the first full cell that is not larger than a pixel.

- Starting from zero is too slow: about 113 steps for each ray when you stand on the ground.
- So each ray starts from what the last picture already knew. My first small test needed 12 to 15 steps for that. The real code needs 22 to 27 outdoors.
- **On your phone that takes 29 to 35 ms outdoors, and 1.6 was the plan.** So this is not enough. Next I try to trace only the pixels that are new: when you turn fast, 97 of 100 were already there in the picture before ([more](08-STAGES.md#stage-0-second-part-speed)).
- Fewer than 1 pixel in 10,000 came out different.
- In turn, some pixels are still traced from zero in every picture. So any mistake is gone within a fraction of a second.

**2. Light lives in the world, not in the picture.**
Every visible patch of the world remembers the light that reaches it. When you turn around, the light is already there.

**3. A few new light rays in each picture.**
About one ray for every 8 pixels, about 70,000 in each picture. On your phone they take 6.7 ms, and 1.1 was the plan. So there must be fewer in each picture, and the remembered light must do more.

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
