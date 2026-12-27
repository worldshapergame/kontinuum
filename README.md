# Kontinuum

A physics and building game with no largest and no smallest thing, for phone and PC. Written in Goose. By Brainiac.

**New: Stage 1, the endless stone, version 0.2.0.** One bare ball of stone with a sun. Zoom in to 10^-38 m and out to 5 x 10^27 m without a stop, carve and add, and find it all again in a file of a few hundred bytes. [How to play it](docs/13-THE-ENDLESS-STONE.md). It is built and tested on this side, and [it waits for a test on the real phone](docs/08-STAGES.md#stage-1-the-endless-stone).

**Stage 0,** a small app that checks the phone. On 26 December 2026 version 0.1.2 ran on the real phone at **120 pictures a second** with the real stone. But the picture was small (256 x 560 pixels), and it smeared where something was seen for the first time.

**Version 0.1.4 repairs that:** stone is made before it comes into view, light is not copied any more, and the picture has at least 384 x 840 pixels. In a replay with the phone's own costs, blotches in a fast turn fell from 57.2 to 16.0 %.

**Version 0.1.8 repairs blotches while walking:** each pixel now remembers its true place on the ground, not one slightly in front of it. In the replay of a sprint, small blotches fell from 12.0 to 2.8 %. [It waits for a test on the real phone](docs/08-STAGES.md#stage-0-third-part-the-clean-picture). [All numbers](docs/11-PHONE-MEASUREMENTS.md).

**Walk mode, new in 0.1.3:** tap "Walk around" and move through the stone without any test. [How it works](docs/12-WALK-MODE.md).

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
13. [The endless stone](docs/13-THE-ENDLESS-STONE.md)

**[Your answers to the four questions](docs/QUESTIONS.md)**

## Build it

`python3 scripts/build.py` on Linux makes the app. More in [Playing together, and the builds](docs/06-MULTIPLAYER-AND-BUILDS.md).

## Open source

Kontinuum is public and fully open source, under the [MIT licence](LICENSE). Anyone may read it, use it, change it and share it, also in their own projects. Only the licence text has to stay with it.

The app also contains [work of others](THIRD_PARTY.md) under their own open licences.
