# Walk mode

New in version 0.1.3. You move through the stone, and no test runs. It is a small extra of Stage 0, not Stage 1.

**Start it:** open the app and tap **Walk around**. The button is under "Copy report", and on the first page when there is no report yet. "Back" at the top left ends it.

## The controls

Copied from Trivox: the same places, sizes, colours and the same drag.

| Touch | What it does |
| --- | --- |
| Stick, lower left | Moves you, level with the ground |
| Drag anywhere else | Looks around |
| ▲ and ▼, lower right | Up and down |

No collisions and no weight, so you also go through hills. Trivox is played sideways. This app stays upright, as its picture is made for that.

## The speed

How far you push the stick says how fast you go. The speed stands above the stick.

| Stick | Speed |
| --- | --- |
| Just off its middle | 0.3 m/s |
| Half way | about 9 m/s |
| Almost at the ring | about 250 m/s |
| At the ring | starts there and **doubles every second**, for as long as you hold it |
| Finger twice as far out as the ring | doubles twice a second |

- After 10 seconds at the ring you go about 300 km/s, after 20 seconds about as fast as light, after 30 seconds about 1,000 times as fast.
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

The code: `src/walk.goose`, `native/walk.c`, `android/java/WalkActivity.java`.
