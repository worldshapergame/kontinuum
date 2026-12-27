# The endless stone

Stage 1, version 0.2.0. One bare planet with a sun. You zoom from a grain of its ground out to where a galaxy would be a speck, you carve and add stone, and all of it is kept in a file of a few KB.

**No number on this page is from your phone.** They come from a computer without a graphics chip and from a virtual phone. What only your phone can say stands [at the end](#what-only-your-phone-can-say).

## How to play

Open the app and tap **New kosmos**. There is no loading picture: you stand on the ground.

| Touch | What it does |
| --- | --- |
| One finger | Looks around |
| Two fingers apart, together | Nearer, farther. What is between your fingers stays between them. Let go in the middle of it, and it glides on for a moment |
| **+** and **−** | The same with one thumb, to the middle of the picture. The longer you hold, the faster: up to 150 times nearer in each second |
| **Add**, **Carve** | Now one finger works the stone. **Look** ends that |
| Small, middle, large ball | The size of your hand. It is a part of the picture and not of the world: so with the same finger you carve a grain or a mountain |
| Stick, ▲, ▼ | As in [walk mode](12-WALK-MODE.md), with the same speed curve of 0.1.7, but measured by how large you are: half the stick is a jog for a person, and just as quick for an ant or a giant |
| **Home** | Back to where you began, at the size of a person |
| **Back** | To the list of your kosmoses. Everything is saved by itself |

The words at the top say how wide the picture is ("1.8 m wide", later "10^-300 m wide"), how many pictures a second the screen shows, and how large the file is **right now**.

Walk mode and the check of the phone from Stage 0 are still there, below the list.

## What is new inside

### The zoom

- **A place is three very long whole numbers,** 4,224 bits each (`native/deep.cpp`). The plan said 256.
- The smallest step is 10^-1177 m, the farthest place 10^27 m. From the ground, holding **+** takes about nine minutes to the smallest one. It is one constant in the source (`WORDS` in `native/places.h`), so a mod can move it.
- **The graphics chip never sees these numbers.** It gets a stack of "windows": each has coordinates of 32 bits around your eye, and each is 65,536 times larger than the one below. A ray that leaves one goes on in the next.
- **The ground has waves of every size,** and each depends on its place alone. So the same grain is there when you come back, also a year later.
- **The tree is made new all the time.** What nobody sees any more is thrown away while you play: two halves of the memory take turns, and moving over is spread over many pictures. In Stage 0 the memory got full after 12 seconds of walking.
- **Very deep down, the tree gets a new beginning.** Below 2^-600 units the way from the whole planet down to a grain would be longer than a ray can walk. So the tree then begins with 64 cells around you.
- **Up follows the ground.** Each size of waves tilts the ground a little more, and after some hundred sizes "up" pointed into the stone. Now, when you are smaller than about 0.1 mm, up is where the ground around you says it is.

### The light

- **It bounces now.** Every patch of 8 x 8 pixels sends a ray to a random side now and then, new patches six at once. Where the ray lands, it reads the light that is remembered there. So light goes on and on from stone to stone, over many pictures, and shade is not black.
- **These rays ask for stone, too.** Much of what gives light back is not on the screen, so nobody else asks for it. They ask last, after all rays that you can see.
- The remembered light goes along with the stone when you turn or walk. The plan was to keep it in the world for every patch. For now it is kept only for what is on the screen: when you turn around, it starts new and gets smoother in the next pictures.
- **Shadows have a soft edge,** as wide as three pixels. Where a light ray stops at a cell of the tree, the exact rule of the ground says if there is really stone.
- **The picture gets brighter in the dark,** as your eye does.
- **One small thing is made up:** a very weak light from the stars, a little stronger from one side. Without it, a deep hole on the night side would be pure black. There is no air yet (Stage 6), so the sky is black.
- **When you zoom out into space,** your head turns to the planet, so you see it get small.
- **The sun is a ball** of the right size at the right distance. You can fly to it. It keeps you out at a tenth of its width.

### The hand

- A stroke is a chain of round bars. Its edge is stone, too: it gets the same fine waves as the ground, so a cut does not look like plastic when you zoom into it.
- Only the part of the tree that a stroke touches is made anew: 4,000 to 13,400 nodes in the tests, of about 200,000. It is right in the very picture in which you draw.
- When a second finger comes, or you tap **Home** in the middle of a stroke, the stroke ends there. When the phone takes the touch away (a call, a gesture of the system), nothing is added.
- Nothing is rounded off when you go deeper: a scratch of 10^-900 m is as exact as a valley.

### The kosmos file

- A new kosmos has **54 bytes**.
- A stroke needs about **14 bytes**. The plan said 19.
- Every stroke goes to a small journal as soon as your finger leaves. Every 20 seconds, and when you leave, the whole file is written new beside the old one and then takes its place. So an empty battery takes the last stroke at most.
- A damaged file is not thrown away: it is kept beside the new one, and so is its journal.
- When the memory of the phone is full, the app says so, keeps your strokes in its own memory, and tries again every 20 seconds.
- There is no undo yet. That is Stage 2.

### No loading

- The first picture is there at once and coarse, and gets fine in the next ones. Making it took a tenth of a second on the virtual phone, which has no graphics chip at all. Starting the driver took 1 to 2 seconds before that.
- The driver of the phone has to translate the 17 programs for the graphics chip. That now happens on four cores at once, and the result is kept (`shaders.bin`). So only the very first start takes longer.

## The numbers

The tests are in `tests/run.py`, and each can be run again. "Wrong" means: not the same as a picture that is worked out from zero, or not the same as what the rule itself says.

| What | Result |
| --- | --- |
| Zoom, 36 places from 10^27 m down to 10^-1177 m | At most 0.5 % of the pixels see another place. What a person could notice: 0.03 % |
| A fifth of a second after a fast zoom with two fingers | 1 % of the pixels see another place, 3 % of the picture lies in patches that are too bright or too dark |
| Four strokes at each of four sizes, asked from the rule without any tree | 1.6 to 5.5 % of the pixels lie more than 2 % off, just as many as before the stroke. These are edges and far hills |
| Pixels that still show the stone from before the stroke | At most 3.4 % of those that change, on edges. A new tree gives the same |
| Light after a stroke, compared with a new tree | 0.994 to 1.001 times as bright |
| Places wrongly in the shade, wrongly in the sun | At most 0.41 %, 0.06 % |
| 400 pieces of strokes over each other in one place | Right |
| As many pieces as fit, 16,384: the processor of the test computer, for a picture | 1.5 to 2 ms. A phone takes two to three times as long |
| Closed and opened again | 0.3 % of the pixels differ, on the virtual phone 0.7 to 1.9 % |
| A kosmos file cut off at each place, 400 damaged files, a full disk | No crash. At most the last stroke is lost |

### Ten minutes of play

A made-up person walks, looks around, zooms in with two fingers, carves and adds, holds the plus key, zooms out to space, goes home, and all of that again and again. Each picture costs what it would cost on your phone, by the times that your phone reported in run 3. That is a calculation and not a measurement.

| | The chip stays cool | It gets hot and loses a third of its speed |
| --- | --- | --- |
| Pictures in time, all ten minutes | 99.4 % | 98.4 % |
| Pictures in time, the worst minute | 99.0 % | 96.5 %, in another run 95.0 % |
| Time for a picture, the middle one | 6.2 to 6.6 ms of 8.33 | 6.3 to 7.2 ms |
| One of a hundred takes longer than | 8.1 to 8.3 ms | 8.1 to 9.3 ms |
| The processor of the test computer, for a picture | 0.1 to 0.3 ms | 0.1 to 0.3 ms |
| How often the stone moved into a new tree | 36 times | 26 times |
| The file at the end | 668 pieces of strokes, 1,952 bytes | 655 pieces, 1,949 bytes |

These ten minutes had small pictures, because they take hours in the size of your phone. One minute in the full size gave the same: 99.8 % in time, 6.2 ms for the middle one, 42 MB of memory. The picture was 306 pixels wide on average. In 0.1.8 it was 384: the bounced light and the endless zoom take the rest.

A chip that is **twice as slow** as yours held 120, too, with a picture of half the width.

## What did not work

- **The old tree from the planet down to a grain.** The picture was black below 10^-180 m, and then again below 10^-210. Three different reasons: a table that was too short, a tree that was too deep, and "up".
- **The heights of all waves as one number.** In a deep hole the eye is under many large waves, and the small ones got lost in rounding. There was "no stone below the eye". Now the waves that matter are added up from the smallest.
- **Hard shadows.** When the sun skims the ground, single black pixels stood everywhere.
- **Bounced light for free.** At first the detail control did not know what it costs. On a pretend hot phone only 60 of 100 pictures would have been in time.
- **A stroke that was only half there.** Large cells of the tree said "these strokes are too small to be seen here", and smaller cells believed it. So a groove was missing in some pictures. No test had seen it, because the picture was compared with the same wrong tree. Now a test asks the rule itself, without a tree.
- **Light from stone that nobody had made yet.** Rays for bounced light that met missing stone took it for bright stone. So a quarter of the light was false, and it jumped when a new tree took over.
- **One coarse cell put half of the picture into the shade.** 40 of 100 pixels were wrongly dark at one place in the zoom. Now it is 0.15.
- **The spare time that ate itself.** After a late picture, the detail control saves some time. On a slow chip that left too little for new land, so rays had to look again and again, and all pictures were late. Now no picture gets more work than fits before the screen wants it.
- **Too little time for new stone in a fast zoom.** It could have a fifth of each picture at most, while a third of the time was not used at all. So 24 of 100 pixels waited for finer stone, now 6. Only a test with pictures as large as yours showed it: the small ones had looked fine.
- **Each stroke measured anew in each picture.** With numbers of 4,224 bits, 16,000 pieces took 11 to 14 ms of the processor. Ten minutes of play make only 670, so the long test had never shown it, but after two hours of carving 120 would have been over. Now each piece remembers where it was a moment ago, and only the last bit of the way is added. A test compares that with the exact way.
- **Numbers beside the memory.** One table had 18 places for 19 numbers. And since 0.1.8, some new pixels in the top row looked for their neighbour above the picture. Both are repaired, and two tests now watch each read and each write.
- **What one kosmos left behind for the next.** The app stays the same program when you go back to the list. So walk mode showed the strokes of the last kosmos, and a half-made tree could be used for the next one. No test had opened two worlds in one go. Now one does.
- **One stiff limit for the smallest picture.** 384 pixels wide was too much for a chip that has lost a third of its speed. Now it may go down to 320, and in an emergency to 256.

## What is still not perfect

- **In a fast zoom into the stone,** the ground close to you can be grainy for a moment, above all where the edge of a cut comes by. In the worst picture of the tests a person would notice 2.7 % of the pixels. Such a zoom also makes the picture a little smaller.
- **When you zoom out very fast** (500 times farther in a second), the lower edge of the picture is flat and too bright for a moment.
- **Right after a kosmos is opened,** the edges of strokes can be ragged, and single bright spots can stand in the shade, until every pixel has been looked at again. That is 40 to 200 pictures: a third of a second to two seconds on your phone, but 15 seconds on the virtual one.
- **When new land comes in fast,** it is coarse for a moment, as in 0.1.8.
- **Deep places often lie in the shade** of a larger bump. The picture gets brighter there, but it has less contrast.
- **On a hot chip** the picture gets smaller, down to 256 pixels wide. That looks soft.
- **16,384 pieces of strokes** fit into a kosmos at once. Then the app says that it is full. A stroke has about 5 pieces.
- **Next to the sun** its light has soft rings.

## What only your phone can say

- Does 120 hold after ten minutes? The line at the top shows the pictures that truly reached the screen.
- Does it get warm, and is the picture softer then?
- How long is the very first start, and how long the second?
- Is the zoom too slow, too fast, or right? Does the stone stay under your fingers?
- Is the shade too dark or too bright?

The code: `src/kosmos.goose` (moving, zoom, hand), `src/play.goose` (the loop), `native/deep.cpp` and `deep_seen.inc` (long numbers), `native/kosmos.cpp` (the file), `shaders/chain.comp`, `cut.comp`, `bounce.comp`, `glow.comp`.
