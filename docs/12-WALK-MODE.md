# Walk mode

New in version 0.1.3, steering repaired in 0.1.5, gentler speed since 0.1.6. You move through the stone, and no test runs. It is a small extra of Stage 0, not Stage 1.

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

**Slow in the middle, fast only close to the ring.** The farther your finger is from the middle, the faster you go. For most of the way the speed grows gently, and near the ring it shoots up. It stands above the stick.

| Finger | Speed | Feels like |
| --- | --- | --- |
| Just off the middle | 0.3 m/s | creeping |
| A quarter of the way | 0.9 m/s | a slow walk |
| Half way | 2.5 m/s | a jog |
| Three quarters | 8 m/s | a sprint |
| 85 of 100 | 18 m/s | a car in town |
| 90 of 100 | 34 m/s | a car on a motorway |
| 95 of 100 | 82 m/s | a racing car |
| At the ring | 300 m/s, and it **doubles every second** for as long as you hold it | |
| Half a radius beyond the ring | 9.5 km/s at once, and it doubles faster | |
| One radius beyond the ring | 300 km/s at once, and it doubles twice a second | |

The rule, with x = distance from the middle / radius of the ring:

    up to the ring:    speed = 0.3 m/s x e ^ (4.2 x + 2.7 x^10)
    beyond the ring:   speed = 0.3 m/s x 1000 ^ x

The knob stops at the ring, as in Trivox, but your finger may go on.

- After 10 seconds just at the ring you go about 300 km/s, after 20 seconds about as fast as light, after 30 seconds about 1,000 times as fast.
- There is no top speed in the design. The numbers of the computer end at about 10^299 m/s, after a quarter of an hour at the ring.
- Pull the stick back a little, and you are slow again at once.
- ▲ and ▼ start at 3 m/s and double every 0.7 seconds while you hold them.

## Good to know

- **You go round the moon.** It is 1,900 km wide, so at high speed you circle it, again and again. Above some thousand km/s each picture shows another place, and it looks like noise.
- **The sun comes along,** so it never gets dark.
- **Hills are up to about 1.5 km high.** Hold ▲ for some seconds before you go fast, or you race through the inside of them.
- **The highest place is 98 km up.** The cube that holds the stone ends there.
- **The finest detail is half a millimetre.** Endless zoom is Stage 1.
- **A short stop now and then.** The memory for the stone holds 128 MB. When it is nearly full, the stone is made anew around you, usually in about a quarter of a second.

## What changed in 0.1.6

- **The speed grows far more gently.** At a quarter, half and three quarters of the stick it was 1.7, 9.5 and 53 m/s. Now it is 0.9, 2.5 and 8 m/s. At the ring and beyond it nothing changed.

## What changed in 0.1.5

- **The stick follows the camera.** Until 0.1.4, forward was a fixed direction of the world, and turning the camera did not change your way. That was my mistake: the stick was never turned with the camera.
- **The speed goes on growing beyond the ring.** Until 0.1.4 the distance counted only up to the ring.

The code: `src/walk.goose`, `native/walk.c`, `android/java/WalkActivity.java`.
