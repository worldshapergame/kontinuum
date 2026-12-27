# Stage 1: w3 against w4

Two builds of "The endless stone", compared by the worker who made w3: stage1/w3 (713753b) and stage1/w4 (93aca3f), each built exactly as it is.

**Verdict: w4 should go to the phone.** Do not send w3 before its ▼ button is repaired.

How it was tested: one test program gave both builds the same orders (look, turn, run, zoom, finger) and the same prices for work. Only counters were added to copies of the code. The times are **calculated** from the phone's run 3. Nothing here was measured on the real phone. "Wrong pixels" means: against the same view with every ray traced from zero.

| Test | w3 | w4 | Better |
|---|---|---|---|
| Long play, minutes 1 and 2: late pictures of 14,400 | 54 | 12 | **w4** |
| Long play, slowest single picture in these two minutes | 9.6 ms | 16.4 ms | **w3** |
| Long play, minutes 3 to 5: late pictures of 21,600 | no valid number | 30 | - |
| Long play, minutes 6 to 10 | no valid number | not measured | - |
| Memory for the stone in use (w3 minutes 1 and 2, w4 minutes 1 to 5) | 50 % | 13 to 25 % | **w4** |
| App memory on the virtual phone | 37 to 39 MB | 24 to 25 MB | **w4** |
| Seven short moves at phone size: late pictures of 1,680 | 4 | 6 | same |
| Zoom in, 4 and 64 times a second: late | 0 | 0 | same |
| Zoom out, 64 times a second: late of 240 | 1 | 1 | same |
| Picture width in the seven moves | 68 to 81 % | 60 to 75 % | **w3** |
| Visibly wrong brightness: looking | 1.19 % | 0.63 % | **w4** |
| ... turning 90 degrees a second | 1.21 % | 0.85 % | **w4** |
| ... running 8 m/s | 1.87 % | 0.45 % | **w4** |
| ... zooming in, 4 and 64 times a second | 1.63 and 1.29 % | 0.59 and 0.49 % | **w4** |
| ... zooming out, 64 times a second | 1.44 % | 1.17 % | **w4** |
| ... carving and adding while turning | 3.82 % | 0.74 % | **w4** |
| Wrong shape (edges, horizon) in the seven moves | 0.00 to 0.48 % | 0.45 to 1.82 % | **w3** |
| Half a second after six strokes, at 1.7 m: wrong brightness | 2.54 % | 2.59 % | same |
| The same at 2^-50 m | 4.50 % | 3.79 % | **w4** |
| Save and load: strokes that came back, at five sizes | 6 of 6 | 6 of 6 | same |
| File with six strokes at 1.7 m, closed | 316 bytes | 193 bytes | **w4** |
| Small pictures needed to open that file | 80 | 26 | **w4** |
| ... and a file at 2^-200 m | 150 | 20 | **w4** |
| Damaged file, closed properly before | lost, but kept on the phone | the same | same |
| Damaged file, app died while playing | 2 or 3 of 6 strokes saved | not tested, it writes the whole file anew each time | - |
| Virtual phone: crashes | 0 | 0 | same |
| Virtual phone: stone on the screen after the tap (new, opened again) | 3.7 s, 4.8 s | 4.2 s, 4.4 s | same |
| Virtual phone: back from the home screen | goes on in the kosmos | shows the first page | **w3** |
| ▼ held for half a second or longer, at 120 pictures a second | **the eye falls to 2^-117 m or deeper** | has no such button | **w4** |

## What is not proven

- **The ten minutes are not complete for either build.** w3: in the first run the test program held ▼ while walking. In minute 4 the eye fell into the stone and the picture went black, so the rest is worthless. That is how the fault below was found. The numbers above are from a second run that walks with w3's own stick. It was stopped after minute 2. w4: I stopped its run after minute 5 by mistake.
- 120 pictures a second on the real phone is open for both.
- w3 with strokes at 2^-200 m: its right picture was not ready after ten minutes, so there is no number.

## The fault in w3

Standing on the ground, ▼ for a quarter of a second is fine. For half a second or longer the eye falls into the smallest sizes and goes on sinking after one lets go. − does not bring it back, only ▲ does. The virtual phone hides this, because it draws only 2 to 5 pictures a second there. My tests before the handover never held ▼.

## The pictures

w4 looks truer while something moves: its moving picture is almost the same as its right one, strokes are round and smooth, shadows are clean. w3 has the nicer ground when one stands still: more depth, more contrast, a warmer colour. But w3 breaks into small blocks when one runs, has a dotted shadow while one carves, and shows black specks when one zooms fast.

## 1. Which is better

w4. In the part of the long play that could be compared it is late less often, it needs less memory, and its light is closer to the truth in every move. w3 has better edges, a wider picture and the nicer ground, but its ▼ button can throw the player deep into the stone, and that decides it.

## 2. What w3 could take from w4

- How it keeps the eye out of the stone: it pushes again and again within one picture, until there is enough room (`keep_out` in src/kosmos.goose). That could also be the cure for ▼.
- The light that is remembered in the world, so that moving pictures have the right light at once.
- Smoother strokes, and undo for any stroke.
- The smaller file, and opening it with far fewer pictures.
- The faster + and −, and the ring that shows where the planet is when one is far out.

## 3. What looks wrong or missing in w4

- A line of false stone in the topmost row in a fast turn: 13 of 288 pixels (`shaders/settle.comp:75`). It is an old mistake from 0.1.8. w3 has 0.
- The skyline is ragged when one zooms out, and stands some pixels too high while one moves.
- Black dots in lit grooves for some seconds after carving.
- Two single pictures of 16 ms while carving in the first minute.
- The ground looks flat and grey, like sand.
- It does not work less when the phone gets warm, it only reports it.
- Missing: brush size, up and down buttons, and going on in the kosmos after the home screen.
- Walk mode still has the mistake where a ray stops in the air. Its own docs say so.

w4's own quick tests: 15 of 15 right.
