**English** | [Español](07-graphics.es.md) | [Français](07-graphics.fr.md)

# 7. Graphics

The Vircon32 screen is not a grid of pixels your program writes into. It is a **GPU** that your program sends **commands** to: "clear to this colour", "draw this rectangle of that image here, turned this way". This chapter is about that model and everything built on it: **textures** (the images in the cartridge), **regions** (the rectangles of them you can draw) and their **hotspots**, the four ways of drawing a region (plain, zoomed, rotated, rotozoomed), animation by switching regions, tint and blending, rectangles, text (the BIOS font and a font of your own), draw order, a sprite as a C struct, and the **pixel budget** the GPU gives you each frame and what happens when you spend it. It ends with a complete demo.

You need [chapter 4](04-the-build-pipeline.md) (the `#texture` hint and the build) and [chapter 6](06-game-loop-and-timing.md) (the frame). The programs are in [`examples/ch07-graphics/`](examples/ch07-graphics/); `make_assets.py` there writes the three PNG textures they use. The hardware side is in the [assembly reference](../asmref.md#gpu); this chapter is the C side of it.

## Contents

- [The GPU model](#the-gpu-model)
  - [Commands, not a framebuffer](#commands-not-a-framebuffer)
  - [Textures live in the cartridge](#textures-live-in-the-cartridge)
- [Textures from PNG files](#textures-from-png-files)
  - [The hints and the generated assets](#the-hints-and-the-generated-assets)
  - [Size limits](#size-limits)
  - [Selecting a texture](#selecting-a-texture)
- [Regions and hotspots](#regions-and-hotspots)
  - [Defining a region](#defining-a-region)
  - [The hotspot](#the-hotspot)
  - [A region table for a sprite sheet](#a-region-table-for-a-sprite-sheet)
  - [Selecting a region, and what resets it](#selecting-a-region-and-what-resets-it)
- [Drawing](#drawing)
  - [The four draw commands](#the-four-draw-commands)
  - [Zoom, rotation and flipping](#zoom-rotation-and-flipping)
  - [Animation by cycling regions](#animation-by-cycling-regions)
- [Colour](#colour)
  - [Tint and fading: the multiply colour](#tint-and-fading-the-multiply-colour)
  - [Blending modes](#blending-modes)
  - [Rectangles](#rectangles)
- [Text](#text)
  - [The BIOS font](#the-bios-font)
  - [Numbers, centring and enlarging](#numbers-centring-and-enlarging)
  - [A font of your own](#a-font-of-your-own)
- [Drawing order and layers](#drawing-order-and-layers)
- [Sprites as structs and arrays](#sprites-as-structs-and-arrays)
- [The pixel budget](#the-pixel-budget)
  - [What each command costs](#what-each-command-costs)
  - [Measuring it and exceeding it](#measuring-it-and-exceeding-it)
- [A complete demo: coins](#a-complete-demo-coins)
- [Common pitfalls](#common-pitfalls)
- [Summary](#summary)

## The GPU model

### Commands, not a framebuffer

On many small machines you draw by writing pixels into memory. Vircon32 does not give you that memory. The GPU has **no framebuffer your program can read or write**; it has a handful of **ports** (settings) and a **command port**. To draw you set the ports that describe what you want, then write a command:

```mermaid
flowchart LR
    P["your program<br/>(the CPU)"] -- "OUT ports:<br/>selected texture, region,<br/>drawing point, scale, angle,<br/>multiply colour, blending" --> G["GPU"]
    P -- "OUT GPU_Command:<br/>ClearScreen / DrawRegion /<br/>DrawRegionZoomed / ...Rotated / ...Rotozoomed" --> G
    T["textures<br/>(in the cartridge,<br/>plus the BIOS texture)"] --> G
    G --> S["the picture<br/>shown at frame end"]
```

Every function in `video.h` is a one-to-three line wrapper that writes ports: `select_texture( id )` is `OUT GPU_SelectedTexture`, `draw_region_at( x, y )` writes the two drawing-point ports and then `GPU_Command`. Open `video.h` once; there is nothing in it you cannot read. The consequences matter more than the mechanics:

- **Nothing stays on screen by itself.** Each frame you clear and draw everything again ([chapter 6](06-game-loop-and-timing.md#the-shape-of-a-game-loop)). There are no sprites that "exist" between frames.
- **The settings are sticky.** The multiply colour, the scale, the angle, the blending mode, the selected texture and region stay as you left them until you change them. Most graphics bugs are a setting left over from the last draw ([pitfalls](#common-pitfalls)).
- **You cannot read pixels back.** There is no "what colour is the pixel at x, y". Collision is done on your own data, never on the picture.
- **The GPU spends a budget** of pixels per frame: [below](#the-pixel-budget).

### Textures live in the cartridge

A **texture** is an image of up to 1024 x 1024 pixels held by the GPU, from the cartridge's video ROM ([texture format](../asmref.md#texture-vtex)). A cartridge carries up to 256 of them, numbered from 0 in the order of the ROM definition. There is one more, always present: **texture -1, the BIOS texture**, which holds the console's character font. That is why text works with no assets: `print_at` selects texture -1 ([below](#the-bios-font)).

Nothing is ever drawn from a texture directly. You first define a **region**, a rectangle of the texture with a reference point, and draw that. A texture with a sprite sheet on it is "just pixels" until your program says where the sprites are.

## Textures from PNG files

### The hints and the generated assets

You declare a texture in the source with the `#texture` hint ([chapter 4](04-the-build-pipeline.md)). The three textures of this chapter's programs are declared once, in the header they all include, `gfx.h`:

```c
#texture TEX_SHEET "assets/sheet.png"      // 128 x 96: coin frames, a ship, an arrow, a box, a glow
#texture TEX_TILES "assets/tiles.png"      //  64 x 64: sixteen 16 x 16 tiles
#texture TEX_FONT  "assets/font.png"       // 224 x 72: forty-two glyphs of 16 x 24
```

`TEX_SHEET`, `TEX_TILES` and `TEX_FONT` become **macros for the texture indexes**, 0, 1 and 2, in order of appearance (the same file twice keeps its index). The same lines write the ROM definition, in the same order, so the macro and the cartridge always agree:

```xml
    <textures>
        <texture path="sheet.vtex" />
        <texture path="tiles.vtex" />
        <texture path="font.vtex" />
    </textures>
```

and `Make.sh` converts each PNG to a `.vtex` with `png2vircon` before `packrom` packs them (other image formats go to the community converter [MEDIAtoVIRCON](04-the-build-pipeline.md#other-media-formats-mediatovircon)). Use the macros, never the bare numbers: reordering the hints then cannot break the drawing.

The PNGs come from [`make_assets.py`](examples/ch07-graphics/make_assets.py), a short Python script (PIL) that paints them and is committed with its output, so that the pictures are reproducible and you can see what a "sheet" is:

![The sprite sheet: eight frames of a spinning coin, a ship, an arrow, a white box and a glow, on a 4 by 3 grid of 32 by 32 cells](images/ch07-regions.png)

The left of this screenshot is the sheet itself, drawn as one big region; on the right are its twelve regions, each drawn at its id. Alpha matters: the transparent pixels of the PNG stay transparent on screen, and the glow has a soft alpha gradient.

### Size limits

- A texture is **at most 1024 x 1024** pixels; `packrom` refuses a larger one ("texture size is larger than allowed by Vircon32 GPU").
- **Power-of-two sizes are not required.** `png2vircon` stores the PNG at its own width and height (the sheet is 128 x 96, the font 224 x 72). The GPU keeps every texture as a full 1024 x 1024 image with your picture in the top-left corner and transparent pixels elsewhere, so a region outside your picture simply draws nothing.
- **256 textures** per cartridge, **4096 regions** per texture.
- Each pixel is a 32-bit word, so a 1024 x 1024 texture is 4 MB of ROM; the cartridge's size is the limit you will meet first. Pack small images together on a sheet.

### Selecting a texture

`select_texture( TEX_SHEET )` makes the texture the one that the region ports and the draw commands refer to. `get_selected_texture()` reads it back, and `select_texture( -1 )` selects the BIOS texture. An id that is not an existing texture is **ignored** (the old selection stays), so a typo draws from the wrong texture rather than failing.

## Regions and hotspots

### Defining a region

A region is six numbers: the rectangle's corners in the texture (**inclusive**, so a 32-pixel cell is `0..31`) and the **hotspot**. `define_region` sets them on the *currently selected* region of the *currently selected* texture, so defining is always three steps: pick the texture, pick the region number, define it:

```c
select_texture( TEX_SHEET );
select_region( 8 );
define_region( 0, 64, 31, 95,      // min x, min y, max x, max y
               16, 80 );           // hotspot x, y: in texture coordinates, not relative to the region
```

Two shorter forms set the hotspot for you:

| Function | Hotspot |
|---|---|
| `define_region( min_x, min_y, max_x, max_y, hotspot_x, hotspot_y )` | as given |
| `define_region_topleft( min_x, min_y, max_x, max_y )` | the top-left corner, `(min_x, min_y)` |
| `define_region_center( min_x, min_y, max_x, max_y )` | the middle, `( (min_x + max_x) / 2, (min_y + max_y) / 2 )` in integer arithmetic |
| `set_region_hotspot( x, y )` | changes only the hotspot of the selected region |
| `define_region_matrix( first_id, min_x, min_y, max_x, max_y, hotspot_x, hotspot_y, columns, rows, gap )` | defines `columns x rows` regions with consecutive ids, all of the size of the first one, laid out row by row with `gap` pixels between them; the hotspot keeps the same place in each |

Region numbers are 0 to 4095 and belong to the texture: region 5 of texture 0 and region 5 of texture 1 are different regions, and each keeps its definition while you work with another. **Cartridge regions have no defined contents at start-up**: define them before the first draw. The BIOS texture's regions are the exception ([text](#the-bios-font)).

Regions are only data. The same pixels can be several regions, and regions may overlap, which is how you get the same picture with two different hotspots.

### The hotspot

The **hotspot** is the point of the region that is placed on the **drawing point** when you draw it, and the point that **zoom and rotation turn around**. It decides where the sprite sits and how it moves when it turns. [`hotspot.c`](examples/ch07-graphics/hotspot.c) defines three regions on the same ship pixels and draws each at the same point, marked with a red cross, plain on top and rotated 45 degrees below (the ship is also enlarged three times so that it is easy to see):

![The ship drawn with its hotspot at the centre, at the top left and at the nose; below, the same turned 45 degrees clockwise around the red cross](images/ch07-hotspot.png)

- **Centre**: the ship sits around the point, and turns on the spot. This is what you want for something whose position is its middle: a ship, a ball, a coin.
- **Top left**: the cross is at the region's top-left corner, so the sprite hangs down and to the right of the point. This is the natural hotspot for tiles and anything laid out on a grid, and what `define_region_topleft` gives.
- **Nose**: the sprite sits behind the point and turns around its tip, like a hand of a clock. The arrow in the sheet has its hotspot at its tail for the same reason (`set_region_hotspot`).

Pick the hotspot for the *movement*, not for the picture. A character whose feet are the hotspot can be placed on the ground with `y = ground`; a rotating sprite needs its pivot there.

> [!NOTE]
> `define_region_center` uses integer arithmetic on pixel coordinates, so on a 32-pixel cell it chooses pixel 15 (`(0 + 31) / 2`), not 16. The sprite is half a pixel off true centre; with nearest-neighbour drawing nobody sees it, but if you want exactly 16, call `define_region` with `x + 16`.

### A region table for a sprite sheet

A sheet is a grid of cells, and the region of cell `n` follows from `n` by arithmetic, so a sheet is best defined **in a loop**, with the region numbers named by an enum. This is `gfx.h`:

```c
// the regions of the sheet: cell n of the 4 x 3 grid of 32 x 32 cells is region n
enum SheetRegion
{
    R_COIN0, R_COIN1, R_COIN2, R_COIN3, R_COIN4, R_COIN5, R_COIN6, R_COIN7,
    R_SHIP, R_ARROW, R_BOX, R_GLOW,
    R_PIXEL,                                // one white pixel of the box, for rectangles
    SHEET_REGION_COUNT
};

#define COIN_FRAMES     8
#define SHEET_COLUMNS   4
#define CELL_SIZE       32

// defines every region of the sheet; call it once, before the first draw
void define_sheet_regions( void )
{
    select_texture( TEX_SHEET );

    // the 12 cells of the grid: each region is a cell, with its hotspot at the centre
    for( int id = R_COIN0; id <= R_GLOW; id++ )
    {
        int x = ( id % SHEET_COLUMNS ) * CELL_SIZE;
        int y = ( id / SHEET_COLUMNS ) * CELL_SIZE;
        select_region( id );
        define_region_center( x, y, x + CELL_SIZE - 1, y + CELL_SIZE - 1 );
    }

    // the arrow turns around its tail: the hotspot is the tail, not the centre
    select_region( R_ARROW );
    set_region_hotspot( 33, 79 );

    // a region of one pixel, taken from inside the white box
    select_region( R_PIXEL );
    define_region_topleft( 70, 70, 70, 70 );
}
```

Three things to take from it. The **enum** gives every region a name and keeps the numbers in step with the sheet (`R_COIN0 + i` is frame `i` of the coin, which the [animation](#animation-by-cycling-regions) uses). The **loop** replaces twelve hand-written `define_region` calls, and a region that does not follow the pattern (the arrow's hotspot, the one-pixel region) is a line after it. And a **region table in code** costs nothing in the cartridge: the numbers become instructions, executed once at start-up.

When every cell has the same size and the same hotspot position, `define_region_matrix` is the loop already written. The tile set and the font use it:

```c
void define_tile_regions( void )
{
    select_texture( TEX_TILES );
    define_region_matrix( 0,                              // the first region id
                          0, 0, 15, 15,                   // the first tile: min x, min y, max x, max y
                          0, 0,                           // its hotspot
                          4, 4,                           // 4 x 4 tiles
                          0 );                            // no gap between them
}
```

Tile `n` of the 4 x 4 grid is region `n`, with its hotspot at its top left, so drawing a tile at `(column * 16, row * 16)` puts it exactly in its cell.

### Selecting a region, and what resets it

`select_region( id )` picks the region that the next draw uses. The selected region is **one port for all textures**, and several helpers change it behind your back:

- `print_at` selects texture -1 and a region per character, and restores only the **texture**, not the region.
- Any helper of yours that draws something else (a rectangle, a tile) selects its own region.

So **select the texture and the region again before every draw**. The calls cost a few cycles each, and hours of confusion are not worth the saving. `hotspot.c` has a good example: it draws a cross-hair with rectangles between the plain and the rotated draw, and the rotated one vanishes until `show` selects the region again (the rectangle helper also resets the scale, so the scale is set again too).

## Drawing

### The four draw commands

There are four draw commands, from the cheapest to the dearest, and a `_at` form of each that sets the drawing point first:

| Function | Uses | Also available as |
|---|---|---|
| `draw_region()` | the drawing point | `draw_region_at( x, y )` |
| `draw_region_zoomed()` | the point and the **scale** | `draw_region_zoomed_at( x, y )` |
| `draw_region_rotated()` | the point and the **angle** | `draw_region_rotated_at( x, y )` |
| `draw_region_rotozoomed()` | the point, the scale **and** the angle | `draw_region_rotozoomed_at( x, y )` |

The settings they read come from `set_drawing_point( x, y )`, `set_drawing_scale( sx, sy )` and `set_drawing_angle( radians )`, with matching `get_` functions. The point is in screen pixels, from the top-left, y growing **down**; the scale and the angle are **floats** (an `int` argument is converted); and a command **ignores the settings it does not use**: `draw_region_at` draws at natural size and straight even if a scale and angle are set.

### Zoom, rotation and flipping

[`transforms.c`](examples/ch07-graphics/transforms.c) draws the same ship every way:

![Twelve ships: the four commands, zoom 2 and 0.5, a 30 degree rotation, flips with negative scales, and a row showing which setting each command ignores](images/ch07-transforms.png)

- **Zoom** multiplies the region's width and height, independently for x and y, **around the hotspot**. A scale of 2 draws a 64 x 64 ship, 0.5 a 16 x 16 one. Scaling is nearest-neighbour: the pixels get bigger, not smoother, which suits pixel art. The scale may be fractional and may differ in x and y (that is how a one-pixel region becomes a rectangle, [below](#rectangles)).
- **Rotation** is in **radians**, and because y grows downward, a growing angle turns **clockwise**. `pi / 6` is 30 degrees (`pi` is a macro in `math.h`). Rotation too is around the hotspot, so the hotspot is the pivot ([above](#the-hotspot)). To point something along a direction, use `atan2( dy, dx )`: with the ship drawn pointing right, that is its angle. The ship's picture points right on purpose, since angle 0 is "no turn".
- **Flipping** is a **negative scale**: `-1` in x mirrors left to right, `-1` in y top to bottom, both is a half turn. It flips around the hotspot, so a flipped sprite stays at its place when the hotspot is at the centre; with a top-left hotspot it flips *into* the area to the left (or above) of the point, and you adjust the position. The other way to mirror is a region with `min` larger than `max` on that axis ([the reference](../asmref.md#gpu-textures-and-regions)), which costs nothing at draw time; the sign of the scale is simpler when the direction changes during the game.
- Rotation and zoom together is `draw_region_rotozoomed_at` after setting both. The scale is applied first, then the rotation.

Use the **cheapest command that gives the picture**: plain draws are cheaper in GPU pixels than zoomed, and zoomed than rotated ([the costs](#what-each-command-costs)).

### Animation by cycling regions

An animation is a row of regions and a counter: the frame to show is `first_region + ( time / frames_per_step ) % frame_count`. The coin of the sheet has eight frames in regions `R_COIN0` to `R_COIN7`. [`anim.c`](examples/ch07-graphics/anim.c):

```c
#define FRAMES_PER_STEP  6               // screen frames per animation frame: 10 animation frames a second

int step = ( elapsed / speeds[ i ] ) % COIN_FRAMES;       // one of three speeds
select_texture( TEX_SHEET );
select_region( R_COIN0 + step );
draw_region_at( 100 + i * 100, 160 );

// out of step: each coin starts a frame later than the one before
int step = ( elapsed / FRAMES_PER_STEP + i ) % COIN_FRAMES;
```

![The eight coin frames in a row; the coins below show different frames at three speeds, and a row of coins out of step with each other](images/ch07-anim.png)

Time is the **frame counter, in frames** (`elapsed` is a difference of `get_frame_counter()`, as in [chapter 6](06-game-loop-and-timing.md#frames-not-seconds)). The divisor is the animation's speed: dividing by 6 shows each frame for six screen frames, ten animation frames a second. A state change that restarts an animation (a jump, an attack) stores the frame it began on and counts from it. Giving each object an *offset* is what makes a crowd of identical coins not spin in lockstep.

## Colour

Colours are words `0xAABBGGRR`: alpha in the top byte, then blue, green, red ([colour format](../asmref.md#gpu-color-binary-format)), which is why red is `0xFF0000FF`. `video.h` has `color_white`, `color_red`, `color_black` and a dozen more, `make_color_rgb( r, g, b )` and `make_color_rgba( r, g, b, a )` (0 to 255 each), `make_gray( v )` and `get_color_red()` and its siblings to take a colour apart. `clear_screen( color )` paints the whole screen with a colour.

### Tint and fading: the multiply colour

`set_multiply_color( color )` multiplies every pixel the GPU draws by this colour, channel by channel, **including alpha**. White (`0xFFFFFFFF`, the default) changes nothing, so it is the value to restore. The effect:

- a **tint**: multiply by red and only the red of the picture survives; one white sprite can be drawn in any colour (that is how the font texture of [below](#a-font-of-your-own) is painted, and why it is drawn white);
- **darkening**: a gray (`make_gray( 128 )`) halves every channel;
- **fading and translucency**: an alpha under 255 (`0x80FFFFFF`) draws the sprite half transparent.

```c
set_multiply_color( color );
set_drawing_scale( 2, 2 );
draw_region_zoomed_at( x, y );
set_multiply_color( color_white );       // the next draw expects the neutral value
```

### Blending modes

The **blending mode** says how a drawn pixel combines with the pixel already on the screen ([the formulas](../asmref.md#blending)). `set_blending_mode` takes one of three constants, and the mode stays until you change it:

| Mode | Result | Use |
|---|---|---|
| `blending_alpha` (the default) | the source over the screen, by its alpha | ordinary sprites, translucent panels |
| `blending_add` | screen **plus** source | light: glows, flashes, fire, lasers |
| `blending_subtract` | screen **minus** source | shadows, darkening, negative effects |

[`color.c`](examples/ch07-graphics/color.c) shows the multiply colour (top) and the same orange glow drawn in each mode over three bands of different brightness (middle):

![Top: a ship in white, red, green, dim gray and half transparent over a red stripe. Middle: an orange glow drawn with alpha, add and subtract over three bands. Bottom: solid, translucent and outline rectangles](images/ch07-color.png)

Add brightens and clips to white; subtract carves a dark hole (in the blue band it takes the *orange*, leaving the blue part deeper). Always put the mode back to `blending_alpha` after the effect, as `glow_in` does: a forgotten `blending_add` makes everything after it glow.

> [!WARNING]
> `clear_screen` is a full-screen rectangle drawn with the *active* blending mode. With a translucent clear colour, or with add or subtract active, it blends with the previous frame instead of replacing it. Clear in `blending_alpha` with an opaque colour unless you want that trail.

### Rectangles

There is no "fill rectangle" command. You make one from a region: a **region of one pixel** (the sheet's `R_PIXEL` is one white pixel inside the white box), **stretched** to the rectangle's size with the zoom and painted with the multiply colour. This is the whole helper, from `gfx.h`:

```c
void fill_rect( int x, int y, int w, int h, int color )
{
    select_texture( TEX_SHEET );
    select_region( R_PIXEL );
    set_multiply_color( color );
    set_drawing_scale( w, h );
    draw_region_zoomed_at( x, y );

    // leave the GPU as everyone else expects to find it
    set_multiply_color( color_white );
    set_drawing_scale( 1, 1 );
}
```

The pixel's hotspot is its top-left corner, so `(x, y)` is the rectangle's top-left. Any alpha in the colour gives a translucent panel, and frames and lines are a few thin rectangles (`frame_rect` is four). Because the helper restores the scale and the colour it can be called anywhere; it does change the selected texture and region, as every drawing helper does.

> [!TIP]
> A cartridge with no texture of its own can still draw rectangles: the BIOS texture (`-1`) already has one. Its region **256** is a single white pixel, next to the 256 characters of the font (regions 0 to 255). `select_texture( -1 ); select_region( 256 );` in place of the first two lines of `fill_rect` gives the same rectangles, and keeps working in a program that has no sprite sheet yet. The BIOS defines that region at start-up; leave it as it is, since other code (or a library) may rely on it.

## Text

### The BIOS font

Text needs no assets. The BIOS texture (-1) holds a font whose **region number is the character code**, each glyph **10 x 20 pixels**, already defined when your cartridge starts ([BIOS text](../asmref.md#bios-text)). `print_at( x, y, text )` from `video.h` is that and nothing else: it selects texture -1, draws one region per character advancing x by `bios_character_width` (10), starts a new line at a `'\n'` (y advances by `bios_character_height`, 20), and selects the previous texture again. There is also `print( text )`, which prints at the current drawing point.

Characters 32 to 126 are ASCII; the rest are accented letters and symbols. [`text.c`](examples/ch07-graphics/text.c) draws every glyph of the font on its right:

![The BIOS font table on the right; on the left, print_at with a line break, numbers, centred and enlarged text and the font texture in three colours](images/ch07-text.png)

`print_at` costs a draw per character, about 60 to 80 CPU cycles each and 200 GPU pixels each (10 x 20), so a screenful of text is not free ([chapter 6](06-game-loop-and-timing.md#measuring-with-the-cycle-counter) measured it). Text is drawn with the current multiply colour, so `set_multiply_color` before `print_at` colours it, and the BIOS glyphs are white-on-transparent so the tint is exact.

### Numbers, centring and enlarging

`print_at` prints strings. To print a number make a string first with `itoa( value, buffer, base )` from the stock `string.h` (base 2 to 16; only base 10 is signed; **no check of the buffer's size**, so give it 16 words, enough for any 32-bit number and a sign):

```c
int score = 12450;
char number[ 16 ];
itoa( score, number, 10 );
print_at( 8, 56, "Score: " );
print_at( 8 + 7 * bios_character_width, 56, number );     // after the 7 characters of the label
itoa( score, number, 16 );                                 // base 16: 30A2
```

`draw_int( x, y, label, value )`, from chapter 6's `hud.h`, joins a label and a number with `strcpy`, `itoa` and `strcat` for the common case. Because the font is **fixed width**, layout is arithmetic: a string of `n` characters is `n * 10` pixels wide, and that gives **centred text**, from `gfx.h`:

```c
void print_centered( int y, char* text )
{
    int x = ( screen_width - strlen( text ) * bios_character_width ) / 2;
    print_at( x, y, text );
}
```

(For text with `'\n'`, centre each line yourself.) Larger text is the same glyphs drawn **zoomed**: select the region of each character and `draw_region_zoomed_at`, advancing by `10 * scale`. `print_scaled( x, y, text, scale )` in `gfx.h` does it; a whole-number scale keeps the pixels square, and each glyph costs as a zoomed draw.

### A font of your own

A font is a sheet whose regions are glyphs, and "printing" is the draw loop of `print_at` with your texture. The `font.png` of this chapter holds 42 glyphs (digits, capitals, `: - + ! .`) of 16 x 24 pixels on a grid of 14 columns, in the order of the string `FONT_CHARS`; `define_region_matrix` makes the regions, and the **index of a character in that string is its region**:

```c
#define FONT_CHARS   "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ:-+!."
#define FONT_ADVANCE 16

// the region of a character in the font texture: its index in FONT_CHARS, or -1 if the font lacks it
int font_region( char c )
{
    char chars[] = FONT_CHARS;
    for( int i = 0; chars[ i ] != 0; i++ )
        if( chars[ i ] == c )
            return i;
    return -1;
}

// text in the font texture (capitals, digits and : - + ! . only); a space or an unknown character is a gap
void font_text( int x, int y, char* text, int color )
{
    select_texture( TEX_FONT );
    set_multiply_color( color );
    while( *text )
    {
        int region = font_region( *text );
        if( region >= 0 )
        {
            select_region( region );
            draw_region_at( x, y );
        }
        x += FONT_ADVANCE;
        text++;
    }
    set_multiply_color( color_white );
}
```

Mapping through a string keeps the font file and the code in step: to add a glyph, add it to the PNG and to the string. The glyphs are painted white, so the colour argument tints them (the three coloured lines in the screenshot are one font). This font is fixed width too; a proportional font needs a table of widths per glyph, an array indexed by region. Numbers use `itoa` again (`font_number`).

## Drawing order and layers

There is no depth buffer and no sorting: **the last thing drawn is on top.** The order of your draw calls *is* the layering. [`layers.c`](examples/ch07-graphics/layers.c) draws three squares in two orders, and a small scene in layers:

![Three overlapping squares drawn red, green, blue, and again blue, green, red; and a scene of ground tiles, a coin, a ship, an additive glow and a translucent HUD bar](images/ch07-layers.png)

The scene is the usual order, back to front: **background** (the clear or a tile map), **things on the ground**, **characters**, **effects** (glows, in `blending_add`), **HUD** (text and panels, so nothing covers them). Keep `draw()` structured this way, one function per layer, and layering bugs become one-line fixes. When objects must overlap in a depth that changes (a character walks behind a tree), sort the *table* by y before drawing, or draw in two passes.

## Sprites as structs and arrays

A game has many things to draw, each with the same kind of data: a position, a region, a size, an angle, a colour. In C that is a **struct and an array of them**, the layout [chapter 5](05-c-on-vircon32.md#structs-and-arrays) recommends: the update and draw loops are plain `for` loops over the table, and the cost per sprite is a few words. `sprite.h`:

```c
// everything needed to draw one thing and move it: where, which region, how big, how turned, what colour
typedef struct
{
    int   x, y;               // the drawing point, in pixels
    int   vx, vy;             // speed, pixels per frame
    int   region;             // region of TEX_SHEET; for animated sprites the first frame
    int   frames;             // 1 for a still picture, else the number of consecutive regions to cycle
    int   step_frames;        // screen frames per animation frame
    float scale;              // 1.0 is natural size; negative flips
    float angle;              // radians, clockwise
    float spin;               // change of angle per frame
    int   color;              // multiply color
    int   visible;            // 0 skips the sprite
} Sprite;

#define MAX_SPRITES 64

Sprite sprites[ MAX_SPRITES ];
int    sprite_count = 0;
```

`add_sprite( x, y, region, frames )` fills the next slot with defaults (scale 1, angle 0, white) and returns its index; `move_sprite( s )` adds the speed to the position and the spin to the angle. The draw function picks the animation frame from the time and the **cheapest command** for what the sprite needs:

```c
void draw_sprite( Sprite* s, int now )
{
    if( !s->visible )
        return;

    int region = s->region;
    if( s->frames > 1 )
        region += ( now / s->step_frames ) % s->frames;

    select_texture( TEX_SHEET );
    select_region( region );
    set_multiply_color( s->color );

    int turned = ( s->angle != 0 );
    int sized  = ( s->scale != 1 );
    set_drawing_scale( s->scale, s->scale );
    set_drawing_angle( s->angle );

    if( turned && sized ) draw_region_rotozoomed_at( s->x, s->y );
    else if( turned )     draw_region_rotated_at( s->x, s->y );
    else if( sized )      draw_region_zoomed_at( s->x, s->y );
    else                  draw_region_at( s->x, s->y );

    set_multiply_color( color_white );
}
```

It passes a **pointer** to the table entry (`Sprite* s`), so nothing is copied, and it sets *every* setting it needs, so it works whatever the last draw left behind. [`sprites.c`](examples/ch07-graphics/sprites.c) fills the table with twelve bouncing coins and two arrows, and its loop is the shape of every game:

```c
for( int i = 0; i < sprite_count; i++ )         // update
    move_sprite( &sprites[ i ] );
...
clear_screen( make_color_rgb( 20, 24, 40 ) );   // draw
for( int i = 0; i < sprite_count; i++ )
    draw_sprite( &sprites[ i ], now );
```

![Twelve coins in different animation frames and two turning arrows, one enlarged, one yellow and one cyan](images/ch07-sprites.png)

> [!WARNING]
> Do not name a struct field `frame_time`: `time.h` defines it as a **macro** (one frame in seconds), and the field's declaration fails with a baffling "declaration does not declare anything". The struct above uses `step_frames`. The same goes for `frames_per_second` and the names in `video.h` such as `screen_width`.

## The pixel budget

The GPU does not draw an unlimited number of pixels per frame. It has a **budget of nine screens**: 9 x 640 x 360 = **2,073,600 pixels** per frame, refilled at each frame start ([the reference](../asmref.md#gpu-pixel-budget)). Every command spends from it, and when it reaches zero, **that draw and every later draw in the frame are dropped**: nothing is drawn, nothing is reported to the program, and the picture simply lacks them.

### What each command costs

| Command | Cost in pixels |
|---|---|
| a draw | the region's width x height (clipped to the size of the screen) |
| a **zoomed** draw | the *scaled* size, times 1.15 |
| a **rotated** draw | the size, times 1.25 |
| **rotozoomed** | the scaled size, times 1.40 |
| `clear_screen` | half a screen: **115,200** |

Cost is for the region's size, **whether or not it is on screen**: a sprite far outside the picture still pays, so do not draw what you can see is off-screen. Some figures: a BIOS glyph is 200 pixels, a 32 x 32 coin 1,024, a 16 x 16 tile 256, so a full map of 40 x 23 tiles costs 235,520, 11% of the budget. A 160 x 160 rectangle drawn with the stretched one-pixel region costs 160 x 160 x 1.15 = **29,440**, and a full-screen one 265,000: **the dear things are the big things**, big rectangles, big zoomed sprites and full-screen layers. A game of small sprites runs out of CPU cycles long before pixels; a game with many full-screen layers or large translucent panels can run out of pixels first.

### Measuring it and exceeding it

`video.h` has no function for the remaining budget, but it is one port, `GPU_RemainingPixels`, and a function that reads it is a one-line `asm` block like the ones in `video.h` (from `gfx.h`):

```c
// pixels the GPU can still draw this frame (-1 once it has run out): a read of GPU_RemainingPixels
int get_remaining_pixels( void )
{
    asm
    {
        "in R0, GPU_RemainingPixels"
    }
}
```

[`budget.c`](examples/ch07-graphics/budget.c) draws `count` translucent 160 x 160 rectangles (UP and DOWN change `count`) after a clear, reads the remaining pixels, and then draws its HUD **last**. With 60 rectangles the expected cost is 115,200 for the clear plus 60 x 29,440, which is 1,881,600, and the GPU agrees to the pixel:

![budget.c with 60 rectangles: the HUD says expected cost 1881600 and remaining pixels 192000](images/ch07-budget-ok.png)

2,073,600 - 1,881,600 = 192,000 left. Fifteen presses of UP later, 75 rectangles ask for more than there is:

![budget.c with 75 rectangles: the panel of text has disappeared, and the last rectangles are missing](images/ch07-budget-over.png)

The HUD is gone: those were the last draws, so they were the dropped ones. Nothing signalled it, and the program's own cycle count is unaffected. From outside, **`v32orun -g` reports the dropped draws**: the `STATUS` line ends with `gpu_dropped=`, and says when it began:

```sh
$ v32orun --bios StandardBios.v32 --cart bin/budget.v32 -f 400 -g -p "300:Up=1;301:Up=-1;304:Up=1;305:Up=-1;..." | grep ^STATUS
STATUS FRAMES_EXHAUSTED frames=400 cycles=2483831 ip=20000390 overruns=0 gpu_dropped=7228 (in 83 frames, first F317: over the GPU's 9-screen pixel budget)
```

The run with 60 rectangles and no presses ends with `gpu_dropped=0`, and so do all the other programs of this chapter. `-g` also logs every GPU command with the computed rectangle, which helps for the question "what did frame N draw":

```text
F300 GPU ClearScreen color=FF141414
F300 GPU DrawZoomed tex=0 reg=12 pt=(0,0) sx=160 sy=160 ang=0 mul=5AC82828 blend=20 src=(70,70)-(70,70) hot=(70,70) SCREEN=(0.00,0.00 160.00x160.00)
```

In a game, the remedy is the cost table: fewer or smaller draws, no draws of what is off-screen, a smaller clear-and-redraw (a tile map that fills the screen needs no `clear_screen`, saving 115,200), and **draw the important things first**, so that when the budget fails what is lost is a decoration and not the HUD. `get_remaining_pixels()` read at the end of a frame during development shows how close you are.

## A complete demo: coins

[`demo.c`](examples/ch07-graphics/demo.c) puts the chapter together: a tile-map background computed by a hash (no map data), a table of sprites (a ship enlarged 1.5 times that **turns to the way it flies** with `atan2`, ten coins that spin out of step), an additive flash where a coin is collected, a translucent HUD panel, the score in the font texture and a hint in the BIOS font. The D-pad flies the ship ([chapter 8](08-input.md) covers input properly). The heart of it:

```c
void draw( int now )
{
    draw_map();                                              // ground: no clear needed

    for( int i = SHIP + 1; i <= COINS; i++ )                 // things on the ground
        draw_sprite( &sprites[ i ], now );
    draw_sprite( &sprites[ SHIP ], now );                    // the ship above the coins

    if( flash > 0 )                                          // effects: an additive glow
    {
        set_blending_mode( blending_add );
        select_texture( TEX_SHEET );
        select_region( R_GLOW );
        set_multiply_color( make_color_rgb( 255, 220, 120 ) );
        set_drawing_scale( 3 + flash * 0.2, 3 + flash * 0.2 );
        draw_region_zoomed_at( flash_x, flash_y );
        set_multiply_color( color_white );
        set_drawing_scale( 1, 1 );
        set_blending_mode( blending_alpha );
        flash--;
    }

    // the HUD: a translucent panel, the score in the font texture, a hint in the BIOS font
    fill_rect( 0, 0, screen_width, 34, make_color_rgba( 0, 0, 0, 150 ) );
    font_text( 8, 5, "SCORE", color_white );
    font_number( 8 + 6 * FONT_ADVANCE, 5, score, color_yellow );
    print_at( screen_width - 21 * bios_character_width - 8, 8, "D-pad: fly over coins" );
}
```

![The coins demo: a tile-map field with water at the lower left, spinning coins, the ship pointing right, and a HUD bar with the score](images/ch07-demo.png)

Build and run it as always:

```sh
$ python3 make_assets.py
$ v32cc demo.c -o obj/demo.asm --rom-xml obj/demo.xml && ./Make.sh
```

A frame of the demo costs about **73,700 CPU cycles** (29% of 250,000, measured with `v32orun -b`) and issues about 960 draw commands, nearly all of them tiles, which is why a map that is drawn in full every frame is the first thing to optimize in a bigger game: draw only the tiles on screen (this one fills the screen), or build the map from fewer, larger regions. The GPU side is comfortable: 920 tiles x 256 = 235,520 pixels, a few sprites and a panel, about 13% of the budget, and `gpu_dropped=0`.

## Common pitfalls

- **A setting left behind.** The multiply colour, scale, angle, blending mode, texture and region are sticky. A helper that changes one must restore it, or every draw must set what it needs ([`draw_sprite`](#sprites-as-structs-and-arrays) sets them all). Symptoms: everything tinted, everything huge, everything rotating, everything glowing.
- **Drawing with an undefined region.** A cartridge region has no contents until you define it: a forgotten `define_all_regions()` draws nothing, or garbage. The BIOS font is the exception.
- **Selecting the region before the texture.** The region port is global, and the texture decides which table it indexes. Always: texture, region, draw.
- **A helper that changed the region.** `print_at` and every drawing helper select regions. Select again before the next draw.
- **Forgetting the hotspot's meaning.** A sprite that is "off by half its size" has a top-left hotspot where you wanted a centre; a sprite that swings around when it turns has its hotspot off-centre.
- **Hotspot in the wrong coordinates.** `define_region`'s hotspot is in *texture* pixels, not relative to the region: a region at `(32, 64)` with hotspot `(16, 16)` has its hotspot far outside it.
- **Not clearing.** The previous picture is gone, and a frame that does not clear and draws less shows what the GPU holds from before. Clear first, or cover the whole screen.
- **A dropped HUD.** If the last things on screen disappear, check the budget: `v32orun -g` and `gpu_dropped`.
- **Off-screen draws cost pixels.** Skip them in your own code.
- **Names that are macros.** `frame_time`, `pi`, `screen_width` and the rest of the headers' `#define`s cannot be field or variable names.

## Summary

- The GPU takes **commands**; there is no framebuffer. Its settings are sticky ports, written by the `video.h` functions.
- **Textures** (up to 1024 x 1024, any size, 256 of them) come from PNGs through `#texture` hints, which also define the index macros; texture -1 is the BIOS texture with the font.
- A **region** is a rectangle of a texture and a **hotspot**; the hotspot is the position and the pivot. Define a sheet's regions in a loop, name them with an enum, use `define_region_matrix` for uniform grids.
- Drawing: `draw_region_at`, `_zoomed_at`, `_rotated_at`, `_rotozoomed_at`; a negative scale flips; angles are radians, clockwise. Cycle regions with a frame counter to animate.
- `set_multiply_color` tints and fades; `blending_alpha`, `_add`, `_subtract` combine with the screen; a one-pixel region stretched makes any rectangle.
- Text is regions: `print_at` with the 10 x 20 BIOS font, `itoa` for numbers, your own font as a texture mapped through a string.
- Draw order is layering. A **struct and an array** with one `draw_sprite` is the shape of an object table.
- The GPU spends **2,073,600 pixels a frame**, a clear 115,200; excess draws are silently dropped, and `v32orun -g` reports `gpu_dropped`.

Next, [chapter 8](08-input.md) reads the gamepad that makes these pictures move.

---

← [6. Game loop and timing](06-game-loop-and-timing.md) · [Index](README.md) · [8. Input](08-input.md) →
