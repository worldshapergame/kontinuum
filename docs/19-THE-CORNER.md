# Zooming into a corner

You installed 0.2.6 and wrote that you *"kept zooming into a corner"*. There was no black screen and no restart any more. But the game lagged, and **black blotches grew while you kept zooming in**. You sent **Copy report**. This page says what was wrong and what version 0.2.7 does.

## What your report says

| Line in the report | What it means |
| --- | --- |
| "longest wait 624 ms" | The first four pictures after a start took more than half a second each. While you zoom into a corner, single pictures took 350 to 430 ms, too |
| "135 times warned" | 135 times a picture took longer than 7.6 ms. That is counted four times a second at most, so for at least 34 of these 60 seconds the pictures were late or nearly late |
| "62.6 pictures a second, 75.6 % in time" | The same |
| "zoom in fast 0.10 %" | **The check on your phone did not see the blotches.** It looks for sky inside the stone. The blotches are stone, only dark and in the wrong place |
| "the careful way, because an earlier start stopped at: first view 1, rays" | One start before this one failed at its very first picture. The chip had to do one piece of work that was far too long |
| "Sky in the stone: quiet, worst 43.39 %" | Just after that start, nearly half of the picture was not ready, and what was not ready was black |

## The black blotches

I could make them here. In a new test a finger zooms into an edge between twelve strokes, with the costs of your phone. With 0.2.6 the same blotches grow in the same way.

**Why they grew.** When you zoom in, one pixel fills the whole picture after seven doublings. So every place has to be looked at again and again. Three things went wrong:

1. **A check that always said yes.** A new ray does not start at your eye. To save time it starts just before the old point. But some old points were a little *behind* the surface. Then the new ray started **inside the stone** and said: "stone, right here". So a wrong point was never found out. With each doubling it was twice as far off. After some seconds up to 60 of 100 points were not on the stone any more. That is the black: the dark inside of the stone, seen through the holes between the good points.
2. **Too few new points.** In a corner of many strokes there was no time to look at each new pixel. Up to 90 of 100 were only copies of the pixels beside them. After some doublings the picture was made of copies of copies.
3. **False shadows.** The ray that asks for the sun started inside the stone, too, and said: "shadow". The next doublings copied that.

**What 0.2.7 does:**

1. A ray that starts inside the stone begins again at your eye.
2. While you zoom in a hard corner, places of 16 x 16 pixels are forgotten in turn, and get fresh rays: one for 4 x 4 pixels. The whole picture is new after about one and a half doublings. This is cheap, and nothing is a copy of a copy any more.
3. A light ray that starts inside the stone begins again higher up. If that does not help, the pixel keeps the light that it had.
4. **The report tells it now.** For each kind of movement it has a new number: "Stone in the wrong place". On open ground it is 0.0 %.

## The white specks in the shade

I saw these on the virtual phone, in my first try of 0.2.7. There were two causes:

- Where nobody knew the light yet, the app guessed: "as sunny as the edge of the picture". That is right for places that come into view when you turn. While you zoom it was wrong. Now such a pixel keeps the light that it had.
- A new limit for the work of one picture was too tight on a very slow chip. The light rays come last, and got no time. Now the limit is at least four times the plan.

## The lag

**A late picture made the next one later.** The zoom follows your fingers. When a picture was late, the next step of the zoom was larger. So more of the next picture was new, and it took longer still. In the end one step was more than half a doubling.

**What 0.2.7 does:**

1. **One picture never zooms farther than 0.07 doublings.** What is left follows in the next pictures. At 120 pictures a second that is still 8 doublings a second.
2. **The app knows before each picture how much will be new.** Before, it learned that three pictures later.
3. **It learns what new pixels cost** at the place where you are. Before, that was a fixed number. In a corner of many strokes it was 4 to 10 times too low.
4. **A tiny gap gets no new point.** Half of all new points were lost again at once.
5. **In a hard corner the picture gets smaller while you zoom,** down to 160 of 512 pixels wide. It grows again when you stop.

## The numbers

Calculated from the steps that I counted, with 30 ns for a step. That price comes from your reports. Each row is a finger that zooms in for five seconds, 25 to 33 doublings. Both versions ran the same test.

