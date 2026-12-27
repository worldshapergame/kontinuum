# The endless stone

New in version 0.2.0. This is Stage 1: one bare planet, its sun, your eye and your hand.

**Start it:** open the app and tap **The endless stone**. Walk mode and the check of Stage 0 are still there, unchanged.

## The controls

The stick, the arrows and looking around are those of [walk mode](12-WALK-MODE.md): the same places and the same curve for the speed.

| Touch | What it does |
| --- | --- |
| Two fingers apart or together | Zoom. The place between your fingers stays between them |
| + and −, lower right | Zoom while you hold them. It gets faster for three seconds |
| Stick, lower left | Moves you along the ground |
| ▲ and ▼ | Up and down |
| Drag, with **Look** on | Looks around. From space, it turns the planet |
| Drag, with **Carve** on | Takes stone away |
| Drag, with **Add** on | Puts stone there. Hold still, and it goes on growing slowly |
| Two fingers, with any tool | Zoom and look. Nobody carves with two fingers |

**Menu, at the top right:** back to my body, copy the report, a test of ten minutes that plays by itself, a new kosmos.

**At the top** stands how much of the world fits into the width of the picture, how many pictures a second you get, and how large the file is.

## Size

- **Your view and your hand change size, your body does not.** Zoom moves the eye: twice as near is twice as large. "Back to my body" brings you home at once.
- **The stick counts in heights of the eye.** Close to a grain you cross a grain as fast as you cross a field when you stand.
- **The hand is always 7.5 % of the picture wide.** So the same finger makes a scratch or a valley.
- **From space you look at the planet by yourself.** While you zoom out, the head turns towards it.
- **Narrow cracks:** the eye stays outside when a crack is too narrow for it. If you zoom out of a hole that gets too small for you, you go to the nearest place with enough room, through stone if there is no other way.
- **If zooming out brings more new land than your phone can make, the zoom gets slower, not the pictures.**

## Is there an end?

The numbers have one, but you do not get there with your eyes.

| | Size |
| --- | --- |
| Smallest that the numbers can hold | about 10^-41 m from eye to stone |
| Tested here, picture compared with exact numbers | 5.7 x 10^-39 m to 65 thousand million light-years |
| Largest that the numbers can hold | about 10^27 m, wider than the visible universe |

- **Down:** the stone has relief at every size, by one rule. Below the size of atoms that is no longer what nature does. It is the same stone going on.
- **Out:** the planet becomes a dot, then the sun does. There are no other stars yet, they belong to Stage 9. So at galaxy distance you see one white dot on black. That is honest, but it is not much to look at.

## The light

All light comes from somewhere now. Nothing is lit by a fixed grey as in Stage 0:

1. **The sun**, with true shadows. What your hand makes throws shadows, too.
2. **Light from stone to stone.** Lit ground lights the shaded side of a hole. It goes around corners, one corner more with each picture.
3. **Starlight.** Weak, and stronger from one side, because our galaxy is a band in the sky. You do not see the stars themselves yet.

In the shade **the eye opens** in one or two seconds, up to six times, as real eyes do. Then sunny stone beside it is very bright.

## Your strokes

- Each stroke is stored as a line with a thickness, not as voxels. The surface of a stroke has the fine grain of the stone, without end, so you can zoom into your own scratch.
- **At one single place at most 12 strokes count.** If more lie there, those are dropped that change nothing. If all 12 change something, the oldest goes. In a test with 400 strokes at random places this never changed the stone.
- **One kosmos holds 8,192 pieces for now.** One stroke of a second is about 5 to 20 pieces.
- **No undo yet.** That is Stage 2.

## Saving

It saves by itself: after each stroke, every few seconds while you move, and when you leave. There is no button. [How the file works and how large it is](05-KOSMOS-FILE.md#stage-1-measured).

The code: `src/play.goose` (fingers and time), `src/kosmos.goose` (eye and hand), `src/place.goose` with `native/place.cpp` (places with 256 bits, strokes), `native/kosmos.cpp` (the file), `shaders/`, `android/java/KosmosActivity.java`.
