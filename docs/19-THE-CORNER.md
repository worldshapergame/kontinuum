# Your report of 0.2.6: the corner

You installed 0.2.6, *"kept zooming into a corner"*, and sent **Copy report**. That report helped a lot. This page reads it line by line, says what was wrong, and what version 0.2.7 does.

## What your report says

| Line in the report | What it means |
| --- | --- |
| "the careful way, because an earlier start stopped at: first view 1, rays" | One start before this one failed at its very first picture. The chip had to do **one piece of work that was far too long** |
| "longest wait 624 ms" | Yes, this is the corner too. The first four pictures after a start took more than half a second each |
| "135 times warned" | 135 times a picture took longer than 7.6 ms. That is counted four times a second at most, so for at least 34 of these 60 seconds the pictures were late or nearly late |
| "62.6 pictures a second, 75.6 % in time" | The same |
| "Sky in the stone: quiet, worst 43.39 %" | Just after that start, nearly half of the picture was not ready, and what was not ready was **black** |
| No line about -4 | **This is a mistake in 0.2.6.** Most likely the chip stopped with -4 here, too. Then the app started itself again, and the new start did not know why any more |

## What was wrong

**1. The first view was cut into pieces, but not small enough.** Version 0.2.6 put a limit on **one ray**. It put no limit on **all rays together**. When a kosmos opens, the first small picture sends 35,000 rays at once. On open ground that is quick. Deep in a corner every ray is long, and the stone is not ready yet. I counted: about **92 million steps in one piece of work**, two to three seconds on your phone. Android stops a chip after about two.

**2. The app could not help itself there.** After -4 it opened the chip again, at the same corner. The first view was again too long, and the chip stopped a second time. For that case I had only planned the start in the careful way. So the limit for one ray did what I meant. The recovery did not. (It could also be that 0.2.6 opened at the corner where 0.2.5 had left you, and stopped there at once. The cause and the repair are the same.)

**3. The first pictures after a start had no limit.** The app learns how fast your chip is from the first pictures. Until then it sent a ray for every pixel. That is your 624 ms. My test says 632 ms.

**4. The plan had a wrong price.** While you zoom, new pixels open between the old ones, and the app works out the stone there. I had told it that this always costs the same. In a corner of many strokes it costs 4 to 10 times as much. So the plan was late, again and again.

**My tests did not see any of this.** They opened a kosmos only on open ground, and gave the first view 6 seconds, where your phone gives it 0.2.

## What version 0.2.7 does

1. **The first view is made of short pieces.** The app gives the chip a few rays, looks how long they took, and then gives more or fewer. No piece can grow long, however deep you are.
2. **First the stone, then the picture.** The first tiny pictures only make the stone. They are 32 pixels wide and cost next to nothing.
3. **Every picture has a limit for all its rays together.** It is far below what stops the chip. If it is used up, the rest of the picture shows what is known already, and the next picture goes on. The first pictures after a start have a tighter one.
4. **What is not ready is plain stone, never black.**
5. **The app learns what new pixels cost** at the place where you are, as soon as the pictures are late.
6. **The app helps itself in the first view, too.** If the chip stops there, it opens the chip again and starts farther out: 3 doublings, then 10. Only when that fails, it starts in the careful way.
7. **The report never forgets.** The start line now says what the chip said, and how often it was opened again.

## The numbers

These are calculated from the steps that I counted, with 30 ns for a step. Your report gave me that price. A test opens a kosmos in a corner between 12 strokes and then goes deeper. You were between the last two rows.

