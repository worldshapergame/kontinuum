# Stone in the sky while you zoom

You said: *"the stone was on the sky when zooming so measuring isn't working properly"*. You were right. My check said 0.00 % because it never looked during a zoom. This page says what was wrong with the check, what was wrong with the picture, what version 0.2.4 does now, and what I measured.

**0.2.4 did not start on your phone.** [0.2.5 has my best repair for that](17-THE-START.md) and keeps everything on this page.

**All numbers on this page come from the test chip here, not from a phone.** Your own phone gives you its numbers with **Copy report**.

## Why the check missed it

The check on your phone asks the exact rule: is here really sky? It had five holes:

1. **It slept while you zoomed.** Two fingers on the glass begin as one finger, and one finger is the brush. After each touch of the brush the check waited for half a second. So most zooms were over before it looked.
2. **It had no word for a zoom.** What it did see of a zoom, it counted as "quiet".
3. **It looked too rarely:** one picture a second, and every 24th pixel. A thin piece of stone in the sky fell between them.
4. **It asked with the wrong numbers.** It works on a picture for some time. While you zoom, the app changes its units, and then the check asked with the new ones about an old picture.
5. **It said nothing when it did not know.** A long ray that it could not finish was left out, without a word.

My tests here had a hole, too. The zooms in them looked down at the ground, and there was hardly any sky in the picture.

## What the check does now

It has its own lines for a zoom, in **Copy report** under "STONE IN THE SKY":

| Line | When |
| --- | --- |
| while zooming in, slowly | less than 2.5 doublings a second |
| while zooming in, fast | more than that |
| while zooming out, slowly | |
| while zooming out, fast | |

- **It takes a picture every sixth picture of a zoom,** up to three of each kind, and works through them bit by bit. So no picture comes late because of the check.
- **It looks at every eighth pixel,** and at all places where stone and sky meet. Around a wrong place it asks all places beside it, too.
- **Each line also says the opposite fault:** sky in the stone. Those are the black pixels.
- **"Not looked at yet"** stands there when it has not seen this kind of zoom. So silence never looks like a good result.
- **"Nobody knows"** counts the rays that it could not finish.

**The proof that it finds the fault:** I gave the same check to the old versions, and let all of them make the same zoom between ridges.

| The phone's own check says | 0.2.2 | 0.2.3 | **0.2.4** |
| --- | --- | --- | --- |
| while zooming in, slowly: false stone in the sky, worst picture | 0.00 % | 0.00 % | **0.00 %** |
| while zooming in, slowly: sky in the stone, worst picture | 0.06 % | 0.06 % | **0.00 %** |
| while zooming in, fast: false stone in the sky, worst picture | 0.46 % | 0.00 % | **0.00 %** |
| while zooming in, fast: sky in the stone, worst picture | 0.06 % | 0.00 % | **0.00 %** |
| while zooming out, slowly: false stone in the sky, worst picture | 0.00 % | 0.00 % | **0.00 %** |
| while zooming out, slowly: sky in the stone, worst picture | 1.84 % | 1.79 % | **0.00 %** |
| while zooming out, fast: false stone in the sky, worst picture | 0.00 % | 0.00 % | **0.00 %** |
| while zooming out, fast: sky in the stone, worst picture | 27.71 % | 0.00 % | **0.06 %** |

In 0.2.2 it now finds the stone in the sky that you saw. In 0.2.3 it finds black in the stone, which I did not know about.

## What was wrong with the picture

**1. Zooming out threw the eye into the stone behind it, and through it.** This was the largest fault, and it was in the movement, not in the picture. When you zoom out, the eye moves back. Between ridges there is stone behind it. There were two ways to go wrong:

- The eye ended up inside that stone. Then the app thought that the stone was 100,000 times nearer than a moment before, and had to make every pixel new.
- The eye went through a ridge, from one picture to the next. Then the ridge stood in front of it, but the old picture stayed for a while.

Both took many pictures, and until then you saw smear, holes and black. Now the eye looks behind itself, and climbs over a ridge instead of going through it. (`zoom` in `src/kosmos.goose`) I tried 200 zooms out between ridges, 14,400 steps:

| | 0.2.3 | **0.2.4** |
| --- | --- | --- |
| Zooms where the eye came nearer to the stone, more than twice as near | 106 of 200 | **0** |
| Steps with the eye inside the stone | 37 | **0** |
| Steps through stone | 223 | **6** |

**2. Late pictures tore the skyline.** In 0.2.2 nearly every picture of a zoom between strokes came late, and each late picture made the next step larger. That left white pieces of stone in the sky. 0.2.3 repaired most of it, because it is three times as quick there.

**3. New places had a flat grey light.** Soft light is kept in patches on the stone, and their size follows the zoom. After each doubling all patches were new, and a new patch knew nothing. So grey blocks stood in the picture. Now a new patch takes over the light that the last picture showed at that place. (`tile_before` in `shaders/kosmos/light.comp`)

**4. Glare.** The app opens and closes its eye like you do, for dark and bright places. It closed much too slowly. When you came out of a dark groove, the sunny ground was white for a moment. Now it closes five times as fast. (`shaders/kosmos/plan.comp`)

## The numbers

Each row is 0.6 seconds of zoom among some 140 strokes, with a chip at 75 % of its best speed. The fingers do the same in each version, but the eye of 0.2.4 takes another way, so the pictures do not show the same place. **Stone** is false stone in the sky, **black** is sky in the stone: the worst single picture, in per cent of it. **Wrong** is how much of the last picture looks wrong to the eye, with all light: that is the smear.

