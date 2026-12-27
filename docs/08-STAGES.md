# The stages

Each stage ends with a build that **you** test. The next one starts only when you say so. If a stage misses its goal, we repair it first or change the plan.

## How to install on your phone

1. Open the link that I send you. It needs no account.
2. Download the file that ends with `.apk` and tap it.
3. Android asks whether the browser may install apps. Allow it. Xiaomi may show one more warning with a short wait.
4. Open Kontinuum.

A new version installs over the old one, and your kosmoses stay.

**To report:** the app has a button "Copy report". Tap it and paste the text here, with a few words about how it felt. The report holds speed and phone details, and nothing leaves the phone by itself.

**On the PC, when it is back:** download the zip, unpack it, start `kontinuum.exe`.

---

## Stage 0: The check

**State: one goal reached, one open.** Version 0.1.1 ran on your phone on 26 December 2026. The screen shows a true 120.1, own code runs, and the stone is drawn right. But a whole picture took 40.41 ms instead of 8.33. So the second part, speed, follows below.

A tiny app, a few minutes of your time. It answers what could break the whole plan.

- **In it:** a moving pattern that shows the true speed of the screen, tests of the ways to trace rays, and a piece of code that the app compiles and loads by itself.
- **You test:** start it, wait, paste the report.
- **Good when:** the screen truly shows 120, and one way of tracing is fast enough.

What it does, in this order:

1. **The screen.** Two moving bars. The upper one moves in every picture, the lower one 60 times a second. The app counts when each picture truly reached the screen: without a wish, with the wish for 120, and with the fastest mode. If it stays below 100, it asks you to slide a finger over the screen, because some phones only speed up then.
2. **The graphics chip.** How much it can calculate, read and copy in a second.
3. **Rays.** The same stone seen in four ways: an arm's length away, turning fast, on a hill, walking fast. Each is traced from zero, as in 0.1.1, and in the new way. The app compares the pictures, so that a fast way that shows something wrong is found out. You should see gray stones, and a black sky in all views but the first.
4. **Own code.** The app writes a small program in Goose, builds it on your phone and runs it. Mods need this.
5. **Whole pictures, held at 120.** Three parts of 12 seconds: looking around, turning fast, walking fast. The app chooses for each picture how much it can do in the time.

The report shows the answers first and all numbers below them. If the app is interrupted or stops by itself, open it again: it shows how far it came, and that is also worth sending.

It is not a game yet: gray stone, one sun, nothing to touch. The app asks for no permissions and never goes online.

## Stage 0, second part: Speed

