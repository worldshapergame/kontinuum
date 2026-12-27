# Playing in a kosmos

New in version 0.2.0, for Stage 1. One bare planet with a sun, and you.

**Start it:** open the app and tap **New kosmos**. A kosmos that you made before stands above that button, with its size. Hold it to delete it. "Walk around" and "The check" of Stage 0 are below.

## The controls

The stick, the drag and the arrows are those of [walk mode](12-WALK-MODE.md).

| Touch | What it does |
| --- | --- |
| Stick, lower left | Moves you over the ground. It goes up hills and down into holes, and never into the stone |
| One finger on the world, tool "Look" | Looks around |
| Two fingers | Zoom, toward the place between them. They also turn the view |
| **+** and **−**, held | The same zoom, toward the middle of the screen: 3 doublings a second |
| ▲ and ▼ | Up and down |
| **Carve** | One finger pulls a ball over the stone and takes it away. A tap makes one hole |
| **Add** | The same, but it leaves stone |
| **To my body** | Flies back to where your body stands. It only shows when you are away from it |
| **Back** | Closes the kosmos. Everything is kept by itself |
| **Report** | Copies the numbers |

## What you see

- **Above, in the middle:** how far you are from the stone, and something of that size: "a grain of sand", "the Earth", "our galaxy".
- **Above, on the right:** pictures in the last second, and the size of the file.
- **Above the stick:** how fast you go.
- **Small rings:** where the planet, the sun and your body are when they are too small to see.

## Steps grow with the zoom

Your body stays 1.7 m high and stays where it is. Only your view and your hand change size.

- The farther you are from the stone, the larger your steps. At body height the stick has exactly the speeds of walk mode.
- The brush is always as large on the screen: 7 of 100 of its height. So with the same finger you carve a grain or a mountain.
- While you hold the stick, you stay as far from the ground as you were.

## How far does it go?

| | How far | Holding + or − from your body |
| --- | --- | --- |
| In | 10^-1177 metres. The smallest length that physics can name is 10^-35 | 22 minutes |
| Out | 10^27 metres, all that we can see of our universe | 30 seconds |

**So the zoom in does have an end.** It is one number in the source, `LIMBS` in `native/deep.cpp`. Every 64 more digits cost a little time in each picture. At the end the screen says so, and nothing breaks.

There is only this one planet and this one sun until Stage 9. So from a galaxy away you see black space, and rings that show where they are.

## What your hand does

- A stroke follows the stone that was there before it, not itself. So the ball does not dig deeper and deeper while your finger rests.
- If the stone under your finger is still coarse, the stroke waits up to 0.6 seconds for the true one. The finger is not forgotten.
- What you carved gets the same endless roughness as the ground, only finer waves than a quarter of the ball.
- A stroke much smaller than a pixel is not drawn. It is still there when you come closer.

There is no undo yet. That is Stage 2.
