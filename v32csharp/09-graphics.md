**English** | [Español](09-graphics.es.md) | [Français](09-graphics.fr.md)

# 9. Graphics

The console draws pictures in one way: it copies rectangles out of textures onto the screen, scaled, turned and tinted on the way. There is no `SpriteBatch` to begin and end, and no sprite object: you select a texture and a region, and draw. This chapter covers regions and hotspots, the ways of drawing one, colors and blending, text, and scrolling tile maps with a camera. The examples are in [examples/ch09-graphics/](examples/ch09-graphics/).

![An apple plain, big and wide; a face plain and mirrored; faces turned about their middle and their corner; six tinted body pieces and a see-through face; overlapping squares in added and subtracted colors; text in white and yellow on a translucent box](images/ch09-graphics.png)

## Contents

- [The screen](#the-screen)
- [Textures and regions](#textures-and-regions)
- [The hotspot](#the-hotspot)
- [Drawing a region](#drawing-a-region)
- [Colors and tint](#colors-and-tint)
- [Blending](#blending)
- [Rectangles and text](#rectangles-and-text)
- [State that stays](#state-that-stays)
- [Tile maps](#tile-maps)
- [A camera](#a-camera)
- [What the two ways cost](#what-the-two-ways-cost)

## The screen

640 x 360 pixels, (0, 0) at the top left, x to the right and y **down**. `Video.ScreenWidth` and `Video.ScreenHeight` are those numbers. `Video.ClearScreen(color)` paints the whole screen, usually first thing in the draw, and everything after it is drawn on top in order.

## Textures and regions

A **texture** is a PNG in the cartridge, named by a cartridge line:

```csharp
#texture Sheet "assets/snake.png"
```

`Sheet` is an `int`, the texture's number: 0 for the first `#texture`, 1 for the next. A texture can be up to 1024 x 1024 pixels. Put many small pictures in one texture, a sheet, rather than one picture per file.

A **region** is a numbered rectangle of a texture. Each texture has its own, up to 4096, and the numbers are yours to choose, so give them names:

```csharp
// region numbers of Sheet: the program chooses them
const int Head = 0, Body = 1, Tail = 2, Apple = 3, Corner = 4;

static void DefineRegions()
{
    Video.SelectTexture(Sheet);
    // four 20x20 pictures, 4 pixels apart, hotspot in the middle of each
    Video.DefineRegionMatrix(Head, 0, 0, 19, 19, 10, 10, 4, 1, 4);
    // the head again, with its hotspot in its top left corner
    Video.SelectRegion(Corner);
    Video.DefineRegionTopLeft(0, 0, 19, 19);
}
```

The corners are the first and last pixel, **both included**: `0, 0, 19, 19` is 20 x 20. All of this works on what is selected: `SelectTexture`, then `SelectRegion`, then define or draw.

| Call | Defines |
|---|---|
| `DefineRegion(minX, minY, maxX, maxY, hotspotX, hotspotY)` | the selected region, hotspot wherever you say |
| `DefineRegionTopLeft(minX, minY, maxX, maxY)` | hotspot at the top left corner |
| `DefineRegionCenter(minX, minY, maxX, maxY)` | hotspot in the middle |
| `DefineRegionMatrix(first, minX, minY, maxX, maxY, hotspotX, hotspotY, across, down, gap)` | a grid of equal regions, numbered row by row from `first` |

## The hotspot

The hotspot is the point of the region that lands on the position you draw at, and the point it turns and scales about. It is given **in the texture's coordinates**, like the corners, and not counted from the region's corner: the middle of the region from (24, 0) to (43, 19) is (34, 10). `DefineRegionMatrix` takes the first region's hotspot and moves it along with each rectangle.

| Use | Hotspot |
|---|---|
| a ball, a ship, anything that turns or is placed by its middle | the middle |
| a tile of a map, a digit, anything on a grid | the top left |
| a character standing on the ground | the middle of its feet |

## Drawing a region

`Video.DrawRegionAt(x, y)` draws the selected region as it is. The other calls add a scale, an angle, or both:

| Call | Uses |
|---|---|
| `DrawRegionAt(x, y)` | nothing else |
| `DrawRegionZoomedAt(x, y)` | the scale of `SetDrawingScale(scaleX, scaleY)` |
| `DrawRegionRotatedAt(x, y)` | the angle of `SetDrawingAngle(radians)` |
| `DrawRegionRotozoomedAt(x, y)` | both |

Setting a scale or an angle has no effect on a call that does not use it: after `SetDrawingScale(3, 3)`, `DrawRegionAt` still draws at size 1. [graphics.cs](examples/ch09-graphics/graphics.cs) wraps the zoomed case in a method:

```csharp
static void Zoomed(int region, int x, int y, float scaleX, float scaleY)
{
    Video.SelectRegion(region);
    Video.SetDrawingScale(scaleX, scaleY);
    Video.DrawRegionZoomedAt(x, y);
}
```

A **negative scale mirrors**: `-3, 3` is three times as big and flipped left to right, so a ship that faces left needs no picture of its own.

The angle is in radians and positive turns clockwise on the screen. A region turns about its hotspot, which the example shows with one picture defined twice:

```csharp
Video.SetDrawingAngle(angle);
Video.SelectRegion(Head);
Video.SetDrawingScale(3, 3);
Video.DrawRegionRotozoomedAt(80, 160);
Video.SelectRegion(Corner);
Video.DrawRegionRotozoomedAt(200, 160);
Video.FillRect(198, 158, 4, 4, Color.Yellow);       // the hotspot
Video.SelectRegion(Tail);
Video.DrawRegionRotatedAt(280, 160);
```

## Colors and tint

A color is an `int`. `Color.RGB(r, g, b)` makes an opaque one, `Color.RGBA(r, g, b, a)` one with alpha (0 invisible, 255 opaque), `Color.GrayLevel(n)` a gray, and `Color` has names for the common ones (`Color.White`, `Color.Yellow`, `Color.Orange`, ...). `Color` is not a struct with `R`, `G`, `B` properties as in XNA.

`Video.SetMultiplyColor(color)` multiplies every pixel drawn afterwards by that color. White leaves the picture as it is, a color tints a white picture to exactly that color, and an alpha below 255 makes it translucent:

```csharp
// the multiply color tints what is drawn after it
for (int i = 0; i < 6; i++)
{
    Video.SetMultiplyColor(Color.RGB(40 * i, 255 - 30 * i, 120 + 20 * i));
    Zoomed(Body, 350 + 34 * i, 160, 1.5f, 1.5f);
}
Video.SetMultiplyColor(Color.RGBA(255, 255, 255, 80));    // mostly see-through
Zoomed(Head, 580, 160, 3, 3);
Video.SetMultiplyColor(Color.White);
```

This is why the sheets of this series are mostly white: one picture serves as two paddles, or as a snake that changes shade from head to tail. A tint can only darken: on the red apple, any tint but white gives a darker apple.

## Blending

`Video.SetBlendingMode` chooses how a drawn pixel joins the one under it:

| Mode | Result | Use |
|---|---|---|
| `Blending.Alpha` | covers it, according to alpha (the start) | everything normal |
| `Blending.Add` | adds the two colors, brighter | fire, lasers, glows |
| `Blending.Subtract` | subtracts from what is there, darker | shadows, color effects |

```csharp
Video.SetBlendingMode(Blending.Add);
Video.FillRect(40, 240, 70, 70, Color.RGB(200, 0, 0));
Video.FillRect(75, 260, 70, 70, Color.RGB(0, 200, 0));
Video.FillRect(110, 240, 70, 70, Color.RGB(0, 0, 200));
Video.SetBlendingMode(Blending.Alpha);
```

## Rectangles and text

`Video.FillRect(x, y, width, height, color)` fills a rectangle. It needs no texture of yours. It serves for walls, bars, boards, and with a translucent color for dimming the screen behind a pause menu.

`Video.Print(x, y, text)` writes in the console's own font, 10 x 20 pixels a character, at a pixel position. It has one size; its color is the multiply color:

```csharp
Video.FillRect(400, 240, 200, 90, Color.RGBA(255, 80, 80, 128));
Video.Print(420, 250, "Video.Print");
Video.SetMultiplyColor(Color.Yellow);
Video.Print(420, 280, "in yellow");
Video.SetMultiplyColor(Color.White);
```

To center a line, subtract half its width: `(Video.ScreenWidth - 10 * text.Length) / 2`. `Console.Write` is the other way to show text, on an 80 x 24 screen drawn over the picture: good for tools and debugging. A game draws its words with `Video.Print`, as part of the picture.

## State that stays

The selected texture and region, the multiply color, the scale, the angle and the blending mode are settings of the GPU, and each keeps its value until something changes it, across frames too. Two habits avoid surprises:

- Put back what you changed (`SetMultiplyColor(Color.White)`, `SetBlendingMode(Blending.Alpha)`).
- `Video.FillRect` and `Video.Print` need no such care: they leave your selected texture, region and tint as they were.

## Tile maps

A level is a grid of tiles. Draw it in [Tiled](https://www.mapeditor.org) and name one of its layers:

```csharp
#texture Tiles "assets/room.png"
#tilemap Level "assets/level.tmx"
```

`Level[y, x]` is the tile in row `y`, column `x`, both from 0, the top row first. `Level_WIDTH` and `Level_HEIGHT` are the size in tiles and `Level_TILE_WIDTH` and `Level_TILE_HEIGHT` the size of a tile in pixels, all constants. Tiles count from 0 and an empty place is also 0, so leave the first tile of the tileset's picture empty. The map stays in the cartridge's ROM: it is read only, and it is not an `int[,]`, so it cannot be passed to a method or walked with `foreach`. `#tilemap Walls "assets/level.tmx" "walls"` reads the layer of that name.

**A `.vmap` in `#tilemap`.** `#tilemap` also takes a `.vmap`, with the map's width in tiles after the file and, optionally, its height (needs v32csharp and v32cc `20261229-dev` or later): `#tilemap Level "obj/level.vmap" 60 24`. The file holds nothing but the tile numbers, so the width cannot be left out; `Level_WIDTH` and `Level_HEIGHT` are defined, but not the two tile sizes. Give the height too: it is checked, while a wrong width that happens to divide the number of tiles goes unnoticed and skews the map. If you have the `.tmx`, naming it is simpler. A released `tiled2vircon` (up to v26.11.05) writes a broken `.vmap` when the map's Tile Layer Format is Base64: set it to CSV, or convert with MEDIAtoVIRCON.

In [tiles.cs](examples/ch09-graphics/tiles.cs) a tile's number is also its region's number:

```csharp
Video.SelectTexture(Tiles);
Video.DefineRegionMatrix(0, 0, 0, 31, 31, 0, 0, 4, 1, 0);     // tile n is region n
```

The program draws the map in two ways. The first is a loop over the cells that the screen shows:

```csharp
static void DrawWithLoop(int cameraX, int cameraY)
{
    int lastColumn = Math.Min((cameraX + Video.ScreenWidth - 1) / Level_TILE_WIDTH, Level_WIDTH - 1);
    int lastRow = Math.Min((cameraY + Video.ScreenHeight - 1) / Level_TILE_HEIGHT, Level_HEIGHT - 1);
    for (int y = cameraY / Level_TILE_HEIGHT; y <= lastRow; y++)
        for (int x = cameraX / Level_TILE_WIDTH; x <= lastColumn; x++)
        {
            int tile = Level[y, x];
            if (tile == 0) continue;
            Video.SelectRegion(tile);
            Video.DrawRegionAt(x * Level_TILE_WIDTH - cameraX, y * Level_TILE_HEIGHT - cameraY);
        }
}
```

The second is `Video.DrawTiles(map, columns, cameraX, cameraY, tileWidth, tileHeight)`, which does the whole job in one call. It takes an `int[]` with a region number for each cell, row after row, and a negative number for nothing. So the program copies the map once, at the start:

```csharp
// the map as DrawTiles wants it: a region number per cell, -1 for nothing
static readonly int[] Cells = new int[Level_WIDTH * Level_HEIGHT];

static void CopyLevel()
{
    for (int y = 0; y < Level_HEIGHT; y++)
        for (int x = 0; x < Level_WIDTH; x++)
            Cells[y * Level_WIDTH + x] = Level[y, x] != 0 ? Level[y, x] : -1;
}
```

and then draws with:

```csharp
Video.DrawTiles(Cells, Level_WIDTH, cameraX, cameraY, Level_TILE_WIDTH, Level_TILE_HEIGHT);
```

The array is yours, so a block that breaks or a door that opens is an assignment to `Cells`. `DrawTiles` draws each cell at its top left corner, so define the tile regions with the hotspot there.

The map of this example, 60 x 24 tiles, was written by [make_assets.py](examples/ch09-graphics/make_assets.py); open [level.tmx](examples/ch09-graphics/assets/level.tmx) in Tiled to change it.

## A camera

A camera is the point of the world that appears at the top left corner of the screen. Everything in the world is drawn at its position minus the camera's. To follow the player, put the player in the middle and do not show what is past the edges of the map:

```csharp
// the camera: the player in the middle, without showing past the edges
int cameraX = Math.Clamp(playerX + 16 - Video.ScreenWidth / 2, 0, WorldWidth - Video.ScreenWidth);
int cameraY = Math.Clamp(playerY + 16 - Video.ScreenHeight / 2, 0, WorldHeight - Video.ScreenHeight);
```

What belongs to the screen, such as the score bar, is drawn without subtracting the camera, after the world.

![Brick walls and ledges with a few bushes and a small yellow player; a bar at the top reads A: DrawTiles, tiles: 2830 cycles, camera 721,381](images/ch09-tiles.png)

## What the two ways cost

The example measures its own drawing with `Time.CycleCounter()` and shows the number; A switches between the two ways. At the starting position, where the screen covers 21 x 12 cells:

| Way | Plain cartridge | Optimized |
|---|---|---|
| the loop with `DrawRegionAt` | 16,510 cycles | 14,760 cycles |
| `Video.DrawTiles` | 2,596 cycles | 2,564 cycles |

The loop takes about 7% of a frame, which a small game can afford. `DrawTiles` takes about 1%. The GPU does the same work either way. Copying the 1440 cells and defining the regions happens once, in the first frame.

---

← [8. Game loop and scenes](08-game-loop-and-scenes.md) · [Index](README.md) · [10. Input](10-input.md) →
