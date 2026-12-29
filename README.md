# Kontinuum

A physics and building game with no largest and no smallest thing, for phone and PC. Written in Goose. By Brainiac.

**Now:** Stage 1, the endless stone. Version 0.2.7 has a planet that never ends, inwards or outwards. You zoom from a grain of its ground to galaxy distance and far beyond, carve and add stone at every size, and the whole kosmos is a file of some hundred bytes. [What you can do](docs/13-KOSMOS-MODE.md). The first test on the phone showed stone that smears over the sky in fast turns; 0.2.1 repaired most of it in the kosmos, and [0.2.2 repaired walk mode and the rest](docs/14-STONE-AND-SKY.md): on the phone the false stone is gone. What the phone still showed was smear while zooming and black pixels while carving, and [0.2.3 repaired both](docs/15-ZOOM-AND-BRUSH.md), but not all of it: there was still stone in the sky while zooming between ridges, and the check on the phone did not look there. [0.2.4 repairs the zoom, and the check looks at it now](docs/16-SKY-WHILE-ZOOMING.md). But 0.2.4 got stuck at the start on the phone. [0.2.5 repaired the start](docs/17-THE-START.md): on the phone the kosmos starts again. Then the graphics chip stopped while zooming far in on a corner. [0.2.6 gives the chip shorter pieces of work, and goes on by itself if the chip stops](docs/18-FAR-ZOOM.md). The next test showed no black screen any more, but while zooming into a corner the game lagged and black blotches grew. [0.2.7 repairs both](docs/19-THE-CORNER.md), and the start deep in a corner. [It waits for the next test on the real phone](docs/08-STAGES.md#stage-1-the-endless-stone).

**Before:** Stage 0, a small app that checks the phone. On 26 December 2026 version 0.1.2 ran on the real phone at **120 pictures a second** with the real stone. Version 0.1.4 made the picture larger and cleaner, and **version 0.1.8 repaired blotches while walking:** each pixel now remembers its true place on the ground, not one slightly in front of it. The check is still in the app. [Walk mode](docs/12-WALK-MODE.md) is, too, and since 0.2.2 it draws its stone like the kosmos does. [All numbers](docs/11-PHONE-MEASUREMENTS.md).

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
13. [Your kosmos](docs/13-KOSMOS-MODE.md)
14. [Stone is stone, sky is sky](docs/14-STONE-AND-SKY.md)
15. [Zoom and brush: no smear, no black](docs/15-ZOOM-AND-BRUSH.md)
16. [Stone in the sky while you zoom](docs/16-SKY-WHILE-ZOOMING.md)
17. [The start](docs/17-THE-START.md)
18. [The far zoom](docs/18-FAR-ZOOM.md)
19. [Zooming into a corner](docs/19-THE-CORNER.md)

**[Your answers to the four questions](docs/QUESTIONS.md)**

## Build it

`python3 scripts/build.py` on Linux makes the app. More in [Playing together, and the builds](docs/06-MULTIPLAYER-AND-BUILDS.md).

## Open source

Kontinuum is public and fully open source, under the [MIT licence](LICENSE). Anyone may read it, use it, change it and share it, also in their own projects. Only the licence text has to stay with it.

The app also contains [work of others](THIRD_PARTY.md) under their own open licences.
