# The world

## The one rule behind everything

**Everything exists. Only what someone can notice is worked out.**

Your suggestion was: only what has a place in a pixel exists. For the picture, that is right and we use it. Alone, it breaks in four places:

- A rock behind you must still throw its shadow into view.
- A rock behind you must still be able to hit you.
- A friend sees other pixels than you do.
- If a pixel shows only the one thing at its centre, fine detail flickers when you move.

So the better version is:

- The world is a **rule plus your changes**. Any place, at any size, can be asked "what is here?", and the answer is always the same.
- We only ask where it can be noticed: by a pixel, by a light ray, by a touch, or by another player.
- A pixel shows the **average** of everything inside it, not one random piece. That stops the flicker.

This is why the cost follows the screen and not the size of the world.

## Voxels, SDFs or polygons?

| | Good | Bad |
| --- | --- | --- |
| Polygons (Nanite) | Fast on big PC cards | Hard to carve, crack and melt. Very tiny triangles are slow on phones |
| SDFs | Small, smooth, easy to blend | Many shapes in one place get slow. Cracks and burns are awkward |
| **Voxels that keep splitting** | Carve, crack, burn and copy are all easy. Always on the grid | Need a clever tree, or memory explodes |

**Choice: voxels that keep splitting**, as you prefer.

SDFs keep one small job: a brush or a rule can use a formula to answer "is this voxel full?". What you see, touch and break is always voxels. Unreal's newest Nanite also turns far foliage into pixel-sized voxels, so this direction is proven on PCs.

## It looks smooth

You chose **smooth**. So a voxel on the screen is as small as **one pixel**, at every distance and every zoom. You see round stones and clean edges, not blocks.

Voxels get larger only for the moments when 120 FPS needs it, and return to one pixel after that. See [04](04-KEEPING-120.md).

## The tree (instead of chunks)

- The whole cosmos is one tree. Every cell splits into 4 x 4 x 4 smaller cells, again and again.
- One tree node is 12 bytes: which of its 64 cells hold something, and where to find them. In the app of Stage 0 it has 16, with a colour and a slope for each node.
- No world chunks, no render distance, no last level.
- In memory there is only the part that someone can notice now. When you zoom in, cells split. When you leave, they are forgotten, because the rule can make them again.
- **How it forgets, built in Stage 1:** the memory has two halves. When one is 55 % full, new cells go into the other one, and what rays still meet moves there, too, a little in each picture. After about half a second everything that is still seen has moved, and the old half is free. No picture waits for it.

I measured this with a planet that has relief at every size (`evidence/`):

- One picture needed about 1.4 to 1.9 nodes per pixel when standing, on a hill or in an aeroplane.
- For the phone's picture that is roughly 10 to 13 MB, for a whole planet.
- From a hand's length away or from space it needed less.

## How big and how small

- A place is three whole numbers of 256 bits each.
- The largest place is about 4 x 10^28 metres, some 45 times the width of the observable universe.
- The smallest step is about 7 x 10^-49 metres, far below anything physics has a name for.
- It is one constant in the source. A mod can make it longer, so there is no true end.
- The graphics chip never sees these huge numbers. It gets places relative to your eye, one size level at a time. That is why nothing shakes far from the start point.

**Built in Stage 1.** Around the eye lie windows, one inside the other, each a cube of 2^32 steps and 65,536 times larger than the one inside it. A ray begins in the finest one that it needs and goes over into the next one when it has gone far. So a way from a grain of sand to another galaxy has 14 windows, and in each of them the ordinary numbers of the chip are exact enough. The processor does the exact sums with 256 bits, once for each picture and not for each pixel.

## Zoom: your view and your hand

You chose **view and hand**. When you zoom:

- **your view** goes closer or farther, without end
- **your hand** follows, so you carve a grain of sand or a mountain with the same finger
- **your body** keeps its size and its place. You never become tiny or gigantic, and other players always see you at normal size.

## Always on the grid, also when things turn

- Every moving thing keeps its own original voxels, plus where it is and how it is turned.
- For each visible world cell we ask: "which original voxel is here now?" The answer fills the **world's** cell.
- So a falling crate, your body and an NPC are always made of world-grid voxels. Nothing is ever drawn at an angle.
- We always ask the original, never the last copy. So things do not wear away by turning.
- Only visible cells are asked. A huge statue costs what its pixels cost.

## Copy a million times

- A copy is one small note: "that shape, here, turned like this".
- "A million copies in rows" is **one** note, not a million.
- Copies of copies work the same way.
- From far away, a node that holds a thousand copies has one average answer, so it costs one step.
- Carve one copy, and only that copy gets its own changes.

The idea of sharing equal parts of a voxel tree is well researched (HashDAG, 2020; trees that also share turned and mirrored parts, 2025). HashDAG is MIT, so we may use its code.

## Textures with endless detail

- There are no image files. Each material is a rule that says what is inside a cell at **every** size.
- Zoom into wood: boards, then grain, then fibres, then cells. Each texture pixel is a real voxel and splits into smaller ones.
- Each level only adds what the level above left open, so the average colour stays right when you zoom out.
- Below the last level that a material describes, its pattern goes on by a general rule. It never turns into a blur.
- A lesson from Trivox: phones are slow at the usual random-number maths. We read random values from a small table instead.

## "Nothing is fake": what I can promise

- No painted sky, no flat pictures of far things, no planets drawn from a ball formula. Far things are the same voxels, only larger ones.
- But no computer can **store** endless detail. Untouched detail comes from a rule. It is truly there in the sense that it is always the same, for everyone, and you can go there, touch it and break it.

## Air

- An empty cell is never "nothing". It holds air with pressure, warmth and what is mixed in.
- Still air follows a simple rule by height, so it costs nothing to store.
- Disturbed air is worked out: wind, smoke, heat, blasts. See [03](03-PHYSICS.md).
- Air slows things, carries sound, feeds fire and scatters light.
- Between planets the air rule gets thinner until almost nothing is left.
