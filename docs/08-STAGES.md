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

**State: one goal reached, one missed.** Version 0.1.1 ran on your phone on 26 December 2026. The screen shows a true 120.1, own code runs, and the stone is drawn right. **But no way of tracing is fast enough:** the best one takes up to 34.88 ms, and a whole picture 40.41 ms instead of 8.33 ([all numbers](11-PHONE-MEASUREMENTS.md)).

A tiny app, a few minutes of your time. It answers what could break the whole plan.

- **In it:** a moving pattern that shows the true speed of the screen, tests of three ways to trace rays, and a piece of code that the app compiles and loads by itself.
- **You test:** start it, wait, paste the report.
- **Good when:** the screen truly shows 120, and one way of tracing is fast enough.

What it does, in this order:

1. **The screen.** Two moving bars. The upper one moves in every picture, the lower one 60 times a second. The app counts when each picture truly reached the screen: without a wish, with the wish for 120, and with the fastest mode. If it stays below 100, it asks you to slide a finger over the screen, because some phones only speed up then.
2. **The graphics chip.** How much it can calculate, read and copy in a second.
3. **Rays.** The same stone seen in four ways: an arm's length away, turning fast, on a hill, walking fast. Each is traced from zero, from the last picture (with blocks of 4 x 4 and of 2 x 2 pixels), and with boxes that the chip draws. It also compares the pictures, so that a fast way that shows something wrong is found out. You should see gray stones, and a black sky in all views but the first.
4. **Own code.** The app writes a small program in Goose, builds it on your phone and runs it. Mods need this.
5. **A whole picture**, for 40 seconds: rays, new detail, sunlight, colour, enlarging. It shows whether the phone gets slower as it gets warm.

The report shows the answers first and all numbers below them. If the app is interrupted or stops by itself, open it again: it shows how far it came, and that is also worth sending.

**Tested before it came to you:** the whole check ran to its end on a virtual phone with Android 16, and the checker for Vulkan (the way to the graphics chip) found no mistake. That was also true for 0.1.0, and still the stone was missing on your phone: a virtual phone has no real graphics chip and forgives things that a real one does not. So **0.1.1 checks its own picture** and says in the report if it is wrong.

It is not a game yet: grey stone, one sun, nothing to touch. The app asks for no permissions and never goes online.

## Stage 0, second part: Speed

**State: a proposal. It starts when you say so.** By our own rule, a stage that misses its goal is repaired before the next one starts. So this comes before Stage 1.

It is the same small app, and again only gray stone. It tries faster ways, one by one, and measures each part alone:

1. **Trace only what is new.** This should help the most. When you turn fast, 97 of 100 pixels were already there in the picture before. When you walk fast, more than 99 of 100. Today the app traces all of them again. The new way moves them to their new place, traces the new ones, and checks a part of the old ones in turn.
2. **The same for the light.** The stone remembers its light. Only new places get a light ray, and a few old ones in turn.
3. **Begin deeper in the tree.** Today every ray starts at the root. Outdoors that is about 9 of 37 to 41 reads, close up 15 of 20.
4. **Larger voxels and a smaller picture for hard moments.** At the lowest setting a picture needs 5 million reads instead of 21 to 23 million. That helps, but alone it is not enough.

- **You test:** start it, wait, paste the report. And look whether anything smears or flickers.
- **Good when:** a whole picture stays below 8.33 ms with some reserve, and your phone shows 120.
- **If not:** I show you the best I have, and we decide together what to give up.

## Stage 1: The endless stone

It starts when the speed is solved. Its goal is 120 pictures a second, and today it would get 25.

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
