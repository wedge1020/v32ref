**English** | [Español](12-tutorial-scroller.es.md) | [Français](12-tutorial-scroller.fr.md)

# 12. Tutorial: a scroller

Pong had two paddles and a ball, Snake had one growing list on a grid. A **side-scrolling shooter** has a world wider than the screen and *dozens of things that come and go*: shots, saucers, tanks, enemy bullets, explosions. This chapter builds one, **Starfall**, in steps that each compile and run, and spends its words on what plain C makes natural for such a game: **structs and fixed arrays of structs as pools** with an `alive` flag, functions that take a pointer to a pool or to one slot, **constant tables in ROM** for the waves and the tile map, a **camera** that is just a number, **parallax** layers, a **tile map** that is read as data, boxes that overlap, aiming with a **normalised vector**, a sound manager with **music that loops on its own channel and pauses with the game**, and a state machine for the screens.

It is the same game as the [C++](../v32cxx/15-tutorial-scroller.md), [Lua](../v32lua/12-tutorial-scroller.md) and [assembly](../v32as/13-tutorial-scroller.md) scrollers: the numbers, rules, screens, waves, art and sound are agreed in [`starfall.md`](../starfall.md), and the art and sound files are byte for byte the C++ build's. What differs is the shape of the code. It is not a port: there are no classes, no virtual calls and no dynamic allocation, only the data and the functions that work on it.

You need [chapter 6](06-game-loop-and-timing.md) (the frame and the state machine), [chapter 7](07-graphics.md) (regions and drawing), [chapter 8](08-input.md) (the `Pad`) and [chapter 9](09-sound.md) (channels), and the structs and `const` data of [chapter 5](05-c-on-vircon32.md). [Chapter 10](10-tutorial-pong.md) and [chapter 11](11-tutorial-snake.md) built the habits used here (one struct for the state, functions that take a pointer to it, `change_state`) and they are not explained again. The data of the maps and the waves is kept to plain `const` arrays; [chapter 13](13-data-tilemaps-and-saves.md) goes deeper into data in ROM, `embedded` data and tile maps. Everything is in [`examples/scroller/`](examples/scroller/): `scroller1.c` to `scroller8.c` are the steps and [`scroller.c`](examples/scroller/scroller.c) is the finished game.

**What was run.** Every program here was compiled with v32cc `20270101-release`, assembled with v32as `20270101-release`, packed with the official `packrom`, and run on v32sim `20270101-release` with scripted gamepad input (`--input=`), headless, taking screenshots at chosen frames; the pictures below are those screenshots. The sound was checked from v32sim's SPU trace (what was played, on which channel, at which volume, on which frame), not by ear.

## Contents

