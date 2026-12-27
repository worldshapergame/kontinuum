# What is hard, and what I do not know

Ordered by how much damage it could do.

| Risk | What we know | When we find out | If it goes wrong |
| --- | --- | --- | --- |
| Rays are slower than calculated | **It happened** in 0.1.1: 29 to 35 ms outdoors on your phone, where 1.6 was the plan. **0.1.2 holds 120**, but [only with a quarter of the pixels](11-PHONE-MEASUREMENTS.md#run-3-app-012-26-december-2026-from-your-phone-all-numbers-count) | Stage 0, third part | I show you the best I have, and we decide what to give up |
| Mistakes that stay, because pixels are kept from picture to picture | **It happened** in 0.1.2: new places smear on your phone in a fast turn, because light is copied from pixel to pixel. [The cause is found](11-PHONE-MEASUREMENTS.md#why-it-smears-and-looks-like-blotches). **Repaired in 0.1.4.** Then you still saw blotches while walking in 0.1.6: [two more causes](11-PHONE-MEASUREMENTS.md#version-018-blotches-while-walking), repaired in 0.1.8, in the replay | Your next report | If you still see blotches, I look for the next cause |
| A compiler for graphics chips translates my code wrongly | **It happened twice.** In 0.1.0 on your phone (a packed number), and now on the test chip: one loop gave wrong light in 3 to 20 of 100 pixels | Every stage | The tests run on three different compilers that must agree. And the app checks its own picture on your phone |
| ~~The stone's memory gets full~~ | **Solved in Stage 1:** two memories, and what still matters moves over. In ten minutes of play they changed places about 50 times, and nothing stopped | Done | |
| Your chip does something else than the test chip here | Happened in 0.1.0: gray instead of stone. **Repaired on your phone** in 0.1.1 | Every stage | The app checks its own picture and says what is wrong |
| ~~The screen stays at 60 Hz~~ | **Solved:** a true 120.1 on your phone | Done | |
| 120 does not hold on a warm phone | 40 seconds of full work did not warm it: 0.33 before and after (1 = slows down). Ten minutes are not tried | Every stage | The detail control lowers more. If that looks bad, I show you and we decide |
| Making new detail when you turn fast | **It happened** in 0.1.2: new land looks like blotches for as long as you turn. **Much better in 0.1.4, not perfect:** in the replay 16.0 % of the picture is in blotches after one second, before it was 57.2 % | Your next report | It is prepared before it comes into view now. If that is not enough for your eyes, we decide what else may get coarser for it |
| The phone's chip does not run at full speed | It ran at 51 to 69 % while the app needed more. 0.1.4 asks Android for speed, but a phone does not have to obey. **At 45 % the new picture size would not hold 120** | Your next report | The app also fills its pictures more, so that the chip has a reason. If nothing helps, the picture gets smaller again |
| The prices of the new parts of Stage 1 are guessed | Bounced light, colours with it, and moving the stone to the other memory were never measured on your phone. I counted what they do and took the prices from what is known | Your next report | The detail control learns the true prices from the first picture on. If they are higher, the picture gets smaller. Then I make those parts cheaper |
| Two memories of 128 MB each, 373 MB with everything | The app of Stage 0 needed 225 | Your next report | Smaller memories change places more often. They still hold several pictures |
| Noisy or slow light | A hole that you carve is lit by its own walls after about half a second. Blocks of 8 x 8 pixels are too large for the edges of small things: there the light is a guess | Your next report | Smaller blocks where it matters, longer memory |
| A stroke comes three pictures after the finger | Only the graphics chip knows what lies under a finger, and its answer comes three pictures later: 25 thousandths of a second, and about as long again until you see it | Your next report | The processor can find it alone, because the ground is a rule. That is more code |
| You can see solids change their way of moving | Never done in this form | Stage 4 | Fewer ways, later changes |
| Building mods on a real phone | **A small program works on your phone.** It runs 2.8 times slower than one built on a PC. A whole game is not tried | Stage 3 | Build on the PC, use on the phone |
| Files grow past 10 MB | About 1 month of extreme building fits into 10 MB. In the game a stroke of a second or two takes about 60 bytes, a short one 20 | Stage 2 | They keep growing, as you decided. We pack better, and never lose detail for it |
| Goose is young | It changes quickly | Always | We stay on one version and change it only on purpose |

## What my measurements are, and are not

The first tests are small programs on a PC processor, with one artificial planet, a still scene and a small picture of 200 x 433 pixels. They show how much **work** there is. They do not show how fast your phone does it. The programs are in `evidence/`. They are not game code.

- **Rays** (`rays.cpp`), average steps for each ray:

| View | From zero | From the last picture |
| --- | --- | --- |
| A hand's length away | 12 | 4.5 |
| Standing, walking | 113 | 12 |
| Standing, turning fast | 113 | 15 |
| Hill top | 98 | 14 |
| Aeroplane | 58 | 12 |
| Orbit | 30 | 7.5 |
| Whole planet in view | 19 | 4.4 |

Rays that met only sky in the last picture are counted as free here. The test goes out to 20,000 km. Galaxy distances were not measured there. Stage 1 did that: [the numbers](11-PHONE-MEASUREMENTS.md#version-020-the-endless-stone).

- **The real code of Stage 0** (`tests/run.py`) needs more steps than that small test. Pictures of 128 x 280 pixels, planet of 950 km radius, sky counted, average steps for each ray:

| View | From zero | Last picture, 4 x 4 | Last picture, 2 x 2 |
| --- | --- | --- | --- |
| An arm's length away | 12 | 4.5 | 4.1 |
| Standing, turning fast | 91 | 30 | 23 |
| Standing, walking fast | 89 | 29 | 21 |
| On a hill, 30 m a second | 76 | 27 | 19 |

So starting from the last picture saves two thirds to three quarters of the steps, not the nine tenths that the small test promised. The pictures are right: at most 0.006 % of the pixels differed from tracing from zero, with boxes 0.15 %.

The way with 2 x 2 pixels and the boxes are gone from the source since 0.1.2: both were slower on your phone.

- **The same in the size of your phone** (512 x 1112), also counted on the test chip here:

| View | From zero | Last picture, 4 x 4 | Last picture, 2 x 2 | Reads for one picture, 2 x 2 |
| --- | --- | --- | --- | --- |
| An arm's length away | 15 | 4.5 | 4.2 | 11.3 million |
| Standing, turning fast | 105 | 27 | 21 | 19.3 million |
| Standing, walking fast | 102 | 24 | 18 | 17.3 million |
| On a hill, 30 m a second | 88 | 22 | 17 | 14.4 million |

**Your phone needs 29 to 35 ms for it outdoors** (4 x 4), and 7 ms at an arm's length. It counted the same steps as the test chip here. With 2 x 2 blocks there are fewer steps, but it takes longer (36 to 43 ms outdoors), so carrying the last picture over costs a lot, too. [All numbers, also those of the new way](11-PHONE-MEASUREMENTS.md).

- **Strokes** (`strokes.py`): 1,500 artificial strokes, packed: 28 bytes each when exact to 1/16 of the brush, 19 at 1/8, 11 at 1/4.

Run them with:

```
g++ -O3 -march=native -std=c++17 rays.cpp -o rays && ./rays 200 433 0 7
python3 strokes.py 2
```
