# The endless stone

Stage 1, version 0.2.0, branch `stage1/w6`. One bare planet with a sun. Open the app, and you stand on it. There is no menu before it and nothing to load.

**No number on this page is from your phone.** They come from a computer without a graphics chip. "Calculated" means: I counted the work of each picture and multiplied it with what your phone needed for the same work in Stage 0.

## Your part

1. **Zoom in** with two fingers until you are tired of it. Put the fingers down again and again.
2. **Zoom out** to space and beyond, until the planet is a dot.
3. Tap **1:1**. You fly back to your own size.
4. Tap **Carve** or **Add** and draw with one finger. Do it in your own size, then as small as a grain, then from space.
5. **Close the game, open it again.** You are where you were, and so is what you made. The line at the top shows the size of the file.
6. **Play for ten minutes.** Then Menu, **Copy report**, and paste it here.

The report says, for each minute, how many pictures the screen truly showed, how many came in time, how sharp they were and how warm the phone was. If you leave the app before you copied it, it stays: the next report has it at its end.

**Good when:** 120 holds in minute ten as in minute one, you find no end, nothing ever loads, and the file has a few KB.

## The hands

| Touch | What it does |
| --- | --- |
| **Two fingers open or close** | Zoom in or out. The stone under your fingers stays under them |
| **Two fingers move** | You go around the place that they hold |
| One finger, anywhere | Looks around |
| Stick, ▲ and ▼ | As in [walk mode](12-WALK-MODE.md), with the same speeds. But they count in your size: as small as an ant, you are as slow as an ant |
| **Carve**, then one finger | Takes stone away. The three dots choose how wide the brush is, as a part of the screen |
| **Add**, then one finger | Adds stone |
| **1:1** | Back to your own size, to the place where you stood |
| **Menu** | How it works, New kosmos, My kosmos files, Copy report, Walk mode, The check |

- **The brush counts in what you see.** Zoom in, and the same finger carves a grain of dust. Zoom out, and it carves a valley.
- **Zooming has a highest speed:** 100 times nearer in a second, 35 times farther away. Faster than that, no picture could show the new stone in time. What your fingers did beyond that follows right after.
- **On the sky** two fingers hold the nearest stone. Out in space the view turns to the planet by itself, so you never lose it.
- When you zoom at something very far away, like a mountain at the horizon, you fly towards it, and not into the ground before your feet.

## How far it goes

| | In numbers | |
| --- | --- | --- |
| In | about 10^-300 metres | An atom is 10^-10. At full speed it takes more than two minutes to get there |
| Out | about 10^48 metres | The part of the universe that we can see is about 10^27 wide |

There the numbers of the processor end. It is one constant in the source (`FINEST` in `src/kosmos.goose`, `CUBES` in `native/world.cpp`). The stone has no last level: every size has relief of its own, and the deeper you go, the steeper the slopes may be.

**How it can go on without end:** the chip has only numbers with 32 digits. So it sees the tree through a chain of up to 64 cubes around your eye, each 65,536 times as large as the one before. The processor (`native/world.cpp`, C++) knows each place with as many digits as it needs. So nothing shakes, however small or far.

**Nothing loads:** the stone itself stays in memory when you zoom, only the chain of cubes moves. What nobody has looked at for a while is forgotten, a few thousand pieces in each picture. The rule makes it again when you come back.

When the app opens, it makes the whole way from the planet down to your eye at once, before the first picture. So a kosmos that you closed as small as an atom opens as fast as any other.

## The light

- **The sun** gives real shadows, as before.
- **Light bounces**, new: stone in the shadow gets the light that the sunny stone around it throws back, and passes it on. One small ray for some of the blocks of 8 x 8 pixels in each picture, remembered on the stone.
- There is no air. So the sky is black, and shadows are dark where no sunny stone is near.
- There are no other stars yet. That is Stage 9.

## The file

It keeps what your hands did, never the stone.

| | Bytes |
| --- | --- |
| A new kosmos with one stroke | 107 |
| Each stroke with 40 points, on average of 108 | 42 |
| All 108 strokes | 4,581 |
| Four short strokes, as in the test | 212 |

- That is **more than the 19 bytes for a stroke** that the first plan calculated. Those artificial strokes had fewer points and no size of their own. 1,500 such strokes would be about 60 KB, and that is more than a kosmos can hold now (see the end of this page).
- **After each stroke the file is written anew,** completely, beside the old one, and then takes its place. A crash can never leave half a file, and at most the stroke that you are drawing is lost. Because the file is so small, no separate journal is needed yet.
- If a file is damaged, the app says so, does not touch it and begins a new one beside it.

## What was measured

**Tests:** `python3 tests/run.py kosmos` and `python3 tests/run.py minutes 10`. They draw small pictures, 96 x 210, and give each picture only the work that your phone has time for. "In time" means: calculated below 8.33 ms.

