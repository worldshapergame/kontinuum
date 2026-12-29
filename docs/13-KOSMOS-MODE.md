# Your kosmos

New in version 0.2.0. This is Stage 1: one bare planet of stone with a sun, and no end inwards or outwards. **Versions 0.2.1 and 0.2.2 repair the stone that smeared over the sky** when you turned fast: [what was wrong](14-STONE-AND-SKY.md). **Version 0.2.3 repairs the smear in the zoom and the black pixels while you carve:** [what was wrong](15-ZOOM-AND-BRUSH.md). **Version 0.2.4 repairs the zoom between ridges,** and the check on your phone now looks while you zoom: [what was wrong](16-SKY-WHILE-ZOOMING.md). **Version 0.2.5 repairs the start,** which got stuck on your phone: [what I found](17-THE-START.md). **Version 0.2.6 repairs the far zoom,** where the graphics chip stopped: [what I found](18-FAR-ZOOM.md). **Version 0.2.7 repairs the black blotches and the lag** when you keep zooming into a corner: [what I found](19-THE-CORNER.md).

**If the graphics chip stops,** the app opens it again by itself, reads your file, and goes on where you were. That takes some seconds. If it stops again at once, the app goes a little farther out first.

**Start it:** open the app and tap **Open your kosmos**. If the start gets stuck, the app says so after some seconds and starts itself again, in a [careful way](17-THE-START.md). The first time, it makes a new one. After that, it opens the last one, at the place where you left it. The check and walk mode are still there. Since 0.2.2 [walk mode](12-WALK-MODE.md) shows the same kind of stone.

## The controls

| Touch | What it does |
| --- | --- |
| Two fingers apart or together | Zoom in or out. The stone under your fingers stays under your fingers |
| **+** and **−**, held | The same with one finger. After two and a half seconds it is 64 times nearer or farther with each second |
| One finger, **Look** chosen | Looks around. From space it turns the planet |
| One finger, **Carve** chosen | Takes stone away |
| One finger, **Add** chosen | Puts stone there |
| **Undo** | Takes back the last stroke, and the one before, as far as you like. Also strokes from yesterday |
| Stick, lower left | Walks. The speeds are those of [walk mode](12-WALK-MODE.md), but for your size: when the view is 1 mm wide, you creep like a mite |
| Two fingers while Carve or Add is chosen | Still zoom |
| **Menu** | Copy report, new kosmos, open another one. Since 0.2.2 the report also says how much [stone stood in the sky](14-STONE-AND-SKY.md) on your phone, in your kosmos and in walk mode |

- **The brush is always as wide as a finger on the screen.** So it carves a grain when you are near, and a valley when you are far away. It is the same finger for both.
- **At the top** you see how wide the view is, how large your file is, how many strokes it holds, and the pictures a second.
- **There is no save button.** Each stroke is stored as soon as your finger is up. If you leave the app while you still draw, that stroke is stored, too. If the storage of your phone is full, the top line says **NOT STORED**, and the app tries again every five seconds.

## The planet

- It is 1,900 km wide, as in walk mode. The sun is as far away as our real sun, and as large.
- The ground is a sum of waves. The longest is 64 km long, the next half of that, and so on, **without a last one**. So there are always smaller hills on the hills.
- Each new kosmos has another start number, and so another ground.
- It is one kind of stone in five shades. Stone that you cut or added is a little darker. Colours and materials are Stage 2.

## How far it goes

| | Where it ends | Compared with |
| --- | --- | --- |
| Inwards | A view that is 10^-1200 m wide | An atom is 10^-10 m wide |
| Outwards | 10^87 m | All that people can see of the universe is about 10^27 m wide |

At the highest speed of the + key you need about 11 minutes to the end inwards. It is one number in the source (`BELOW` in `native/place.cpp`), and a mod can make it larger. So this is not a true "endless", but no hand reaches it by accident.

## How it works

