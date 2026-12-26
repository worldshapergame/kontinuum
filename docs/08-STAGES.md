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

**State: a proposal. It starts when you say so.** It becomes version 0.1.3 of the same small app.

1. **Light is never copied along.** Every small group of new pixels asks the sun itself. In the replay, wrong light while looking around fell from 7.75 to 0.39 %, for about 0.13 ms more.
2. **Stone is made before it comes into view.** The app knows where you turn and walk. A few rays look a little past the edge of the screen, so that the stone there is fine when you see it. The most this can bring: from 30.9 % visibly wrong down to about 3.6 %, as on the second look. This is the largest piece of work, and not tried yet.
3. **The chip runs at full speed.** The app tells Android how long a picture may take and how long it took. Android has a function for that. Whether your phone listens to it, only your phone can show. If it does not, the app tries larger pictures in bigger steps, so that the chip wakes up.
4. **A larger picture.** With the chip at full speed, 384 x 840 pixels should fit: about 6.2 ms in the fast turn, calculated from your phone's numbers, not measured. The full 512 x 1112 would need about 10.5 ms there, so it only fits in calmer moments.
5. **An honest check.** It says which part is wrong and why, for the still views and for the moving parts, each on its own. And it checks the first second of the fast turn, not only the end.

- **You test:** the same as before. Look at new land in a fast turn.
- **Good when:** the app says 120 and "right" for each part, and you see no smear and no blotches.

## Stage 1: The endless stone

It starts when the speed is solved on your phone and you say so.

The smallest thing that proves the engine.

- **In it:** one bare planet with a sun. Zoom from a grain of its ground out to galaxy distance. Our path tracer. Carve and add. Save as a tiny kosmos. The detail control.
- **You test:** zoom in until you are tired of it. Zoom out to space. Carve something, close the game, open it again. Look at the file size.
- **Good when:** 120 FPS after ten minutes, no end to the zoom, no loading, a file of a few KB.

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
