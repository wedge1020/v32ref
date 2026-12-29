**English** | [Español](10-graphics.es.md) | [Français](10-graphics.fr.md)

# 10. Graphics

The Vircon32 GPU is simple and strict: it draws **rectangles of textures** onto a 640 x 360 screen, nothing
else, and it has a fixed budget of pixels per frame. This chapter explains the model (a texture is only pixels; a
*region* is a rectangle of it that your program defines at run time), then builds the graphics half of the game
library step by step: **`SpriteSheet`** (a texture and its regions), **`Sprite`** (one drawable value with
position, scale, rotation, tint and blending), **`Animation`**, **`Text`** (the BIOS font) and
the **rectangle** helpers. It ends with the pixel budget and the surprising fact that small sprites run out of
*CPU* before they run out of pixels.

You need [chapter 9](09-game-loop-and-scenes.md) (the frame loop and `Scene`). The hardware in full depth is in
[v32as chapter 8](../v32as/08-graphics.md) and the [assembly reference](../asmref.md#gpu-textures-and-regions); here
it is shown through C++ classes. The programs are in [`examples/ch10-graphics/`](examples/ch10-graphics/); their
assets (`assets/sheet.png` and `assets/tiles.png`) are made by `make_assets.py`, and the map `assets/level.tmx` is
written by hand. Build each with `v32c++ -o obj/NAME.c NAME.cpp && ./Make.sh`.

## Contents

- [Textures and regions](#textures-and-regions)
- [A sprite class](#a-sprite-class)
- [Drawing](#drawing)
- [Text](#text)
- [Rectangles](#rectangles)
- [The pixel budget](#the-pixel-budget)
- [Tile maps](#tile-maps)
- [Putting it together](#putting-it-together)

## Textures and regions

A **texture** is an image of up to 1024 x 1024 pixels that lives in the GPU, not in RAM. A cartridge carries up to
256 of them. You never convert them by hand: you name the PNG in the source and the generated build script
runs the official `png2vircon` ([chapter 4](04-the-build-pipeline.md#the-cartridge-directives); other image formats go to the community converter [MEDIAtoVIRCON](04-the-build-pipeline.md#other-media-formats-mediatovircon)):

```cpp
#texture Sheet "assets/sheet.png"
```

v32c++ turns the name into a `#define` holding the texture's number (0 for the first `#texture`, 1 for the next):
`select_texture(Sheet)` is how you pick it. Texture **-1** is the BIOS texture, the console's own font and a few
extra images, always present.

The texture is *just pixels*. The GPU does not know that your sheet has a ship at the top left: **nothing can be
drawn until the program has defined regions**. A **region** is a rectangle of the selected texture (inclusive
corners), plus a **hotspot**: the point of the region that is placed at the drawing position. Each texture has its
own 4,096 regions, a region of a cartridge texture has no contents at start-up, and defining one is writing six
numbers to GPU ports. The SDK wraps it:

```cpp
select_texture( Sheet );
select_region( 0 );                          // region 0 of THIS texture
define_region( 0, 0, 31, 31, 16, 16 );       // min x, min y, max x, max y, hotspot x, hotspot y
```

> [!IMPORTANT]
> The hotspot is given in **texture coordinates**, not relative to the region. A region at (64, 0) whose hotspot
> should be its center needs hotspot (80, 16), not (16, 16). With the wrong value the picture is drawn offset by
> the difference, scaled by the zoom, which is a baffling bug for every region except the first one on the sheet (whose
> corner is at the origin). The library's `SpriteSheet::define` takes the hotspot **relative to the region** and does
> the addition for you.

Region numbers are chosen by you. A convenient habit is one `enum` of region names:

```cpp
enum Regions { Ship, Glow, Block, Gem, OrbFirst, ShipCorner = 20, TileFirst = 30 };
```

## A sprite class

`SpriteSheet` is the texture-and-region bookkeeping. It remembers the texture number and defines regions, singly
or as a grid:

```cpp
class SpriteSheet {
public:
    int texture;          // the number a "#texture" hint gave

    SpriteSheet(int textureId = -1) : texture(textureId) {}

    // One region: pixels (x, y) to (x + w - 1, y + h - 1).  The hotspot is given RELATIVE to the
    // region's top-left corner (hotX, hotY); the GPU wants it in TEXTURE coordinates, so this adds
    // (x, y) before calling define_region().
    void define(int region, int x, int y, int w, int h, int hotX, int hotY) {
        select_texture(texture);
        select_region(region);
        define_region(x, y, x + w - 1, y + h - 1, x + hotX, y + hotY);
    }

    // One region whose hotspot is its center: it is drawn around the point you give.
    void defineCentered(int region, int x, int y, int w, int h) {
        define(region, x, y, w, h, w / 2, h / 2);
    }

    // A grid of equal cells, numbered row by row from firstRegion, hotspot at each cell's
    // center.  Returns the next unused region number, so grids can follow one another.
    int defineGrid(int firstRegion, int x, int y, int cellW, int cellH, int cols, int rows) {
        int region = firstRegion;
        for (int r = 0; r < rows; r++) {
            for (int c = 0; c < cols; c++) {
                defineCentered(region, x + c * cellW, y + r * cellH, cellW, cellH);
                region++;
            }
        }
        return region;
    }
};
```

Everything is an ordinary member function with plain integers: nothing to destroy, nothing hidden. A **file-scope**
`SpriteSheet sheet(Sheet);` is constructed when `main()` starts, and `main()` then defines the regions once. This
is the program `regions.cpp`, which defines the same pixels twice with two different hotspots:

```cpp
void main() {
    // A region is defined once, before anything is drawn from it.
    sheet.defineCentered(Ship, 0, 0, 32, 32);            // hotspot at the middle
    sheet.define(ShipCorner, 0, 0, 32, 32, 0, 0);        // the same pixels, hotspot top-left
    sheet.defineCentered(Glow, 32, 0, 32, 32);
    sheet.defineCentered(Block, 64, 0, 32, 32);
    sheet.defineCentered(Gem, 96, 0, 32, 32);
    sheet.defineGrid(OrbFirst, 128, 0, 32, 32, 4, 1);    // regions 4, 5, 6, 7
    sheet.defineGrid(TileFirst, 0, 32, 16, 16, 8, 1);    // regions 30 .. 37

    Game game;
    game.run(new RegionScene());
}
```

and draws the ship at a crosshair with each, then the orb and tile strips that `defineGrid` made:

```cpp
class RegionScene : public Scene {
public:
    Text t;
    RegionScene() : t() {}
    void update() {}

    void draw() {
        // a crosshair at (120, 120) and (120, 260): the drawing point
        fillRect(100, 120, 40, 1, color_red);  fillRect(120, 100, 1, 40, color_red);
        fillRect(100, 260, 40, 1, color_red);  fillRect(120, 240, 1, 40, color_red);

        Sprite centered(sheet, Ship);
        centered.pos = Vec2(120, 120);
        centered.draw();
        Sprite corner(sheet, ShipCorner);
        corner.pos = Vec2(120, 260);
        corner.draw();
        t.draw(20, 20, "HOTSPOT: CENTER");
        t.draw(20, 300, "HOTSPOT: TOP-LEFT");

        // every region of the grid in a row (the orb), then the tiles
        for (int i = 0; i < 4; i++) {
            Sprite orb(sheet, OrbFirst + i);
            orb.pos = Vec2(300 + i * 48, 120);
            orb.draw();
        }
        for (int i = 0; i < 8; i++) {
            Sprite tile(sheet, TileFirst + i);
            tile.pos = Vec2(300 + i * 24, 260);
            tile.draw();
        }
        t.draw(300, 20, "defineGrid: 4 ORBS");
        t.draw(300, 300, "defineGrid: 8 TILES");
    }
};
```

![regions: two hotspots, two grids; and the draw modes of the next section](images/ch10-regions-draw.png)

In the left half the red crosshair is the drawing position. With the hotspot in the middle of the region the ship
is *centered* on the cross; with the hotspot at the top-left the cross is at the ship's corner. Choose the hotspot
by what you will want to do with the sprite: a centered hotspot for things that rotate or are placed by their
middle; a foot or corner hotspot for characters standing on the ground.

Next the drawable thing itself. A `Sprite` is a **value type**: a texture, a region, a `Vec2` position, scale and
angle, a tint and a blending mode. About ten words, no destructor, so you can copy it, keep arrays of it and make
temporaries freely (`Sprite s(sheet, Ship);`):

```cpp
class SpriteSheet {
public:
    int texture;          // the number a "#texture" hint gave

    SpriteSheet(int textureId = -1) : texture(textureId) {}

    // One region: pixels (x, y) to (x + w - 1, y + h - 1).  The hotspot is given RELATIVE to the
    // region's top-left corner (hotX, hotY); the GPU wants it in TEXTURE coordinates, so this adds
    // (x, y) before calling define_region().
    void define(int region, int x, int y, int w, int h, int hotX, int hotY) {
        select_texture(texture);
        select_region(region);
        define_region(x, y, x + w - 1, y + h - 1, x + hotX, y + hotY);
    }

    // One region whose hotspot is its center: it is drawn around the point you give.
    void defineCentered(int region, int x, int y, int w, int h) {
        define(region, x, y, w, h, w / 2, h / 2);
    }

    // A grid of equal cells, numbered row by row from firstRegion, hotspot at each cell's
    // center.  Returns the next unused region number, so grids can follow one another.
    int defineGrid(int firstRegion, int x, int y, int cellW, int cellH, int cols, int rows) {
        int region = firstRegion;
        for (int r = 0; r < rows; r++) {
            for (int c = 0; c < cols; c++) {
                defineCentered(region, x + c * cellW, y + r * cellH, cellW, cellH);
                region++;
            }
        }
        return region;
    }
};

// One drawable thing: a texture, a region, a position and the draw parameters.  It is a value
// type (about ten words): copy it, keep arrays of it, put it in another object.
class Sprite {
public:
    int texture;
    int region;
    Vec2 pos;             // where the region's hotspot lands on screen
    float scaleX;
    float scaleY;
    float angle;          // radians; positive turns CLOCKWISE on screen
    int tint;             // multiply color, 0xAABBGGRR; white leaves the pixels unchanged
    int blend;            // blending_alpha, blending_add or blending_subtract
    bool visible;

    Sprite()
        : texture(-1), region(0), pos(), scaleX(1.0), scaleY(1.0), angle(0.0),
          tint(color_white), blend(blending_alpha), visible(true) {}

    Sprite(const SpriteSheet &sheet, int regionId)
        : texture(sheet.texture), region(regionId), pos(), scaleX(1.0), scaleY(1.0),
          angle(0.0), tint(color_white), blend(blending_alpha), visible(true) {}

    void setScale(float s)   { scaleX = s; scaleY = s; }
    void flipX()             { scaleX = -scaleX; }

    // Draws the sprite.  The GPU has four draw commands (plain, zoomed, rotated, rotozoomed)
    // with different costs, so pick the cheapest one that does the job.  The drawing state it
    // changes (tint, blending) is put back to neutral, so the next sprite does not inherit it.
    void draw() const {
        if (!visible) return;
        select_texture(texture);
        select_region(region);
        int x = pos.x;
        int y = pos.y;
        if (tint != color_white)         set_multiply_color(tint);
        if (blend != blending_alpha)     set_blending_mode(blend);

        bool zoomed  = (scaleX != 1.0 || scaleY != 1.0);
        bool rotated = (angle != 0.0);
        if (zoomed)  set_drawing_scale(scaleX, scaleY);
        if (rotated) set_drawing_angle(angle);

        if (zoomed && rotated)  draw_region_rotozoomed_at(x, y);
        else if (zoomed)        draw_region_zoomed_at(x, y);
        else if (rotated)       draw_region_rotated_at(x, y);
        else                    draw_region_at(x, y);

        if (tint != color_white)         set_multiply_color(color_white);
        if (blend != blending_alpha)     set_blending_mode(blending_alpha);
    }

    // A rectangle (in screen pixels) the size of region w by h around the hotspot, for
    // collision tests.  Only exact for regions whose hotspot is the center.
    Rect bounds(float w, float h) const {
        return Rect(pos.x - w * scaleX / 2.0, pos.y - h * scaleY / 2.0, w * scaleX, h * scaleY);
    }
};
```

Two design choices worth seeing. First, a sprite stores the **texture number and region number**, not a pointer to its
sheet: a copy of a sprite stays valid whatever happens to the sheet object and the sprite is self-contained
for drawing. Second, `draw()` picks **the cheapest of the four GPU commands** for what the sprite asks, and puts
the state it changed back to neutral, so one sprite's tint never leaks into the next.

`Animation` chooses the region over time. It owns no pictures, just the arithmetic: `count` consecutive regions
from `first`, each shown for `ticks` game frames:

```cpp
class Animation {
public:
    int first;
    int count;
    int ticks;
    int time;

    Animation(int firstRegion = 0, int frameCount = 1, int ticksPerFrame = 1)
        : first(firstRegion), count(frameCount), ticks(ticksPerFrame), time(0) {}

    void restart()    { time = 0; }
    void update()     { time++; if (time >= count * ticks) time = 0; }
    int  region() const { return first + time / ticks; }
};
```

You call `update()` once per frame and copy the result into the sprite (`orb.region = spin.region();`). The demo
in [`lib/demo`](examples/lib/demo/demo.cpp) does exactly that for a four-frame orb.

## Drawing

Drawing a region is: select the texture and region, set the position, issue a command. The hotspot lands on the
position, in screen pixels from the top-left, **y growing downward** (the screen is 640 x 360; parts outside it are
clipped, so partly off-screen sprites are fine). There are four commands, and the scale and angle are separate
GPU registers that the command may or may not use:

| SDK function | Uses | Extra cost |
|---|---|---|
| `draw_region_at(x, y)` | position | none |
| `draw_region_zoomed_at(x, y)` | + scale | +15% of the pixels |
| `draw_region_rotated_at(x, y)` | + angle | +25% |
| `draw_region_rotozoomed_at(x, y)` | + both | both |

The values persist until you change them, which is why `Sprite::draw` sets what it needs every time. The scale is a
float per axis: 1.0 natural size, 2.0 double, and a **negative scale mirrors** that axis (`flipX()` turns a character
round around its hotspot). The angle is in **radians** and **the hardware rotates clockwise**, because y grows downward.
`sprites.cpp` draws one ship (a picture that points *up*) in every mode:

```cpp
class DrawScene : public Scene {
public:
    Text t;
    float spin;
    DrawScene() : t(), spin(0.0) {}

    void update() { spin += 0.03; if (spin > 6.2832) spin -= 6.2832; }

    void draw() {
        Sprite s(sheet, Ship);

        s.pos = Vec2(60, 80);   s.draw();                         // plain
        s.pos = Vec2(160, 80);  s.setScale(2.0); s.draw();        // zoomed
        s.pos = Vec2(260, 80);  s.scaleX = 2.0; s.scaleY = 0.6; s.draw();   // stretched
        s.setScale(1.0);
        s.pos = Vec2(360, 80);  s.angle = 1.5708; s.draw();       // a quarter turn: points right
        s.pos = Vec2(460, 80);  s.angle = spin; s.setScale(1.5); s.draw();    // rotozoomed
        t.draw(30, 130, "plain  x2  stretch  90 deg  spinning");

        Sprite b(sheet, Block);
        b.pos = Vec2(60, 220);   b.tint = color_red;    b.draw();
        b.pos = Vec2(110, 220);  b.tint = color_green;  b.draw();
        b.pos = Vec2(160, 220);  b.tint = 0x80FFFFFF;   b.draw();   // half transparent
        t.draw(30, 250, "tints");

        fillRect(300, 190, 280, 80, color_darkgray);
        Sprite g(sheet, Glow);
        g.pos = Vec2(340, 230);  g.draw();                        // alpha blending: a soft spot
        g.pos = Vec2(420, 230);  g.blend = blending_add; g.draw();
        g.pos = Vec2(500, 230);  g.blend = blending_add; g.tint = color_orange; g.draw();
        t.draw(300, 280, "alpha  add  add+orange");
    }
};
```

(Mirroring is invisible on this symmetrical ship, which is why the example stretches it instead; a ship that points
left or right shows `flipX()` immediately.) The rotation of 1.5708 radians (a quarter turn) turns the arrow from
pointing up to pointing right: clockwise. If you aim a sprite with `atan2(dy, dx)` (the angle from the +x axis towards +y,
which on screen is also clockwise) a picture drawn pointing **right** needs no correction, and one pointing **up**
needs `+ pi/2`.

**Tint.** `set_multiply_color` multiplies every texel by a color (`0xAABBGGRR`: alpha first, then blue, green,
red, so `color_red` is `0xFF0000FF`). White changes nothing. Draw white art and tint it to get several colors from one
image: the three blocks in the screenshot are one picture. The alpha byte of the tint makes the sprite translucent.

**Blending.** The default `blending_alpha` mixes by the texel's alpha. `blending_add` adds the color to what is already on
the screen (light, sparks, explosions) and `blending_subtract` darkens. The soft glow sprite in the picture has an alpha that falls
off to nothing at its rim: with alpha blending it is a gentle grey spot, with add it glows, and tinted orange it is a flame.
Blending applies to everything drawn afterwards, which is why `Sprite::draw` restores it.

**Draw order** is the order of the calls: what you draw later is on top. There is no depth buffer and no layers
other than your own order of drawing.

## Text

The BIOS texture holds a font whose **region number is the character code**, each glyph 10 x 20 pixels. Printing is
therefore: select texture -1, then for each character select the region equal to its code, draw it, advance x
by 10. The SDK's `print_at` does exactly that, but cannot tint or enlarge the text. `Text` is the same loop with a color
and a whole-number scale:

```cpp
class Text {
public:
    int color;        // multiply color of the glyphs (the font is white)
    int scale;        // whole-number enlargement: 1 = 10 x 20 pixels per character

    Text(int textColor = color_white, int textScale = 1) : color(textColor), scale(textScale) {}

    int charWidth() const  { return bios_character_width * scale; }
    int charHeight() const { return bios_character_height * scale; }
    int width(const char *s) const { return strlen(s) * bios_character_width * scale; }

    // Draws s with its top-left corner at (x, y).  A '\n' starts a new line below.
    void draw(int x, int y, const char *s) const {
        int previousTexture = get_selected_texture();
        select_texture(-1);
        set_multiply_color(color);
        if (scale != 1) set_drawing_scale(scale, scale);
        int cx = x;
        int cy = y;
        for (int i = 0; s[i] != 0; i++) {
            if (s[i] == '\n') {
                cx = x;
                cy += charHeight();
            } else {
                select_region(s[i]);
                if (scale == 1) draw_region_at(cx, cy);
                else            draw_region_zoomed_at(cx, cy);
                cx += charWidth();
            }
        }
        if (color != color_white) set_multiply_color(color_white);
        select_texture(previousTexture);
    }

    // The same, centered on the screen's middle column.
    void drawCentered(int y, const char *s) const {
        draw((screen_width - width(s)) / 2, y, s);
    }

    // The same, ending at x (right-aligned).
    void drawRight(int x, int y, const char *s) const {
        draw(x - width(s), y, s);
    }

    // A whole number in decimal.
    void number(int x, int y, int value) const {
        char digits[16];
        itoa(value, digits, 10);
        draw(x, y, digits);
    }
    ...
};
```

Strings are zero-terminated sequences of words, one character per word (Vircon32's `char` is a full word), and a
`"literal"` is converted for you; `const char *` is simply a pointer to those words. `number()` formats an integer with the SDK's
`itoa` into a small local buffer; `numberPadded()` adds leading zeros for scores.

```cpp
class TextScene : public Scene {
public:
    Text plain;
    Text yellow;
    Text big;
    Text score;

    TextScene() : plain(), yellow(color_yellow, 2), big(color_cyan, 4), score(color_green, 2) {}
    void update() {}

    void draw() {
        plain.draw(20, 20, "SCALE 1, WHITE.\nA SECOND LINE.");
        yellow.draw(20, 80, "SCALE 2, YELLOW");
        big.drawCentered(130, "SCALE 4");
        plain.drawCentered(230, "CENTERED");
        plain.drawRight(620, 20, "RIGHT-ALIGNED");
        score.draw(20, 280, "SCORE");
        score.numberPadded(140, 280, 420, 6);
        plain.draw(20, 330, "lower case works too: the BIOS font has it");
    }
};
```

The output below is the output of the whole of [`sprites.cpp`](examples/ch10-graphics/sprites.cpp), listed here in full so that nothing in it is unseen:

<details>
<summary>The whole program: <code>sprites.cpp</code></summary>

```cpp
// sprites.cpp: the draw modes of Sprite: plain, zoomed, stretched, rotated, rotozoomed,
// tinted, and additive blending.

#title "Ch 10: drawing"
#version 1.0
#texture Sheet "assets/sheet.png"

#include "../lib/gamelib.hpp"

SpriteSheet sheet(Sheet);

enum Regions { Ship, Glow, Block, Gem };

class DrawScene : public Scene {
public:
    Text t;
    float spin;
    DrawScene() : t(), spin(0.0) {}

    void update() { spin += 0.03; if (spin > 6.2832) spin -= 6.2832; }

    void draw() {
        Sprite s(sheet, Ship);

        s.pos = Vec2(60, 80);   s.draw();                         // plain
        s.pos = Vec2(160, 80);  s.setScale(2.0); s.draw();        // zoomed
        s.pos = Vec2(260, 80);  s.scaleX = 2.0; s.scaleY = 0.6; s.draw();   // stretched
        s.setScale(1.0);
        s.pos = Vec2(360, 80);  s.angle = 1.5708; s.draw();       // a quarter turn: points right
        s.pos = Vec2(460, 80);  s.angle = spin; s.setScale(1.5); s.draw();    // rotozoomed
        t.draw(30, 130, "plain  x2  stretch  90 deg  spinning");

        Sprite b(sheet, Block);
        b.pos = Vec2(60, 220);   b.tint = color_red;    b.draw();
        b.pos = Vec2(110, 220);  b.tint = color_green;  b.draw();
        b.pos = Vec2(160, 220);  b.tint = 0x80FFFFFF;   b.draw();   // half transparent
        t.draw(30, 250, "tints");

        fillRect(300, 190, 280, 80, color_darkgray);
        Sprite g(sheet, Glow);
        g.pos = Vec2(340, 230);  g.draw();                        // alpha blending: a soft spot
        g.pos = Vec2(420, 230);  g.blend = blending_add; g.draw();
        g.pos = Vec2(500, 230);  g.blend = blending_add; g.tint = color_orange; g.draw();
        t.draw(300, 280, "alpha  add  add+orange");
    }
};

void main() {
    sheet.defineCentered(Ship, 0, 0, 32, 32);
    sheet.defineCentered(Glow, 32, 0, 32, 32);
    sheet.defineCentered(Block, 64, 0, 32, 32);
    Game game;
    game.run(new DrawScene());
}
```

</details>

![Text: scales, colors, alignment, a padded score](images/ch10-text.png)

The font has lower-case letters, the digits, punctuation and box-drawing characters ([BIOS font](../asmref.md#bios-font)). The cost is
about 80 CPU cycles per character (measured in [chapter 9](09-game-loop-and-scenes.md#the-cycle-budget)): a handful of status lines are
free, a page of text every frame is not. A glyph also costs GPU pixels: 200 for a plain 10 x 20 character, more for the
enlarged ones.

## Rectangles

There is no "fill rectangle" command, but the BIOS texture has region **256**: a **single white pixel** with its
hotspot at its top-left corner. Draw it zoomed by (w, h) and it covers exactly a w x h rectangle, and the multiply color
paints it. That is all `fillRect` does:

```cpp
void fillRect(float x, float y, float w, float h, int color) {
    select_texture(-1);
    select_region(256);
    set_multiply_color(color);
    set_drawing_scale(w, h);
    draw_region_zoomed_at(x, y);
    set_multiply_color(color_white);
}
```

An alpha below 255 in the color gives a translucent panel (`0x80FF0000` is half-transparent blue). The cost is a zoomed
draw: a 100 x 100 rectangle spends 11,500 pixels. `fillBox` and `frameBox` are the same with a `Rect`; the outline is
four thin rectangles. (They have different names from `fillRect` for simplicity: the library keeps one signature per name. See the
[library README](examples/lib/README.md#conventions-and-things-to-know).)

## The pixel budget

Each frame the GPU can draw **2,073,600 pixels** (9 screens). Every command spends: a plain draw costs the region's
width x height (clipped to the screen), times 1.15 if it is zoomed, times 1.25 if rotated; a `clear_screen` costs half
a screen, **115,200**. When the budget is gone further commands in that frame **draw nothing** (they are "dropped"):
there is no error, things just vanish, and the budget is refilled next frame ([asmref](../asmref.md#gpu-pixel-budget)).

Two programs show the two ways to hit a limit. `pixels.cpp` draws big translucent blocks (5x zoomed, 160 x 160, which is
29,440 pixels each) and prints the cost it expects; the HUD is drawn **last**, so it is the first thing to go:

```cpp
    void draw() {
        for (int i = 0; i < count; i++) {
            block.pos = Vec2(80 + (i % 6) * 96, 80 + ((i / 6) % 3) * 100);
            block.draw();
        }
        fillRect(0, 0, 330, 24, 0xFF000000);
        t.draw(8, 2, "BLOCKS");
        t.number(80, 2, count);
        t.draw(140, 2, "PIXELS");
        t.number(220, 2, count * 29440 + 115200);
    }
};
```

The output below is the output of the whole of [`pixels.cpp`](examples/ch10-graphics/pixels.cpp), listed here in full so that nothing in it is unseen:

<details>
<summary>The whole program: <code>pixels.cpp</code></summary>

```cpp
// pixels.cpp: running out of GPU pixels, not CPU cycles.  Up / Down change how many big
// (5x zoomed, 160 x 160) translucent blocks are drawn each frame.  The GPU's budget is
// 2,073,600 pixels; the HUD is drawn last, so it is the first thing to disappear.

#title "Ch 10: running out of pixels"
#version 1.0
#texture Sheet "assets/sheet.png"

#include "../lib/gamelib.hpp"

SpriteSheet sheet(Sheet);

class PixelScene : public Scene {
public:
    Text t;
    Sprite block;
    int count;

    PixelScene() : t(), count(0) {
        block = Sprite(sheet, 2);
        block.setScale(5.0);
        block.tint = 0x30FFFFFF;
    }

    void update() {
        if (game->pad1.repeated(BtnUp, 15, 6))   count += 5;
        if (game->pad1.repeated(BtnDown, 15, 6) && count > 0) count -= 5;
    }

    void draw() {
        for (int i = 0; i < count; i++) {
            block.pos = Vec2(80 + (i % 6) * 96, 80 + ((i / 6) % 3) * 100);
            block.draw();
        }
        fillRect(0, 0, 330, 24, 0xFF000000);
        t.draw(8, 2, "BLOCKS");
        t.number(80, 2, count);
        t.draw(140, 2, "PIXELS");
        t.number(220, 2, count * 29440 + 115200);
    }
};

void main() {
    sheet.defineCentered(2, 64, 0, 32, 32);
    Game game;
    game.run(new PixelScene());
}
```

</details>

![25 blocks and the HUD; then more blocks than the budget: the HUD has vanished](images/ch10-pixels.png)

Under `v32sim --frame-stats=FILE` the per-frame pixel count of this run grows by exactly 147,200 for every 5 blocks
(5 x 29,440), reaches **2,042,108** pixels with 87 draws (the HUD's characters count too), and from the next
step on every frame shows 2,073,600 pixels with **26 dropped draws**: the budget is spent, the last blocks and all of
the HUD are lost. That is the picture on the right.

`budget.cpp` does the opposite: many *small* sprites (32 x 32, 1,024 pixels each), 100 more per press of Up. The frame
statistics of that run show the cost per 100 sprites growing by 100 x 1,024 = 102,400 pixels... and by **about 15,800 CPU
cycles**. That is 158 cycles per sprite (the `Vec2` position, the `draw()` call, the four select/draw port writes). The
CPU budget of 250,000 cycles is exhausted at about **1,580 sprites per frame**, when only 1.73 million of the 2.07
million pixels have been spent: after that every frame ends with `b` (budget) instead of `w` (wait) in the statistics
and the game slows down instead of dropping draws.

| Budget | Per frame | Limits you first when |
|---|---:|---|
| GPU pixels | 2,073,600 | drawing big or many overlapping things (backgrounds, zoomed sprites, translucent layers) |
| CPU cycles | 250,000 | drawing many small things (about 158 cycles each through `Sprite::draw`) |

> [!TIP]
> Spend pixels on a background that covers the screen *once* (a clear is 115,200, a full-screen tiled background a
> little more than 230,400), draw sprites at their natural size when you can (zoom and rotation add 15% and 25%), and
> keep an eye on both numbers with `--frame-stats`. In a game of a few hundred small sprites, the CPU time of the *logic*
> will matter long before the GPU does.

## Tile maps

A level made of tiles is a grid of small numbers, and drawing it by hand in the source gets old quickly. **`#tilemap NAME "level.tmx" ["Layer"]`** (needs v32cxx 20261224-dev or later) takes one layer of a [Tiled](https://www.mapeditor.org) map and makes it a table in the cartridge's ROM, `NAME[y][x]`, row 0 at the top. v32c++ reads the `.tmx` itself: there is no conversion step, and the build depends on the file. The example's map, [`assets/level.tmx`](examples/ch10-graphics/assets/level.tmx), has 40 x 12 tiles of 32 x 32 pixels in two layers: `scenery` (clouds and bushes) and `walls` (what the player cannot cross). Its tile set is `assets/tiles.png`, eight tiles in a row. You can edit it in Tiled or in the tile map editor of the [v32emu IDE](../v32emu-ide.md).

```cpp
#texture Tiles "assets/tiles.png"
#tilemap Scenery "assets/level.tmx" "scenery"
#tilemap Walls   "assets/level.tmx" "walls"
```

Each name also brings `NAME_WIDTH` and `NAME_HEIGHT` (in tiles) and `NAME_TILE_WIDTH` and `NAME_TILE_HEIGHT` (in pixels). Without a layer name you get the first tile layer.

> [!IMPORTANT]
> A cell holds the tile's number in the tile set, counted from 0, and **an empty place is also 0**. Leave the first tile of the picture empty, so that both mean "nothing". These are the numbers of the official `tiled2vircon`. A flipped tile keeps its number and loses the flip, with a warning. Layers saved as CSV, XML or Base64 (plain, zlib or gzip) are read; infinite maps and Zstandard compression are not.

**A `.vmap` in `#tilemap`.** `#tilemap` also takes a `.vmap`, with the map's width in tiles after the file and, optionally, its height (needs v32cxx `20261229-dev` or later, and with `--target=v32cc` also v32cc `20261229-dev` or later): `#tilemap Walls "obj/walls.vmap" 40 12`. The file holds nothing but the tile numbers, so the width cannot be left out; `Walls_WIDTH` and `Walls_HEIGHT` are defined, but not the two tile sizes. Give the height too: it is checked, while a wrong width that happens to divide the number of tiles goes unnoticed and skews the map. If you have the `.tmx`, naming it is simpler. A released `tiled2vircon` (up to v26.11.05) writes a broken `.vmap` when the map's Tile Layer Format is Base64: set it to CSV, or convert with MEDIAtoVIRCON.

The program's `TileMap` class holds a **pointer to the first cell** and the size, and does two jobs: it draws the tiles the screen can see, and it answers collision questions. A pointer lets one class serve any layer of any size, and it avoids a cost of the stock target: there, each `NAME[y][x]` in the generated C calls a small function for the table's address.

```cpp
// One layer of a map: where its numbers are, and how many columns and rows.
class TileMap {
public:
    const int *cells;     // cols * rows tile numbers, row after row
    int cols;
    int rows;

    TileMap(const int *table, int c, int r) : cells(table), cols(c), rows(r) {}

    int width() const  { return cols * TileSize; }     // in pixels
    int height() const { return rows * TileSize; }

    // Is the point inside a tile?  Everything outside the map counts as solid.
    bool solidAt(int x, int y) const {
        if (x < 0 || y < 0 || x >= width() || y >= height()) return true;
        return cells[y / TileSize * cols + x / TileSize] != 0;
    }

    // Does a box touch a solid tile?  Testing the four corners is enough for a box that
    // is no larger than a tile.
    bool boxHits(int x, int y, int w, int h) const {
        return solidAt(x, y) || solidAt(x + w - 1, y)
            || solidAt(x, y + h - 1) || solidAt(x + w - 1, y + h - 1);
    }

    // Draws the tiles the screen can see; (camX, camY) is the map pixel at its top-left.
    void draw(const SpriteSheet &sheet, int camX, int camY) const {
        int firstCol = camX / TileSize;
        int firstRow = camY / TileSize;
        int lastCol = (camX + screen_width - 1) / TileSize;
        int lastRow = (camY + screen_height - 1) / TileSize;
        if (lastCol >= cols) lastCol = cols - 1;
        if (lastRow >= rows) lastRow = rows - 1;

        select_texture(sheet.texture);
        for (int row = firstRow; row <= lastRow; row++) {
            for (int col = firstCol; col <= lastCol; col++) {
                int tile = cells[row * cols + col];
                if (tile == 0) continue;                  // nothing there
                select_region(tile);                      // region n shows tile n
                draw_region_at(col * TileSize - camX, row * TileSize - camY);
            }
        }
    }
};
```

The draw loop goes straight to the SDK: the texture is selected once, and each tile is one region and one draw. Only the columns and rows on screen are visited, at most 21 x 12 of them, however large the map is. The scene moves the player one axis at a time and draws the two layers in order, shifted by the camera:

```cpp
// The camera's position on one axis: the player in the middle, the screen inside the map.
int follow(int player, int screen, int map) {
    int cam = player - screen / 2;
    if (cam > map - screen) cam = map - screen;
    if (cam < 0) cam = 0;
    return cam;
}

class MapScene : public Scene {
public:
    TileMap scenery;
    TileMap walls;
    int x;                // the player's top-left corner, in map pixels
    int y;
    Text t;

    MapScene()
        : scenery(&Scenery[0][0], Scenery_WIDTH, Scenery_HEIGHT),
          walls(&Walls[0][0], Walls_WIDTH, Walls_HEIGHT),
          x(64), y(64), t() {}

    void update() {
        int dx = 3 * game->pad1.dx();
        int dy = 3 * game->pad1.dy();
        // one axis at a time, so that the player can slide along a wall
        if (!walls.boxHits(x + dx, y, PlayerSize, PlayerSize)) x += dx;
        if (!walls.boxHits(x, y + dy, PlayerSize, PlayerSize)) y += dy;
    }

    void draw() {
        int camX = follow(x, screen_width, walls.width());
        int camY = follow(y, screen_height, walls.height());
        scenery.draw(tiles, camX, camY);
        walls.draw(tiles, camX, camY);
        select_region(PlayerTile);
        draw_region_at(x - 4 - camX, y - 4 - camY);       // the tile has a 4 pixel margin
        t.draw(40, 40, "X");
        t.number(60, 40, x);
        t.draw(120, 40, "Y");
        t.number(140, 40, y);
    }
};

void main() {
    // one region per tile, hotspot at its top-left corner
    for (int n = 0; n < 8; n++)
        tiles.define(n, n * TileSize, 0, TileSize, TileSize, 0, 0);
    Game game;
    game.run(new MapScene());
}
```

![tilemap: two layers, the camera scrolled, the player stopped by a wall](images/ch10-tilemap.png)

The d-pad moves; the screenshot was taken after walking right, down and right again, with the camera 518 pixels into the map and the player against a wall. There a frame costs about 17,700 CPU cycles (7% of the budget) and 197,696 pixels. Build it like the others:

```sh
v32c++ -o obj/tilemap.c tilemap.cpp && ./Make.sh
```

## Putting it together

A frame's `draw()` is now: clear (the loop does it), draw the background and the sprites in back-to-front order with
`Sprite::draw()`, then the text on top. The pieces of the library:

| Class | What it holds | Costs |
|---|---|---|
| `SpriteSheet` | a texture number | nothing: it only defines regions, once |
| `Sprite` | texture, region, `Vec2`, scale, angle, tint, blend | about 150 cycles to draw |
| `Animation` | first region, count, ticks | a few cycles per `update()` |
| `Text` | color, scale | about 80 cycles per character |
| `fillRect` / `fillBox` | nothing | 88 cycles and w x h x 1.15 pixels |

[Chapter 11](11-input.md) reads the gamepad that moves the sprites.

---

← [9. Game loop and scenes](09-game-loop-and-scenes.md) · [Index](README.md) · [11. Input](11-input.md) →