**One tree for everything.** There is one tree from the whole planet down to the pixel under your finger, and it only holds what someone can notice now. Zooming in adds smaller cells below, and zooming out forgets them. Nothing is swapped, so there is nothing to load.

**Long numbers on the processor, small ones on the graphics chip.** A place is a number with 4,600 binary digits. No graphics chip can work with that. So the processor works out one place near your eye exactly: how high every wave is there, how it leans, and how far each brush stroke is away. The chip only adds the small difference from there to each cell. (`native/place.cpp`, `shaders/kosmos/rule.glsl`)

**The brush is part of the rule.** A stroke is not stored as cells. It is a round way through the stone, and the rule asks: is this cell inside it? When you carve, only the cells at the moving edge of the brush are worked out again. Since 0.2.3 the newest stroke is asked first. Where it covers a place, the older ones below it do not matter, so a place with a hundred strokes is nearly as quick as bare ground.

**A cell is only a box around its stone.** When a ray touches one, it asks the rule if stone is really there. If not, it goes on behind it. So the skyline is sharp, also while the cells are coarse.

**New places are never copied.** When you turn, every fourth new pixel in both directions gets a ray at once. The pixels between them ask the rule. Where stone and sky meet, each pixel gets its own ray, still in the same picture. ([14](14-STONE-AND-SKY.md), `shaders/settle.comp`, `shaders/fill.comp`, `shaders/ray.comp`)

**A ray ends at the true ground, not at a cell.** It goes to the front of a cell as large as a pixel, and from there the rule itself says where the stone is. New pixels that open between two old ones while you walk or zoom ask the rule, too, without a ray. This is what keeps the ground clean while you move. Walk mode has it since [0.1.8](11-PHONE-MEASUREMENTS.md#version-018-blotches-while-walking). Here it also works for grooves of the brush and at every size. (`shaders/kosmos/ground.glsl`)

**In a hard corner the picture is made new all the time.** Where many strokes meet, there is no time to ask for each new pixel while you zoom. So places of 16 x 16 pixels get fresh rays in turn, and the picture gets smaller. When you stop, it gets sharp again. ([19](19-THE-CORNER.md))

**The hand draws on the stone as it was.** While you carve, the finger follows the ground from before the stroke. Else it would dig deeper and deeper.

**Light bounces.** Each picture sends about 1,600 rays from the ground to anywhere. Where one lands, it asks: does the sun shine here, and what light is remembered here? So light goes into a hole over several pictures. It is remembered in the world and not in the picture. ([02](02-LIGHT.md))

**The eye gets used to the dark.** Deep in a hole the picture gets brighter, slowly, up to 60 times.

## The file

[05](05-KOSMOS-FILE.md) has the format and all measured sizes. In short: a new kosmos has about 50 bytes, and a stroke adds 20 to 26.

Your files are in the app's own folder. **If you delete the app, Android deletes them, too.** A way to send them out of the phone is not built yet.

## Good to know

- **Far out it is dark.** There is only one planet and one sun. From 1,000 times the distance to the sun on, both are one dot. A thin blue ring marks where it is, so that you find back. Stars and galaxies are Stage 9.
- **The very first start of a new version** takes longer: your phone translates the programs for its graphics chip and keeps the result. The app says so when it takes more than a second.
- **The first moment after opening** may show the ground a little coarse, for less than half a second.
- **After an undo** the stone comes back from the end of the stroke to its beginning, within some pictures.
- **You cannot carve the sun.**
- **A brush as large as the planet** is the largest one: 730 km.
- **More than 65,536 pieces of strokes** do not fit on the graphics chip. That is about 8,000 strokes. The file keeps all of them, but the picture leaves out the oldest. Stage 2 has to lift that.

The code: `src/play.goose` (the loop), `src/kosmos.goose` (eye and picture), `src/hand.goose` (the brush), `src/kept.goose` (the file), `src/far.goose` and `native/place.cpp` (long numbers and the rule), `shaders/kosmos/`, `android/java/KosmosActivity.java`.
