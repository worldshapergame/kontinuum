# Kontinuum

A physics and building game with no largest and no smallest thing, for phone and PC. Written in Goose. By Brainiac.

**Now: Stage 1, the endless stone, version 0.2.0.** One bare moon with a sun. Zoom from a grain of its ground out to where the sun is one star. Carve stone away, put stone there, close the game and open it again. Nothing loads, and the file has some hundred bytes. [How it works, and what to try](docs/13-ENDLESS-STONE.md). **It waits for a test on the real phone.**

![The ground, carved and added to](docs/pictures/carved.png)

**Before that: Stage 0,** a small app that checks the phone. On 26 December 2026 version 0.1.2 ran on the real phone at **120 pictures a second**. Version 0.1.8 repaired the blotches while walking: in a replay of a sprint, small ones fell from 12.0 to 2.8 %. The check and [walk mode](docs/12-WALK-MODE.md) are still in the app, with these repairs. [All numbers](docs/11-PHONE-MEASUREMENTS.md).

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
13. [The endless stone](docs/13-ENDLESS-STONE.md)

**[Your answers to the four questions](docs/QUESTIONS.md)**

## Build it

`python3 scripts/build.py` on Linux makes the app. More in [Playing together, and the builds](docs/06-MULTIPLAYER-AND-BUILDS.md).

## Open source

Kontinuum is public and fully open source, under the [MIT licence](LICENSE). Anyone may read it, use it, change it and share it, also in their own projects. Only the licence text has to stay with it.

The app also contains [work of others](THIRD_PARTY.md) under their own open licences.
