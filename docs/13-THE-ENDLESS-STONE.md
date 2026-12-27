# The endless stone

Stage 1, version 0.2.0. One bare ball of stone with a sun, 1,900 km wide. You can come closer without end, go away without end, carve it and add to it. What you did is kept in one tiny file.

**Start it:** open the app and tap **Open the kosmos**. There is no loading screen. "Back" at the top left ends it.

## The controls

| Touch | What it does |
| --- | --- |
| **Two fingers apart or together** | Zoom, toward the place between your fingers. If you let go while they still move, the zoom rolls out by itself |
| **Two fingers, moved together** | Goes around the place between them |
| **One finger, "Look" is on** | Looks around |
| **One finger, "Carve" is on** | Takes stone away along your finger |
| **One finger, "Add" is on** | Puts stone there |
| **small, medium, large** | The size of the brush. It counts on the screen, so with zoom the same finger carves a grain of sand or a valley |
| **Stick, ▲ and ▼** | As in [walk mode](12-WALK-MODE.md), with the same speeds. When you have zoomed, they are as much slower or faster as your view is smaller or larger |
| **Home** | Brings your view back to your body, in about two seconds, from anywhere |
| **New** | Begins a new kosmos, after a question. The old one is put away on the phone until you do it once more |

You chose "view and hand": zoom moves your view and your hand. Your body stays where you stood, and "Home" goes there. It only moves when you walk or fly with the stick and the arrows while your view has its normal size.

**The words at the top right:** how wide the picture is and what is about as large, how many strokes there are and how many bytes the file has, how many pictures a second reach the screen and how many of them in time, and for how long you play.

## Try this

1. Zoom in until you are tired of it.
2. Zoom out until the stone is a point, and the sun is a point, too.
3. Tap "Home". Carve something, add something, zoom into it.
4. Close the app completely and open it again. Everything is there. Look at the size of the file.
5. Play for ten minutes and look at the last line of the words: the pictures a second, and how many of 100 came in time.

## How large, how small

| | |
| --- | --- |
| Closest | the picture is about 10^-38 m wide. An atom is 10^28 times larger. The smallest length that physics knows is 1,000 times larger |
| Farthest | about 5 x 10^27 m. All that telescopes can see is a sixth of that |
| Between them | 65 steps, each ten times as large as the one before |

It is not truly without an end: there the numbers of 256 bits stop ([01](01-WORLD.md#how-big-and-how-small)). With two quick fingers, either end is about a minute away. One constant makes them longer.

## What is there

- **The stone** is a rule, not a file: a ball with waves on it, the longest 64 km, each one half as long as the one before, down to the smallest numbers. So there is always more to see when you come closer. It looks alike at every size, because there is only this one rule yet. Materials come in Stage 2.
- **One sun**, half a degree wide as our own. It does not move. So one half of the ball lies in the night, and there it is really dark: only a little light comes from the stars and the bright band of the galaxy.
- **Light:** shadows from the sun, and light that goes from stone to stone. In a deep pit it gets dark, and beside a bright wall it is a little brighter. Your eye gets used to the dark in about two seconds.
- **No other stars, planets or galaxies yet.** "Galaxy distance" means that you can go so far away. There is nothing else out there before Stage 9.

## The file

- It holds what your hands did, and where you look. A new kosmos has 125 bytes.
- 40 long strokes of the test had 1,156 bytes, 29 for each.
- Each stroke is written down at once, in a small journal. Three seconds after your last stroke, and when you leave, the whole file is written new. If the app or the phone dies in between, at most the stroke under your finger is lost.
- A damaged file is noticed. It is put beside the new one and never thrown away.

## What you may see

- **When you turn or zoom very fast,** new places come in rough, as stripes at the edge or as larger grains, and get sharp within a moment. The app would rather show them rough than show a picture too late.
- **When the phone's chip runs slowly or gets hot,** the whole picture gets softer while much moves, and sharp again about two seconds after. That keeps the 120.
- **After a jump** (Home, a very fast zoom) light and small shadows need about a second to settle.
- **In a shadow, light may be a little patchy** at first.
- **If you zoom into a dark place, it stays dark,** because the place itself lies in a shadow. Go around it with two fingers, or carve it open.

The code: `src/play.goose` (fingers and the loop), `src/kosmos.goose` (one picture), `native/kosmos.cpp` (exact places, brush, zoom), `native/file.cpp` (the file), `shaders/kosmos/` (everything on the graphics chip), `android/java/KosmosActivity.java` (buttons and words).
