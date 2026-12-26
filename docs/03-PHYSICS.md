# The physics

## The goal

Endless solids that fall and collide, and everything can affect everything.

## Why a faster Box3D is not enough

- The fastest published method I found (AVBD, 2025) needs 17.6 ms for 510,000 blocks on an RTX 4090.
- Your phone has about 1/140 of that card's power. That gives roughly 200 blocks per millisecond, at best.
- Box3D and all engines of its kind have the same wall: they work on **every** object.

No faster solver reaches "endless". The way out is the same as for the picture: **work on what can be noticed.**

## The key number

A phone picture of 512 x 1109 pixels has room for at most about **8,900** solids of 8 x 8 pixels. A billion stones may be falling, but you can never see more than that many clearly at once. So the work has a ceiling, and the number of solids does not.

## Five ways to move

Every solid is always in one of these. It changes by itself, and you should not notice.

| | What it is | Cost |
| --- | --- | --- |
| **Resting** | Part of the world. Wakes when touched | Nothing |
| **Full** | Own contacts, spin, friction, joints, breaking | High. Some hundreds on the phone, thousands on the PC |
| **Group** | Solids that move together count as one until a hit splits them | One solid for the whole group |
| **Guided** | You see each one. The stream it is in carries it, plus a cheap "do not overlap" check | Very low. Thousands |
| **Stream** | Too many or too far to tell apart. A cell only knows how many, how heavy, how fast, how hot, which shapes | Per cell, not per solid. A billion costs the same as a thousand |

**What decides:** size on any player's screen, how close it is to a player, whether you hold it or built it, and how hard it is about to hit.

**What never gets lost:** mass, momentum, spin and energy are carried over at every change. Stones that come out of a stream are the right kinds, in the right numbers.

This is built on published work: groups (Coevoet, 2020), solids and streams side by side (Hybrid Grains, 2018, almost 7 times faster in one example), and guided grains (Gupta, 2025: almost 2 million visible grains from 97,000 calculated ones). What is new here is joining all of them and letting the screen, the touch and all players decide.

## The solver for full solids

- **Start: AVBD.** It stays stable with stiff stacks, and it can stop early when time is short. The authors' example code is MIT.
- It runs on the phone's fast processor cores, because the graphics chip is busy with light.
- 120 small steps per second, in time with the picture.
- Contacts are found tree against tree. It goes to finer cells only where the two shapes could really touch.
- Things in free fall need no small steps. They take one large step to the next possible hit.
- **Test:** the same pile on your phone, once with Box3D and once with ours. If ours does not clearly win, I change it before we go on.

## Bending

- A bent thing has a coarse frame of 8 to about 200 points. Only these are worked out.
- Its voxels ask the frame where they are. So a bent bridge with a billion voxels costs a few hundred points.
- The frame gets finer only where the bend is sharp.

## Cracking and breaking

- The frame also knows the strain. Where it is too high, a crack begins.
- The path follows the material: wood along the grain, glass in long shards, stone in chunks.
- The crack is one small note: where, how strong, which random number. Its fine teeth appear when you look closely.
- The pieces share the original shape. A wall in 500 pieces does not become 500 copies.

## Burning and melting

- Each region keeps a few coarse numbers: how hot it is, how hot it was, how much has burnt or melted.
- Only the **edge** of a fire or a melt is worked out. The burnt middle and the cold rest cost nothing.
- The fine look (char, embers, drips) comes from the material's rule, at any zoom.
- Melted matter becomes a liquid and joins the water system. When it cools, it becomes a solid again.

## Water, smoke, fire and air

- **No falling sand rules.** Real flow with speed and pressure, on cells of different sizes.
- Small cells at the surface and near you, large ones deep down and far away.
- Splashes and drops become guided grains, then join the water again.
- Air uses the same cells: wind, blasts, rising heat, smoke. Fire eats the oxygen and dies without it.

## Not one big matter system

You asked not to repeat Agon's unified matter. On your phone, its first test scene of 25,536 particles took 79 ms for a single sixtieth of a second. A later, smaller one of about 4,000 particles still took 5.6 ms.

Here there are four small systems, each made for its job: **solids, flow, heat and damage, air.** They meet in the tree. Each one leaves its push, heat and matter in the cells, and the others pick it up. So everything can affect everything, without a rule for every pair.

## Honest limits

- An endless number of solids, **each** fully worked out, is impossible on any machine. What you get: no limit on how many exist and move, and full detail wherever you could notice.
- In a huge avalanche, one certain far stone may end up in a slightly different place than if you had stood beside it. The avalanche as a whole behaves the same.
- The change between the five ways must be invisible. That is the hardest part of the physics, and you are the judge in Stage 4.
