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

Version 0.1.3 was [walk mode](12-WALK-MODE.md), 0.1.5 to 0.1.7 made its steering better. Its picture gets all the repairs, too. Since 0.2.2 it is drawn by the same code as your kosmos.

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

**State: built as version 0.2.0. You chose this build and tried it. You saw stone that smears over the sky. 0.2.1 repaired most of it in your kosmos. You still saw some: walk mode had none of the repairs. 0.2.2 has them, and your phone counted 0.00 % false stone. But the zoom smeared, and carving left black pixels. 0.2.3 repaired most of it. Then you saw stone in the sky while you zoomed, and the check said nothing. 0.2.4 repairs the zoom and the check, but it did not start your kosmos on your phone. 0.2.5 repaired the start: you say that the kosmos starts now. But when you zoomed far in on a corner, the graphics chip stopped. 0.2.6 repaired that. Then you saw black blotches that grow while you zoom into a corner, and the game lagged there. 0.2.7 repairs both, and it waits for your phone.** [How it works and what you can do](13-KOSMOS-MODE.md). [What was wrong with the sky, and the numbers](14-STONE-AND-SKY.md). [What was wrong with the zoom and the brush](15-ZOOM-AND-BRUSH.md). [Stone in the sky while you zoom](16-SKY-WHILE-ZOOMING.md). [Why it did not start](17-THE-START.md). [Why the chip stopped in the far zoom](18-FAR-ZOOM.md). [Black blotches and lag in the corner](19-THE-CORNER.md). [All other numbers](11-PHONE-MEASUREMENTS.md#version-020-waiting-for-your-phone).

The smallest thing that proves the engine.

- **In it:** one bare planet with a sun. Zoom from a grain of its ground out to galaxy distance. Our path tracer. Carve and add. Save as a tiny kosmos. The detail control.
- **You test:** zoom in until you are tired of it. Zoom out to space. Carve something, close the game, open it again. Look at the file size.
- **Good when:** 120 FPS after ten minutes, no end to the zoom, no loading, a file of a few KB.

| Goal | State |
| --- | --- |
| No end to the zoom | Built. Inwards to a view 10^-1200 m wide, outwards to 10^87 m. That takes 11 minutes of holding + |
| No loading | Built. One tree, nothing is swapped. Opening a kosmos takes half a second to a second on your phone, calculated, and [up to two seconds deep in a corner](19-THE-CORNER.md) |
| A file of a few KB | Built and measured. A new kosmos has about 50 bytes, a stroke adds 20 to 26. So 100 strokes are about 2.5 KB |
| Our path tracer | Built. Direct light and shadows for each pixel, and now light that bounces |
| Carve and add, save and load | Built, at every size. Undo came along, because it was cheap |
| 120 FPS after ten minutes | **Only your phone can show it.** In a replay with the costs of your phone, all 15 ways to move are in time with a cool chip. With a hot one at 45 % of its speed, 6 of 11 are, and the others have one to three late pictures. In ten minutes of play with 0.2.0, 307 of 72,000 pictures were late, 0.4 %. With 0.2.1 I ran only the first minute again: 40 of 7,200 late, 0.6 % |
| Stone is stone, sky is sky | **Repaired in 0.2.1 in your kosmos, and in 0.2.2 in walk mode.** There up to 7.8 % of the picture was false stone in a fast swipe. [Now](14-STONE-AND-SKY.md) at most 0.02 % on a cool chip, in both. Your phone counted 0.00 % with 0.2.2, **but it did not look while you zoomed.** [Since 0.2.4](16-SKY-WHILE-ZOOMING.md) it does |
| Clean while you zoom and carve | **Repaired in 0.2.3 and 0.2.4.** With many strokes at one place, 0.2.2 was late, smeared in the zoom and showed black pixels. [Now](15-ZOOM-AND-BRUSH.md) there are no black ones in the test, and hardly any smear. Between ridges the zoom was still not clean: the eye was thrown into the stone behind it. [0.2.4 repairs that](16-SKY-WHILE-ZOOMING.md). **With 0.2.6 you saw black blotches that grow** while you zoom into a corner. [0.2.7 repairs them](19-THE-CORNER.md): in the test they fell from 7.2 to 0.4 % of the picture, and a picture there takes 10 ms instead of 86. **Only your eyes can say if it is gone** |
| The kosmos starts | **0.2.4 got stuck on your phone.** I could not make that happen here. **0.2.5 starts, you said so.** [It](17-THE-START.md) asks much less of your chip, says where it gets stuck, and starts itself again in a careful way |
| The graphics chip does not stop | **It stopped on your phone** with 0.2.5, when you zoomed far in on a corner. I could not make that happen here. [0.2.6](18-FAR-ZOOM.md) gives the chip shorter pieces of work. If the chip stops all the same, the app goes on by itself. **Your report of 0.2.6** shows that it stopped once more, in the first view deep in a corner. [0.2.7](19-THE-CORNER.md) makes that view of short pieces, too |

### Your part

1. Install the new version over the old one and tap **Open your kosmos**. Take the old one, with the many strokes. If the app starts itself again, that is all right: tap **Copy report** afterwards and send it.
1. **Add something and keep zooming into its corner,** slowly and fast. Do it again while you turn, and once right after you added it. **Do black blotches grow? Does it lag?** Close the app there and open it again. If the top line says that the graphics chip stopped, send the report.
2. **Zoom in and out where you carved most,** slowly and fast. Does it smear? Go down between the ridges, too: does stone show in the sky while you zoom? Then hold still for five seconds, so that the check can work through its pictures. **Carve there,** also through a ridge that you added. Do you see black pixels?
3. **Look at the skyline and swipe as fast as you can,** to the side and up from the ground. Do it standing, very near and from space. Does the stone still smear over the sky?
4. **The same in walk mode:** go back, tap **Walk around**, sprint and swipe. Then open your kosmos again.
5. **Zoom in** with two fingers or by holding **+** until you are tired of it.
6. **Zoom out** to space, by holding **−**.
7. **Go back in**, tap **Carve** and draw on the stone. Tap **Add** and draw. Try **Undo**.
8. **Close the app and open it again.** Is everything there? The size of the file stands at the top.
9. **Play for ten minutes.** Then tap **Menu**, **Copy report** and paste it here. It has one line for each minute: how many pictures a second, how many in time, and how warm the phone was. Under "STONE IN THE SKY" it says how much false stone your phone itself counted.

Tell me about:

- **Clean?** Any stone in the sky, any lines at the edge while you swipe.
- **Smooth?** While you zoom, while you carve, and after ten minutes.
- **Does it look right?** Blotches, holes, flicker, stone that jumps when it gets finer.
- **Does the brush feel right?** Its width, and that it follows your finger.
- **Lost?** Did you know where you were at every size?

## Stage 2: Building

- **In it:** sculpting tools of any size, copy and rows, ~~undo~~ (already in Stage 1), the first materials with endless detail, lamps. The first Windows build.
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
