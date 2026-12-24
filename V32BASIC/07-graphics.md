**English** | [Español](07-graphics.es.md) | [Français](07-graphics.fr.md)

# 7. Graphics

The console draws pictures in one way: it copies rectangles out of textures onto the screen, scaled, turned and tinted on the way. V32BASIC gives that a BASIC shape. A **texture** is a PNG in the cartridge, a **sprite** is a rectangle of a texture with a point to hold it by, and `SPRITE` draws one anywhere. The QBasic shapes (`LINE`, `CIRCLE`, `PSET`) and text in the console's font (`DRAWTEXT`) complete the set.

The example is [examples/ch07-graphics/graphics.bas](examples/ch07-graphics/graphics.bas): every way of drawing on one screen.

![A box, a translucent filled box, a line, a circle and a row of dots on the left; apples plain, big and wide; a face plain, mirrored and turning two ways; six tinted body pieces; a big fading face; the words DRAWTEXT, BIG and ANY COLOUR](images/ch07-graphics.png)

## Contents

- [The screen](#the-screen)
- [Textures](#textures)
- [Sprites](#sprites)
  - [The hotspot](#the-hotspot)
  - [Cutting a sheet with a loop](#cutting-a-sheet-with-a-loop)
- [Drawing a sprite](#drawing-a-sprite)
  - [Scale and mirror](#scale-and-mirror)
  - [Rotation](#rotation)
  - [Tint and transparency](#tint-and-transparency)
- [Colours](#colours)
- [Shapes](#shapes)
- [Text](#text)
- [Clearing and the background](#clearing-and-the-background)
- [White pictures, coloured by the tint](#white-pictures-coloured-by-the-tint)
- [What drawing costs](#what-drawing-costs)

## The screen

640 x 360 pixels, (0, 0) at the top left, x to the right, y **down**. Everything drawn in a frame is drawn in the order of the statements, later on top of earlier, and the text screen goes on top of all at `VSYNC`.

`SCREEN n` picks QBasic's coordinate systems for programs written for them (`SCREEN 13` is 320 x 200, scaled 1.8 times and centred). Games leave it at the default, `SCREEN 0`, where a coordinate is a pixel.

## Textures

```basic
CONST SHEET = TEXTURE("assets/snake.png")   ' 128 x 64: white shapes, and a red apple
```

`TEXTURE("file.png")` puts the image into the cartridge and is its number: 0 for the first file named, 1 for the next. A cartridge can carry 256 textures of up to 1024 x 1024 pixels. The number is fixed when the program is translated, so it is a `CONST`, and the file goes into the build ([chapter 4](04-the-build-pipeline.md#files-the-program-names)).

Put many small pictures in one texture, a **sheet**, rather than one picture per texture. It is fewer files, and the GPU draws faster when it does not change textures.

## Sprites

```basic
SPRITEDEF SPHEAD, SHEET, (0, 0)-(19, 19), (10, 10)     ' the hotspot in the middle: it turns about it
SPRITEDEF SPAPPLE, SHEET, (72, 0)-(91, 19), (10, 10)
SPRITEDEF SPCORNER, SHEET, (0, 0)-(19, 19)             ' the same picture, hotspot (0, 0): its top left
```

`SPRITEDEF n, texture, (x1, y1)-(x2, y2)[, (hx, hy)]` makes sprite `n` (0 to 4095) from the texture's pixels x1 to x2 and y1 to y2, **both ends included**: `(0, 0)-(19, 19)` is 20 x 20. The numbers are yours to choose; give them names with `CONST`. A sprite can be defined again, which changes it from then on.

### The hotspot

The hotspot is the point of the sprite that `SPRITE` puts at the position you give, counted from the rectangle's top left corner. It is also the point the sprite turns about and scales from. Choose it by how the sprite is used:

| Use | Hotspot |
|---|---|
| a ball, a ship, anything that turns or is placed by its middle | the middle: `(10, 10)` for a 20 x 20 sprite |
| a tile of a map, a digit, anything placed on a grid | the top left: leave it out |
| a character standing on the ground | the middle of its feet: `(w \ 2, h - 1)` |

A map of such tiles drawn in Tiled is read with [`TILEMAP`](13-data-includes-and-saves.md#tile-maps-from-tiled).

### Cutting a sheet with a loop

A row of pictures of the same size is a loop:

```basic
CONST SPDIGIT = 10
FOR n = 0 TO 9
    SPRITEDEF SPDIGIT + n, SHEET, (n * 32, 80)-(n * 32 + 31, 127)   ' ten 32 x 48 digits
NEXT
...
SPRITE SPDIGIT + score, (x, y)          ' the digit for the score
```

That is how Pong draws its scores ([chapter 10](10-tutorial-pong.md)). For bigger sheets, a script can write the `SPRITEDEF` lines for you: the scroller's `make_assets.py` draws its sheet and writes `layout.bi` with a `CONST` and a `SPRITEDEF` for each picture ([chapter 12](12-tutorial-scroller.md#the-assets)).

## Drawing a sprite

`SPRITE n, (x, y)[, scalex][, scaley][, angle][, tint]`. The last four can be left out, or left empty between commas:

```basic
SPRITE SPAPPLE, (220, 50)                       ' as it is
SPRITE SPAPPLE, (300, 50), 3                    ' three times as big, both ways
SPRITE SPHEAD, (220, 150), 2, , angle!          ' twice as big, turned
SPRITE SPBODY, (380, 150), , , , RGB(40, 255, 120)   ' as it is, tinted
```

### Scale and mirror

One scale scales both ways; two scale across and down separately (`3, 1` is three times as wide). A **negative scale mirrors**: `-2, 2` is twice as big, flipped left to right. A ship that faces right is the same sprite as one that faces left.

### Rotation

The angle is in radians, like `SIN` and `COS`: a quarter turn is 1.5707963, positive turns clockwise on the screen (y points down). The sprite turns about its hotspot, which the example shows with the same picture defined twice:

```basic
angle! = FRAMES * .03                            ' a full turn every 3.5 seconds
SPRITE SPHEAD, (220, 150), 2, , angle!           ' turned about its middle
SPRITE SPCORNER, (300, 130), 2, , angle!         ' turned about its top left corner
```

Snake turns its head by the direction it is going, `heading * HALFPI!`, so one picture of a head facing right serves all four directions.

### Tint and transparency

The tint multiplies every pixel's colour: red, green, blue and alpha. White times a colour is that colour, so a white picture can be drawn in any colour, and an alpha below 255 makes it translucent:

```basic
FOR i = 0 TO 5                                   ' one white picture, six colours
    SPRITE SPBODY, (380 + i * 30, 150), 1.4, , , RGB(40 * i, 255 - 30 * i, 120 + 20 * i)
NEXT
SPRITE SPHEAD, (460, 230), 4, , , RGBA(255, 255, 255, 90 + 80 * SIN(angle!))   ' fading in and out
```

A tint never makes a picture brighter than it is: on the red apple, a white tint is the apple and any other tint darkens it.

## Colours

| Function | Gives |
|---|---|
| `RGB(r, g, b)` | an opaque colour; each part 0 to 255 |
| `RGBA(r, g, b, a)` | a colour with alpha: 0 is invisible, 255 opaque |
| 0 to 15 | QBasic's 16 colours (`15` is white, `4` red) |
| 16 to 255 | a fixed 3-3-2 colour cube (not VGA's palette) |

Every statement that takes a colour takes any of these. A colour is a LONG value; keep colours you use often in variables (`colWall = RGB(70, 90, 150)`), so that the game's look is in one place.

## Shapes

QBasic's graphics statements draw with the GPU:

```basic
LINE (20, 20)-(140, 80), sky, B                       ' a box
LINE (30, 30)-(130, 70), RGBA(255, 80, 80, 128), BF   ' a filled box, half transparent
LINE (20, 100)-(140, 140), gold                       ' a line
CIRCLE (80, 200), 40, sky
PSET (20, 280), RGB(0, 255, 160)                      ' one pixel
```

A filled box (`BF`) is one rectangle for the GPU and is as cheap as a sprite: the games use it for walls, bars, the board and the dimming over a paused game. A line, a circle and `PSET` are drawn a point at a time, which is fine for a few and slow for many ([below](#what-drawing-costs)). `CIRCLE` also draws arcs, and QBasic's `POINT`, `PAINT`, `GET`, `PUT` and `PALETTE` are there too (needs V32BASIC `20261221-dev` or later); a program that uses them keeps a copy of the screen in RAM, which costs CPU time.

## Text

There are two ways to put text on the screen.

**`DRAWTEXT (x, y), t$[, scale][, tint]`** draws in the console's own font, 10 x 20 pixels a character, at a pixel position, as part of the picture:

```basic
DRAWTEXT (200, 280), "DRAWTEXT", 1
DRAWTEXT (300, 270), "BIG", 2, gold
DRAWTEXT (380, 300), "ANY COLOUR", 1, sky
```

The scale enlarges it (2 is 20 x 40 a character), and the tint colours it (white by default). Games draw all their words this way. To centre text, use its width, 10 pixels a character times the scale:

```basic
SUB TextCentered (y, t$, scale, c)
    DRAWTEXT ((640 - LEN(t$) * 10 * scale) \ 2, y), t$, scale, c
END SUB
```

**`PRINT` and `LOCATE`** write on the text screen of 80 x 24 characters, 8 x 15 pixels each, which is drawn over everything at `VSYNC`. It is a separate layer that keeps its contents from frame to frame until `CLS` clears it: good for a debugging line, less good for a game's words, which belong to the picture.

```basic
LOCATE 24, 2: PRINT "frame"; FRAMES;
```

## Clearing and the background

`CLS` clears the screen to the background colour, and the text screen with it. `COLOR , bg` sets the background:

```basic
COLOR , RGB(24, 28, 40)             ' the background colour that CLS paints
DO
    CLS
    ...
    VSYNC
LOOP
```

A frame loop calls `CLS` first, every frame. It costs one rectangle.

## White pictures, coloured by the tint

Every sheet in this series is drawn in white, apart from the few things that have their own colours (the apple, the explosion). The colour comes from the tint when the sprite is drawn: the two Pong paddles are one picture in blue and orange, the snake's body is one picture shaded from tail to head, and a ship flashes red when it is hit by drawing it with a red tint. One white picture is a whole family of coloured ones.

## What drawing costs

Measured on this console (CPU cycles of the 250,000 in a frame, [chapter 6](06-game-loop-and-timing.md#the-budget)):

| Statement | CPU cycles | GPU work |
|---|---|---|
| `SPRITE` | 150 | its pixels |
| `LINE ... , BF` | 210 | its pixels |
| `DRAWTEXT` of 10 characters | 570 | a small rectangle per character |
| `CIRCLE` of radius 20 | 2,300 | a point per pixel of the outline |
| `CLS` | small | the whole screen |

The GPU has a budget of pixels per frame too: drawing the whole screen several times over (big translucent rectangles, a full-screen backdrop, a scaled-up sprite) is where it goes. `v32sim --frame-stats` reports both budgets. This example uses 29% of the CPU, nearly all of it on the circle and the line of `PSET`s, and the games, which draw only sprites, boxes and text, use far less.

---

← [6. Game loop and timing](06-game-loop-and-timing.md) · [Index](README.md) · [8. Input](08-input.md) →
