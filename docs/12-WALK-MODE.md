# Walk mode

New in version 0.1.3, steering repaired in 0.1.5, gentler speed since 0.1.6 and again since 0.1.7. You move over the stone, and no test runs. **Since 0.2.2 its picture is made exactly like that of [your kosmos](13-KOSMOS-MODE.md).** The controls and the speeds are those of 0.1.7.

**Start it:** open the app and tap **Walk around**. The button is under "Copy report", and on the first page when there is no report yet. "Back" at the top left ends it.

## The controls

Copied from Trivox: the same places, sizes, colours and the same drag.

| Touch | What it does |
| --- | --- |
| Stick, lower left | Moves you where the camera looks: forward is the way you look, sideways is beside it, level with the ground |
| Drag anywhere else | Looks around. While you hold the stick, this bends your way at once |
| ▲ and ▼, lower right | Up and down |

No weight. Up to 0.2.1 you went through hills. **Since 0.2.2 you go over them:** when a hill is higher than you, it lifts you, and behind it you come down again to your old height. Trivox is played sideways. This app stays upright, as its picture is made for that.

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

- **You go round the planet.** It is 1,900 km wide, so at high speed you circle it, again and again. Above some thousand km/s each picture shows another place, and it looks like noise.
- **The sun comes along,** so it never gets dark.
- **You never come nearer to the stone than 30 cm.** So with ▼ you stop just above the ground.
- **The highest place is 98 km up,** as before.
- **There is no zoom here.** Endless zoom is in [your kosmos](13-KOSMOS-MODE.md), since 0.2.0.
- **No short stops any more.** Up to 0.2.1 the stone was made anew when its memory was full. Now the app forgets what nobody looks at, all the time.
- **The first start after an update may take some seconds:** your phone prepares itself.

## What changed in 0.2.2

- **The stone no longer smears over the sky.** You still saw it in 0.2.1, and the largest fault that I found was here: in a normal swipe 4.3 % of its picture was false stone, and more than half of the pictures were late. Now it is 0.00 %, and none are late. [All numbers](14-STONE-AND-SKY.md).
- **It is another ground.** The stone comes from the same rule as in your kosmos. It is the same ground each time you start.
- **You see the sun now,** and light bounces from stone to stone.
- **Hills lift you.** Before, you went through them.
- Stick, buttons, looking around and speeds are those of 0.1.7.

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
