# What your phone measured

Real numbers from your Xiaomi 2510ERA8BG (Android 16, chip SM7635, Adreno 810). Newest first. Each run says what counts and what does not.

## Run 1: app 0.1.0, 26 December 2026

Battery 7 %, battery saver off. You said: *"yes it looked smoother, but at the parts where it was making rays or the image i only saw gray no image"*.

### In short

- **The screen shows a true 120.** That was the largest risk of the whole plan.
- **Your phone builds and runs its own code.** Mods can work.
- **The rays were not measured.** The gray picture was a mistake in my app. There was no stone, so the rays had nothing to do.

### These numbers count

| What | Measured |
| --- | --- |
| Screen, 120 wished, held for 8 s without touching | 120.1 pictures a second, 100.0 % in time |
| Screen without any wish | 119.7 pictures a second, 99.7 % in time |
| The system wakes the app | 119.6 times a second |
| Goose to C, on the phone | 120 ms |
| C to machine code, on the phone | 13 ms, and the answer was right |
| Speed of code built on the phone | 46.3 ms. The same code built on a PC: 16.7 ms on the same phone. So 2.8 times slower |
| A library file that the app wrote itself | loads |
| Sums | 124 thousand million a second |
| Sums in shared memory | 3.15 thousand million a second |
| Reads from places all over 0.5 MB, all over 32 MB, one after the other | 0.82, 0.08 and 0.22 thousand million a second |
| Copies (of empty memory) | 43.4 GB a second |
| Colour and enlarging, chip busy | 0.42 and 0.56 ms |
| The same while the whole picture ran at 120 | 1.34 and 1.75 ms |
| Warmth before and after 40 s (1 = slows down) | 0.29 and 0.28 |

The last two lines about colour and enlarging do the same work at different speeds. My reading: the phone lets the chip run slower when it has time to spare.

### These numbers do not count

| What the report said | Why it says nothing |
| --- | --- |
| Tracing from zero 0.42 ms, from the last picture 0.78 to 0.84 (4 x 4) and 0.67 to 0.74 (2 x 2), boxes 1.25 to 1.29 | The rays made 0.0 steps. The right number is 15 to 102 |
| One light ray for 8 pixels 0.16 ms, seeing 2.37 ms, new detail 0.02 ms | The same: there was no stone |
| A whole picture 5.73 ms of 8.33, slowest of 100 13.72 | Most of its parts had nothing to do |
| 88.5 pictures a second in the whole picture | A counting mistake, see below. The last 1,200 pictures came at 119.5 a second |

**Why gray?** The tree of the stone ended after 2 nodes. The right one has 65,656 and more. Every ray stopped at once at the same huge cell, so every pixel got the same gray.

- On this computer the same app makes the whole stone. When I put a fault into the making of the second node on purpose, I get the numbers of your report exactly: 2 nodes, 0.0 steps, 0 % sky, in all four views. On the virtual phone the whole picture is then one single gray. Without the fault it has 172 different brightnesses, and a third of it is black sky.
- Two things in my code could do this on your chip: a packed number that uses its top bit, and one memory with two names. Version 0.1.1 has neither. **I cannot prove here that this was the reason on your chip.** Only your phone can show it: the app now tries the old ways, too, and writes into the report which of them fails.
- The report should have noticed it, and it praised an empty picture instead. Version 0.1.1 compares each view with what is right, and says so.

**Why 88.5?** The phone tells the app a little later when a picture was shown. The app counted five old pictures, the oldest from about 14 seconds before this part began. That pulled the average down. It was not the low battery: 99.6 % of the pictures came in time, which cannot be true at 88.5 a second.