| What the fingers do | In time | Middle | Slowest of 100 |
| --- | --- | --- | --- |
| Zoom in from your own size to 2^-60 m, at 35 times a second | 100 % | 7.5 ms | 7.9 ms |
| Zoom out to 2^60 m, a planet like a dot | 100 % | 4.0 ms | 7.7 ms |
| First stroke in a new kosmos: 1 picture of 90 was late, by 0.2 ms | 98.9 % | 6.2 ms | 8.3 ms |
| Three more strokes | 100 % | 5.8 to 6.0 ms | 7.2 to 7.4 ms |
| **Ten minutes of play, each minute by itself** | **99.7 to 99.9 %** | 6.9 to 7.3 ms | 7.8 to 7.9 ms |

The ten minutes are mixed: looking, walking, zooming in, carving and adding, zooming out, 1:1, again each minute. Each minute had between 99.69 and 99.90 %, the tenth 99.82 %. Afterwards the kosmos had 1,683 pieces of strokes, and its file 3,850 bytes.

**Is the picture right?** I compare it with one where every pixel gets its own ray from the beginning. Share of the pixels where a person would see a difference:

| When | Wrong |
| --- | --- |
| Half a second after a stroke | 0.06 to 0.6 % |
| 1.25 s after a zoom of 16 times, down to 2^-25 m | 0.1 to 1.1 % |
| 3 s after it | 0.1 to 0.5 % |
| The same in space, up to 2^38 m | 0.0 % |
| Far below any atom, 2^-60 to 2^-900 m, after 3 s | 0.1 to 1.6 % |
| Opening a kosmos at 2^-470 m, 3.5 s after it opened | 1.2 % |

**As large as on your phone, 384 x 840:** one zoom in, 16,000 times nearer. 100 % in time, middle 6.4 ms, slowest of 100 7.4 ms. Half a second after it 0.63 % would look wrong, after 1.5 s 0.03 %, after 3 s 0.01 %. 

**One minute of play as large as on your phone:** 99.9 % in time, middle 6.4 ms, slowest of 100 7.7 ms. Two seconds after it the picture was exactly right, 0.00 % wrong. The ten minutes I did with the small pictures: with large ones, this computer needs about 13 minutes for each minute.

**Memory:** what nobody sees any more is forgotten, so it does not grow.

| | Most at any time | At the end | Room |
| --- | --- | --- | --- |
| One minute, as large as on your phone | 101 MB | 72 MB | 128 MB |
| Ten minutes, small pictures | 11 MB | 8 MB | 16 MB |

**The processor** has little to do: at most 0.5 ms for each picture, in 99 of 100 pictures, with up to 1,700 pieces of strokes in the kosmos. Strokes that are far away cost it nothing. A picture is counted as late, too, when it takes more than 3 ms.

**Stage 0 is still right:** 8 of 8 tests, on three different graphics chips made of software. Walking and turning have as few blotches as in 0.1.8, or fewer: 2.0 % small blotches in the sprint (2.8 % before), 3.3 % in the fast turn (5.6 %), 2.7 % looking around (4.9 %).

### Mistakes that these tests found

- **Black dots in the far stone,** for seconds. Where finer stone had come, some pixels still showed the sky that was there before. Now sky with stone beside it is looked at first.
- **Stutters of 200 to 300 ms** when you run into a wall that you have carved. Inside of the stone, the processor looked for a unit that is fine enough, 400 times. The first ten minutes did not count this as late, because only the graphics chip was counted. Now both are.
- **1:1 took you home too high,** up to 9 m above the ground. Now your eyes are as high as you are.
- **Walk mode stayed black** when you opened it from the kosmos, and so did the kosmos when you came back. Android starts the new screen before it ends the old one, and the end of the old one stopped the new one. Now a screen can only stop itself.
- **A damaged file:** what you made after it was lost the next time you opened it. Now it stays.

**The app itself, on an Android 16 in a computer** (`python3 tests/phone.py kosmos`): opened, zoomed in with two fingers, carved, added, closed, opened again, zoomed out to 56 km, and home with 1:1. The view and both strokes were there again, the file had 133 bytes. It makes only 10 to 20 pictures a second there, because its graphics chip is made of software. So that says nothing about 120.

## What is not good yet

- **Your phone decides.** The times above are calculated. The heat is not calculated at all.
- After a stroke, the new surface is a little coarse for up to half a second.
- When you run so fast that every picture shows new land, it is coarse until you slow down. Being in time goes first.
- **A kosmos is full after 16,384 pieces of strokes.** A long stroke with 40 points has about 21, a tap has 1. So that is about 760 long strokes, or 32 KB. Then the app says so and takes no more. You decided that a kosmos keeps growing, so Stage 2 has to lift this: strokes that made one shape get folded together.
- Bounced light needs about a second to settle where a place comes into view for the first time.
- Undo, copying, materials and lamps are Stage 2.