| Where | Time for a picture, 0.2.6 | **0.2.7** | Longest, 0.2.6 | **0.2.7** | Largest black blotch, 0.2.6 | **0.2.7** |
| --- | --- | --- | --- | --- | --- | --- |
| An edge | 86 ms | **10 ms** | 429 ms | **17 ms** | 7.2 % of the picture | **0.4 %** |
| An edge, the careful way, as on your phone | 69 ms | **7 ms** | 365 ms | **17 ms** | 3.9 % | **0.3 %** |
| A crease | 89 ms | **8 ms** | 353 ms | **22 ms** | not counted | not counted |
| A crease, the careful way | 82 ms | **7 ms** | 381 ms | **12 ms** | not counted | not counted |
| An edge, while you turn | 21 ms | **8 ms** | 111 ms | **38 ms** | 0.0 % | 3.2 %, see below |
| The same, the careful way | 29 ms | **9 ms** | 116 ms | **21 ms** | 0.1 % | **0.1 %** |

In a crease the light itself is so uneven that this count means nothing. There I looked at the pictures: no blotches. What counts there is the next table. The 3.2 % are no blotch: there the zoom came into a real shadow, and the light that bounces into it was not there yet.

| Points that are not where the stone is, while you zoom | 0.2.6 | **0.2.7** |
| --- | --- | --- |
| An edge | 8 to 50 %, more and more | **4 to 12 %** |
| An edge, the careful way | 10 to 60 %, more and more | **4 to 13 %** |
| A crease | 13 to 23 % | **0 to 4 %** |
| A crease, the careful way | 8 to 23 % | **0 to 3 %** |
| An edge, while you turn | 12 to 25 % | **3 to 6 %** |
| The same, the careful way | 3 to 23 % | **2 to 11 %** |

The first half second of each zoom is not in this table. It starts with a very coarse picture.

So in the hardest corner you can expect about 100 to 120 pictures a second. With 0.2.6 it was 11 to 47 there.

## The start deep in a corner

This was wrong in 0.2.6, too, and 0.2.7 repairs it.

- **The first view was one piece of work.** Version 0.2.6 put a limit on one ray, not on all rays together. Deep in a corner that was up to 92 million steps, two to three seconds on your phone. Android stops a chip after about two. Now the chip gets a few rays, the app looks how long they took, and then gives more or fewer.
- **The first pictures after it had no limit.** The app learns how fast your chip is from the first pictures. Until then it sent a ray for every pixel. **That is your 624 ms.** My test says 632 ms. Now they have a limit of their own.
- **What was not ready was black.** Now it is plain stone.
- **If the chip stops in the first view,** the app opens it again and starts farther out: 3 doublings, then 10. Only when that fails, it starts in the careful way. The report now always says what the chip said, and how often it was opened again.

| How near the next stone is | Longest piece of work, 0.2.6 | **0.2.7** | Whole first view, 0.2.6 | **0.2.7** | First pictures after it, 0.2.6 | **0.2.7** |
| --- | --- | --- | --- | --- | --- | --- |
| 1.7 m | 609 ms | **28 ms** | 1.4 s | **0.7 s** | 237 ms | **4 ms** |
| 0.1 mm | 811 ms | **35 ms** | 1.8 s | **0.9 s** | 235 ms | **6 ms** |
| 2^-26 m | 2,529 ms | **45 ms** | 5.0 s | **1.2 s** | 339 ms | **14 ms** |
| 2^-38 m | 2,772 ms | **84 ms** | 6.7 s | **1.5 s** | 1,450 ms | **13 ms** |
| 2^-50 m | 2,719 ms | **97 ms** | 6.9 s | **1.5 s** | 1,395 ms | **16 ms** |

The time for the stone itself is not in this table. I cannot count it in steps. So the real first view is a little longer.

## What is not perfect

