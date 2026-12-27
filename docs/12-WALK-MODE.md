# Walk mode

New in version 0.1.3, steering repaired in 0.1.5, gentler speed since 0.1.6 and again since 0.1.7. You move through the stone, and no test runs. It is a small extra of Stage 0, not Stage 1.

**Start it:** open the app and tap **Walk around**. The button is under "Copy report", and on the first page when there is no report yet. "Back" at the top left ends it.

## The controls

Copied from Trivox: the same places, sizes, colours and the same drag.

| Touch | What it does |
| --- | --- |
| Stick, lower left | Moves you where the camera looks: forward is the way you look, sideways is beside it, level with the ground |
| Drag anywhere else | Looks around. While you hold the stick, this bends your way at once |
| ▲ and ▼, lower right | Up and down |

No collisions and no weight, so you also go through hills. Trivox is played sideways. This app stays upright, as its picture is made for that.

## The speed

**Your rule: one second after you drag the stick to any place on the screen, you are never faster than 10 km/s.** The highest it can be is 2 km/s, however far out your finger is. The speed stands above the stick.

| Finger | At once | After 1 second | Feels like |
| --- | --- | --- | --- |
| Just off the middle | 0.3 m/s | 0.3 m/s | creeping |
| A quarter of the way | 0.9 m/s | 0.9 m/s | a slow walk |
| Half way | 2.5 m/s | 2.5 m/s | a jog |
| Three quarters | 7 m/s | 7 m/s | a sprint |
| 90 of 100 | 15 m/s | 15 m/s | a car in town |
| At the ring | 30 m/s | 60 m/s | a car on a motorway |
| Twice as far out as the ring | 170 m/s | 350 m/s | an aeroplane |
| The farthest corner of the screen | 0.8 km/s | 1.7 km/s | a rocket |

**At the ring and beyond it the speed doubles every second** for as long as you hold it, the same everywhere. So there is still no top speed. The time counts from the moment your finger reaches the ring. From the ring it takes about 8 seconds to 10 km/s, from the farthest corner about 3 and a half.

The rule, with x = distance from the middle / radius of the ring:

    up to the ring:    speed = 0.3 m/s x e ^ (4.2 x + 0.4 x^10)
    beyond the ring:   speed = 30 m/s x 33 ^ (1 - 1/x)          never more than 1 km/s
    from the ring on:  that, x 2 for each second

The knob stops at the ring, as in Trivox, but your finger may go on.

- After 10 seconds just at the ring you go about 30 km/s, after 20 seconds about a tenth as fast as light, after 30 seconds about 100 times as fast as light.
- There is no top speed in the design. The numbers of the computer end at about 10^299 m/s, after a quarter of an hour at the ring.
- Pull the stick back a little, and you are slow again at once.
- ▲ and ▼ start at 3 m/s and double every 0.7 seconds while you hold them.

## Good to know

- **You go round the moon.** It is 1,900 km wide, so at high speed you circle it, again and again. Above some thousand km/s each picture shows another place, and it looks like noise.
- **The sun comes along,** so it never gets dark.
- **Hills are up to about 1.5 km high.** Hold ▲ for some seconds before you go fast, or you race through the inside of them.
- **The highest place is 98 km up.** The cube that holds the stone ends there.
- **The finest detail is a quarter of a millimetre.** For the endless zoom, open [the kosmos](08-STAGES.md#stage-1-the-endless-stone).
- **No stops any more,** since 0.2.0. Before that, the stone was made anew when its memory was nearly full, and that took about a quarter of a second. Now it forgets a little in every picture.

## What changed in 0.2.0

- **Steering and speed are the same.** Nothing of that was touched.
- **The picture is that of the kosmos now:** light that bounces from stone to stone, a black sky, and an eye that opens in the dark. The repair of 0.1.8 is in it, and [there are fewer blotches still](11-PHONE-MEASUREMENTS.md#walking-looking-and-turning-with-the-new-light).

## What changed in 0.1.8

- **Only the picture.** The stone no longer gets blotches while you walk. [Why it did](11-PHONE-MEASUREMENTS.md#version-018-blotches-while-walking). Stick, buttons, looking around and speeds are exactly those of 0.1.7.

## What changed in 0.1.7

- **Far slower from the ring on.** The ring begins at 30 m/s and not at 300. In 0.1.6 a finger far outside was faster than light at once, and the speed doubled the more often the farther out it was. Now it begins with 1 km/s at most and doubles once a second everywhere.

## What changed in 0.1.6

- **The speed grows far more gently.** At a quarter, half and three quarters of the stick it was 1.7, 9.5 and 53 m/s. Then it was 0.9, 2.5 and 8 m/s.

## What changed in 0.1.5

- **The stick follows the camera.** Until 0.1.4, forward was a fixed direction of the world, and turning the camera did not change your way. That was my mistake: the stick was never turned with the camera.
- **The speed goes on growing beyond the ring.** Until 0.1.4 the distance counted only up to the ring.

The code: `src/walk.goose`, `native/walk.c`, `android/java/WalkActivity.java`.