- [How to read this chapter](#how-to-read-this-chapter)
- [The design](#the-design)
  - [Coordinates and the camera](#coordinates-and-the-camera)
  - [Why pools](#why-pools)
  - [The data model](#the-data-model)
- [The assets](#the-assets)
- [Step 1: the camera and the backdrop](#step-1-the-camera-and-the-backdrop)
- [Step 2: the ground](#step-2-the-ground)
- [Step 3: the ship](#step-3-the-ship)
- [Step 4: shots, and the first pool](#step-4-shots-and-the-first-pool)
- [Step 5: levels as data, waves and drones](#step-5-levels-as-data-waves-and-drones)
- [Step 6: tanks that stand on the ground](#step-6-tanks-that-stand-on-the-ground)
- [Step 7: collisions and damage](#step-7-collisions-and-damage)
- [Step 8: sound and music](#step-8-sound-and-music)
- [Step 9: screens, pause and the end](#step-9-screens-pause-and-the-end)
- [Four lessons in C](#four-lessons-in-c)
- [Checking it against starfall.md](#checking-it-against-starfallmd)
- [What it costs](#what-it-costs)
- [The finished program](#the-finished-program)
- [Build it](#build-it)
- [Ideas to extend it](#ideas-to-extend-it)

## How to read this chapter

| File | What it is |
|---|---|
| `scroller1.c` | step 1: the camera, and two parallax layers |
| `scroller2.c` | step 2: the tile map in ROM, `solid()`, `ground_top()`, drawing only the tiles on the screen; a probe to try them with |
| `scroller3.c` | step 3: the ship |
| `scroller4.c` | step 4: shots, and the pool |
| `scroller5.c` | step 5: `levels.h`, waves, drones |
| `scroller6.c` | step 6: tanks and enemy shots |
| `scroller7.c` | step 7: collisions, damage, explosions, lives, score, HUD: the whole game on one level, without sound |
| `scroller8.c` | step 8: sound and music |
| `scroller.c` | step 9, the finished game: the title, the pause, level 2, the end screen |
| `levels.h` | the two levels: scroll speed and the waves, as `const` tables |
| `art.h`, `pad.h`, `sfx.h`, `sounds.h` | textures and drawing helpers; the `Pad` of [chapter 8](08-input.md); the sound manager of [chapter 9](09-sound.md), adapted; the five sound hints |
| `make_assets.py` | writes the pictures, the sounds and three generated headers |
| `layouts.c` | not part of the game: the small program behind [Four lessons in C](#four-lessons-in-c) |

The steps are cumulative, and a listing is *new or changed* code, cut from the file of that step. Build one as before; `Make.sh` is rewritten for each program, so build and run one step at a time ([chapter 10](10-tutorial-pong.md#how-to-read-this-chapter)):

```sh
$ cd examples/scroller
$ python3 -I make_assets.py                     # only to regenerate assets/: they are committed
$ mkdir -p obj
$ v32cc scroller4.c -o obj/scroller4.asm --rom-xml obj/scroller4.xml && ./Make.sh
$ ls bin
scroller4.v32  scroller4Opt.v32
```

## The design

### Coordinates and the camera

The world is 100 columns of 40-pixel tiles: **4000 pixels wide and 360 high**, which is the screen's height, so there is no vertical scrolling. The **camera** is one `float`: the world x of the screen's left edge. It starts at 0 and moves right by the level's scroll speed every frame until it reaches 4000 - 640 = 3360.

```text
world x:   0                    camera                camera + 640                      4000
           |----------------------|=====================|-------------------------------|
                                   the screen: what is drawn
 screen x = world x - camera       (a thing at world x = camera + 100 is drawn at x = 100)
```

Everything that exists has a **world** position, and the game logic never mentions the screen. Only the drawing code subtracts the camera: `( int )( x - camera )`. That one rule removes a whole class of bugs (a shot that "moves with the camera" and so never arrives), and it makes the camera cheap to change: the ship rides it (its speed is the camera's plus the player's), tanks stand still in the world and the screen slides past them. Positions are floats because the speeds are not whole: the camera moves 1.5 pixels a frame, a tank 0.4. The `(int)` cast at the end of every draw truncates, as the C++ build does.

### Why pools

Shots, drones, tanks, enemy shots and explosions appear and disappear all the time. There is no `malloc` in the stock dialect (and with the C library you would not want one here): the usual answer is a **pool**, a fixed array of structs with an `alive` flag. A new thing takes the first slot that is not alive; a thing that leaves gives its slot back by clearing the flag. The array is allocated once, as part of a struct, and never moves; a loop over it is `for` and an `if( !alive ) continue`.

| Pool | Slots | What happens when it is full |
|---|---|---|
| shots | 24 | the shot is not fired |
| drones | 12 | the rest of the wave is skipped |
| tanks | 6 | the rest of the wave is skipped |
| enemy shots | 12 | the tank does not fire (and tries again next frame) |
| explosions | 12 | the explosion is not drawn (its sound still plays) |

The sizes are the ones of `starfall.md`, and they are guarantees as well as limits: the whole world is **333 words** (`sizeof( World )` is folded into a constant by the compiler) and is cleared by one `memset` at the start of a level.

```mermaid
flowchart TD
    main["main: game_update, game_draw, end_frame"] --> gu[game_update]
    main --> gd[game_draw]
    gu --> up[update_play]
    up --> wu[world_update]
    wu --> cam[camera_update]
    wu --> wv[waves_update]
    wu --> mv["ship / tanks / drones / shots / enemy shots / blasts _update"]
    wu --> co[world_collide]
    gd --> wd[world_draw]
    wd --> dr["backdrop, ground, the pools, ship, HUD"]
```

### The data model

| Thing | Kind | What it holds |
|---|---|---|
| `Ship`, `Shot`, `Drone`, `Tank`, `EnemyShot`, `Blast` | structs | one slot of a pool: `alive`, the position, and what only that kind needs (`hp`, `flash`, `reload`, `age`...) |
| `World` | struct | one level being played: the camera, the level, the score and lives, the phase and its timer, the ship and every pool |
| `Wave`, `Level` | structs in `const` tables | when and what to launch; map, speed, waves |
| `Game` | struct | what outlives a level: the state, the pad, the title's camera, the level number, the pause flag |
| `find_free`, `FREE_SLOT` | function and macro | the first free slot of any pool |
| `*_spawn`, `*_update`, `*_draw`, `*_hit` | functions over `World*` | what a kind does; they never reach for a global |
| `solid`, `ground_top`, `tile_at` | functions over a `TileMap` | the ground as a question |

There is **one struct per kind**, not one struct for everything. A shot is three words and a tank seven; a single fat `Entity` with every member would waste most of its words in every slot and would hide which fields a kind uses. The price is that the five pools cannot share loops, and the lessons at the end say what that costs (little) and where it shows (in `find_free`).

## The assets

The game has two textures and five sounds, made by [`make_assets.py`](examples/scroller/make_assets.py), which is the C++ build's script with only its output changed: `sheet.png` (256 x 256: three terrain tiles, the ship's three flame frames, two drones, two tanks, the two kinds of shot, five explosion frames, the life icon) and `backdrop.png` (640 x 500: the stars, 640 x 360, above the mountains, 640 x 140). All the files are **identical, byte for byte**, to the C++ ones (checked with `cmp`). The script also writes three **generated headers**, so that the pictures and the code cannot drift apart. [`layout.h`](examples/scroller/assets/layout.h) holds the region numbers and the region tables:

```c
#define MAP_ROWS     9        // rows of every map
#define MAP_COLS     100      // columns of every map
#define TILE         40       // a tile is 40 x 40 pixels

#define SHEET_REGIONS 18
enum SheetRegion
{
    R_GRASS = 1,
    R_DIRT = 2,
    R_ROCK = 3,
    R_SHIP0 = 4,
    R_SHIP1 = 5,
    R_SHIP2 = 6,
    R_DRONE0 = 7,
    R_DRONE1 = 8,
    R_TANK0 = 9,
    R_TANK1 = 10,
    R_SHOT = 11,
    R_ENEMYSHOT = 12,
    R_BOOM0 = 13,
    R_BOOM1 = 14,
    R_BOOM2 = 15,
    R_BOOM3 = 16,
    R_BOOM4 = 17,
    R_LIFE = 18
};
```
```c
const RegionDef sheet_regions[ SHEET_REGIONS + 1 ] =
{
    [ R_GRASS ] = { 0, 0, 39, 39, 0, 0 },
    [ R_DIRT ] = { 40, 0, 79, 39, 40, 0 },
    [ R_ROCK ] = { 80, 0, 119, 39, 80, 0 },
    [ R_SHIP0 ] = { 0, 40, 39, 63, 20, 52 },
    [ R_SHIP1 ] = { 40, 40, 79, 63, 60, 52 },
```

The numbers start at 1, as in the C++ build, so entry 0 of each table is unused. A region's hotspot is given in **texture** coordinates, as `define_region` wants it ([chapter 7](07-graphics.md#regions-and-hotspots)): ship 0 is the rectangle (0, 40) to (39, 63) with its hotspot at (20, 52), its centre. Every sprite's hotspot is its centre, so a thing is drawn *at its position*; the terrain tiles' hotspots are their top-left corners. `terrain1.h` and `terrain2.h` hold the maps, one string per row:

```c
const char* const terrain1[ MAP_ROWS ] =
{
    ".........................RRRRRRRRRRRRRRRRRRRRRRRRR.....RRRR.....RR.......RRRRRR.....................",
    "............................RR......................................................................",
```
```text
   ...  (seven more rows of 100 characters: '.' empty, '=' grass, '#' dirt, 'R' rock; the last has the ground)
```

> [!NOTE]
> The sizes are `#define`s (`MAP_ROWS`, `SHEET_REGIONS`...), never `const int`. v32cc, like C, does not accept a `const` object where a constant is needed: `int a[ N ];` or `int b = N * 2;` with `const int N = 4;` is the error *"'N' is a const object, not a constant expression in C: use a #define or an enum constant"* ([chapter 5](05-c-on-vircon32.md#where-the-two-differ), [chapter 16](16-replacing-the-stock-compiler.md#where-the-stock-dialect-and-c-differ)). The stock compiler allowed both; the C++ scroller's comments say the same. `const char* const terrain1[ MAP_ROWS ]` is an array of pointers to strings, all of it `const`, so all of it lives in ROM ([chapter 5](05-c-on-vircon32.md#const-rom-and-where-data-lives)): reading a tile is two loads, `map[ row ][ col ]`.

The headers are the programs' [`art.h`](examples/scroller/art.h) includes: it declares `RegionDef`, includes the generated `layout.h`, and gives `define_regions()` (a loop over each table), `put()` and `put_tinted()` for sprites and `text_at()`, `text_centered()`, `text_right()` and `number_at()` for the BIOS font in any size and colour.

## Step 1: the camera and the backdrop

[`scroller1.c`](examples/scroller/scroller1.c) has a `World` with one member, the camera, and a loop that moves it. Two backdrop layers are drawn at a fraction of the camera: the stars (factor 0.1, top at y = 0) and the mountains (factor 0.35, top at y = 220). The farther away a layer is, the less it moves, which is all that *parallax* is.

```c
// one frame of logic: the camera moves right, and goes back to the start at the end of the world
void world_update( World* w )
{
    w->camera += SCROLL_SPEED;
    if( w->camera >= CAMERA_END )
        w->camera = 0;
}

// draws one backdrop picture, shifted left by its share of the camera. The picture is 640 wide and
// repeats: when the shift is more than 0, a second copy fills the gap on the right
void draw_layer( int region, int top, float factor, float camera )
{
    int offset = ( int )( camera * factor ) % LAYER_W;      // 0 .. 639

    select_texture( TEX_BACKDROP );
    select_region( region );
    draw_region_at( -offset, top );
    if( offset > 0 )
        draw_region_at( LAYER_W - offset, top );
}
```

A picture 640 pixels wide, shifted left by `offset`, leaves a gap of `offset` pixels at its right edge; a second copy drawn at `640 - offset` fills it, and when the offset is 0 nothing needs filling. The offset is the whole-pixel part of `camera * factor`, modulo 640, so it wraps seamlessly: the mountains are drawn from sine waves of whole cycles for exactly that reason. At the end of the world this step starts again from 0, so that you can watch the layers repeat; from step 3 on the camera stops there.

> [!TIP]
> A draw costs the **size of its region**, whether or not it is on screen ([chapter 7](07-graphics.md#the-pixel-budget)). The stars are 640 x 360 and, whenever the offset is not 0, are drawn twice: 460,800 pixels, a fifth of the GPU's budget, for a backdrop. It is the dearest thing in the game and [What it costs](#what-it-costs) measures it.

## Step 2: the ground

[`scroller2.c`](examples/scroller/scroller2.c) adds the tile map and three small functions that turn it into questions.

```c
// the tile character at a column and row of the map; '.' (empty) outside it
char tile_at( TileMap map, int col, int row )
{
    if( col < 0 || col >= MAP_COLS || row < 0 || row >= MAP_ROWS )
        return '.';
    return map[ row ][ col ];
}

// is the world point (x, y) inside a tile that is not empty?
int solid( TileMap map, float x, float y )
{
    return tile_at( map, ( int )x / TILE, ( int )y / TILE ) != '.';
}

// the y of the top of the ground in a column: the first grass tile from the top, or the bottom of the
// world (MAP_ROWS * TILE = 360) when the column has no grass
int ground_top( TileMap map, int col )
{
    for( int row = 0; row < MAP_ROWS; row++ )
    {
        if( tile_at( map, col, row ) == '=' )
            return row * TILE;
    }
    return MAP_ROWS * TILE;
}
```

`solid( x, y )` is "is the world point inside a tile that is not empty", and `tile_at` returns `'.'` outside the map, so nothing is solid beyond the edges. (`( int )x / TILE` truncates toward zero, so a point just left of the map, x = -10, is column 0, not column -1; nothing in the game goes there.) `ground_top( column )` is the y of the first grass tile from the top, the surface of the ground, or 360 for a column without any.

Drawing the ground is the other half. The map is 100 columns, the screen shows 17 (16 whole tiles plus the part of one, whatever the camera's fraction), so the loop covers only those, and skips the empty tiles; it fetches each row's string once, outside the inner loop:

```c
// draws the ground: only the columns that are on the screen, and only the tiles that are not empty
void draw_ground( TileMap map, float camera )
{
    int cam_x = ( int )camera;
    int first = cam_x / TILE;
    int last = first + screen_width / TILE;     // 16 columns further: 17 cover the screen at any offset

    if( last >= MAP_COLS )
        last = MAP_COLS - 1;

    select_texture( TEX_SHEET );
    for( int row = 0; row < MAP_ROWS; row++ )
    {
        const char* line = map[ row ];
        int y = row * TILE;

        for( int col = first; col <= last; col++ )
        {
            char tile = line[ col ];

            if( tile == '.' )
                continue;
            select_region( tile == '=' ? R_GRASS : tile == '#' ? R_DIRT : R_ROCK );
            draw_region_at( col * TILE - cam_x, y );
        }
    }
}
```

The program has a **probe**, the red dot, which the D-pad moves about the screen. The text says whether the point under it is `SOLID` or `EMPTY`, and a life icon sits on the top of the ground in the probe's column:

![Step 2: the ground scrolling by, the probe (a red dot) above the ground, the text EMPTY and GROUND TOP 320](images/ch12-step2-probe.png)

Fly the probe into the grass and the text changes; move it over the low ground and the icon drops to y = 320, one tile above the bottom. This is the only test the rest of the game needs of the map, and `solid` and `ground_top` are all the tank, the shot and the ship ever ask.

## Step 3: the ship

[`scroller3.c`](examples/scroller/scroller3.c) drops the probe for the ship: a struct, a spawn function, an update, five points on its outline that must not be in the ground.

```c
typedef struct
{
    int   alive;            // 1 while it flies
    float x, y;             // the centre, in world pixels
    int   protection;       // frames of protection left: it cannot be hit, and it blinks
    int   anim;             // frame counter of the flame
} Ship;
```
```c
// puts the ship at its starting place, relative to the camera, protected for a while
void ship_spawn( World* w )
{
    w->ship = ( Ship ){ .alive = 1, .x = w->camera + SHIP_START_X, .y = SHIP_START_Y, .protection = SHIP_PROTECTION };
}

// flies the ship: the camera's speed plus the player's, kept inside the screen
void ship_update( World* w, const Pad* pad )
{
    Ship* s = &w->ship;
    int dx, dy;

    pad_direction( pad, &dx, &dy );
    s->x += SCROLL_SPEED + dx * SHIP_SPEED;         // it rides the camera, and moves on top of it
    s->y += dy * SHIP_SPEED;

    if( s->x < w->camera + SHIP_MARGIN_X )                s->x = w->camera + SHIP_MARGIN_X;
    if( s->x > w->camera + screen_width - SHIP_MARGIN_X ) s->x = w->camera + screen_width - SHIP_MARGIN_X;
    if( s->y < SHIP_MIN_Y )                               s->y = SHIP_MIN_Y;
    if( s->y > SHIP_MAX_Y )                               s->y = SHIP_MAX_Y;

    s->anim = ( s->anim + 1 ) % ( SHIP_FRAMES * SHIP_FRAME_TICKS );
    if( s->protection > 0 )
        s->protection--;
}

// is any of five points of the ship's outline inside a solid tile?
int ship_in_terrain( const World* w )
{
    float x = w->ship.x;
    float y = w->ship.y;

    return solid( w->map, x + 18, y ) || solid( w->map, x - 18, y - 8 ) || solid( w->map, x - 18, y + 8 ) ||
           solid( w->map, x, y + 11 ) || solid( w->map, x, y - 11 );
}

// the ship is hit: back to the start, protected. Nothing happens while it is protected.
void ship_hit( World* w )
{
    if( !w->ship.alive || w->ship.protection > 0 )
        return;
    w->hits++;
    ship_spawn( w );
}
```

* **It rides the camera.** Its speed is the scroll speed plus the player's 3 pixels a frame in each direction: with the D-pad released it holds its place on the screen, and with LEFT it drifts back. The limits are 24 pixels from the screen's sides and 20 to 340 vertically. At the end of the world the camera stops and the ship goes on pressing against the right limit.
* **A struct literal as a spawn.** `( Ship ){ .alive = 1, .x = ..., .y = ..., .protection = 120 }` builds the whole struct with every other member zero and copies it over the old one, which is why a respawn forgets the cooldown and the flame frame without a line each. The compiler builds the temporary on the stack, clears it and copies it ([below](#four-lessons-in-c)).
* **Protection** counts down from 120 frames; the ship is drawn only while `( protection / 4 ) % 2 == 0`, so it blinks four frames on, four off, and is always drawn at 0.
* **The ground hurts.** `ship_in_terrain` tests five points (the nose, the two tail corners, the belly and the back), which is the ship's outline rather than its box: it can fly very close to the ground. In this step a hit only counts (`HITS`) and sends the ship back; step 7 makes it a life.

## Step 4: shots, and the first pool

[`scroller4.c`](examples/scroller/scroller4.c) adds the player's shots, and with them the first pool. Taking a slot is the same for every pool, so there is one function for it:

```c
// the index of the first free slot of a pool, or -1 when every slot is alive. A pool is an array of structs
// that each have an `alive` member: `alive` points at the first slot's flag, and the next slot's flag is
// `stride` words further on (a struct's size, which on this machine counts words, is exactly that)
int find_free( const int* alive, int count, int stride )
{
    for( int i = 0; i < count; i++ )
    {
        if( !alive[ i * stride ] )
            return i;
    }
    return -1;
}

// find_free for a whole pool: its first flag, its length and the size of one slot
#define FREE_SLOT( pool )  find_free( &( pool )[ 0 ].alive, sizeof( pool ) / sizeof( ( pool )[ 0 ] ), sizeof( ( pool )[ 0 ] ) )
```

A pool is an array of structs that each have an `alive` member. `find_free` receives the address of the first slot's flag, the number of slots and the **stride**, the distance in words from one slot's flag to the next, which is exactly `sizeof` of a slot, because on this machine `sizeof` counts words ([chapter 5](05-c-on-vircon32.md#the-word-machine)). The macro fills in all three from the array itself, so `FREE_SLOT( w->shots )` is correct for any pool and cannot be given the wrong length. (`sizeof( pool ) / sizeof( ( pool )[ 0 ] )` is folded by the compiler: the call site loads the constants 24 and 3.) The price is that it relies on the layout of the struct: it is a convention, `alive` must be an `int`, and a pool that does not follow it will misbehave without a warning. The plain alternative is one three-line loop per pool; with five pools, the shared one wins.

```c
// launches one of the player's shots from (x, y); with every slot alive it does nothing
void shot_fire( World* w, float x, float y )
{
    int i = FREE_SLOT( w->shots );

    if( i >= 0 )
        w->shots[ i ] = ( Shot ){ .alive = 1, .x = x, .y = y };
}

// moves every shot; one that has left the screen on the right, or is inside the ground, is gone
void shots_update( World* w )
{
    for( int i = 0; i < MAX_SHOTS; i++ )
    {
        Shot* s = &w->shots[ i ];

        if( !s->alive )
            continue;
        s->x += SHOT_SPEED + SCROLL_SPEED;
        if( s->x > w->camera + screen_width + 20 || solid( w->map, s->x, s->y ) )
            s->alive = 0;
    }
}
```

A shot is created with the same compound literal as the ship. It moves `7 + scroll` pixels a frame, faster than the camera, and dies when it passes the screen's right edge by 20 pixels or when its centre is in a solid tile. The ship fires while A is held and its cooldown is 0, a shot every 7 frames, 8.6 a second:

```c
    if( s->cooldown > 0 )
        s->cooldown--;
    if( pad_held( pad, PAD_A ) && s->cooldown == 0 )
    {
        shot_fire( w, s->x + SHIP_MUZZLE_X, s->y );
        s->cooldown = SHIP_COOLDOWN;
    }
```

Drawing skips what cannot be seen. `on_screen` is a two-comparison test, applied before every `put`:

```c
// is something centred at world x, `half` pixels wide on each side, on the screen?
int on_screen( const World* w, float x, float half )
{
    return x + half > w->camera && x - half < w->camera + screen_width;
}

// draws the shots that are on the screen
void shots_draw( const World* w )
{
    for( int i = 0; i < MAX_SHOTS; i++ )
    {
        const Shot* s = &w->shots[ i ];

        if( s->alive && on_screen( w, s->x, SHOT_HALF_W + 4 ) )
            put( R_SHOT, ( int )( s->x - w->camera ), ( int )s->y );
    }
}
```

## Step 5: levels as data, waves and drones

A level is a map, a scroll speed and a list of waves, and the game code should never mention a particular level. [`levels.h`](examples/scroller/levels.h) holds them as `const` tables:

```c
enum Kind { KIND_DRONE, KIND_TANK };

// "When the right edge of the screen (plus a little) reaches world x, launch `count` enemies of this
// kind, the first at x and the others `gap` pixels further right, at height y." A tank ignores y: it
// stands on the ground wherever it is.
typedef struct
{
    int x;
    int kind;
    int count;
    int y;
    int gap;
} Wave;
```

The waves are sorted by x, and each table **ends with a sentinel**, a wave whose x is -1, which no real wave has; so the table needs no length, and a loop can stop at it:

```c
const Wave level1_waves[] =
{
    {  700, KIND_DRONE, 4, 150,  50 },
    { 1000, KIND_DRONE, 3, 120,  60 },
    { 1150, KIND_TANK,  1,   0,   0 },
```
```text
    ...   (ten more waves)
    {   -1, 0,          0,   0,   0 },      // the end of the table
};
```

A level and the table of levels come next:

```c
// one level: its name for the HUD, its map, how fast the camera moves, its waves
typedef struct
{
    const char* name;
    TileMap     map;
    float       scroll;         // camera speed, world pixels per frame
    const Wave* waves;
} Level;

#define LEVEL_COUNT  2

const Level levels[ LEVEL_COUNT ] =
{
    { "SECTOR 1", terrain1, 1.5, level1_waves },
    { "SECTOR 2", terrain2, 2.0, level2_waves },
};
```

Everything is `const`, so it is in ROM: `levels[ 1 ].waves` is a pointer to ROM and `levels[ 1 ].map` a pointer to the second map. Two levels are two rows of data; a third would be another row and its table.

`world_start` clears the world and points it at a level, and the waves are launched as the camera advances:

```c
// launches every wave that is due: the table is sorted, so only the next one needs asking
void waves_update( World* w )
{
    const Wave* wave = &w->level->waves[ w->next_wave ];

    while( wave->x >= 0 && w->camera + screen_width + WAVE_LEAD >= wave->x )
    {
        launch( w, wave );
        w->next_wave++;
        wave = &w->level->waves[ w->next_wave ];
    }
}

// launches the enemies of one wave: `count` of them, `gap` pixels apart, the first at the wave's x
void launch( World* w, const Wave* wave )
{
    for( int i = 0; i < wave->count; i++ )
    {
        float x = wave->x + i * wave->gap;

        if( !drone_spawn( w, x, wave->y ) )
            break;                                  // no free slot: the rest of the wave is skipped
    }
}

// puts the world at the start of a level
void world_start( World* w, int level )
{
    memset( w, 0, sizeof( World ) );
    w->level = &levels[ level ];
    w->map = w->level->map;
    w->scroll = w->level->scroll;
    ship_spawn( w );
}
```

`waves_update` asks only for the **next** wave (the table is sorted), and launches every wave that is due in one frame (two waves of level 2 share x = 2300). `launch` puts `count` enemies `gap` pixels apart and stops at the first pool that is full. A wave is launched when the right edge of the screen plus 60 reaches its x, so its enemies start just beyond the screen.

The drone is the first enemy: a struct with a base height, a phase and an animation counter.

```c
// launches a drone at (x, y). Returns 0, doing nothing, if every slot is alive.
int drone_spawn( World* w, float x, float y )
{
    int i = FREE_SLOT( w->drones );

    if( i < 0 )
        return 0;
    w->drones[ i ] = ( Drone ){ .alive = 1, .x = x, .y = y, .base_y = y, .phase = x * DRONE_PHASE_SKEW };
    return 1;
}

// moves every drone along its wave; one that has fallen behind the camera is gone
void drones_update( World* w )
{
    for( int i = 0; i < MAX_DRONES; i++ )
    {
        Drone* d = &w->drones[ i ];

        if( !d->alive )
            continue;
        d->phase += DRONE_PHASE_STEP;               // before it is used: the first frame is already a step on
        d->x -= DRONE_SPEED;
        d->y = d->base_y + DRONE_AMPLITUDE * sin( d->phase );
        d->anim = ( d->anim + 1 ) % ( DRONE_FRAMES * DRONE_FRAME_TICKS );
        if( d->x < w->camera - 40 )
            d->alive = 0;
    }
}
```

The phase starts at `x * 0.02`, so drones in a line are out of step, and grows by 0.07 each frame *before* it is used; the height is `base_y + 32 * sin( phase )`. `sin` is a single instruction of the machine, the function in `math.h` just wraps it. A drone is gone when it is 40 pixels behind the camera.

## Step 6: tanks that stand on the ground

[`scroller6.c`](examples/scroller/scroller6.c) adds the tank and the tank's shot. Look at the line that matters:

```c
// moves every tank: it follows the ground, fires when it may, and is gone once it is behind the camera
void tanks_update( World* w )
{
    for( int i = 0; i < MAX_TANKS; i++ )
    {
        Tank* t = &w->tanks[ i ];

        if( !t->alive )
            continue;
        t->x -= TANK_SPEED;
        t->y = ground_top( w->map, ( int )t->x / TILE ) - TANK_HALF_H;      // on the ground, every frame
        t->anim = ( t->anim + 1 ) % ( TANK_FRAMES * TANK_FRAME_TICKS );

        if( t->reload > 0 )
            t->reload--;
        if( t->reload == 0 && w->ship.alive && t->x - w->ship.x > TANK_RANGE &&
            t->x > w->camera && t->x < w->camera + screen_width )
        {
            enemy_fire( w, t->x, t->y - TANK_MUZZLE_Y, w->ship.x - t->x, w->ship.y - t->y );
            t->reload = TANK_RELOAD;
        }
        if( t->x < w->camera - 60 )
            t->alive = 0;
    }
}
```

**`t->y = ground_top( ... ) - TANK_HALF_H` runs on every frame.** The tank's height is not stored when it is spawned and left alone; it is *derived* from the map, from the column under the tank, each frame. (`tank_spawn` does not even take a y: the y of a tank in the wave table is ignored.) The reason is in the numbers. The tank moves 0.4 pixels a frame, so it crosses a 40-pixel tile in 100 frames; the ground is a staircase, and wherever it steps up or down by a tile the tank must step with it. A y worked out once at spawn would be right for exactly one column: the tank would hover over a valley and sink into a hill. A y worked out each frame is right wherever the tank is, whatever the map, and the map is data that never needs to be told about tanks. It is the lesson of Snake's tail index again: **do not store what you can compute, when the stored copy has to be kept in step with the thing it came from.** It costs one `ground_top` call per live tank per frame, at most nine tile reads.

![Step 6 in the finished game: a tank on the grass near the bottom edge fires a shot at the ship](images/ch12-play.png)

(The picture is the finished game, frame 500 of the run in [Checking it against starfall.md](#checking-it-against-starfallmd): the tank stands on the ground, a drone weaves above, an explosion is playing, and the tank's shot, the small red dot, is flying toward where the ship was.)

**Aiming.** The tank fires when its reload has run out, the ship is alive, the tank is **more than 100 pixels in front of the ship** (`tank.x - ship.x > 100`: the tank is to the right of the ship), and the tank is on the screen. The shot starts at the tank's muzzle, `( x, y - 14 )`, and flies toward the ship with a **normalised vector**:

```c
// fires an enemy shot from (x, y) in the direction (dx, dy), which need not have length 1
void enemy_fire( World* w, float x, float y, float dx, float dy )
{
    int i = FREE_SLOT( w->enemy_shots );
    float length = sqrt( dx * dx + dy * dy );

    if( i < 0 || length == 0 )
        return;
    w->enemy_shots[ i ] = ( EnemyShot ){ .alive = 1, .x = x, .y = y,
                                         .vx = dx / length * ENEMY_SHOT_SPEED, .vy = dy / length * ENEMY_SHOT_SPEED };
}
```

The vector from tank to ship is `( dx, dy )`; its length is `sqrt( dx*dx + dy*dy )`; dividing by it gives a vector of length 1 that points the same way, and multiplying by 2.5 gives a shot whose **speed is 2.5 pixels a frame whatever the direction**. Without the division a ship 300 pixels away would be shot at by a bullet 300 / 2.5 = 120 times too fast. (The aim is taken from the tank's centre, as in the reference, and the muzzle is only where the shot is drawn from.) A zero-length vector would divide by zero, which on this machine stops the program ([chapter 5](05-c-on-vircon32.md#when-the-cpu-stops-you)), so it is refused first; it cannot happen with a 100-pixel range, but the line is free. The shot has a velocity and no gravity, and dies off the screen, outside 0 to 360, or in a solid tile.

## Step 7: collisions and damage

[`scroller7.c`](examples/scroller/scroller7.c) makes it a game. The file has grown enough to be put in order: starting things, damage, updating, colliding, drawing; each function only calls functions above it, because C has no need of prototypes then.

**Boxes.** Two boxes overlap when the distance of their centres is less than the sums of their half sizes on both axes. The sums are given by the caller as constants, which the compiler adds:

```c
// do two hit boxes overlap? Two centres, and the sums of the two half sizes
int overlap( float ax, float ay, float bx, float by, float half_w, float half_h )
{
    float dx = ax - bx;
    float dy = ay - by;

    if( dx < 0 )
        dx = -dx;
    if( dy < 0 )
        dy = -dy;
    return dx < half_w && dy < half_h;
}
```

**Damage.** Enemies have hit points (drone 2, tank 5) and a hit flash. A hit takes a pointer to the slot, because a copy would change nothing:

```c
// a drone loses hit points and flashes; at none it explodes and its score is paid
void drone_hit( World* w, Drone* d, int damage )
{
    d->hp -= damage;
    d->flash = HIT_FLASH;
    if( d->hp <= 0 )
    {
        d->alive = 0;
        explode( w, d->x, d->y );
        w->score += DRONE_SCORE;
    }
}

// the ship is hit: an explosion, one life less, and either the end or a new start. Nothing happens while the
// ship is protected, or already gone.
void ship_hit( World* w )
{
    if( !w->ship.alive || w->ship.protection > 0 )
        return;

    explode( w, w->ship.x, w->ship.y );
    w->lives--;
    if( w->lives <= 0 )
    {
        w->ship.alive = 0;
        w->phase = PHASE_LOST;
        w->timer = LOST_FRAMES;
        return;
    }
    ship_spawn( w );                                // back to the start position, protected for a while
}
```

At 0 hit points the enemy dies at once: an explosion at its position, the score added. The flash is a **red tint** (`0xFF6060FF`, in the `0xAABBGGRR` order) for four frames, which `draw_enemy` applies with `put_tinted`. The ship, when hit, explodes, loses a life and either respawns, protected, or is gone for good; with no lives left the level is *lost* and 150 frames later the game ends.

**The rules, in order.** `world_collide` follows `starfall.md`: the ship against the ground; each shot against the drones, then the tanks (a shot hits **at most one** enemy, the first it overlaps, and is spent); then, if the ship is alive, the ship against drones, tanks and enemy shots, where the first thing overlapped in each group takes 5 damage (so it dies) and the ship is hit.

```c
// a shot against the enemies: the first drone or tank it overlaps takes one damage, and the shot is spent
void shot_collide( World* w, Shot* s )
{
    for( int i = 0; i < MAX_DRONES; i++ )
    {
        Drone* d = &w->drones[ i ];

        if( d->alive && overlap( s->x, s->y, d->x, d->y, SHOT_HALF_W + DRONE_HALF_W, SHOT_HALF_H + DRONE_HALF_H ) )
        {
            drone_hit( w, d, 1 );
            s->alive = 0;
            return;
        }
    }
    for( int i = 0; i < MAX_TANKS; i++ )
    {
        Tank* t = &w->tanks[ i ];

        if( t->alive && overlap( s->x, s->y, t->x, t->y, SHOT_HALF_W + TANK_HALF_W, SHOT_HALF_H + TANK_HALF_H ) )
        {
            tank_hit( w, t, 1 );
            s->alive = 0;
            return;
        }
    }
}

// all the collisions of a frame, in the order the rules give
void world_collide( World* w )
{
    if( w->ship.alive && ship_in_terrain( w ) )
        ship_hit( w );
    for( int i = 0; i < MAX_SHOTS; i++ )
    {
        if( w->shots[ i ].alive )
            shot_collide( w, &w->shots[ i ] );
    }
    if( w->ship.alive )
        ship_collide( w );
}
```

> [!NOTE]
> The three groups of `ship_collide` are separate loops, as in the C++ reference, so in one frame a ship that touches a drone *and* an enemy shot destroys both, though only the first hit counts (the second finds the ship protected). `starfall.md` says "only the first overlapping thing counts"; the code's behaviour, which the reference defines, is the one here.

**The level's end.** The camera stops at 3360 and the clear starts a 180-frame timer; a lost level starts 150. Both are in the phase and timer of the `World`, and `world_update` ticks the timer first, then moves the camera, then launches waves, moves everything and collides:

```c
// the camera moves right; at the end of the world it stops, and the level is cleared (once)
void camera_update( World* w )
{
    if( w->camera < CAMERA_END )
    {
        w->camera += w->scroll;
        return;
    }
    w->camera = CAMERA_END;
    if( w->phase == PHASE_PLAYING )
    {
        w->phase = PHASE_CLEARED;
        w->timer = CLEAR_FRAMES;
    }
}

// one frame of the level, in the order of the rules: timer, camera, waves, movers, collisions
void world_update( World* w, const Pad* pad )
{
    if( w->phase != PHASE_PLAYING && w->timer > 0 )
        w->timer--;
    camera_update( w );
    waves_update( w );
    if( w->ship.alive )
        ship_update( w, pad );
    tanks_update( w );
    drones_update( w );
    shots_update( w );
    enemy_shots_update( w );
    blasts_update( w );
    world_collide( w );
}
```

At the end of step 7 `main` simply starts level 1 again when the level is cleared or lost.

## Step 8: sound and music

Sound is a header, [`sfx.h`](examples/scroller/sfx.h), adapted from the manager of [chapter 9](09-sound.md#a-sound-manager) in three ways, each for a reason of this game. **Effects take any free channel**, not a fixed one: an explosion, a hurt and a shot can come in the same frame and must not cut each other. **The music is a looping track on its own channel** (the last, 15, as in chapter 9) with a start that is immediate, a stop, a pause and a resume; there are no fades. **The volumes** are those of `starfall.md`: music 0.7, shoot 0.35, boom 0.6, hurt 0.8, clear 0.7.

```c
// plays an effect on the first free effect channel and returns the channel, or -1 if all are busy: the
// effect is then dropped, which is what a game wants (a sound that cannot be heard is not worth a cut)
int sfx_play( int effect )
{
    const Effect* e = &effects[ effect ];

    for( int c = 0; c < EFFECT_CHANNELS; c++ )
    {
        if( get_channel_state( c ) != channel_stopped )
            continue;

        // volume and speed belong to the channel and stay set from its last sound, so set both every time
        select_channel( c );
        set_channel_volume( e->volume );
        set_channel_speed( 1.0 );
        play_sound_in_channel( e->sound, c );
        return c;
    }
    return -1;
}

// starts a track on the music channel, from its beginning, looping; whatever the channel played is cut
void music_start( int sound, float volume )
{
    // looping belongs to the sound, and the channel copies it when it starts to play
    select_sound( sound );
    set_sound_loop( true );

    stop_channel( CH_MUSIC );                       // a channel's sound can only change while it is stopped
    select_channel( CH_MUSIC );
    set_channel_volume( volume );
    set_channel_speed( 1.0 );
    play_sound_in_channel( sound, CH_MUSIC );
}

// pauses the music where it is
void music_pause( void )
{
    pause_channel( CH_MUSIC );
}

// goes on from where music_pause stopped it (and does nothing if the music is not paused)
void music_resume( void )
{
    if( get_channel_state( CH_MUSIC ) == channel_paused )
        play_channel( CH_MUSIC );
}
```

`sfx_play` looks for a stopped channel among 0 to 14, sets the volume and speed (they belong to the channel and stay from its last sound, so they are set every time), plays, and returns the channel; when all fifteen are busy it returns -1 and the effect is **dropped**, which is what a game wants of a shot sound. It does not use `play_sound` because that function does not set a volume. `music_start` sets the *sound's* loop flag first (the channel copies it when it starts), stops the channel (a channel's sound can only change while it is stopped), then plays: so it always begins from the first sample. `music_resume` asks first: `play_channel` on a *playing* channel **restarts** it, on a paused one it resumes ([chapter 9](09-sound.md#stopping-pausing-and-resuming)).

The sounds are started by **events in the rules**, not by what the screen shows, so each is one line in the function that makes the event: `sfx_play( FX_SHOOT )` where the ship fires, `FX_BOOM` in `explode`, `FX_HURT` in `ship_hit`, `FX_CLEAR` where the camera reaches the end. The step also gives the level a beginning:

```c
// begins a level: the world, and the music from its first note
void level_begin( World* w, int level, int score, int lives )
{
    world_start( w, level, score, lives );
    music_start( SND_THEME, MUSIC_VOLUME );
}
```

Five `#sound` hints are the only change to the cartridge's size that matters: the whole cartridge is 2,244,888 bytes, of which the textures are 262,144 and 1,280,000, the sounds 673,844, and the program the remainder. Steps 1 to 7 leave `sounds.h` out, because every `#sound` goes into the ROM whether it is played or not.

## Step 9: screens, pause and the end

[`scroller.c`](examples/scroller/scroller.c) puts a `Game` around the `World`: the title, the play and the end are a state machine, as in [chapters 6, 10 and 11](06-game-loop-and-timing.md#a-state-machine-for-title-play-and-game-over).

```mermaid
stateDiagram-v2
    [*] --> TITLE
    TITLE --> PLAY: START or A (level 1)
    PLAY --> PLAY: level cleared (level 2)
    PLAY --> END: level 2 cleared (YOU WIN), or the last life (GAME OVER)
    END --> TITLE: START
```

```c
// the screens of the game
enum State { STATE_TITLE, STATE_PLAY, STATE_END };

// everything that outlives a level: the screen, the pad, and the level being played
typedef struct
{
    int   state;
    int   frame;            // frames since the program began (the title's blink)
    Pad   pad;
    float title_camera;     // the title's backdrop slides on its own
    int   level;            // the index of the level being played
    int   paused;           // 1 while START has frozen the level
    int   won;              // on the end screen: 1 for YOU WIN, 0 for GAME OVER
    int   score;            // on the end screen: what the player scored
    World world;
} Game;

Game game;
```
```c
// every change of screen goes through here, so entering one has a single place to set things up. Entering
// STATE_END expects g->won and g->score to be set.
void change_state( Game* g, int next )
{
    switch( next )
    {
        case STATE_TITLE:
            music_stop();
            g->title_camera = 0;
            break;

        case STATE_PLAY:                            // a new game: level 1, no score, all lives
            g->level = 0;
            g->paused = 0;
            level_begin( &g->world, 0, 0, START_LIVES );
            break;

        case STATE_END:
            music_stop();
            break;
    }
    g->state = next;
}

// the level: START pauses it (the music with it) and resumes it; otherwise it runs, and what it ends with
// decides what comes next
void update_play( Game* g )
{
    World* w = &g->world;

    if( pad_pressed( &g->pad, PAD_START ) )
    {
        g->paused = !g->paused;
        if( g->paused )
            music_pause();
        else
            music_resume();
    }
    if( g->paused )
        return;

    world_update( w, &g->pad );
    if( world_cleared( w ) )
    {
        if( g->level + 1 < LEVEL_COUNT )
        {
            g->level++;                             // the next level, with the score and the lives so far
            level_begin( w, g->level, w->score, w->lives );
        }
        else
        {
            g->won = 1;
            g->score = w->score;
            change_state( g, STATE_END );
        }
    }
    else if( world_lost( w ) )
    {
        g->won = 0;
        g->score = w->score;
        change_state( g, STATE_END );
    }
}
```

**The pause is a flag, not a state.** Pong made it a state because it also had to remember where to return. Here a paused game is the playing game with `world_update` skipped, and nothing else differs, not even the picture; `START` flips `g->paused` and pauses or resumes the music. (`START` is read with `pad_pressed`, true for one frame, so the press that left the title cannot also pause the level.) **A new level is not a state change either:** `level_begin` starts the next level with the score and lives so far and restarts the music from its first note; `change_state` is for the screens. The title and the end screen are silent (`music_stop`).

```c
// the title: the sliding backdrop, the name, the controls, and a prompt that blinks twice a second
void draw_title( const Game* g )
{
    draw_backdrop( g->title_camera );
    text_centered( 110, 4, color_yellow, "STARFALL" );
    text_centered( 200, 1, color_white, "D-PAD: FLY    A: FIRE    START: PAUSE" );
    if( ( g->frame / BLINK_FRAMES ) % 2 == 0 )
        text_centered( 260, 1, color_white, "PRESS START" );
}

// the end: how it ended, the score as six digits, and the way out
void draw_end( const Game* g )
{
    text_centered( 110, 3, color_yellow, g->won ? "YOU WIN" : "GAME OVER" );
    text_centered( 190, 1, color_white, "SCORE" );
    number_at( ( screen_width - 6 * bios_character_width ) / 2, 215, color_white, g->score, 6 );
    text_centered( 280, 1, color_white, "PRESS START" );
}
```

![The title: STARFALL in yellow, the controls, the stars and the mountains drifting at camera speed 1.0 (the PRESS START line is in its blinked-off half here)](images/ch12-title.png)

![Level 2, SECTOR 2: the ground rises and falls, tanks stand on it, drones come in; the score carries over from level 1](images/ch12-sector2.png)

![The end screen after the last life: GAME OVER, SCORE 001200](images/ch12-gameover.png)

![The end screen after level 2: YOU WIN](images/ch12-win.png)

## Four lessons in C

**1. Compute, do not store: the tank.** [Above](#step-6-tanks-that-stand-on-the-ground). The same habit serves `ground_top`, the sprite's screen position (`x - camera`, never stored), the animation frame (`anim / ticks`) and the explosion's picture (`age / 4`): every one is a function of numbers that are already there.

**2. Array of structs, or struct of arrays, on a word machine.** On a machine with caches the struct of arrays can win, because a loop over one member reads contiguous memory. Vircon32 has no cache: every word costs the same one cycle, so the layout matters only through the **instructions** the compiler writes to find each member. [`layouts.c`](examples/scroller/layouts.c) writes the same loop three ways and v32cc compiles it; the table counts the instructions of each function in `obj/layouts.asm`, entry and return included.

| Version | Instructions |
|---|---|
| array of structs, `Drone* d = &drones[ i ];` once, then `d->x` | 38 |
| the same, naming `drones[ i ]` every time | 48 |
| a struct of arrays, `x_of[ i ]` | 43 |

```c
// the loop with the slot's address taken once
void aos_pointer( void )
{
    for( int i = 0; i < DRONES; i++ )
    {
        Drone* d = &drones[ i ];

        if( !d->alive )
            continue;
        d->x -= 1.2;
        d->y = d->y + d->x;
    }
}

// the same loop, naming the slot by its index every time
void aos_index( void )
{
    for( int i = 0; i < DRONES; i++ )
    {
        if( !drones[ i ].alive )
            continue;
        drones[ i ].x -= 1.2;
        drones[ i ].y = drones[ i ].y + drones[ i ].x;
    }
}
```

The pointer version wins because the address of the slot (a `mov`, an `imul` by the struct size, an `iadd`) is computed **once**; `d->x` is then two instructions, a load of the pointer and a load or store at an offset. `drones[ i ].x` redoes the multiplication at every mention, and the struct of arrays does the same for each of its arrays. The `imul` is one cycle like everything else, so the cost is not the multiplication but the *number of times the address is rebuilt*. The rule that follows is simple: **take a pointer to the slot at the top of the loop**, which is how every function of the game is written, and keep one struct per kind so that its fields sit together.

**3. Pass a struct by pointer.** A function that must change a slot needs its address: a struct is passed **by value** in C, as a copy.

```c
// a hit, given the address of the drone: it changes the drone in the pool
void hit_by_pointer( Drone* d, int damage )
{
    d->hp -= damage;
    d->flash = 4;
}

// a hit, given a copy of the drone: it changes the copy, which is gone when the function returns
void hit_by_value( Drone d, int damage )
{
    d.hp -= damage;
    d.flash = 4;
}

// the two calls, as a game would make them
void hit_both_ways( void )
{
    hit_by_pointer( &drones[ 3 ], 1 );
    hit_by_value( drones[ 4 ], 1 );
}
```

The call by pointer is six instructions (the address, the damage, the call); the call by value is eight, one of which, `movs`, copies the eight words of the drone onto the stack, a cycle each, and the function changes the copy and loses it. Even for a function that only *reads*, a pointer is one word on the stack where a copy is the whole struct; with `const` ( `const World* w` in every draw function ) it says that nothing is changed.

**4. Avoid per-frame work.** A frame has 250,000 cycles, but a good deal of the code runs sixty times a second for nothing if it is not careful. What Starfall does about it: dead slots are skipped by the first test of every loop (about 18 instructions for a free slot, counted in the assembly of `drones_update`); nothing off screen is drawn, because a draw costs its region's pixels either way; the ground draws 17 columns, not 100, and an empty tile costs 18 instructions where a drawn one costs about 50; `waves_update` looks only at the next wave; `solid` and `ground_top` are asked of ROM tables, and nothing is copied out of them; the world is cleared once per level with one `memset`; sums of half sizes, strides and the pool length are constants the compiler folds. None of it is clever, and all of it is the difference between a loop that scales with the number of things *alive* and one that scales with the number of things *possible*.

## Checking it against starfall.md

The finished game was run on v32sim with the scripted input `START@100-102,A@110-1500,RIGHT@150-400,UP@420-470,DOWN@500-540` (START on the title, A held from frame 110 on, a little flying) and screenshots at the frames named. Level 2 and the win need a ship that survives 4500 frames; that run used a copy of the program with `START_LIVES` at 99 (or a 100000-frame protection for the cost measurement below), which is a test and not the program.

| `starfall.md` item | How it was verified |
|---|---|
| Title: STARFALL at scale 4 in yellow, the three controls, backdrop drifting | frame 30: [the title](images/ch12-title.png) (PRESS START is in its off half: `( frame / 30 ) % 2`) |
| START begins level 1 with 3 lives, score 0, music from the first sample | SPU trace: at cart frame 100 (START) the music's loop flag is set, channel 15 is stopped, its volume set to 0.7 (0x3F333333), sound 0 assigned and played; the HUD of frames 300 and 500 shows 3 icons at start |
| HUD: SCORE, six digits, life icons, level name at the right | [frame 300](images/ch12-flying.png) and [frame 500](images/ch12-play.png) |
| Ship rides the camera, fires while A is held, shots outrun the screen | frame 300: the ship at x about 535 and a stream of shots to its right |
| Tanks stand on the ground, follow it, and fire at a ship more than 100 pixels in front | frame 500: a tank on the grass at y 320 with an enemy shot in the air; a harness run in C on the host (same source, SDL-free stubs) checked `y == ground_top - 15` for every live tank on every frame: no exception in two levels |
| Drones weave | frames 500 and 2900: drones at different heights, neighbours out of step |
| Hits give a red flash, the ship blinks after a hit | frame 500: the ship is hidden in its blink after the hit that left 2 lives |
| Explosion plays | frame 500: an explosion sprite |
| The ceiling is rock; the ground changes height | frames 500, 2900 |
| Pause freezes the game and the music | START at 700 and again at 760: the screenshots at frames 705 and 740 are **byte-identical** files; SPU trace: pause command (0x31) at frame 700, resume (play on a paused channel) at 760; no shot sounds between |
| Effects at 0.35 / 0.6 / ...; dropped when channels are busy | SPU trace: volume writes 0x3EB33333 (0.35) for each shot, 0x3F19999A (0.6) for each explosion |
| Level 1 cleared, 3 s later level 2 starts with score and lives | frame 2900: SECTOR 2 with SCORE 003600 and three icons (cheat build) |
| Level 2 cleared: YOU WIN, score as six digits | frame 4700: [YOU WIN](images/ch12-win.png) with 006800 |
| Last life: GAME OVER after 150 frames, START to the title | frame 1400 of the real game: [GAME OVER](images/ch12-gameover.png), SCORE 001200 |
| Same art for both levels, level 2 busier | frame 2900 |

Not checked by the run: the exact frame of each wave and the numbers of `starfall.md`'s parity list beyond what the screenshots show; they follow from the tables in `levels.h`, which are copied from `starfall.md`.

## What it costs

v32sim's `--frame-stats` counted the finished game over 4,450 frames after the BIOS logo: the title, level 1, level 2 and the win screen, with the ship protected so that it survived (a test copy). Over the frames in which the level was being played:

| | Per frame |
|---|---|
| CPU cycles, mean | about 16,800 of 250,000 (6.7%) |
| CPU cycles, worst | 29,970 (12.0%) |
| GPU pixels, worst | 863,826 of 2,073,600 (41.7%) |
| draw commands, worst | 101 |
| draws dropped, frames over budget | 0, 0 |

(The title frames cost about 11,300 cycles: text, a draw for each glyph.) These come from `v32sim -r --fast --frame-stats=...` on the program, so they are measurements, not estimates.

Counting the assembly says where it goes. A play frame is **about a hundred draw commands**: the backdrop is four (two layers, each drawn twice), the ground at most 63 tiles on level 1 and 49 on level 2 (counted from the maps), then the sprites, then about twenty glyphs of HUD, each a draw of about 60 instructions as [chapter 6](06-game-loop-and-timing.md#the-cycle-budget) said of text. The logic is the smaller part: a live drone's update is about 80 instructions, a free slot 18, a shot against a drone about 45. The CPU is not the problem; **the GPU is the dearer budget**: the two backdrop layers alone, copies included, are 640,000 pixels, 31% of the budget, and the finished game never drops a draw at 41.7%. A third full-screen layer would be the thing to think twice about, not a hundred more enemies.

## The finished program

<details>
<summary><code>scroller.c</code> in full</summary>

```c
// scroller.c -- Starfall, the finished game of chapter 12: a side-scrolling shooter in C for Vircon32.
//
//   D-pad flies the ship, A fires, START pauses and resumes.
//   title -> SECTOR 1 -> SECTOR 2 -> YOU WIN; the last life lost is GAME OVER; START on the end screen is the title.
//
// The same game as the C++, Lua and assembly scrollers (../../../starfall.md says exactly what it is). The
// data are tables in levels.h and the generated assets/ headers; the sound is sfx.h; this file is the rules:
// the world (a level being played, with every pool), and a Game around it with the state machine of the screens.
#title "Starfall"

#include "video.h"
#include "time.h"
#include "misc.h"
#include "math.h"
#include "pad.h"
#include "art.h"
#include "levels.h"
#include "sfx.h"

// ---------------------------------------------------------------------------------------- constants

#define WORLD_W           ( MAP_COLS * TILE )         // 4000 pixels: the world is wider than the screen
#define CAMERA_END        ( WORLD_W - screen_width )  // 3360: the last position of the camera
#define WAVE_LEAD         60                          // a wave launches when the screen's right edge is this near

#define LAYER_W           640                         // both backdrop pictures are as wide as the screen
#define STARS_TOP         0
#define STARS_FACTOR      0.1                         // of the camera's movement: far away
#define MOUNTAINS_TOP     220
#define MOUNTAINS_FACTOR  0.35                        // nearer

#define SHIP_SPEED        3                           // pixels per frame, in each direction
#define SHIP_START_X      100                         // where it appears, from the camera's left edge
#define SHIP_START_Y      180
#define SHIP_MARGIN_X     24                          // how close to the screen's sides it may fly
#define SHIP_MIN_Y        20
#define SHIP_MAX_Y        340
#define SHIP_HALF_W       18                          // half the hit box
#define SHIP_HALF_H       9
#define SHIP_FRAMES       3                           // the flame has three pictures ...
#define SHIP_FRAME_TICKS  4                           // ... of four frames each
#define SHIP_PROTECTION   120                         // frames of protection after a start
#define SHIP_COOLDOWN     7                           // frames between two shots
#define SHIP_MUZZLE_X     24                          // a shot starts this far in front of the ship's centre
#define START_LIVES       3

#define MAX_SHOTS         24                          // the pool of the player's shots
#define SHOT_SPEED        7                           // on top of the camera's, so that it outruns the screen
#define SHOT_HALF_W       6
#define SHOT_HALF_H       2

#define MAX_DRONES        12
#define DRONE_SPEED       1.2                         // it flies left ...
#define DRONE_AMPLITUDE   32                          // ... in a sine wave of this height ...
#define DRONE_PHASE_STEP  0.07                        // ... that advances this many radians a frame
#define DRONE_PHASE_SKEW  0.02                        // radians per pixel of x: neighbours are out of step
#define DRONE_HALF_W      13
#define DRONE_HALF_H      12
#define DRONE_FRAMES      2
#define DRONE_FRAME_TICKS 12
#define DRONE_HP          2
#define DRONE_SCORE       100

#define MAX_TANKS         6
#define TANK_SPEED        0.4
#define TANK_HALF_W       19
#define TANK_HALF_H       15                          // so a tank's centre is 15 above the top of the ground
#define TANK_FRAMES       2
#define TANK_FRAME_TICKS  10
#define TANK_HP           5
#define TANK_SCORE        250
#define TANK_FIRST_RELOAD 60                          // frames after it appears until it may fire
#define TANK_RELOAD       100                         // frames between two shots
#define TANK_RANGE        100                         // it fires only at a ship this far (or more) in front of it
#define TANK_MUZZLE_Y     14                          // a shot starts this far above the tank's centre

#define MAX_ENEMY_SHOTS   12
#define ENEMY_SHOT_SPEED  2.5                         // world pixels per frame, whatever the direction
#define ENEMY_SHOT_HALF   4

#define MAX_BLASTS        12                          // explosions
#define BLAST_FRAMES      5                           // five pictures ...
#define BLAST_FRAME_TICKS 4                           // ... of four frames each

#define HIT_FLASH         4                           // frames an enemy stays red after a hit
#define HIT_TINT          0xFF6060FF                  // 0xAABBGGRR: a reddish multiply colour
#define SHIP_DAMAGE       5                           // what the ship does to what it runs into
#define CLEAR_FRAMES      180                         // from the end of the level to what follows it
#define LOST_FRAMES       150                         // from the last life to what follows it

// what the level is doing
enum Phase { PHASE_PLAYING, PHASE_CLEARED, PHASE_LOST };

#define TITLE_SCROLL      1.0                         // how fast the title's backdrop slides
#define BLINK_FRAMES      30                          // "PRESS START" is on for this many frames, then off

// ---------------------------------------------------------------------------------------- types

// the player's ship: a position (its centre, in the world), and what it is doing
typedef struct
{
    int   alive;            // 1 while it flies
    float x, y;             // the centre, in world pixels
    int   cooldown;         // frames until it may fire again
    int   protection;       // frames of protection left: it cannot be hit, and it blinks
    int   anim;             // frame counter of the flame
} Ship;

// one of the player's shots: it flies right
typedef struct
{
    int   alive;            // 1 while it flies; a slot with 0 is free
    float x, y;             // the centre, in world pixels
} Shot;

// a drone: a saucer that flies left on a sine wave
typedef struct
{
    int   alive;
    float x, y;
    float base_y;           // the middle of its wave
    float phase;            // where it is in its wave, in radians
    int   hp;               // hit points left
    int   flash;            // frames of red left after a hit
    int   anim;             // frame counter of its animation
} Drone;

// a tank: it drives left along the ground and shoots at the ship
typedef struct
{
    int   alive;
    float x, y;
    int   hp;
    int   flash;
    int   reload;           // frames until it may fire
    int   anim;
} Tank;

// a tank's shot: it flies in a straight line, in the direction it was aimed
typedef struct
{
    int   alive;
    float x, y;
    float vx, vy;           // world pixels per frame
} EnemyShot;

// an explosion: it plays its five pictures and frees its slot
typedef struct
{
    int   alive;
    float x, y;
    int   age;              // frames since it began: 0 .. 19
} Blast;

// everything the scroller keeps between frames
typedef struct
{
    float camera;           // the world x of the screen's left edge
    float scroll;           // how far it moves each frame: the level's speed
    const Level* level;     // the level being played
    TileMap map;            // its tiles
    int   next_wave;        // the index of the next wave of the level's table
    int   score;
    int   lives;
    int   phase;            // PHASE_PLAYING, PHASE_CLEARED or PHASE_LOST
    int   timer;            // frames left until the end of the level counts, once it is cleared or lost
    Ship  ship;
    Shot  shots[ MAX_SHOTS ];
    Drone drones[ MAX_DRONES ];
    Tank  tanks[ MAX_TANKS ];
    EnemyShot enemy_shots[ MAX_ENEMY_SHOTS ];
    Blast blasts[ MAX_BLASTS ];
} World;

// ---------------------------------------------------------------------------------------- the map

// the tile character at a column and row of the map; '.' (empty) outside it
char tile_at( TileMap map, int col, int row )
{
    if( col < 0 || col >= MAP_COLS || row < 0 || row >= MAP_ROWS )
        return '.';
    return map[ row ][ col ];
}

// is the world point (x, y) inside a tile that is not empty?
int solid( TileMap map, float x, float y )
{
    return tile_at( map, ( int )x / TILE, ( int )y / TILE ) != '.';
}

// the y of the top of the ground in a column: the first grass tile from the top, or the bottom of the
// world (MAP_ROWS * TILE = 360) when the column has no grass
int ground_top( TileMap map, int col )
{
    for( int row = 0; row < MAP_ROWS; row++ )
    {
        if( tile_at( map, col, row ) == '=' )
            return row * TILE;
    }
    return MAP_ROWS * TILE;
}

// ---------------------------------------------------------------------------------------- pools

// the index of the first free slot of a pool, or -1 when every slot is alive. A pool is an array of structs
// that each have an `alive` member: `alive` points at the first slot's flag, and the next slot's flag is
// `stride` words further on (a struct's size, which on this machine counts words, is exactly that)
int find_free( const int* alive, int count, int stride )
{
    for( int i = 0; i < count; i++ )
    {
        if( !alive[ i * stride ] )
            return i;
    }
    return -1;
}

// find_free for a whole pool: its first flag, its length and the size of one slot
#define FREE_SLOT( pool )  find_free( &( pool )[ 0 ].alive, sizeof( pool ) / sizeof( ( pool )[ 0 ] ), sizeof( ( pool )[ 0 ] ) )

// is something centred at world x, `half` pixels wide on each side, on the screen?
int on_screen( const World* w, float x, float half )
{
    return x + half > w->camera && x - half < w->camera + screen_width;
}

// do two hit boxes overlap? Two centres, and the sums of the two half sizes
int overlap( float ax, float ay, float bx, float by, float half_w, float half_h )
{
    float dx = ax - bx;
    float dy = ay - by;

    if( dx < 0 )
        dx = -dx;
    if( dy < 0 )
        dy = -dy;
    return dx < half_w && dy < half_h;
}

// ---------------------------------------------------------------------------------------- starting things

// puts the ship at its starting place, relative to the camera, protected for a while
void ship_spawn( World* w )
{
    w->ship = ( Ship ){ .alive = 1, .x = w->camera + SHIP_START_X, .y = SHIP_START_Y, .protection = SHIP_PROTECTION };
}

// launches one of the player's shots from (x, y); with every slot alive it does nothing
void shot_fire( World* w, float x, float y )
{
    int i = FREE_SLOT( w->shots );

    if( i >= 0 )
        w->shots[ i ] = ( Shot ){ .alive = 1, .x = x, .y = y };
}

// launches a drone at (x, y). Returns 0, doing nothing, if every slot is alive.
int drone_spawn( World* w, float x, float y )
{
    int i = FREE_SLOT( w->drones );

    if( i < 0 )
        return 0;
    w->drones[ i ] = ( Drone ){ .alive = 1, .x = x, .y = y, .base_y = y, .phase = x * DRONE_PHASE_SKEW, .hp = DRONE_HP };
    return 1;
}

// launches a tank at world x. Its y is not asked for: the first update puts it on the ground.
int tank_spawn( World* w, float x )
{
    int i = FREE_SLOT( w->tanks );

    if( i < 0 )
        return 0;
    w->tanks[ i ] = ( Tank ){ .alive = 1, .x = x, .hp = TANK_HP, .reload = TANK_FIRST_RELOAD };
    return 1;
}

// fires an enemy shot from (x, y) in the direction (dx, dy), which need not have length 1
void enemy_fire( World* w, float x, float y, float dx, float dy )
{
    int i = FREE_SLOT( w->enemy_shots );
    float length = sqrt( dx * dx + dy * dy );

    if( i < 0 || length == 0 )
        return;
    w->enemy_shots[ i ] = ( EnemyShot ){ .alive = 1, .x = x, .y = y,
                                         .vx = dx / length * ENEMY_SHOT_SPEED, .vy = dy / length * ENEMY_SHOT_SPEED };
}

// starts an explosion at (x, y): the picture, if there is a slot, and the sound
void explode( World* w, float x, float y )
{
    int i = FREE_SLOT( w->blasts );

    if( i >= 0 )
        w->blasts[ i ] = ( Blast ){ .alive = 1, .x = x, .y = y };
    sfx_play( FX_BOOM );
}

// launches the enemies of one wave: `count` of them, `gap` pixels apart, the first at the wave's x
void launch( World* w, const Wave* wave )
{
    for( int i = 0; i < wave->count; i++ )
    {
        float x = wave->x + i * wave->gap;
        int launched = wave->kind == KIND_TANK ? tank_spawn( w, x ) : drone_spawn( w, x, wave->y );

        if( !launched )
            break;                                  // no free slot: the rest of the wave is skipped
    }
}

// puts the world at the start of a level, with the score and the lives the player brings
void world_start( World* w, int level, int score, int lives )
{
    memset( w, 0, sizeof( World ) );
    w->level = &levels[ level ];
    w->map = w->level->map;
    w->scroll = w->level->scroll;
    w->score = score;
    w->lives = lives;
    ship_spawn( w );
}

// begins a level: the world, and the music from its first note
void level_begin( World* w, int level, int score, int lives )
{
    world_start( w, level, score, lives );
    music_start( SND_THEME, MUSIC_VOLUME );
}

// ---------------------------------------------------------------------------------------- damage

// the ship is hit: an explosion, one life less, and either the end or a new start. Nothing happens while the
// ship is protected, or already gone.
void ship_hit( World* w )
{
    if( !w->ship.alive || w->ship.protection > 0 )
        return;

    explode( w, w->ship.x, w->ship.y );
    sfx_play( FX_HURT );
    w->lives--;
    if( w->lives <= 0 )
    {
        w->ship.alive = 0;
        w->phase = PHASE_LOST;
        w->timer = LOST_FRAMES;
        return;
    }
    ship_spawn( w );                                // back to the start position, protected for a while
}

// a drone loses hit points and flashes; at none it explodes and its score is paid
void drone_hit( World* w, Drone* d, int damage )
{
    d->hp -= damage;
    d->flash = HIT_FLASH;
    if( d->hp <= 0 )
    {
        d->alive = 0;
        explode( w, d->x, d->y );
        w->score += DRONE_SCORE;
    }
}

// the same for a tank
void tank_hit( World* w, Tank* t, int damage )
{
    t->hp -= damage;
    t->flash = HIT_FLASH;
    if( t->hp <= 0 )
    {
        t->alive = 0;
        explode( w, t->x, t->y );
        w->score += TANK_SCORE;
    }
}

// ---------------------------------------------------------------------------------------- update

// flies the ship: the camera's speed plus the player's, kept inside the screen; it fires while A is held
void ship_update( World* w, const Pad* pad )
{
    Ship* s = &w->ship;
    int dx, dy;

    pad_direction( pad, &dx, &dy );
    s->x += w->scroll + dx * SHIP_SPEED;            // it rides the camera, and moves on top of it
    s->y += dy * SHIP_SPEED;

    if( s->x < w->camera + SHIP_MARGIN_X )                s->x = w->camera + SHIP_MARGIN_X;
    if( s->x > w->camera + screen_width - SHIP_MARGIN_X ) s->x = w->camera + screen_width - SHIP_MARGIN_X;
    if( s->y < SHIP_MIN_Y )                               s->y = SHIP_MIN_Y;
    if( s->y > SHIP_MAX_Y )                               s->y = SHIP_MAX_Y;

    s->anim = ( s->anim + 1 ) % ( SHIP_FRAMES * SHIP_FRAME_TICKS );

    if( s->cooldown > 0 )
        s->cooldown--;
    if( pad_held( pad, PAD_A ) && s->cooldown == 0 )
    {
        shot_fire( w, s->x + SHIP_MUZZLE_X, s->y );
        s->cooldown = SHIP_COOLDOWN;
        sfx_play( FX_SHOOT );
    }

    if( s->protection > 0 )
        s->protection--;
}

// moves every shot; one that has left the screen on the right, or is inside the ground, is gone
void shots_update( World* w )
{
    for( int i = 0; i < MAX_SHOTS; i++ )
    {
        Shot* s = &w->shots[ i ];

        if( !s->alive )
            continue;
        s->x += SHOT_SPEED + w->scroll;
        if( s->x > w->camera + screen_width + 20 || solid( w->map, s->x, s->y ) )
            s->alive = 0;
    }
}

// moves every drone along its wave; one that has fallen behind the camera is gone
void drones_update( World* w )
{
    for( int i = 0; i < MAX_DRONES; i++ )
    {
        Drone* d = &w->drones[ i ];

        if( !d->alive )
            continue;
        if( d->flash > 0 )
            d->flash--;
        d->phase += DRONE_PHASE_STEP;               // before it is used: the first frame is already a step on
        d->x -= DRONE_SPEED;
        d->y = d->base_y + DRONE_AMPLITUDE * sin( d->phase );
        d->anim = ( d->anim + 1 ) % ( DRONE_FRAMES * DRONE_FRAME_TICKS );
        if( d->x < w->camera - 40 )
            d->alive = 0;
    }
}

// moves every tank: it follows the ground, fires when it may, and is gone once it is behind the camera
void tanks_update( World* w )
{
    for( int i = 0; i < MAX_TANKS; i++ )
    {
        Tank* t = &w->tanks[ i ];

        if( !t->alive )
            continue;
        if( t->flash > 0 )
            t->flash--;
        t->x -= TANK_SPEED;
        t->y = ground_top( w->map, ( int )t->x / TILE ) - TANK_HALF_H;      // on the ground, every frame
        t->anim = ( t->anim + 1 ) % ( TANK_FRAMES * TANK_FRAME_TICKS );

        if( t->reload > 0 )
            t->reload--;
        if( t->reload == 0 && w->ship.alive && t->x - w->ship.x > TANK_RANGE &&
            t->x > w->camera && t->x < w->camera + screen_width )
        {
            enemy_fire( w, t->x, t->y - TANK_MUZZLE_Y, w->ship.x - t->x, w->ship.y - t->y );
            t->reload = TANK_RELOAD;
        }
        if( t->x < w->camera - 60 )
            t->alive = 0;
    }
}

// moves every enemy shot; one that leaves the screen or the world, or enters the ground, is gone
void enemy_shots_update( World* w )
{
    for( int i = 0; i < MAX_ENEMY_SHOTS; i++ )
    {
        EnemyShot* s = &w->enemy_shots[ i ];

        if( !s->alive )
            continue;
        s->x += s->vx;
        s->y += s->vy;
        if( !on_screen( w, s->x, 8 ) || s->y < 0 || s->y > screen_height || solid( w->map, s->x, s->y ) )
            s->alive = 0;
    }
}

// ages every explosion; at twenty frames its slot is free again
void blasts_update( World* w )
{
    for( int i = 0; i < MAX_BLASTS; i++ )
    {
        Blast* b = &w->blasts[ i ];

        if( !b->alive )
            continue;
        b->age++;
        if( b->age >= BLAST_FRAMES * BLAST_FRAME_TICKS )
            b->alive = 0;
    }
}

// launches every wave that is due: the table is sorted, so only the next one needs asking
void waves_update( World* w )
{
    const Wave* wave = &w->level->waves[ w->next_wave ];

    while( wave->x >= 0 && w->camera + screen_width + WAVE_LEAD >= wave->x )
    {
        launch( w, wave );
        w->next_wave++;
        wave = &w->level->waves[ w->next_wave ];
    }
}

// the camera moves right; at the end of the world it stops, and the level is cleared (once)
void camera_update( World* w )
{
    if( w->camera < CAMERA_END )
    {
        w->camera += w->scroll;
        return;
    }
    w->camera = CAMERA_END;
    if( w->phase == PHASE_PLAYING )
    {
        w->phase = PHASE_CLEARED;
        w->timer = CLEAR_FRAMES;
        sfx_play( FX_CLEAR );
    }
}

// ---------------------------------------------------------------------------------------- collisions

// is any of five points of the ship's outline inside a solid tile?
int ship_in_terrain( const World* w )
{
    float x = w->ship.x;
    float y = w->ship.y;

    return solid( w->map, x + 18, y ) || solid( w->map, x - 18, y - 8 ) || solid( w->map, x - 18, y + 8 ) ||
           solid( w->map, x, y + 11 ) || solid( w->map, x, y - 11 );
}

// a shot against the enemies: the first drone or tank it overlaps takes one damage, and the shot is spent
void shot_collide( World* w, Shot* s )
{
    for( int i = 0; i < MAX_DRONES; i++ )
    {
        Drone* d = &w->drones[ i ];

        if( d->alive && overlap( s->x, s->y, d->x, d->y, SHOT_HALF_W + DRONE_HALF_W, SHOT_HALF_H + DRONE_HALF_H ) )
        {
            drone_hit( w, d, 1 );
            s->alive = 0;
            return;
        }
    }
    for( int i = 0; i < MAX_TANKS; i++ )
    {
        Tank* t = &w->tanks[ i ];

        if( t->alive && overlap( s->x, s->y, t->x, t->y, SHOT_HALF_W + TANK_HALF_W, SHOT_HALF_H + TANK_HALF_H ) )
        {
            tank_hit( w, t, 1 );
            s->alive = 0;
            return;
        }
    }
}

// the ship against drones, then tanks, then enemy shots: in each group the first thing it overlaps takes
// five damage (so it is destroyed), and the ship is hit
void ship_collide( World* w )
{
    const Ship* s = &w->ship;

    for( int i = 0; i < MAX_DRONES; i++ )
    {
        Drone* d = &w->drones[ i ];

        if( d->alive && overlap( s->x, s->y, d->x, d->y, SHIP_HALF_W + DRONE_HALF_W, SHIP_HALF_H + DRONE_HALF_H ) )
        {
            drone_hit( w, d, SHIP_DAMAGE );
            ship_hit( w );
            break;
        }
    }
    for( int i = 0; i < MAX_TANKS; i++ )
    {
        Tank* t = &w->tanks[ i ];

        if( t->alive && overlap( s->x, s->y, t->x, t->y, SHIP_HALF_W + TANK_HALF_W, SHIP_HALF_H + TANK_HALF_H ) )
        {
            tank_hit( w, t, SHIP_DAMAGE );
            ship_hit( w );
            break;
        }
    }
    for( int i = 0; i < MAX_ENEMY_SHOTS; i++ )
    {
        EnemyShot* e = &w->enemy_shots[ i ];

        if( e->alive && overlap( s->x, s->y, e->x, e->y, SHIP_HALF_W + ENEMY_SHOT_HALF, SHIP_HALF_H + ENEMY_SHOT_HALF ) )
        {
            e->alive = 0;
            ship_hit( w );
            break;
        }
    }
}

// all the collisions of a frame, in the order the rules give
void world_collide( World* w )
{
    if( w->ship.alive && ship_in_terrain( w ) )
        ship_hit( w );
    for( int i = 0; i < MAX_SHOTS; i++ )
    {
        if( w->shots[ i ].alive )
            shot_collide( w, &w->shots[ i ] );
    }
    if( w->ship.alive )
        ship_collide( w );
}

// ---------------------------------------------------------------------------------------- one frame of logic

// one frame of the level, in the order of the rules: timer, camera, waves, movers, collisions
void world_update( World* w, const Pad* pad )
{
    if( w->phase != PHASE_PLAYING && w->timer > 0 )
        w->timer--;
    camera_update( w );
    waves_update( w );
    if( w->ship.alive )
        ship_update( w, pad );
    tanks_update( w );
    drones_update( w );
    shots_update( w );
    enemy_shots_update( w );
    blasts_update( w );
    world_collide( w );
}

// has the level been cleared, and the pause that follows run out?
int world_cleared( const World* w )
{
    return w->phase == PHASE_CLEARED && w->timer <= 0;
}

// has the last life been lost, and the pause that follows run out?
int world_lost( const World* w )
{
    return w->phase == PHASE_LOST && w->timer <= 0;
}

// ---------------------------------------------------------------------------------------- draw

// draws one backdrop picture, shifted left by its share of the camera. The picture is 640 wide and
// repeats: when the shift is more than 0, a second copy fills the gap on the right
void draw_layer( int region, int top, float factor, float camera )
{
    int offset = ( int )( camera * factor ) % LAYER_W;      // 0 .. 639

    select_texture( TEX_BACKDROP );
    select_region( region );
    draw_region_at( -offset, top );
    if( offset > 0 )
        draw_region_at( LAYER_W - offset, top );
}

// draws the ground: only the columns that are on the screen, and only the tiles that are not empty
void draw_ground( TileMap map, float camera )
{
    int cam_x = ( int )camera;
    int first = cam_x / TILE;
    int last = first + screen_width / TILE;     // 16 columns further: 17 cover the screen at any offset

    if( last >= MAP_COLS )
        last = MAP_COLS - 1;

    select_texture( TEX_SHEET );
    for( int row = 0; row < MAP_ROWS; row++ )
    {
        const char* line = map[ row ];
        int y = row * TILE;

        for( int col = first; col <= last; col++ )
        {
            char tile = line[ col ];

            if( tile == '.' )
                continue;
            select_region( tile == '=' ? R_GRASS : tile == '#' ? R_DIRT : R_ROCK );
            draw_region_at( col * TILE - cam_x, y );
        }
    }
}

// draws an enemy: red while it flashes, as it is otherwise
void draw_enemy( const World* w, int region, float x, float y, int flash )
{
    int sx = ( int )( x - w->camera );

    if( flash > 0 )
        put_tinted( region, sx, ( int )y, HIT_TINT );
    else
        put( region, sx, ( int )y );
}

// draws the tanks that are on the screen
void tanks_draw( const World* w )
{
    for( int i = 0; i < MAX_TANKS; i++ )
    {
        const Tank* t = &w->tanks[ i ];

        if( t->alive && on_screen( w, t->x, TANK_HALF_W + 4 ) )
            draw_enemy( w, R_TANK0 + t->anim / TANK_FRAME_TICKS, t->x, t->y, t->flash );
    }
}

// draws the drones that are on the screen
void drones_draw( const World* w )
{
    for( int i = 0; i < MAX_DRONES; i++ )
    {
        const Drone* d = &w->drones[ i ];

        if( d->alive && on_screen( w, d->x, DRONE_HALF_W + 4 ) )
            draw_enemy( w, R_DRONE0 + d->anim / DRONE_FRAME_TICKS, d->x, d->y, d->flash );
    }
}

// draws the shots that are on the screen
void shots_draw( const World* w )
{
    for( int i = 0; i < MAX_SHOTS; i++ )
    {
        const Shot* s = &w->shots[ i ];

        if( s->alive && on_screen( w, s->x, SHOT_HALF_W + 4 ) )
            put( R_SHOT, ( int )( s->x - w->camera ), ( int )s->y );
    }
}

// draws the enemy shots that are on the screen
void enemy_shots_draw( const World* w )
{
    for( int i = 0; i < MAX_ENEMY_SHOTS; i++ )
    {
        const EnemyShot* s = &w->enemy_shots[ i ];

        if( s->alive && on_screen( w, s->x, ENEMY_SHOT_HALF + 4 ) )
            put( R_ENEMYSHOT, ( int )( s->x - w->camera ), ( int )s->y );
    }
}

// draws the explosions that are on the screen: one picture for each four frames of age
void blasts_draw( const World* w )
{
    for( int i = 0; i < MAX_BLASTS; i++ )
    {
        const Blast* b = &w->blasts[ i ];

        if( b->alive && on_screen( w, b->x, 12 ) )
            put( R_BOOM0 + b->age / BLAST_FRAME_TICKS, ( int )( b->x - w->camera ), ( int )b->y );
    }
}

// draws the ship, with its flame frame; while it is protected it is drawn on every other group of four frames
void ship_draw( const World* w )
{
    const Ship* s = &w->ship;

    if( ( s->protection / 4 ) % 2 == 0 )
        put( R_SHIP0 + s->anim / SHIP_FRAME_TICKS, ( int )( s->x - w->camera ), ( int )s->y );
}

// the heads-up display: the score, a life icon for each life left, and the name of the level
void hud_draw( const World* w )
{
    text_at( 10, 6, 1, color_white, "SCORE" );
    number_at( 70, 6, color_white, w->score, 6 );
    for( int i = 0; i < w->lives; i++ )
        put( R_LIFE, 300 + 26 * i, 16 );
    text_right( 630, 6, color_white, w->level->name );
}

// the two backdrop layers, far one first
void draw_backdrop( float camera )
{
    draw_layer( B_STARS, STARS_TOP, STARS_FACTOR, camera );
    draw_layer( B_MOUNTAINS, MOUNTAINS_TOP, MOUNTAINS_FACTOR, camera );
}

// one frame of the level, back to front: backdrop, ground, enemies, shots, explosions, ship, HUD
void world_draw( const World* w )
{
    draw_backdrop( w->camera );
    draw_ground( w->map, w->camera );
    tanks_draw( w );
    drones_draw( w );
    shots_draw( w );
    enemy_shots_draw( w );
    blasts_draw( w );
    if( w->ship.alive )
        ship_draw( w );
    hud_draw( w );
}

// ---------------------------------------------------------------------------------------- the game

// the screens of the game
enum State { STATE_TITLE, STATE_PLAY, STATE_END };

// everything that outlives a level: the screen, the pad, and the level being played
typedef struct
{
    int   state;
    int   frame;            // frames since the program began (the title's blink)
    Pad   pad;
    float title_camera;     // the title's backdrop slides on its own
    int   level;            // the index of the level being played
    int   paused;           // 1 while START has frozen the level
    int   won;              // on the end screen: 1 for YOU WIN, 0 for GAME OVER
    int   score;            // on the end screen: what the player scored
    World world;
} Game;

Game game;

// every change of screen goes through here, so entering one has a single place to set things up. Entering
// STATE_END expects g->won and g->score to be set.
void change_state( Game* g, int next )
{
    switch( next )
    {
        case STATE_TITLE:
            music_stop();
            g->title_camera = 0;
            break;

        case STATE_PLAY:                            // a new game: level 1, no score, all lives
            g->level = 0;
            g->paused = 0;
            level_begin( &g->world, 0, 0, START_LIVES );
            break;

        case STATE_END:
            music_stop();
            break;
    }
    g->state = next;
}

// the title: the backdrop slides; START or A begins a game
void update_title( Game* g )
{
    g->title_camera += TITLE_SCROLL;
    if( pad_pressed( &g->pad, PAD_START ) || pad_pressed( &g->pad, PAD_A ) )
        change_state( g, STATE_PLAY );
}

// the level: START pauses it (the music with it) and resumes it; otherwise it runs, and what it ends with
// decides what comes next
void update_play( Game* g )
{
    World* w = &g->world;

    if( pad_pressed( &g->pad, PAD_START ) )
    {
        g->paused = !g->paused;
        if( g->paused )
            music_pause();
        else
            music_resume();
    }
    if( g->paused )
        return;

    world_update( w, &g->pad );
    if( world_cleared( w ) )
    {
        if( g->level + 1 < LEVEL_COUNT )
        {
            g->level++;                             // the next level, with the score and the lives so far
            level_begin( w, g->level, w->score, w->lives );
        }
        else
        {
            g->won = 1;
            g->score = w->score;
            change_state( g, STATE_END );
        }
    }
    else if( world_lost( w ) )
    {
        g->won = 0;
        g->score = w->score;
        change_state( g, STATE_END );
    }
}

// the end: START returns to the title
void update_end( Game* g )
{
    if( pad_pressed( &g->pad, PAD_START ) )
        change_state( g, STATE_TITLE );
}

// one frame of the game: read the pad, then do what the current screen says (draws nothing)
void game_update( Game* g )
{
    pad_read( &g->pad, 0 );

    switch( g->state )
    {
        case STATE_TITLE: update_title( g ); break;
        case STATE_PLAY:  update_play( g );  break;
        case STATE_END:   update_end( g );   break;
    }
}

// the title: the sliding backdrop, the name, the controls, and a prompt that blinks twice a second
void draw_title( const Game* g )
{
    draw_backdrop( g->title_camera );
    text_centered( 110, 4, color_yellow, "STARFALL" );
    text_centered( 200, 1, color_white, "D-PAD: FLY    A: FIRE    START: PAUSE" );
    if( ( g->frame / BLINK_FRAMES ) % 2 == 0 )
        text_centered( 260, 1, color_white, "PRESS START" );
}

// the end: how it ended, the score as six digits, and the way out
void draw_end( const Game* g )
{
    text_centered( 110, 3, color_yellow, g->won ? "YOU WIN" : "GAME OVER" );
    text_centered( 190, 1, color_white, "SCORE" );
    number_at( ( screen_width - 6 * bios_character_width ) / 2, 215, color_white, g->score, 6 );
    text_centered( 280, 1, color_white, "PRESS START" );
}

// one frame of picture: clear, then draw what the current screen says (changes nothing)
void game_draw( const Game* g )
{
    clear_screen( color_black );

    switch( g->state )
    {
        case STATE_TITLE: draw_title( g );          break;
        case STATE_PLAY:  world_draw( &g->world );  break;
        case STATE_END:   draw_end( g );            break;
    }
}

// ---------------------------------------------------------------------------------------- main

int main( void )
{
    define_regions();
    sfx_init();
    change_state( &game, STATE_TITLE );

    while( 1 )
    {
        game_update( &game );
        game_draw( &game );
        end_frame();
        game.frame++;
    }
    return 0;
}
```

</details>

## Build it

```sh
$ cd examples/scroller
$ python3 -I make_assets.py           # only to regenerate assets/: they are committed
$ mkdir -p obj
$ v32cc scroller.c -o obj/scroller.asm --rom-xml obj/scroller.xml && ./Make.sh
...
BUILD SUCCESSFUL
$ v32sim -r --fast --max-frames=1500 --input='START@100-102,A@110-1500,RIGHT@150-400,UP@420-470,DOWN@500-540' \
         --screenshot-at=300,500 --screenshot-file=/tmp/shot-%d.png bin/scroller.v32 </dev/null
```

`obj/scroller.xml` is what `v32cc` derived from the hints in `art.h` and `sounds.h`: two textures, `sheet` and `backdrop`, and five sounds. Play `bin/scroller.v32` in the emulator: **D-pad** flies, **A** fires, **START** begins, pauses and resumes, and leaves the end screen. Every step builds the same way; steps 1 to 7 have no sounds in their XML.

## Ideas to extend it

- **A third level.** Add a map to `make_assets.py`, a wave table to `levels.h` and one row to `levels[]`; change `LEVEL_COUNT`. Nothing in `scroller.c` names a level.
- **A new enemy.** A third kind in `Kind`, a struct, a pool, `*_spawn`, `*_update`, `*_draw`, one more `case` in `launch` and one more loop in `world_collide`. Then notice how much of it is the same as the tank: that is where a shared `Enemy` struct would start to pay.
- **A power-up.** A pool of pickups that fall, a second weapon (three shots in a fan: only `shot_fire` and the cooldown change).
- **A boss at the end of a level.** Stop the camera earlier (`CAMERA_END` as a field of `Level`) and spawn a large tank with many hit points.
- **A high score on the memory card.** Chapter 11 saved a table; the end screen has a score and a place for a name ([chapter 13](13-data-tilemaps-and-saves.md)).
- **A debug overlay.** `get_cycle_counter()` ([chapter 6](06-game-loop-and-timing.md#the-cycle-budget)) printed with `number_at` shows the budget live.
- **The same game, differently.** Read the [C++](../v32cxx/15-tutorial-scroller.md), [Lua](../v32lua/12-tutorial-scroller.md) and [assembly](../v32as/13-tutorial-scroller.md) scrollers: the same numbers, the other shapes.

---

← [11. Tutorial: Snake](11-tutorial-snake.md) · [Index](README.md) · [13. Data, tilemaps and the memory card](13-data-tilemaps-and-saves.md) →
