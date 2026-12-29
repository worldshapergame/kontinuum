# The far zoom

**You tried 0.2.6, and your report shows what was still wrong:** [the corner](19-THE-CORNER.md). The zoom itself did not stop the chip any more, but the first view did.

You said about version 0.2.5: *"after zooming a lot on the corner of something i placed and or zooming while moving the camera it went black and said this"*. The screen said: *"giving work to the graphics chip: Vulkan says -4"*. This page says what that means, what I found, and what version 0.2.6 does.

## What -4 means

Your graphics chip was busy with one piece of work for so long that the phone took it for stuck. Then the phone switched the chip off and on again. Everything in the memory of the chip was lost, and 0.2.5 did not know how to go on. **Your file was never in danger.** It is not in that memory.

## What I know, and what I do not know

**I could not make -4 happen here.** My test chips are made of software. They never stop, however long a piece of work takes. So I measured the work itself: how many steps does the longest ray need while I zoom far in on a corner, and while I turn? I found two mistakes. Both only happen while you zoom far. They are my best explanation, not a proof.

### Mistake 1: a few rays were far too long

A ray goes through the stone in steps. A usual ray needs about 250. At the corner of something that you placed, a few needed up to **14,688**. A chip works on 64 rays or more together, and all wait for the longest one. A chip like yours has a clock for that: if a group of rays does not end in time, the chip stops.

The corner is the worst place, because there many rays pass very near to the stone and do not hit it. When you zoom or turn, the fine stone there is not ready yet. Then it is worse.

### Mistake 2: all stone was thrown away, again and again

When you place something, its stone is made in small portions over the next pictures. If you zoomed far in while some of that was still waiting, the app could not finish it from there. So it threw all stone away and began again. **In each picture.** Then every ray had to find its way without help. One picture could be 15 times as much work as the worst one now.

### The numbers

Steps, the most that I saw in 450 to 940 pictures of zooming far in. Fewer is better:

| What I did | Longest ray, 0.2.5 | Longest ray, **0.2.6** |
| --- | --- | --- |
| One ridge, in on its edge | 4,744 | **1,893** |
| The same, slowly | 3,494 | **1,864** |
| The same, and turning | 4,663 | **1,892** |
| Between 131 strokes, in on an edge | 11,023 | **2,372** |
| The same, and turning | 9,585 | **2,308** |
| The same, as fast as fingers can | 14,688 | **2,213** |
| The same, in and out and turning | 10,389 | **2,343** |
| Add ten ridges, then zoom in at once | 6,786 | **2,030** |
| Add three ridges, zoom in at once, and turn | 5,447 | **1,963** |

| Add ten ridges, then zoom in at once | 0.2.5 | **0.2.6** |
| --- | --- | --- |
| Pictures in which all stone was gone | 92 of 446 | **0 of 790** |
| Steps of all rays, worst picture | 18,572,381 | **1,196,190** |

What else I looked at: does a loop run without an end? No, each has a fixed end. Are the numbers too large when you are very near? No, the app counts from a new place at each size. Is a list too small? I compared each list with its size and found none. I also tried a tool that watches every access to a list, but it was too slow to finish. So that part is only read, not measured.

## What version 0.2.6 does

1. **No ray is that long any more.** After about 1,600 steps a ray stops and writes down how far it came. The next piece of work goes on from there. In the pictures of the test I saw no difference: of about 19 million rays, 3 had to wait for the next picture.
2. **Waiting stone waits.** If you are too near to finish it, it rests until you come back. Nothing is thrown away.
3. **The app helps itself after -4.** It opens the chip again, reads your file, and goes on where you were. That takes some seconds. You do not have to start the app again. At the top it says for 15 seconds: "The graphics chip stopped. It works again. Please send the report".

If the chip stops again within 30 seconds, the app goes out a little from the second time on, so that you do not land in the same trouble. After three times it starts itself again in the [careful way](17-THE-START.md).

If the chip stops while you draw a stroke, that one stroke can be lost. All strokes before it are in the file.

## What is not perfect

- **A ray of the eye needs about a quarter more slow moves** ([what that is](17-THE-START.md)): 1,483 instead of 1,154. In 0.2.4, which got stuck, it was 4,581. A light ray needs fewer: 843 instead of 1,017.
- **Very deep between many strokes, the stone has holes.** In one test I zoomed 64 doublings into the edge of a stroke, as fast as fingers can. At the end, that is far below the size of an atom, about half of the picture was not right. 0.2.5 had the same fault. It does not stop the chip. I left it as it is, because this version should reach you soon.
- **The careful way needs about a second longer** until its first picture is clean.

## Your part

1. Install 0.2.6 over the old one. **Do not remove the old app first:** that would delete your kosmos.
2. Open your kosmos. Add something, then **zoom far in on its corner**, slowly and fast. Do it again while you turn.
3. **Add something and zoom in at once**, before it looks ready.
4. Tap **Copy report** and paste it here, also when all is well. If the chip stopped, the report has a line "THE GRAPHICS CHIP STOPPED". It says how often, and in which piece of work. That tells me if I found the right cause.

## For those who read the code

- `shaders/ray.comp` and `sun.comp`: `LONGEST` is how many steps one ray may take in one piece of work. `goes_on` in `shaders/common.glsl` and `go_on` in `src/kosmos.goose` are the list and the next pieces.
- `can_work` and `TOO_NEAR` in `src/kosmos.goose`: when the waiting stone of a brush rests.
- `run` in `src/play.goose`: what happens after -4. `k_gpu_lost` in `native/gpu.c` says that it was one.

| Test | What it does |
| --- | --- |
| `kosmos 3100` to `3109` | Zooms far in on corners and edges, slowly, fast, and while turning, on one ridge and between 131 strokes. It counts the steps of each ray and fails if one is too long, if a picture is too much work, if stone was thrown away, or if the last picture is not right |
| `kosmos 3004` | The chip is lost once while you play. The app must go on by itself, with all strokes |
| `kosmos 3005` | The chip is lost again and again. After three times the app must start in the careful way, and that must work |

`python3 tests/run.py kosmos 3100 3101` runs the first two, and so on. `python3 tests/phone.py start` loses the chip on the virtual phone. Without the limit for one ray they fail, as they should.

What came out on 29 December 2026:

| Test | Result |
| --- | --- |
| Zooming far in on corners, ten ways | right. In no picture was the sky wrong |
| The chip is lost once, and again and again | right, on two versions of the test chip |
| The chip is lost on the virtual phone with Android 16 | right, the app went on by itself, all 131 strokes were there |
| All other tests of the kosmos, 47 in all | right. Sky in the stone while zooming between strokes: at most 0.09 % of one picture, with the first driver and with the second |
| A checker that looks for wrong use of the graphics chip | no message |
| On your phone | **not tested. Only you can do that** |
