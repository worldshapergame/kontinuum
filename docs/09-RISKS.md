# What is hard, and what I do not know

Ordered by how much damage it could do.

| Risk | What we know | When we find out | If it goes wrong |
| --- | --- | --- | --- |
| Rays are slower than calculated | **It happened.** 29 to 35 ms outdoors on your phone, where 1.6 was the plan | Now | [Speed first](08-STAGES.md#stage-0-second-part-speed): trace only what is new. If that is not enough, I show you the best I have, and we decide what to give up |
| Your chip does something else than the test chip here | Happened in 0.1.0: gray instead of stone. **Repaired on your phone** in 0.1.1 | Every stage | The app checks its own picture and says what is wrong |
| ~~The screen stays at 60 Hz~~ | **Solved:** a true 120.1 on your phone | Done | |
| 120 does not hold on a warm phone | 40 seconds of full work did not warm it: 0.33 before and after (1 = slows down). Ten minutes are not tried | Every stage | The detail control lowers more. If that looks bad, I show you and we decide |
| Making new detail when you turn fast | The most expensive part in my test | Stage 1 | Fast turns look coarser for a moment |
| Noisy or slow light | Few rays per picture | Stage 1 | Larger light blocks, longer memory |
| You can see solids change their way of moving | Never done in this form | Stage 4 | Fewer ways, later changes |
| Building mods on a real phone | **A small program works on your phone.** It runs 2.8 times slower than one built on a PC. A whole game is not tried | Stage 3 | Build on the PC, use on the phone |
| Files grow past 10 MB | About 1 month of extreme building fits into 10 MB | Stage 1 and 2 | They keep growing, as you decided. We pack better, and never lose detail for it |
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

Rays that met only sky in the last picture are counted as free here. The test goes out to 20,000 km. Galaxy distances were not measured, and Stage 1 does that.

- **The real code of Stage 0** (`tests/run.py`) needs more steps than that small test. Pictures of 128 x 280 pixels, planet of 950 km radius, sky counted, average steps for each ray:

| View | From zero | Last picture, 4 x 4 | Last picture, 2 x 2 |
| --- | --- | --- | --- |
| An arm's length away | 12 | 4.5 | 4.1 |
| Standing, turning fast | 91 | 30 | 23 |
| Standing, walking fast | 89 | 29 | 21 |
| On a hill, 30 m a second | 76 | 27 | 19 |

So starting from the last picture saves two thirds to three quarters of the steps, not the nine tenths that the small test promised. The pictures are right: at most 0.006 % of the pixels differed from tracing from zero, with boxes 0.15 %.

- **The same in the size of your phone** (512 x 1112), also counted on the test chip here:

| View | From zero | Last picture, 4 x 4 | Last picture, 2 x 2 | Reads for one picture, 2 x 2 |
| --- | --- | --- | --- | --- |
| An arm's length away | 15 | 4.5 | 4.2 | 11.3 million |
| Standing, turning fast | 105 | 27 | 21 | 19.3 million |
| Standing, walking fast | 102 | 24 | 18 | 17.3 million |
| On a hill, 30 m a second | 88 | 22 | 17 | 14.4 million |

**Your phone needs 29 to 35 ms for it outdoors** (4 x 4), and 7 ms at an arm's length. It counted the same steps as the test chip here. With 2 x 2 blocks there are fewer steps, but it takes longer (36 to 43 ms outdoors), so carrying the last picture over costs a lot, too. [All numbers](11-PHONE-MEASUREMENTS.md).

- **Strokes** (`strokes.py`): 1,500 artificial strokes, packed: 28 bytes each when exact to 1/16 of the brush, 19 at 1/8, 11 at 1/4.

Run them with:

```
g++ -O3 -march=native -std=c++17 rays.cpp -o rays && ./rays 200 433 0 7
python3 strokes.py 2
```