| | Stone: 0.2.2 | 0.2.3 | **0.2.4** | Black: 0.2.2 | 0.2.3 | **0.2.4** | Wrong: 0.2.2 | 0.2.3 | **0.2.4** |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| In, and turning | 0.60 | 0.01 | **0.00** | 0.18 | 0.04 | **0.03** | 87.0 | 28.9 | **0.1** |
| In, fast | 0.00 | 0.01 | **0.00** | 1.15 | 0.49 | **0.01** | 65.0 | 19.5 | **10.4** |
| In and out, 3 times a second | 0.00 | 0.00 | **0.00** | 1.73 | 0.00 | **0.01** | 34.7 | 3.0 | **0.2** |
| A hard pinch, 4 times a second | 0.04 | 0.16 | **0.00** | 17.23 | 0.29 | **0.01** | 58.6 | 46.2 | **0.9** |
| Out, fast | 0.00 | 0.02 | **0.03** | 7.99 | 0.41 | **0.08** | 35.9 | 54.4 | **0.3** |
| Out, and turning | 7.47 | 0.00 | **0.01** | 0.43 | 13.51 | **0.03** | 43.3 | 52.4 | **4.2** |
| Out of a groove, fast | 0.00 | 0.00 | **0.00** | 0.00 | 0.00 | **0.00** | 34.9 | 21.7 | **0.1** |
| In and out over the strokes | 0.07 | 0.02 | **0.00** | 1.49 | 0.01 | **0.00** | 4.6 | 4.0 | **5.7** |

A picture may differ by one pixel at an edge. That does not count as wrong. And the whole picture may be up to a third brighter or darker, evenly, because the eye needs a moment to get used to the light.

The other 22 zooms with 0.2.4, the worst of each group:

| | Stone | Black | Wrong | Late |
| --- | --- | --- | --- | --- |
| Bare ground, 10 zooms | 0.00 % | 0.03 % | 0.2 % | 1 % |
| Other zooms between strokes and ridges, 8 zooms | 0.01 % | 0.03 % | 1.3 % | 4 % |
| From space, to space and around the planet, 4 zooms | 0.03 % | 0.16 % | 0.3 % | 0 % |

**On a hot chip,** at 45 % of its best speed:

| | Stone | Black | Wrong | Late |
| --- | --- | --- | --- | --- |
| In, and turning | 0.02 % | 0.04 % | 0.1 % | 64 % |
| Out, fast | 0.03 % | 0.08 % | 1.1 % | 14 % |
| In and out over the strokes | 0.03 % | 0.01 % | 4.1 % | 73 % |

## The black pixels while you carve

0.2.3 repaired them: [zoom and brush](15-ZOOM-AND-BRUSH.md). I ran those tests again with 0.2.4. Black pixels: **0.0 %** while you carve and **0.0 %** while you add, as in 0.2.3. In 0.2.2 it was 8.1 % and 0.2 %.

## What is still not perfect

- **Right after you come up out of a groove, there are dark dots on the sunny ground.** Each new place needs its own light ray, and there is not enough time for all of them at once. In the worst picture of a test, 9 % of the places were dark for this reason, for a moment. In 0.2.3 the eye did not even get out of that groove. My two tests for it (2003 and 2004) still say WRONG.
- **While you zoom very fast between ridges,** the edges of the nearest ridges are torn for a moment, and small dots are too bright or too dark. In the worst of these zooms, 10 % of the last picture still looks wrong. It is right shortly after you stop.
- **Some pictures come late there:** up to 16 of 100 in these zooms, and up to 73 of 100 on a hot chip.
- **In and out for a whole second, very fast, at the place of 0.2.3 with 133 strokes:** 9.6 % of the last picture is too bright or too dark. It was 13.4 % in 0.2.3. My limit is 5, so this test (2005) still says WRONG, too.
- **Deep between the ridges, where there is no way out,** the eye still goes up through the stone. That was 6 of 14,400 steps. Then the picture changes at once, and needs some pictures to become clean.
- **The check on your phone looks at up to three pictures of each kind at a time.** When you zoom for long, it does not see all of it. If you carve while it still works, it throws those pictures away and says how many.
- **Your phone may count otherwise.** I know what it needs on bare ground. What many strokes cost there, I only know from the test chip.
- **Only your eyes can say if it is gone.**

## How to test it

1. Open your old kosmos, the one with the many strokes, and go down between the ridges, so that you see them stand before the sky.
2. Zoom **in** slowly, then fast. Zoom **out** slowly, then fast. Turn while you do it.
3. Hold still for about five seconds. The check works through its pictures then.
4. Then **Menu**, **Copy report**, and send it to me. The four lines "while zooming" are the ones that matter.

If you see stone in the sky and these lines say 0.00 %, tell me. Then the check still has a hole.

## How I measured

`src/zoom_pc.goose` has 30 zooms: in and out, slow, fast and as fast as fingers can, on bare ground, between strokes, among ridges, from space, very small, and with a turn in the same movement. The time of each picture is calculated from the costs of your phone. When a picture is late, the next step is larger, as in the app. The first three pictures and then every fifth are held against the exact rule: every third pixel where stone and sky meet, and some of the others. The last one is held against the same view, drawn from nothing with a ray for each pixel.

`python3 tests/run.py kosmos 2100 2129` runs two of the 30. `2130` lets the check of the phone look at a zoom, in the same code that runs on your phone. It says WRONG when it did not look at all four kinds, or when it finds a fault. `2131` makes the 200 zooms out, without pictures. Five of these tests are in the usual choice now.
