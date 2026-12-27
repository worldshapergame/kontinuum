# Kontinuum

A physics and building game with no largest and no smallest thing, for phone and PC. Written in Goose. By Brainiac.

**Now:** Stage 1, the endless stone, version 0.2.0. One bare planet with a sun, and you can:

- **zoom without end:** from 10^-1114 metres, far below an atom, out to a thousand times the width of all that can be seen from the Earth. No loading, no jump.
- **carve and add stone** at every size, with one finger.
- **leave and come back:** all of it lies in one tiny file. 200 strokes take about 5 KB.

| Where you start | Carved and added with a finger | Added stone | The planet from 10,000 km |
| --- | --- | --- | --- |
| ![Where you start](pictures/start.jpg) | ![Carved with a finger](pictures/carved.jpg) | ![Balls of added stone, half in shadow](pictures/added.jpg) | ![The planet, zoomed out](pictures/planet.png) |

The first two show the app on a virtual phone, which is much slower than a real one, so they are coarse. The other two have the picture size of a real phone. The test made them on a computer.

It waits for a test on the real phone. [What it can do, and your part](docs/08-STAGES.md#stage-1-the-endless-stone). [All numbers](docs/11-PHONE-MEASUREMENTS.md).

**Before that, Stage 0:** a check of the phone. On 26 December 2026 version 0.1.2 ran on the real phone at **120 pictures a second** with the real stone. It is still in the app, and so is [walk mode](docs/12-WALK-MODE.md).

## The plan in one minute

- **World:** one endless tree of voxels, always on the world grid. No chunks. Cells split as you come closer.
- **The rule:** everything exists, but only what someone can notice is worked out: by a pixel, a light ray, a touch or another player.
- **Light:** our own path tracer. It remembers light in the world and adds a few new rays in each picture.
- **Physics:** no limit on how many solids exist and move. Near ones are fully worked out, masses move as a stream.
- **120 FPS:** every part has a fixed portion of work and lowers its detail before a picture is late.
- **Look:** smooth. A voxel is as small as one pixel.
- **Zoom:** changes your view and your hand, never your body.
- **Kosmos:** the file stores what your hands did, not what the world looks like. It is tiny, and it may keep growing.
- **Mods:** the whole source is inside the game, and mods can change all of it.

## Read

0. [Your commission, word for word](docs/00-COMMISSION.md)
1. [The world](docs/01-WORLD.md)
2. [The light](docs/02-LIGHT.md)
3. [The physics](docs/03-PHYSICS.md)
4. [Keeping 120 FPS](docs/04-KEEPING-120.md)
5. [The kosmos file](docs/05-KOSMOS-FILE.md)
6. [Playing together, and the builds](docs/06-MULTIPLAYER-AND-BUILDS.md)
7. [Mods](docs/07-MODS.md)
8. [The stages, and how to install](docs/08-STAGES.md)
9. [What is hard or unknown](docs/09-RISKS.md)
10. [Sources](docs/10-SOURCES.md)
11. [What your phone measured](docs/11-PHONE-MEASUREMENTS.md)
12. [Walk mode](docs/12-WALK-MODE.md)
13. [The first two runs of your phone](docs/13-FIRST-RUNS.md)

**[Your answers to the four questions](docs/QUESTIONS.md)**

## Build it

`python3 scripts/build.py` on Linux makes the app. More in [Playing together, and the builds](docs/06-MULTIPLAYER-AND-BUILDS.md).

## Open source

Kontinuum is public and fully open source, under the [MIT licence](LICENSE). Anyone may read it, use it, change it and share it, also in their own projects. Only the licence text has to stay with it.

The app also contains [work of others](THIRD_PARTY.md) under their own open licences.
