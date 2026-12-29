# The start

You said about version 0.2.4: *"it wont start a kosmos"*. This page says what I found, what I do not know, and what version 0.2.5 does now.

**You installed 0.2.5, and the kosmos starts.** Then the graphics chip stopped in the far zoom. That is [another mistake, repaired in 0.2.6](18-FAR-ZOOM.md). How the first view works since 0.2.7 is [here](19-THE-CORNER.md).

## What I know, and what I do not know

**I could not make it happen here.** No computer here has the graphics chip of your phone. So the cause below is my best explanation, not a proof.

What your check screen said:

| Words | What they mean |
| --- | --- |
| SwipeUpClean | You swiped the app away. It did not crash |
| importance 400, 165 MB | The phone did not end it because of its memory. 0.2.4 needs only 0.15 MB more than 0.2.2 |
| at: shader pattern.frag | This is only the **last note** of each start, also of a good one. That shader is the same as in 0.2.2. The start got stuck somewhere **after** it, and 0.2.4 wrote down nothing there |

What I checked:

| Question | Answer |
| --- | --- |
| Does 0.2.4 do something else than 0.2.2 before the first picture? | On the processor nearly nothing. On the graphics chip yes: the shaders for rays, for light rays and for the brush are new since 0.2.3 |
| Does it start with 131 strokes on the test chip? | Yes. It is even faster than 0.2.2 there |
| Does it start on the kind of processor that your phone has (ARM)? | Yes, on a computer that plays such a processor. I tested that for the first time |
| Can a loop in the new shaders run without an end? | No. Each has a fixed end |
| How much does **your** graphics chip need for the new shaders? | **Far too much.** See below |

## The best explanation: lists that do not fit into your chip

A ray keeps lists: which strokes are near, how high the ground is. A graphics chip has only a few fast places for that. Your Adreno 810 has 48 for each ray. What does not fit goes to the slow main memory, and each use of it takes a long time.

The test chip here is made of software. It has no such limit, so my tests did not see it. Now I used the open compiler for Adreno chips (Mesa 26.3.3). It knows the Adreno 810 and says how many slow moves are in the code:

| Slow moves in the code | 0.2.2, worked | 0.2.4, stuck | **0.2.5** |
| --- | --- | --- | --- |
| A light ray | 0 | 4,336 | **1,017** |
| A ray of the eye | 1,288 | 4,581 | **1,154** |
| The ground between the rays | 667 | 3,033 | **1,009** |

Two things made it worse:

- **The whole first picture was one piece of work.** When one piece takes many seconds, the phone thinks that the chip hangs.
- **Nobody watched the start.** So you saw "One moment" and nothing else.

The phone itself uses another compiler, made by the maker of the chip. So its numbers are not the same, but the chip and its limit are.

## What version 0.2.5 does

1. **Shorter lists.** A ray keeps 12 pieces of strokes instead of 32, a light ray 6. In 0.2.2 it was 6. Where more meet, the ray stops earlier and goes on from there, as in 0.2.4.
2. **Short pieces of work.** The first view goes to the chip in about 16 small pieces for each picture, not in one.
3. **The first picture fits your chip.** The app first draws tiny pictures and measures them. If the first large picture would take more than 0.4 seconds, it is made smaller and grows while you look.
4. **Each step is written down.** If it gets stuck again, the check screen says exactly where.
5. **It helps itself.** If there is no sign of life for 12 seconds, or if one piece takes more than 8, the app says "The start got stuck" and starts itself again **in a careful way**. That way uses the shaders of 0.2.2, which worked on your phone.
6. **Translated shaders are kept at once.** Up to 0.2.4 all of that work was lost when you closed the app during the first start.
7. **A swipe is no crash.** If the kosmos ran well and you swipe the app away, the next start shows no crash page. After an update you do not see old messages of the version before, either.

The careful way is not as good: zoom and brush look as in 0.2.2. It stays on until the next version. Your kosmos then shows the line "Careful way, because a start got stuck. Please send the report".

If the careful way gets stuck, too, the app asks you: try again, or begin a new kosmos. Your old file stays in the list.

## Your part

1. Install 0.2.5 over the old one. **Do not remove the old app first:** that would delete your kosmos.
2. Open your kosmos. The first time, the phone prepares the shaders. That may take a while.
3. Wait until you see stone, or until the app starts itself again.
4. Tap **Copy report** and paste it here, also when all is well. The line "start:" says which way it went.

## For those who read the code

- `native/start.c` keeps `start.txt`: how the last start went, at which step it was, and for how long it was silent. `python3 tests/run.py kosmos 3003` tests its rules.
- `first_view`, `part` and `usual_or` in `src/kosmos.goose`: the short pieces, the size of the first picture, the careful way.
- `shaders/kosmos/simple_ground.glsl` and `simple_make.comp` are the files of 0.2.2. They are only for the careful way.
- `NEAR_MOST` and `SORTS` in `shaders/kosmos/ground.glsl` are the lengths of the lists. Who makes them longer has to look at the slow moves again.

**Tests that start a kosmos** (`src/start_pc.goose`), with the real code of the app and a file of 131 strokes:

| Test | What it does |
| --- | --- |
| `kosmos 3000` | Starts, draws 60 pictures, asks the exact rule about the last one. Then all of it once more |
| `kosmos 3001` | The chip gets stuck in the first view. The next start must go the careful way and work |
| `kosmos 3002` | The chip is far too slow. The first picture must be small, and there soon |
| `kosmos 3003` | When does a start count as stuck? |

`python3 tests/phone.py start` does it on the virtual phone: it lets the start hang on purpose and looks if the app comes back by itself.

What came out on 29 December 2026:

| Test | Result |
| --- | --- |
| A start with 131 strokes, two versions of the test chip | right, 0.26 % of the picture differs from the exact rule |
| The same, with a checker that looks for wrong use of the graphics chip | no message |
| The same on the virtual phone with Android 16 | right, the kosmos was there after 9 to 15 seconds |
| A start that hangs on purpose, on the virtual phone | right, the app started itself again, all 131 strokes were there |
| On your phone | **right: "the kosmos now starts"** |