**State: 120 reached on your phone, but the picture is not clean yet.** Version 0.1.2 ran at 119.6 to 120.1 pictures a second on 26 December 2026, with a small picture of 256 x 560 pixels, and it smears where something is seen for the first time. [All numbers and the cause](11-PHONE-MEASUREMENTS.md#run-3-app-012-26-december-2026-from-your-phone-all-numbers-count). By our own rule, a stage that misses its goal is repaired before the next one starts. So this comes before Stage 1.

### Your part

Start it, wait, tap "Copy report" and paste it here. Before each of the three moving parts at the end it makes the stone new. That takes a moment.

Look at the moving parts and tell me about:

- **Smooth?** Does it look like 120 when it turns, or does it stutter?
- **Holes:** gray or black places inside the stone.
- **Smears:** stone that is pulled long, or a ghost behind an edge.
- **The edge of the screen while it turns:** new land comes in there. It may look blocky for a moment. Is that all right for you, or ugly?
- **Flicker** of light and shadow.
- **Sharpness:** does the whole picture get softer and sharper again?

In the report, the line **"Does the stone hold 120?"** is the answer.

- **Good when:** it says YES, and you like what you see. It says YES when all three parts have more than 115 pictures a second and more than 95 of 100 in time.
- **If not:** I show you the best I have, and we decide together what to give up.

### What I tried

| Idea | Result |
| --- | --- |
| **Trace only what is new** | Works. It saves the most. 3 to 9 of 100 pixels get a ray |
| **The same for the light** | Works. 0.3 to 1.5 of 100 pixels ask the sun |
| **Begin deeper in the tree** | Works. Each ray begins at the depth of its neighbours, and at the deepest node that holds both the eye and that place |
| **Larger voxels, smaller picture** | Works as a control for hard moments. It learns from the last pictures what fits |
| Four thick rays that find the empty space first | A small help: 18 of 100 reads less where whole areas are new. Kept |
| Taking back places that got lost between two pixels | A large help that I had not planned: it halved the number of rays. Kept |
| New detail for the coarsest places first | Works. Halved the coarse edge in the first moment of a fast turn. Kept |
| Several levels of new detail in one picture | Helped only a little and took about 15 % more memory. Taken out |
| Starting from the last picture with 2 x 2 pixels | Slower than with 4 x 4 on your phone. Taken out |
| Boxes drawn by the chip | The slowest way on your phone. Taken out |
| A softer sun, so that light can be guessed from farther away | Changed nothing. Taken out |

## Stage 0, third part: The clean picture

**State: built as version 0.1.4, repaired in 0.1.8. It waits for your phone.** [All numbers of 0.1.4](11-PHONE-MEASUREMENTS.md#version-014-the-clean-picture), [all numbers of 0.1.8](11-PHONE-MEASUREMENTS.md#version-018-blotches-while-walking).

| Step | State |
| --- | --- |
| 1. Light is never copied along | Built. Every small group of new pixels asks the sun itself |
| 2. Stone is made before it comes into view | Built. In the replay the blotches in the first second of a fast turn fell from 57.2 to 16.0 % |
| 3. The chip runs at full speed | Built. The app asks Android for it. **Only your phone can show if it obeys** |
| 4. A larger picture, at least 384 x 840 | Built. It holds 120 only if step 3 works |
| 5. An honest check | Built. One answer for the stone, one for the moving picture, and since 0.1.8 one for walking |
| 6. No blotches while you walk | You saw them in 0.1.6. Repaired in 0.1.8: in the replay of a sprint they fell from 12.0 to 2.8 % |

Version 0.1.3 was [walk mode](12-WALK-MODE.md), 0.1.5 to 0.1.7 made its steering better. Its picture gets all the repairs, too.

### Your part

1. Tap **"Walk around"** and walk: slowly, then a jog, then a sprint. Do you still see blotches on the ground?
2. Turn quickly with your finger. Is it as clean as before, or better?
3. Start the check, wait about three minutes, tap "Copy report" and paste it here.
4. Tell me about: smears, blotches, stutter, sharpness, and a phone that gets warm.

These lines in the report are the answers:

- **"Does the stone hold 120?"**
- **"Is the stone right?"** Only the still views.
- **"Is it clean while it moves?"** YES, ALMOST or NO.
- **"Is it clean while it walks?"** The same, new in 0.1.8.
- **"Does the chip run faster when asked?"** If this says NO and the pictures come late, the picture has to get smaller again, or we find another way. Then I ask you.

**Good when:** 120 holds, the stone is right, and **you** see no smear and no blotches. If the app says ALMOST and you like what you see, it is good.

## Stage 1: The endless stone

**State: built as version 0.2.0. It waits for your phone.** [How it is played](13-KOSMOS-MODE.md), [all numbers](11-PHONE-MEASUREMENTS.md#version-020-the-endless-stone).

The smallest thing that proves the engine.

- **In it:** one bare planet with a sun. Zoom from a grain of its ground out to galaxy distance. Our path tracer. Carve and add. Save as a tiny kosmos. The detail control.
- **You test:** zoom in until you are tired of it. Zoom out to space. Carve something, close the game, open it again. Look at the file size.
- **Good when:** 120 FPS after ten minutes, no end to the zoom, no loading, a file of a few KB.

| Goal | State |
| --- | --- |
| 120 FPS after ten minutes | **Only your phone can say it.** Here I played ten minutes with the times that your phone reported: 6.6 ms for a picture, 99.5 of 100 in time. That holds only if your chip runs at full speed |
| No end to the zoom | Down to 10^-1177 metres, up to 10^27. So there is an end, but it takes 22 minutes of holding + to reach it |
| No loading | None while you play. Opening a kosmos takes a moment, and only your phone can say how long |
| A file of a few KB | A new kosmos has 79 bytes, one with three strokes 140 to 260 bytes, one with 306 strokes 6.4 KB |
| Carved things are still there | Tested in the game itself: carved, closed, opened again, the same picture |

### Your part

1. Tap **New kosmos**. Hold **+** until you are tired of it. Then hold **−** until the planet is a ball, and longer, until you see only black.
2. Tap **To my body**.
3. Tap **Carve** and pull a finger over the ground. Then **Add**. Zoom into what you made, and carve something tiny inside it.
4. Tap **Back** and open the same kosmos again. Is everything there? How large is the file?
5. Play for **ten minutes** in one go. Then tap **Report** and paste it here.

The report begins with the answer: **"Does it hold 120?"** It says YES when 99 of 100 pictures came in time, and only after ten minutes.

Tell me about:

- **Stutter**, above all while you carve and when you zoom quickly.
- **Softness:** while everything rushes past, the picture gets smaller, down to half. It should be sharp again a moment after you stop. Is that all right for you?
- **The speed of the zoom:** 3 doublings a second with + and −. Too slow, too fast?
- **The brush:** is a ball of 7 of 100 of the screen's height the right size?
- **Blotches or black dots**, and where.

### What is not in it

- Only this planet and this sun. So a galaxy away there is nothing to see but rings that say where they are. More of them come in Stage 9.
- No undo, no brush sizes, no colours. That is Stage 2.
- Nothing falls. What you add in the air stays there.

## Stage 2: Building

- **In it:** sculpting tools of any size, copy and rows, undo, the first materials with endless detail, lamps. The first Windows build.
- **You test:** make something complicated and copy it a million times. Zoom into the materials.
- **Good when:** no stall when copying, 120 FPS with the million in view, and building feels good to you.

## Stage 3: Mods

Early on purpose, so that everything after it is made in a way mods can change.

- **In it:** the mod manager, the whole source inside the game, building on the phone, safe start, three example mods. One of them changes the engine.
- **You test:** switch them on, change a number yourself, look inside the source.
- **Good when:** an engine mod works on your phone, and a broken mod cannot lock you out.

## Stage 4: Endless solids

- **In it:** all five ways to move, throwing and grabbing, stacks, avalanches. The comparison with Box3D.
- **You test:** drop a mountain of blocks. Throw something into it. Try to catch the moment when detail changes.
- **Good when:** 120 FPS with a million falling solids, and you cannot see the changes unless you search for them.

## Stage 5: Matter that changes

- **In it:** bend, crack, shatter, heat, burn, melt, freeze.
- **You test:** bend a beam until it breaks. Burn wood, melt metal, drop glass. Zoom into the crack.
- **Good when:** it looks and feels right to you, at 120 FPS.

## Stage 6: Water, air and fire

- **In it:** water, smoke, wind, blasts, fire that needs air, floating and sinking, sound that travels through air.
- **You test:** flood something, blow something up, put a fire out by closing it in.
- **Good when:** it moves like the real thing and not like falling sand, at 120 FPS.

## Stage 7: Living bodies

- **In it:** a player body and simple NPCs, all of world-grid voxels. Walking, climbing, being pushed.
- **You test:** walk through everything you built, zoom into your own hand.
- **Good when:** moving feels good on touch, and bodies react like all other matter.

## Stage 8: Together

- **In it:** phone and PC in one kosmos, joining in the middle, mods that come along.
- **You test:** build and break things with a friend or on two devices.
- **Good when:** both see the same kosmos, and the phone keeps 120 FPS.

## Stage 9: The cosmos

- **In it:** travel between planets, suns and galaxies without loading, light that is right at every distance, building on several planets.
- **You test:** fly from a stone in your hand to another galaxy and back to the same stone.
- **Good when:** no jump, no shaking, no loading, and the stone is still there.

## Stage 10: Finish

- **In it:** polish, sound, first steps for new players, long tests, release builds.
- **You test:** everything, for as long as you like.
- **Good when:** you say so.

Large-scale world generation is left out on purpose, as you asked. It can come after this, as its own project or as a mod.