| How near the next stone is | Longest piece of work, 0.2.6 | **0.2.7** | Whole first view, 0.2.6 | **0.2.7** | First pictures after it, 0.2.6 | **0.2.7** |
| --- | --- | --- | --- | --- | --- | --- |
| 1.7 m | 609 ms | **54 ms** | 1.4 s | **0.7 s** | 237 ms | **4 ms** |
| 0.1 mm | 811 ms | **42 ms** | 1.8 s | **0.9 s** | 235 ms | **6 ms** |
| 2^-26 m | 2,529 ms | **45 ms** | 5.0 s | **1.2 s** | 339 ms | **14 ms** |
| 2^-38 m | 2,772 ms | **84 ms** | 6.7 s | **1.5 s** | 1,450 ms | **13 ms** |
| 2^-50 m | 2,719 ms | **75 ms** | 6.9 s | **1.5 s** | 1,395 ms | **16 ms** |

Android stops the chip after about 2,000 ms. While the test zooms on into the corner, a picture now takes 7 to 8 ms. With 0.2.6 it was about 9 ms, and sometimes 54.

The time for the stone itself is not in this table. I cannot count it in steps. So the real first view is a little longer.

## What is not perfect

- **I still cannot make -4 happen here.** My test chips never stop. I count the work and compare it with what your phone can do.
- **I never saw the black in my own tests.** I repaired the place in the code where a ray that did not finish stayed black. If you still see black blobs, tell me.
- **Deep in a corner the first picture is coarse.** Up to a third of it is not at the right distance yet. It gets fine in the next seconds. Before, you waited up to 7 seconds for a better one, or the chip stopped.
- **Very deep between many strokes the stone still has holes**, as [in 0.2.6](18-FAR-ZOOM.md#what-is-not-perfect).
- **A new pixel between two others needs a few more [slow moves](17-THE-START.md):** 1,085 instead of 1,009. A ray needs as many as before, 1,486.

## Your part

1. Install 0.2.7 over the old one. **Do not remove the old app first:** that would delete your kosmos.
2. Open your kosmos. It opens deep in the corner where you were. **Does it open, and how long does it take?**
3. Zoom farther into that corner, slowly and fast. Then zoom out again.
4. Tap **Copy report** and send it, also when all is well.

**Please tell me, too:** did the screen go black with 0.2.6 and come back by itself? Did you see blobs, or a line at the top that says "The graphics chip stopped"?

## For those who read the code

- `list_of` in `src/kosmos.goose`: gives a list of rays to the chip in pieces. `first_pictures`: the tiny pictures, then the real ones. `only_asks`: only make the stone.
- `steps` and `fill_steps` in `shaders/common.glsl`: what all rays of a picture took. `most` in `rays::Share` is the limit.
- `h.rule` and `h.step` in `src/hold.goose`: the learned prices. `fence`: the limit for a usual picture. It is always at least four times as much as the plan. `first_share`: the first pictures.
- `run` in `src/play.goose`: what happens after -4. `start_failed` in `native/start.c`: what the next start knows about it.

| Test | What it does |
| --- | --- |
| `kosmos 3110` and `3111` | Opens a kosmos at five sizes in a corner between strokes, the usual way and the careful way. It fails if one piece of work is too long, if the first view or the first pictures take too long, or if something is black |
| `kosmos 3112` and `3113` | The same, and then it zooms on into the corner. It fails if the pictures are late |
| `kosmos 3006` | The chip is lost once in the first view. The app must go on by itself |
| `kosmos 3007` | It is lost in every first view. The careful way must start, and the report must say why |

With the code of 0.2.6 they fail, as they should.

What came out on 29 December 2026:

| Test | Result |
| --- | --- |
| Opening deep in a corner, four ways, at five sizes each | right. Nothing is black |
| The chip is lost in the first view, once, and again and again | right |
| All other tests of the kosmos, 53 in all with these | right. On the way, three of them found a mistake in the new limit: the light got no time any more. That is repaired |
| Four of them with a second driver, and four with a checker that looks for wrong use of the graphics chip | right, and no message about wrong use |
| The virtual phone with Android 16: it starts, goes on after a lost chip (also in the first view), takes the careful way after a hang, and plays in a kosmos and in walk mode | right. It found a second mistake in the new limit: on a chip that slow it was as tight as the plan, and left white specks in the shade. That is repaired |
| On your phone | **not tested. Only you can do that** |