- **While you zoom fast into a hard corner, the picture is coarse:** smaller, softer, and light and shadow come in small squares. It gets sharp again in about two seconds when you stop, calculated. I chose this because you asked for a game that does not lag. It can be sharper and slower: that is your choice.
- **It zooms a little slower there,** about a fifth. Before, it jumped. The limit counts pictures, so a phone that makes fewer pictures zooms slower: at 60 pictures a second at most 4 doublings a second with + held (it was 6). The virtual phone makes about 5 pictures a second, so its `kosmos` test now reaches 12 cm where 0.2.6 reached 2.4 nm. The `corner` test goes deep instead.
- **A few white specks are left** in a deep crease in the careful way.
- **The first moment of a zoom while you turn** can still have a few pictures of 30 to 40 ms.
- **Very deep between many strokes the stone still has holes,** as [in 0.2.6](18-FAR-ZOOM.md#what-is-not-perfect). In one test I zoom 63 doublings into the edge of a stroke between 131 strokes. At the end, far below the size of an atom, 60 % of the picture is in the wrong place. In 0.2.6 it was about half.
- **I still cannot make -4 happen here.** My test chips never stop. I count the work and compare it with what your phone can do.
- **The programs for the chip grew a little.** [Slow moves](17-THE-START.md): a ray needs 1,486 instead of 1,483, a ray in the careful way 1,656 instead of 1,460, a new pixel 1,101 instead of 1,009, a light ray 939 instead of 843. Version 0.2.4, which got stuck, had 4,581.

## Your part

1. Install 0.2.7 over the old one, also over an older 0.2.7. **Do not remove the old app first:** that would delete your kosmos.
2. Open your kosmos and **keep zooming into the corner**, slowly and fast. Then do it while you turn. **Do black blotches still grow? Does it lag?**
3. Stop. Does the picture get sharp soon enough for you?
4. Tap **Copy report** and send it, also when all is well.

## For those who read the code

- `hint` in `shaders/ray.comp`: a ray that starts inside the stone begins again at the eye.
- `anew` in `shaders/settle.comp`, `renewing` and `ANEW` in `src/hold.goose`: the places that get fresh rays.
- `light_ray` in `shaders/sun.comp`, and below it the careful way: a light ray that starts inside the stone.
- `in_steps` in `src/kosmos.goose`: the largest step of a zoom. `opening` in `src/hold.goose`: how much of the next picture will be new.
- `GAPS` and `SHOWN` in `shaders/common.glsl`: wide gaps are filled between farther neighbours, tiny ones get no point.
- `deep` and `OFF` in `src/witness.goose`: the new number in the report.
- `h.rule` and `h.step` in `src/hold.goose`: the learned prices. `fence`: the limit for a usual picture. `first_share`: the first pictures. `LOWEST`: the smallest picture.
- `list_of` in `src/kosmos.goose`: gives a list of rays to the chip in pieces. `first_pictures`: the tiny pictures, then the real ones.
- `run` in `src/play.goose`: what happens after -4. `start_failed` in `native/start.c`: what the next start knows about it.

| Test | What it does |
| --- | --- |
| `kosmos 3120` to `3125` | A finger zooms into an edge or a crease between twelve strokes, also while the head turns, also in the careful way. It keeps eight pictures on the way, and then draws the same places again in peace. It fails if there are dark blotches, if the stone is in the wrong place, or if it is late (`src/blotch_pc.goose`, `tests/dark.py`) |
| `kosmos 3110` to `3113` | Opens a kosmos at five sizes in a corner between strokes. The last two zoom on from there. It fails if one piece of work is too long, if it is late, or if something is black |
| `kosmos 3006` and `3007` | The chip is lost in the first view, once, and again and again |
| `tests/phone.py corner` | The same path on the virtual phone, with two fingers |

With the code of 0.2.6 the first three fail, as they should. The last one makes pictures to look at.

What came out on 29 December 2026:

| Test | Result |
| --- | --- |
| Zooming into an edge or a crease between strokes, six ways | right. With 0.2.6 they fail |
| All tests of the kosmos, 59 with these | right, but one place that is known: very deep between 131 strokes, see above |
| Four of them with a second driver, and four with a checker that looks for wrong use of the graphics chip | right, and no message about wrong use |
| **The virtual phone with Android 16: strokes, then two fingers zoom into the edge between them, from 73 cm to 8 nm, and turn while they zoom** | No blotches and no specks. I looked at the pictures closely. The check in the app looked at 142 of them: sky in the stone 0.00 %, stone in the wrong place 0.0 % |
| The virtual phone: it starts, goes on after a lost chip, takes the careful way after a hang, and plays in a kosmos and in walk mode | right |
| On your phone | **not tested. Only you can do that** |
