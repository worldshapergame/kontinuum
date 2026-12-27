# The endless stone

Stage 1, version 0.2.0. One bare moon, one sun, and a hand that carves and adds stone at any size. This page says how to play it, how it works, and what is still missing.

**Start it:** open the app and tap **Play**. "Back" at the top left ends it. Everything is saved by itself.

## The controls

| Touch | What it does |
| --- | --- |
| One finger, tool **Look** | Holds the ground and pulls it. From space it turns the whole moon. On the sky it only turns your view |
| Two fingers apart or together | Zooms, around the place between your fingers |
| Two fingers turned | Turns the view around that place |
| Two fingers up or down | Tilts the view, from straight down to the horizon |
| **+** and **−** | Zoom while you hold them: 3 times as large in the first second, after six seconds 20 times in each second. If the chip cannot follow, slower, so that 120 holds. Near the ground, calculated for your phone: 3 to 4 times in each second on the way in, 2 to 3 times on the way out |
| One finger, tool **Carve** or **Add** | Takes stone away or adds it, where the finger is. Two fingers still move and zoom |
| **Size** | How thick the stroke is, as a part of the screen. So the same finger makes a scratch in a grain or a valley in the moon |
| **Menu** | Go home, a new kosmos, copy the report |

At the top stands how wide the picture is, from fractions of a millimetre to light years, then the pictures a second and the size of your file.

If you get lost far outside: the moon keeps a thin amber ring around it, and "Go home" brings you back.

## The zoom

| | |
| --- | --- |
| The deepest place | about 10^-259 metres above the stone. An atom is 10^-10 |
| The farthest place | about 10^37 metres, ten thousand million times the width of the universe that people can see |
| The land | There is new relief at every size, all the way down. Some depths are rough and some are calm, so no depth looks like the last one |

**Honest: there is an end, but you will hardly get there.** Holding + from the start, the deepest place comes after three and a half minutes at full speed, and after about ten at the speed that I calculated for your phone. It is one number in the source (`LIMBS` in `native/deep.cpp`). A true end cannot be avoided, because every place has to fit into memory somewhere. But it can be moved as far as you like.

### How it works

- A place is three whole numbers of **1024 bits**. The smallest step is 2^-895 metres, and the cosmos is 2^129 metres wide.
- The graphics chip cannot count that far. So the tree is split into **bands**. Each band has steps that are 65,536 times larger than those of the band below it. A ray starts in the band of what is near, and changes to the next one on its way out.
- For each picture the processor works out exactly where the eye is in each band, how high it is above the land there and how the land leans. The chip only adds the short way from the eye to a cell. So nothing shakes, at any depth.
- The long numbers are slow. So most pictures start from the last place that was worked out exactly and add the difference. In a test with 18,000 pictures on the way down and up, only 49 needed the long numbers.
- **The memory forgets** what nobody has looked at for a while, a little in each picture. So it never gets full, and there is no stop to make the stone anew.

The code: `native/deep.cpp` with `long.h` and `waves.h`, `shaders/walk.glsl`, `shaders/see.glsl`, `shaders/make.comp`, `shaders/sweep.comp`.

## The light

It is our own path tracer now, with light that bounces.

- **The sun** is a disc in the sky, half a degree wide, at its true distance. Its light goes straight to each new pixel, as before.
- **Bounced light** is remembered in the world: small patches of ground, about 8 pixels wide, keep the light that reached them. Each picture sends some hundred to a few thousand new rays from such patches. Where they land, they read what is remembered there. So light goes on from patch to patch, from picture to picture.
- **Light from far hills** reaches you at any depth. Each band knows how much of the sun is free from there, and how bright all directions are.
- **After a stroke** the light around it learns faster for a second.
- **Your eye gets used to the dark.** In a cave the picture gets brighter, slowly, up to 40 times.

The code: `shaders/light.glsl`, `bounce.comp`, `far.comp`, `warm.glsl`, `shade.comp`. The slow reference that it is tested against: `proof.comp`.

## The hand

- A stroke is a ball that goes along a line. Carving takes it away, adding puts it there, and the edge is rounded a little.
- Where strokes meet, the rounded edge is made of all of them together. You can zoom into such an edge as deep as anywhere else. (At first it ended there at 10^-17 metres. A test found it, and it is fixed.)
- If you add so much stone that it would cover your eye, it pushes you out of the way.
- Fresh stone has the same rough detail as the old one, at every size below its own.
- Around a stroke only the parts of the tree are made again that knew the old stone. **The coarse part comes at once, the finest one some pictures later**, so that a large stroke cannot make a picture late. A pixel that got only the coarse part is asked again until it is fine.
- The largest stroke has a radius of about 300 km. Added stone ends 85 km above the ground: there the cube that holds the moon ends.
- Up to 4,096 pieces of strokes can matter in one view, and up to 16,384 in one kosmos. A finger stroke has 5 to 40 pieces. Stage 2 has to raise that.

The code: `src/kosmos.goose`, `native/hand.h`, `shaders/edit.comp`, `make.comp`.

## The file

An untouched kosmos has 50 bytes. The numbers are in [the kosmos file](05-KOSMOS-FILE.md#what-stage-1-writes).

## What is not there yet

- **No stars and no other bodies.** From far away you see one point in a black sky. More suns and galaxies are Stage 9.
- The sun is not a body that you can fly to. It is drawn at its place.
- No undo, no colours, no lamps, no copies: Stage 2.
- Starlight is far stronger than it really is: a thousandth of the sun. Otherwise the night side and every cave without sun would be pure black.
