# Playing together, and the builds

## Playing together

- One device is the host, phone or PC. The others join.
- **Your changes** (strokes, copies, cuts) go to everyone in the same order. They are tiny, and everyone gets exactly the same kosmos.
- **Moving things** are decided by the host. The others show them at once and correct small differences softly.
- Each player receives only what they could notice. It is the same rule as for the picture.
- When things come to rest, the host sends the exact final places.

**Why not let every device calculate the same?** Agon did that. But then every device must work at the same detail, and the slowest one decides. You want detail to change freely on each device, so the host decides.

- A strong PC as host gives the phone richer physics than the phone could do alone.
- Mods of the host are offered to those who join. Nothing is installed without a yes.
- Same Wi-Fi comes first, and it costs nothing. Playing over the internet may need a small server that costs money. I will ask you before that.

## Written in Goose

- Goose is an open-source language by Wouter van Oortmerssen (Apache-2.0). Agon uses version 2026.6, and so do we.
- It becomes C, so the same game code runs on Android, Windows and Linux.
- **Goose:** the game, the world, solids, saving, multiplayer, mods.
- **C:** a thin layer for Vulkan, window, touch, sound and network. Goose has no ready parts for these. The innermost loops of the solids may also be C, if that proves faster.
- **C++:** where the processor calculates with very long numbers, and the kosmos file (`native/deep.cpp`, `rule.h`, `big.h`, `kosmos.cpp`). New in 0.2.0.
- **Shaders (GLSL):** everything on the graphics chip: rays, light, flow, new detail.

## What we reuse from Agon

It is your own code, and it already does this job:

- the build scripts for Android, Windows and Linux
- the thin C layer for Vulkan, window and touch
- the page that checks a phone
- the way to compile mods inside the game

The newest Agon work is not on its main branch. It is on a side branch at version 0.0.32, and I start from there. The matter system is **not** taken.

**Stage 0 is different:** it needs only a tiny part of this. So it has its own small layer for Android and Vulkan (`native/`), and takes from Agon only the build scripts and the way to build code inside the app.

## Building it yourself

On Linux, with Python 3 and nothing else installed:

```
python3 scripts/build.py          the app for the phone
python3 tests/run.py              the ray tests, on a graphics chip made of software
python3 tests/run.py swift        the same with another compiler (also: newer, checked, large)
python3 tests/run.py replay       the moving parts, with the times that your phone reported
python3 tests/run.py journey 1    the endless stone with a made-up hand: 0 zooms in, 1 out, 2 carves, saves and opens again
python3 tests/run.py journey tiny 7 600.0      ten minutes of play, on a pretend phone that gets warm
python3 tests/run.py journey tiny 71 72 73     only minutes 2, 3 and 4 of that, side by side
python3 tests/run.py journey tiny 8 7.0        races close over the ground, on a phone that is warm and slowed down
python3 tests/run.py journey tiny 9 16.0       goes out to the stars on a phone that is far too slow: does something stay behind in the sky?
python3 tests/phone.py on         a virtual phone with Android 16
python3 tests/phone.py play       the endless stone on it: zooms, carves, closes, opens again
python3 tests/phone.py check      the whole check on it
python3 tests/phone.py walk       walk mode on it
```

- The scripts fetch every tool in one fixed version (`tools/pins.json`).
- The app carries its own docs, its whole source and all licences inside (`assets/`). The build stops if they are not the same as in the repository.
- Test builds are signed with a key that anyone can make from the source. A release will have a secret key of your own. Then you uninstall the test app once.

## How I test without your devices

- The real shaders run here on three slow software graphics chips with different compilers. That shows whether the result is **right**, not how fast it is.
- Mesa's compiler counts the instructions for your exact chip.
- The Windows version runs here in Wine.
- **Only your phone can say how fast it is and how it feels.** That is why you test every stage.
