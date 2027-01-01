**English** | [Español](15-tutorial-scroller.es.md) | [Français](15-tutorial-scroller.fr.md)

# 15. Tutorial: a scroller

This is the third and largest game of the series: a small horizontal shooter called *Starfall*. A ship
flies over scrolling terrain, in front of two layers of parallax background, and shoots drones and tanks
that arrive from a table of waves. It has a camera, a tile map, a hierarchy of entities with virtual
`update()` and `draw()`, object pools, a music track and sound effects, a title screen, two levels and a
game-over screen.

It is the game where C++ earns its keep. [Pong](13-tutorial-pong.md) and [Snake](14-tutorial-snake.md)
fit in a few classes; here the *structure* matters: one `Entity` interface that the frame loop calls
without knowing what is behind it, a `World` object whose lifetime is the lifetime of a level, pools that
never allocate while the game runs, and levels that are data. It is not a port of the
[Lua](../v32lua/12-tutorial-scroller.md) or [assembly](../v32as/13-tutorial-scroller.md) scrollers: the
game is the same kind, the design is the one that suits classes. You need chapters
[6](06-classes-and-objects.md) to [9](09-game-loop-and-scenes.md) (classes, `virtual`, pools, scenes) and
[10](10-graphics.md) to [12](12-sound.md) (the game library's `Sprite`, `Gamepad`, `Sound` and `Music`).
The finished game is [`examples/scroller/`](examples/scroller/) and every step below is a complete
program in [`examples/scroller/steps/`](examples/scroller/steps/).

> [!NOTE]
> Everything here was built with v32cxx `20270101-release` (no warnings from v32c++, and from the stock
> `compile` only the harmless `variable "Layer_vtable_instance" is not used`, the vtable of the abstract `Layer`; it also builds with `--compiler=v32cc`), run in v32sim `20270101-release` with scripted input,
> and measured there. The screenshots and every number come from those runs.

## Contents

- [The plan](#the-plan)
- [Memory: a level is one allocation](#memory-a-level-is-one-allocation)
- [Step 1: a camera and parallax layers](#step-1-a-camera-and-parallax-layers)
- [Step 2: terrain from a tile map](#step-2-terrain-from-a-tile-map)
- [Step 3: entities, a pool, the ship](#step-3-entities-a-pool-the-ship)
- [Step 4: enemies, waves and collisions](#step-4-enemies-waves-and-collisions)
- [Step 5: sound, scenes and levels](#step-5-sound-scenes-and-levels)
- [Measuring the frame budget](#measuring-the-frame-budget)
- [The complete listing](#the-complete-listing)
- [Build it](#build-it)
- [Ideas to extend](#ideas-to-extend)

## The plan

**The shape of the program.** Five ideas, each a class or two:

1. **`Entity` is the one interface.** Everything that moves (the ship, bullets, enemies, explosions)
   derives from it and overrides `update()`; most inherit `draw()`. The world calls them through a pointer
   to `Entity` and never asks which kind it has: that is the virtual call of
   [chapter 7](07-inheritance-and-virtual.md#virtual-functions).
2. **`Pool` instead of `new`.** Bullets and enemies come and go dozens of times a second. Each kind has a
   fixed array of objects built once; a pool hands out a slot that is not `alive` and takes it back when
   the entity dies. Nothing is allocated or freed while the game runs
   ([chapter 8](08-memory.md#object-pools)).
3. **`World` owns a level.** The camera, the layers, the terrain and *every* entity are members of one
   object. A level is one `new`; leaving it is one `delete`, which runs the destructors of everything
   (RAII at level scale). "Start again" is "make another one".
4. **`Layer` is the background interface.** A parallax picture and the tile map are both `Layer`s with a
   virtual `draw(camera)`; the world draws its three layers in a loop.
5. **Levels are data.** The tile map is a list of strings and the enemies come from a table of `Wave`
   records. Nothing in the code names a particular level.

```mermaid
classDiagram
    class Entity {
        +World* world
        +bool alive
        +Vec2 pos
        +Vec2 vel
        +spawn(x, y)*
        +update()*
        +draw(camera)*
        +onHit(damage)*
    }
    Entity <|-- Ship
    Entity <|-- Shot
    Entity <|-- Enemy
    Entity <|-- EnemyShot
    Entity <|-- Explosion
    Enemy <|-- Drone
    Enemy <|-- Tank
    class Layer {
        +draw(camera)*
    }
    Layer <|-- ParallaxLayer
    Layer <|-- TileLayer
    class Pool {
        +Entity* items[]
        +acquire()
        +update()
        +draw(camera)
    }
    class World {
        +Camera camera
        +Layer* layers[]
        +Ship ship
        +Shot shots[24]
        +Drone drones[12]
        +start()
        +update()
        +draw()
    }
    World *-- Ship
    World *-- Pool
    World o-- Layer
    Pool o-- Entity
    class Scene {
        +update()*
        +draw()*
    }
    Scene <|-- TitleScene
    Scene <|-- PlayScene
    Scene <|-- EndScene
    PlayScene *-- World
```

(`*` marks a virtual function.) The frame is the one of [chapter 9](09-game-loop-and-scenes.md#the-frame-model):
the library's `Game::run` reads the pads, calls the current scene's `update()`, clears the screen, calls
`draw()` and ends the frame. The play scene hands both to its `World`:

```mermaid
flowchart TD
    A["Game::run: pads, scene->update()"] --> B["PlayScene::update"]
    B --> C["World::update"]
    C --> C1["camera moves; spawnWaves()"]
    C1 --> C2["ship.update(); each pool: update() on every live entity"]
    C2 --> C3["collide(): shots vs enemies, ship vs everything"]
    A --> D["clear_screen; PlayScene::draw"]
    D --> E["World::draw: layers back to front, then each pool, ship, HUD"]
    E --> F["end_frame()"]
```

**Coordinates.** The level is wider than the screen (4,000 pixels, the screen shows 640). Everything that
exists has a **world** position; the **camera** is the world x of the screen's left edge and grows by the
level's scroll speed every frame. Only drawing converts, with one subtraction: `screen_x = world_x -
camera.x`. The ship, too, lives in world coordinates: it adds the camera's speed to its own movement, so
it rides along and the player moves it *on top of* the scrolling. There is no vertical scrolling, so a
world y is a screen y.

**Files.**

| File | What it is |
|---|---|
| `assets/sheet.png` | 256 x 256: terrain tiles, ship, drone, tank, shots, explosion frames |
| `assets/backdrop.png` | 640 x 500: the two parallax pictures (stars; mountains) |
| `assets/layout.hpp` | *generated*: the region numbers (`RegShip0`, ...) and the functions that define the regions |
| `assets/terrain1.hpp`, `terrain2.hpp` | *generated*: the two tile maps, one string per row |
| `assets/theme.wav`, `shoot.wav`, `boom.wav`, `hurt.wav`, `clear.wav` | the sound |
| `make_assets.py` | regenerates all of the above (Python 3 standard library only) |
| `camera.hpp`, `layers.hpp`, `tilemap.hpp` | `Camera`; `Layer`, `ParallaxLayer`; `TileMap`, `TileLayer` |
| `entity.hpp`, `actors.hpp`, `actors.cpp` | `Entity` and `Pool`; the classes derived from `Entity` (declared, then their methods) |
| `levels.hpp`, `world.hpp` | levels as data; `World` |
| `scroller.cpp` | the cartridge hints, the shared resources, the three scenes and `main()` |
| `steps/step1` ... `steps/step4` | the program as it stands after each step, one folder each (step 5 is the folder above) |
| `steps/src/`, `steps/make_steps.py` | the annotated master the steps are cut from (see [Build it](#build-it)) |
| `bench/dispatch.cpp` | a micro-benchmark for [Measuring the frame budget](#measuring-the-frame-budget) |

The code uses the shared game library of [`examples/lib/`](examples/lib/) (`Vec2`, `Sprite`, `Animation`,
`Text`, `Gamepad`, `Sound`, `Music`, `Scene`, `Game`); it is included whole with
`#include "../lib/gamelib.hpp"`.

**What the compilers made us write differently.** The subset of C++ that v32cxx accepts ([chapter 5](05-cpp-on-vircon32.md#what-is-not-there)) and the C compilers behind it
shaped a few details. They are collected here so that they do not look arbitrary later (version 20261128 needed more of them: a `place()` helper instead of `Entity::spawn(x, y)`, enum constants for array sizes and only one constructor per overloaded float function; 20261129 does not):

| Where | What | Instead |
|---|---|---|
| global initializers | v32cc will not take a `const int` variable in a global initializer (the stock compiler does) | a `#define` for the map width |
| data tables | v32cc rejects `sizeof(table) / sizeof(table[0])` in a global initializer | a sentinel entry (a wave with `x` of -1) ends the table |
| classes | no `static` members, nested classes or class-scope enums | file-scope enums and functions |

## Memory: a level is one allocation

[Chapter 8](08-memory.md#where-objects-live) lists where an object can live. The scroller uses three
places, one for each lifetime:

* **File scope**, for what lives as long as the program: the two `SpriteSheet`s and the `Sound` and
  `Music` objects. v32cxx builds file-scope objects at the top of `main()`.
* **The heap, once per level**: `new PlayScene(...)`. The scene contains a `World`, which contains the
  ship and *all the pools' storage*: `Shot shots[24]`, `Drone drones[12]`, and so on, as arrays of
  objects held by value. Building the `PlayScene` constructs them all, one after another; deleting it
  runs every destructor. `Game::change()` deletes the scene it replaces, so the level's memory is
  released when the next scene takes over.
* **The stack**: temporaries such as a `Vec2` returned by value.

How big is a level? A one-off test program (the `main()` of `scroller.cpp` replaced by a few lines that
call `sizeof`, `new` and `delete` between reads of `get_cycle_counter()`) printed these:

| | |
|---|---|
| `sizeof(PlayScene)` | 1,707 words |
| `new PlayScene()` | 21,136 cycles |
| `delete` of it | 2,360 cycles |

About 7 KB of RAM, and a `new` that costs less than a tenth of one frame's 250,000 cycles, paid once at
the start of a level. The alternative, `new Shot` for each bullet and `delete` when it leaves the screen,
would pay an allocator call on every shot and leave holes in the heap; a pool pays nothing after the
start and *cannot* run out of memory in the middle of a fight (it runs out of slots instead, and
`acquire()` says so by returning 0: the game just does without that bullet).

## Step 1: a camera and parallax layers

The first program draws two layers of background that slide at different speeds while the camera moves
by itself at 1.5 pixels per frame. Nothing is interactive yet.

The camera is a small value with three jobs: remember where the screen is, move, and say whether
something is on it.

```cpp
#pragma once
// camera.hpp: the horizontal camera.
//
// The world is wider than the screen.  Everything that exists lives in WORLD coordinates; only
// drawing converts to SCREEN coordinates, by subtracting the camera.  There is no vertical
// scrolling, so a world y is already a screen y.

// The world x of the screen's left edge, and how fast it moves.
class Camera {
public:
    float x;
    float speed;                       // world pixels per frame

    Camera(float scrollSpeed = 0.0) : x(0.0), speed(scrollSpeed) {}

    void update() { x += speed; }

    // Is something centered at worldX, "half" pixels wide on each side, on the screen?
    bool sees(float worldX, float half) const {
        return worldX + half > x && worldX - half < x + screen_width;
    }
};
```

`sees()` is the camera's most useful function: every `draw()` that may be called for something outside
the screen should ask it first. The GPU charges the full size of a region even when it is mostly (or
entirely) off screen, so a draw that cannot be seen is pure waste
([chapter 10](10-graphics.md#the-pixel-budget)).

The background is a `Layer`, an abstract class with one pure virtual function, and `ParallaxLayer` is the
first implementation:

```cpp
#pragma once
// layers.hpp: things drawn behind the action, back to front, each one a Layer.

// What every background layer can do: draw itself for a given camera.
class Layer {
public:
    virtual ~Layer() {}
    virtual void draw(const Camera &cam) = 0;
};

// A picture that repeats horizontally and slides at a fraction of the camera's speed: the
// smaller the factor, the farther away it looks.
class ParallaxLayer : public Layer {
public:
    int texture;
    int region;
    int width;                         // of the region, in pixels: the repeat distance
    float top;                         // screen y of the region's top edge
    float factor;                      // 0.0 = fixed, 1.0 = moves with the world

    ParallaxLayer(int tex = -1, int reg = 0, int w = 640, float y = 0.0, float f = 0.5)
        : texture(tex), region(reg), width(w), top(y), factor(f) {}

    void draw(const Camera &cam) {
        int offset = (int)(cam.x * factor) % width;       // 0 .. width-1
        select_texture(texture);
        select_region(region);
        draw_region_at(-offset, (int)top);                // the picture, shifted left
        if (offset > 0) draw_region_at(width - offset, (int)top);   // its repeat fills the gap
    }
};
```

A parallax layer is a picture that repeats every `width` pixels and moves at `factor` times the camera's
speed: the stars at 0.1, the mountains at 0.35. The offset is `cam.x * factor` wrapped to the picture's
width; the picture is drawn at `-offset` and, when part of the gap is left, once more at
`width - offset`. (This is why the pictures were made to tile: `make_assets.py` builds the mountains from
whole numbers of sine periods.) `ParallaxLayer` has a constructor with default arguments, so it can be a
member constructed in the `World`'s initializer list and also default-constructed.

The `World` of step 1 holds a camera, two layers and an array of `Layer *`. The loop in `draw()` does not
know what kind of layers it has:

```cpp
#pragma once
// world.hpp: the World owns everything that exists while a level is played: the camera, the
// background layers, the terrain and every entity, in pools whose storage is part of the object.
// Building a World allocates nothing at run time except the World itself; deleting one frees
// the lot.  "Start the level again" is "make a new World".

class World {
public:
    Game *game = 0;
    const Gamepad *pad = 0;
    Camera camera;
    ParallaxLayer stars;
    ParallaxLayer mountains;
    Layer *layers[3];
    int layerCount = 0;

    World()
        : camera(1.5),
          stars(Backdrop, RegStars, 640, 0.0, 0.1),
          mountains(Backdrop, RegMountains, 640, 220.0, 0.35)
    {
        layers[layerCount++] = &stars;
        layers[layerCount++] = &mountains;
    }

    // Begins a level.  The scene calls this when it becomes current, because only then does it
    // know the Game (and so the gamepad).
    void start(Game *g, int levelNumber, int startScore, int startLives) {
        game = g;
        pad = &g->pad1;
    }

    void update() {
        float endX = 1000000.0;                    // no end until there is a map
        if (camera.x < endX) {
            camera.update();
        } else {
            camera.x = endX;
        }
    }

    void draw() {
        for (int i = 0; i < layerCount; i++) layers[i]->draw(camera);
    }

};
```

And the program: the scene that owns the world, and `main()`. (The header comment of `scroller.cpp`
describes the finished game, and the file lists in it grow as the steps add files.)

```cpp
// scroller.cpp: "Starfall", a side-scrolling shooter in C++ for Vircon32.
//
//   v32c++ --silence-unused-args -o obj/scroller.c scroller.cpp && ./Make.sh
//
// D-pad flies the ship, A fires, Start pauses.  Layout: camera.hpp, layers.hpp, tilemap.hpp
// (the backdrop and the ground), entity.hpp, actors.hpp and actors.cpp (the things that move),
// levels.hpp (the levels as data), world.hpp (a level being played).  This file has the cartridge
// hints, the shared resources and the scenes.

#title "Starfall"
#version 1.0
#texture Sheet "../../assets/sheet.png"
#texture Backdrop "../../assets/backdrop.png"

#include "../../../lib/gamelib.hpp"

// Resources every class may use.  File-scope objects are built at the top of main().
SpriteSheet sheet(Sheet);
SpriteSheet backdropSheet(Backdrop);

#include "../../assets/layout.hpp"
#include "camera.hpp"
#include "layers.hpp"
#include "world.hpp"

// A level being played.  It owns a World, so starting it again means making a new PlayScene.
class PlayScene : public Scene {
public:
    World world;
    int levelNumber;
    int startScore;
    int startLives;

    PlayScene(int level = 0, int score = 0, int lives = 3)
        : levelNumber(level), startScore(score), startLives(lives)
    {}

    void enter() {
        world.start(game, levelNumber, startScore, startLives);
    }

    void update();
    void draw() { world.draw(); }
};

void PlayScene::update() {
    world.update();
}

void main() {
    defineSheetRegions(sheet);
    defineBackdropRegions(backdropSheet);
    Game game;
    game.run(new PlayScene());
}
```

Two library pieces appear here without introduction: `SpriteSheet` holds a texture and defines its
regions (the generated `defineBackdropRegions()` calls it), and `Game::run()` is the frame loop. Build
and run it from `examples/scroller/steps/step1/`:

```sh
v32c++ --silence-unused-args -o obj/scroller.c scroller.cpp && ./Make.sh
v32sim -B StandardBios.v32 bin/scroller.v32
```

`--silence-unused-args` is for the parameters of the game's own functions that do not read their argument
(a virtual `onHit(int damage) {}` that does nothing, a `draw(const Camera &cam)` that ignores the camera), which the stock
compiler warns about, "argument is not used". The empty `enter() {}` of the library needs no flag any more: v32c++
silences the unused `this` by itself. The flag is kept in the generated `Make.sh`. The `--screenshot-at` option of v32sim captures the next steps' pictures.

## Step 2: terrain from a tile map

The ground is a grid of 40 x 40 pixel tiles. A level's terrain is stored as one string per row, in a
generated header, so that it can be read (and edited) as a picture:

```cpp
enum TerrainSize { TerrainRows = 9 };   // an enum constant: a const int ...

#define Terrain1Cols 100        // a #define: v32cc will not take a cons ...
const char *terrain1[TerrainRows] = {
    ".........................RRRRRRRRRRRRRRRRRRRRRRRRR.....RRRR.....RR. ...
    "............................RR..................................... ...
    "................................................................... ...
    "................................................................... ...
    "................................................................... ...
    "................................................................... ...
    "............=..=.....................============.................. ...
    "..........==#==#=............========############=.............==== ...
    "==========#######============#####################=============#### ...
};
```

`'.'` is empty, `'='` grass (the top of the ground), `'#'` dirt and `'R'` the rock of the ceiling.
(The rows of the real file are 100 characters wide; the listing shows its start.) `TerrainRows` is an
enum constant because of the array-size rule above. A map drawn in [Tiled](https://www.mapeditor.org) can take the place of such rows: [chapter 10](10-graphics.md#tile-maps) shows `#tilemap`.

`TileMap` knows how to read such rows and ask questions of them; `TileLayer` is the second `Layer`:

```cpp
#pragma once
// tilemap.hpp: the ground as a grid of 40 x 40 tiles, and the Layer that draws it.

const int TileSize = 40;

// A grid of tiles stored as strings, one per row (see terrain.hpp).  It does not own the rows.
class TileMap {
public:
    const char **rows;
    int cols;
    int rowCount;

    TileMap() : rows(0), cols(0), rowCount(0) {}

    void set(const char **r, int c, int rc) { rows = r; cols = c; rowCount = rc; }

    // The tile character at a column and row; '.' (empty) outside the map.
    char at(int col, int row) const {
        if (col < 0 || col >= cols || row < 0 || row >= rowCount) return '.';
        return rows[row][col];
    }

    // Is the world point (x, y) inside a solid tile?
    bool solidAt(float x, float y) const {
        return at((int)x / TileSize, (int)y / TileSize) != '.';
    }

    // The y of the top of the ground in a column: the first grass tile from the top.
    float groundTop(int col) const {
        for (int row = 0; row < rowCount; row++) {
            if (at(col, row) == '=') return row * TileSize;
        }
        return rowCount * TileSize;
    }

    float width() const { return cols * TileSize; }
};

// The GPU region that shows each tile character.
int tileRegion(char tile) {
    if (tile == '=') return RegGrass;
    if (tile == '#') return RegDirt;
    return RegRock;
}

// Draws only the columns that are on the screen, and only the tiles that are not empty.
class TileLayer : public Layer {
public:
    int texture;
    const TileMap *map;

    TileLayer(int tex = -1) : texture(tex), map(0) {}

    void draw(const Camera &cam) {
        int camX = (int)cam.x;
        int first = camX / TileSize;
        int last = first + screen_width / TileSize + 1;        // one extra: the partly visible one
        select_texture(texture);
        for (int col = first; col <= last; col++) {
            for (int row = 0; row < map->rowCount; row++) {
                char tile = map->at(col, row);
                if (tile == '.') continue;
                select_region(tileRegion(tile));
                draw_region_at(col * TileSize - camX, row * TileSize);
            }
        }
    }
};
```

`TileMap` does not own its rows, it points at them (`const char **rows`): the data lives in the generated
header, in the cartridge's constant data. `at()` is bounds-checked, so callers never have to think about
the edges of the map; `solidAt()` and `groundTop()` are the questions the game will need (is this world
point inside the ground? where does the ground start in this column?).

`TileLayer::draw()` is the first piece of code whose *cost* matters, because it runs every frame over
17 columns by 9 rows. It draws only the columns that overlap the screen and skips empty tiles. It is
correct and simple, and in [Measuring the frame budget](#measuring-the-frame-budget) it turns out to be
the single most expensive thing the CPU does.

A level is a `LevelDef`: for now a name, a tile map, its width and a scroll speed. `levels` is a table of
them, and the game code reaches a level only through it:

```cpp
#pragma once
// levels.hpp: what a level is, as data.  A level is a tile map, a scroll speed and (from step 4)
// a table of waves; the game code never mentions a particular level.

struct LevelDef {
    const char *name;
    const char **terrain;              // the tile map rows
    int cols;
    float scroll;                      // camera speed, pixels per frame
};

const LevelDef levels[2] = {
    { "SECTOR 1", terrain1, Terrain1Cols, 1.5
    }
};
```

The changes to `World` are small: a `TileMap` and a `TileLayer` as members, the layer added to the array,
and `start()` pointing the map at the level's rows and taking the scroll speed from it. `update()` stops
the camera at the end of the map.

A note on the notation. From here on, a change to a file that is already shown is written as a **diff** against the previous step. A line that starts with `+` is **added** in this step, a line that starts with `-` is **removed** (or replaced by the `+` lines next to it), and a line that starts with a space is unchanged context, there to show where the change goes. A line such as `@@ -10,6 +10,8 @@` only says where in the file the piece is (line 10, six lines before and eight after); you can skip it. Apply the `+` and `-` lines by hand, or open the file of the step in `steps/`, which already has them.

```diff
@@ -10,6 +10,8 @@
     const Gamepad *pad = 0;
     Camera camera;
+    TileMap terrain;
     ParallaxLayer stars;
     ParallaxLayer mountains;
+    TileLayer ground;
     Layer *layers[3];
     int layerCount = 0;
@@ -19,7 +21,10 @@
           stars(Backdrop, RegStars, 640, 0.0, 0.1),
           mountains(Backdrop, RegMountains, 640, 220.0, 0.35)
+        , ground(Sheet)
     {
         layers[layerCount++] = &stars;
         layers[layerCount++] = &mountains;
+        layers[layerCount++] = &ground;
+        ground.map = &terrain;
     }
 
@@ -29,8 +34,13 @@
         game = g;
         pad = &g->pad1;
+        const LevelDef &def = levels[levelNumber];
+        terrain.set(def.terrain, def.cols, TerrainRows);
+        camera.x = 0.0;
+        camera.speed = def.scroll;
     }
 
     void update() {
         float endX = 1000000.0;                    // no end until there is a map
+        endX = terrain.width() - screen_width;
         if (camera.x < endX) {
             camera.update();
```

(`ground(Sheet)` passes the texture's number, the name the `#texture Sheet` hint gave; the layer is built
with only its texture, and `ground.map = &terrain` points it at the map in the constructor body.)
Run it: the ground scrolls at the camera's speed, the mountains at about a third of it, the stars at a
tenth.

![The parallax layers and the tile map](images/scroller-layers.png)

## Step 3: entities, a pool, the ship

Now the things that move. Everything derives from `Entity`:

```cpp
#pragma once
// entity.hpp: Entity, the base of everything that moves, and Pool, a fixed set of entities.

class World;                           // defined later; entities only keep a pointer to it

// Anything in the game world.  The frame loop only knows this interface: it calls update()
// and draw() through a pointer to Entity and each class does its own thing (a virtual call).
class Entity {
public:
    World *world;
    bool alive;                        // a pool slot is free when this is false
    Vec2 pos;                          // world coordinates of the center
    Vec2 vel;                          // world pixels per frame
    float halfW;                       // half the hit box, for collisions and culling
    float halfH;
    Sprite sprite;

    Entity() : world(0), alive(false), pos(), vel(), halfW(8.0), halfH(8.0), sprite() {}
    virtual ~Entity() {}

    // Brings a pool slot to life at a position.  Each class resets its own state in its spawn(),
    // after the shared part: Entity::spawn(x, y).
    virtual void spawn(float x, float y) {
        pos = Vec2(x, y);
        vel = Vec2(0.0, 0.0);
        alive = true;
    }
    virtual void update() = 0;
    virtual void draw(const Camera &cam) {
        if (!cam.sees(pos.x, halfW + 4.0)) return;        // never ask the GPU for what is not seen
        sprite.pos.x = pos.x - cam.x;
        sprite.pos.y = pos.y;
        sprite.draw();
    }
    virtual void onHit(int damage) {}                    // something shot or touched it

    void kill() { alive = false; }

    // Do the hit boxes of two entities overlap?  Four comparisons, no temporary objects.
    bool touches(const Entity &o) const {
        float dx = pos.x - o.pos.x;
        float dy = pos.y - o.pos.y;
        if (dx < 0.0) dx = -dx;
        if (dy < 0.0) dy = -dy;
        return dx < halfW + o.halfW && dy < halfH + o.halfH;
    }
};

enum PoolLimit { MaxPool = 32 };

// A fixed set of entities that are built once and reused.  Nothing is allocated while the game
// runs: acquire() hands out a slot that is not alive, kill() gives it back.
class Pool {
public:
    Entity *items[MaxPool];
    int count;

    Pool() : count(0) {}

    void add(Entity *e) { items[count] = e; count++; }

    // The first free slot, or 0 when the pool is full (the caller just does without).
    Entity *acquire() {
        for (int i = 0; i < count; i++) {
            if (!items[i]->alive) return items[i];
        }
        return 0;
    }

    void update() {
        for (int i = 0; i < count; i++) {
            if (items[i]->alive) items[i]->update();
        }
    }

    void draw(const Camera &cam) {
        for (int i = 0; i < count; i++) {
            if (items[i]->alive) items[i]->draw(cam);
        }
    }

    void clear() {
        for (int i = 0; i < count; i++) items[i]->alive = false;
    }

    int aliveCount() const {
        int n = 0;
        for (int i = 0; i < count; i++) if (items[i]->alive) n++;
        return n;
    }
};
```

Points worth stopping at:

* **State is public and small.** An entity has a position, a velocity, a half-size (for collisions *and*
  for culling in `draw()`), a `Sprite` and a pointer to the `World` it belongs to. The `world` pointer is
  how an entity reaches the camera, the terrain and the services of the world (`fire()`, `explode()`)
  without being a member of it: the classes are declared before `World`, and only a forward declaration
  is needed.
* **`alive` is the pool's free list.** A slot is free when it is not alive. There is no list to
  maintain.
* **Three virtual functions, one pure.** `update()` is pure: every kind of entity moves in its own way.
  `draw()` has a default (cull, convert world to screen, draw the sprite), so most classes do not write
  one. `spawn()` re-initializes a slot when it is handed out; this is what a constructor would do for an
  object that is not being constructed, and why each class resets its own state in it.
* **`onHit()` is an empty virtual function**, not a pure one: bullets, explosions and the ship have
  nothing to do when something hits them, enemies do.
* **`touches()` compares floats and builds nothing.** The library has `Rect::overlaps()`, but making two
  `Rect`s per test is far more expensive than four comparisons ([the measurements below](#measuring-the-frame-budget)).

`Pool` holds pointers to entities, whatever their class. It does not own them: they are members of the
`World`, and the pool is only a view that can find a free one. That is how one class serves every kind
of entity without templates:

```cpp
Entity *e = shotPool.acquire();     // a free Shot, as an Entity *
if (e != 0) e->spawn(x, y);         // a virtual call: Shot::spawn
```

A pointer to a derived class converts to a pointer to its base class implicitly, which is what lets
`pool.add(&shots[i])` work; for the other direction (when an entity needs to be seen as a `Ship`, say)
the world simply keeps a typed member, `Ship ship;`.

The ship and the bullet. The classes are declared first, in `actors.hpp`:

```cpp
class Ship : public Entity {
public:
    Animation flame;                   // the engine flame: three frames
    int cooldown;                      // frames until it may fire again
    int invulnerable;                  // frames of protection left after being hit

    Ship();
    void spawn(float x, float y);
    void update();
};
```

```cpp
class Shot : public Entity {
public:
    Shot();
    void spawn(float x, float y);
    void update();
};
```

Their methods come in `actors.cpp`, *after* `World`, because they call `world->fire()` and read
`world->camera`: a method body that uses a class must come after the class's definition. The file is
`#include`d by `scroller.cpp`: v32cxx works on one translation unit, so a ".cpp" is just a file that is
included in the right place.

```cpp
// actors.cpp: the methods of the entity classes that need the World (and so come after it).

Ship::Ship() : flame(RegShip0, 3, 4), cooldown(0), invulnerable(0) {
    sprite = Sprite(sheet, RegShip0);
    halfW = 18.0;
    halfH = 9.0;
}

void Ship::spawn(float x, float y) {
    Entity::spawn(x, y);
    cooldown = 0;
}

void Ship::update() {
    const Gamepad &pad = *world->pad;
    const Camera &cam = world->camera;
    pos.x += cam.speed + pad.dx() * 3.0;       // the ship rides the camera, and moves on top of it
    pos.y += pad.dy() * 3.0;
    if (pos.x < cam.x + 24.0) pos.x = cam.x + 24.0;
    if (pos.x > cam.x + screen_width - 24.0) pos.x = cam.x + screen_width - 24.0;
    if (pos.y < 20.0) pos.y = 20.0;
    if (pos.y > 340.0) pos.y = 340.0;

    flame.update();
    sprite.region = flame.region();

    if (cooldown > 0) cooldown--;
    if (pad.held(BtnA) && cooldown == 0) {
        world->fire(pos.x + 24.0, pos.y);
        cooldown = 7;
    }
    if (invulnerable > 0) {
        invulnerable--;
        sprite.visible = (invulnerable / 4) % 2 == 0;          // blink while protected
    } else {
        sprite.visible = true;
    }
}

Shot::Shot() {
    sprite = Sprite(sheet, RegShot);
    halfW = 6.0;
    halfH = 2.0;
}

void Shot::spawn(float x, float y) {
    Entity::spawn(x, y);
    vel.x = 7.0;
}

void Shot::update() {
    pos.x += vel.x + world->camera.speed;     // faster than the camera, so it leaves the screen
    if (pos.x > world->camera.x + screen_width + 20.0 || world->terrain.solidAt(pos.x, pos.y)) {
        kill();
    }
}
```

Notice `Ship::update()`: the ship's x grows by `cam.speed` every frame *plus* the player's movement, so
on the screen it stays put unless the player moves it; then it is clamped to the camera's window. The
bullet's x grows by its own speed *plus* the camera's, so its speed relative to the screen is constant.
And `sprite = Sprite(sheet, RegShip0)` in a constructor body builds a temporary and assigns it:
`Sprite` is a value type, the library's [chapter 10](10-graphics.md#a-sprite-class) type.

The world's changes: the ship, the 24 shots, a pool for them, a list of pools that are all updated and
drawn the same way, and `fire()`.

```diff
@@ -5,4 +5,10 @@
 // the lot.  "Start the level again" is "make a new World".
 
+// How many of each thing can exist at once.  They are enum constants because v32c++ wants an
+// array size to be a literal, a #define or an enum constant (a "const int" is not enough).
+enum PoolSizes {
+    ShotCount = 24
+};
+
 class World {
 public:
@@ -16,4 +22,9 @@
     Layer *layers[3];
     int layerCount = 0;
+    Ship ship;
+    Shot shots[ShotCount];
+    Pool shotPool;
+    Pool *pools[5];                    // everything that is updated and drawn the same way
+    int poolCount = 0;
 
     World()
@@ -27,4 +38,7 @@
         layers[layerCount++] = &ground;
         ground.map = &terrain;
+        ship.world = this;
+        for (int i = 0; i < ShotCount; i++) { shots[i].world = this; shotPool.add(&shots[i]); }
+        pools[poolCount++] = &shotPool;
     }
 
@@ -38,4 +52,11 @@
         camera.x = 0.0;
         camera.speed = def.scroll;
+        ship.spawn(camera.x + 100.0, 180.0);
+    }
+
+    // Launches the player's bullet from (x, y), if a slot is free.
+    void fire(float x, float y) {
+        Entity *e = shotPool.acquire();
+        if (e != 0) e->spawn(x, y);
     }
 
@@ -48,8 +69,12 @@
             camera.x = endX;
         }
+        if (ship.alive) ship.update();
+        for (int i = 0; i < poolCount; i++) pools[i]->update();
     }
 
     void draw() {
         for (int i = 0; i < layerCount; i++) layers[i]->draw(camera);
+        for (int i = 0; i < poolCount; i++) pools[i]->draw(camera);
+        if (ship.alive) ship.draw(camera);
     }
 
```

`World::update()` calls `ship.update()` directly (the ship is a `Ship`, the compiler knows which function)
and then goes through the pools with `pools[i]->update()`, which calls `items[j]->update()`. That is the
one place where a virtual call happens in a loop. `-vv` shows what it is in C:

```c
void Pool__update__void(Pool * this)
{
    for (int i = 0; (i < this->count); (i++))
    {
        if (this->items[i]->alive)
        /* virtual call: dispatched through the vtable at runtime ... */
        this->items[i]->vtable->Entity__update__void(this->items[i]);
    }
}
```

(from `v32c++ -vv`; the comment is shortened). Each object starts with a pointer to its class's table
of function pointers, and the call loads it, loads the function and calls it with the object as `this`.
Hold D-pad and A: the ship moves and fires.

## Step 4: enemies, waves and collisions

Enemies share hit points, a score value and a hit flash, so they have a base class of their own, which
is also abstract (it leaves `update()` to the kinds):

```cpp
class Enemy : public Entity {
public:
    int hp;
    int points;                        // the score it is worth
    int flash;                         // frames of "just hit" tint left

    Enemy() : hp(1), points(0), flash(0) {}
    void onHit(int damage);
    void tick();                       // the per-frame work every enemy shares
};
```

```cpp
class Drone : public Enemy {
public:
    Animation anim;
    float baseY;
    float phase;

    Drone();
    void spawn(float x, float y);
    void update();
};
```

```cpp
class Tank : public Enemy {
public:
    Animation anim;
    int reload;

    Tank();
    void spawn(float x, float y);
    void update();
};
```

The rest (`EnemyShot`, `Explosion`) is in [`actors.hpp`](examples/scroller/actors.hpp). The
behaviour is in `actors.cpp`. `Enemy::onHit()` is what makes a destroyed enemy explode and score;
`Drone` and `Tank` differ only in how they move:

```cpp
void Enemy::onHit(int damage) {
    hp -= damage;
    flash = 4;
    sprite.tint = HitTint;
    if (hp <= 0) {
        kill();
        world->explode(pos.x, pos.y);
        world->addScore(points);
    }
}
```

```cpp
void Drone::spawn(float x, float y) {
    Entity::spawn(x, y);
    hp = 2;
    flash = 0;
    sprite.tint = color_white;
    baseY = y;
    phase = x * 0.02;                          // neighbours in a line are out of step
    vel.x = -1.2;
}
```

```cpp
void Drone::update() {
    tick();
    phase += 0.07;
    pos.x += vel.x;
    pos.y = baseY + 32.0 * sin(phase);
    anim.update();
    sprite.region = anim.region();
    if (pos.x < world->camera.x - 40.0) kill();
}
```

```cpp
void Tank::update() {
    tick();
    pos.x += vel.x;
    pos.y = world->terrain.groundTop((int)pos.x / TileSize) - halfH;      // follow the ground
    anim.update();
    sprite.region = anim.region();
    if (reload > 0) reload--;
    const Ship &ship = world->ship;
    if (reload == 0 && ship.alive && pos.x - ship.pos.x > 100.0 &&
        world->camera.sees(pos.x, 0.0)) {
        world->enemyFire(pos.x, pos.y - 14.0, (ship.pos - pos).normalized());
        reload = 100;
    }
    if (pos.x < world->camera.x - 60.0) kill();
}
```

A drone flies a sine wave around the height it was launched at; neighbours in a line are out of step
because each starts at a phase taken from its x. A tank follows the ground (it asks the terrain where
the ground is in its column) and, when it is on screen and the ship is far enough to the left, fires at
it: `(ship.pos - pos).normalized()` is a `Vec2` expression, the value type working as it should, and
`enemyFire()` turns that direction into a bullet's velocity. Two details about how a subclass uses its
base: `Entity::spawn(x, y)` is the shared part of every `spawn()`: a qualified call to the base class's method, which is a direct, non-virtual call, and
`tick()` is the per-frame work *every* enemy does, called first by each kind's `update()`.

**Levels as data.** A wave says: when the right edge of the screen is within 60 pixels of world x, launch
`count` enemies of `kind`, `gap` pixels apart, at height `y`. The table is sorted by `x` and ends with
an entry whose `x` is -1:

```cpp
enum Kind { KindDrone, KindTank };

// "When the right edge of the screen reaches world x, launch `count` enemies of this kind,
// the first at x and the others `gap` pixels further right, at height y."
struct Wave {
    int x;
    int kind;
    int count;
    int y;
    int gap;
};
```

```cpp
const Wave level1Waves[] = {
    {  700, KindDrone, 4, 150, 50 },
    { 1000, KindDrone, 3, 120, 60 },
    { 1150, KindTank,  1,   0,  0 },
    { 1400, KindDrone, 5, 180, 45 },
```

(the table continues; the full file has 13 waves for the first level and 14 for the second.) Reading
the table is a cursor, `nextWave`, that only moves forward. Launching a wave is a loop over `acquire()`:

```cpp
    void launch(const Wave &w) {
        Pool *pool = (w.kind == KindTank) ? &tankPool : &dronePool;
        for (int i = 0; i < w.count; i++) {
            Entity *e = pool->acquire();
            if (e == 0) break;                     // no slot left: skip the rest of the wave
            e->spawn(w.x + i * w.gap, w.y);
        }
    }
```

```cpp
    void spawnWaves() {
        while (level->waves[nextWave].x >= 0 &&
               camera.x + screen_width + 60.0 >= level->waves[nextWave].x) {
            launch(level->waves[nextWave]);
            nextWave++;
        }
    }
```

If the pool is full, `launch()` simply stops: the wave is thinner than designed, nothing crashes, no
memory is touched. The pool sizes were chosen so that this rarely happens in these two levels.

**Collisions.** The world does them, in three small loops that are the same for every kind because they
work on pools and `Entity` pointers:

```cpp
    void bulletsVersus(Pool &bullets, Pool &targets) {
        for (int i = 0; i < bullets.count; i++) {
            Entity *b = bullets.items[i];
            if (!b->alive) continue;
            for (int j = 0; j < targets.count; j++) {
                Entity *t = targets.items[j];
                if (!t->alive) continue;
                if (b->touches(*t)) {
                    t->onHit(1);
                    b->kill();
                    break;
                }
            }
        }
    }
```

```cpp
    void shipVersus(Pool &others) {
        for (int i = 0; i < others.count; i++) {
            Entity *o = others.items[i];
            if (o->alive && ship.touches(*o)) {
                o->onHit(5);
                shipHit();
                return;
            }
        }
    }
```

```cpp
    void collide() {
        if (ship.alive && shipInTerrain()) shipHit();
        bulletsVersus(shotPool, dronePool);
        bulletsVersus(shotPool, tankPool);
        if (ship.alive) {
            shipVersus(dronePool);
            shipVersus(tankPool);
            shipVersus(enemyShotPool);
        }
    }
```

`bulletsVersus()` is generic in the sense that matters: it does not know about drones and tanks, only
that the things in `targets` have a hit box and an `onHit()`. Adding a third kind of enemy needs a new
pool in the list and one more line in `collide()`. A shot that hits calls `t->onHit(1)`; the right
override runs (`Enemy::onHit()`); the ship touching an enemy shot calls `EnemyShot::onHit()`, which
just kills it. The terrain is tested separately, with five probe points around the ship
(`shipInTerrain()`), and shots test the terrain themselves.

This is O(shots x enemies) per frame: 24 x 18 = 432 box tests at most, and a dead slot costs one test of
`alive`. It is not free (see the profile below), but it is simple, and for this many objects a grid or a
sweep would cost more than it saves.

For now the ship, when hit, only explodes and starts again, protected for two seconds (it blinks). Fire
at the first wave:

![The ship, drones, a tank and shots](images/scroller-play.png)

## Step 5: sound, scenes and levels

The last step adds what turns the program into a game. Sound first. The library's `Sound` plays an
effect on the first free one of channels 1 to 15 and `Music` loops a track on channel 0
([chapter 12](12-sound.md#music-and-looping)); both are file-scope objects in `scroller.cpp`, hinted
with `#sound`, and the code that raises an event just says so (`shootFx.play()` in `Ship::update()`,
`boomFx.play()` in `World::explode()`, `hurtFx.play()` when the ship is hit, `clearFx.play()` at the end
of a level). The sound is not entangled with the game's logic: it is one line at the event.

Then the rules, in `World`: score, lives, and a phase (`PhasePlaying`, `PhaseCleared`, `PhaseLost`) with a
`Countdown` from the library that lets the "level clear" and "game over" moments last a couple of
seconds before the scene reacts. The HUD is a handful of `Text` calls and icons. All of it is a diff on
`world.hpp`:

```diff
@@ -15,4 +15,6 @@
 };
 
+enum Phase { PhasePlaying, PhaseCleared, PhaseLost };
+
 class World {
 public:
@@ -41,4 +43,10 @@
     const LevelDef *level = 0;
     int nextWave = 0;
+    int levelIndex = 0;
+    int score = 0;
+    int lives = 3;
+    Phase phase = PhasePlaying;
+    Countdown timer;
+    Text hud;
 
     World()
@@ -47,4 +55,5 @@
           mountains(Backdrop, RegMountains, 640, 220.0, 0.35)
         , ground(Sheet)
+        , hud(color_white, 1)
     {
         layers[layerCount++] = &stars;
@@ -77,4 +86,8 @@
         nextWave = 0;
         ship.spawn(camera.x + 100.0, 180.0);
+        levelIndex = levelNumber;
+        score = startScore;
+        lives = startLives;
+        phase = PhasePlaying;
     }
 
@@ -94,7 +107,9 @@
         Entity *e = blastPool.acquire();
         if (e != 0) e->spawn(x, y);
+        boomFx.play();
     }
 
     void addScore(int points) {
+        score += points;
     }
 
@@ -156,5 +171,16 @@
     void shipHit() {
         if (!ship.alive || ship.invulnerable > 0) return;
+#ifdef GODMODE
+        return;                                    // for testing: build with -DGODMODE
+#endif
         explode(ship.pos.x, ship.pos.y);
+        hurtFx.play();
+        lives--;
+        if (lives <= 0) {
+            ship.alive = false;
+            phase = PhaseLost;
+            timer.start(150);
+            return;
+        }
         ship.spawn(camera.x + 100.0, 180.0);       // back to the start position, protected for a while
     }
@@ -172,4 +198,5 @@
 
     void update() {
+        if (phase == PhaseCleared || phase == PhaseLost) timer.tick();
         float endX = 1000000.0;                    // no end until there is a map
         endX = terrain.width() - screen_width;
@@ -178,4 +205,9 @@
         } else {
             camera.x = endX;
+            if (phase == PhasePlaying) {
+                phase = PhaseCleared;
+                timer.start(180);
+                clearFx.play();
+            }
         }
         spawnWaves();
@@ -189,5 +221,23 @@
         for (int i = 0; i < poolCount; i++) pools[i]->draw(camera);
         if (ship.alive) ship.draw(camera);
+        drawHud();
+    }
+
+    void drawHud() {
+        hud.draw(10, 6, "SCORE");
+        hud.numberPadded(70, 6, score, 6);
+        for (int i = 0; i < lives; i++) {
+            Sprite icon(sheet, RegLife);
+            icon.pos = Vec2(300.0 + i * 26.0, 16.0);
+            icon.draw();
+        }
+        hud.drawRight(screen_width - 10, 6, levels[levelIndex].name);
+#ifdef SHOW_STATS
+        hud.draw(10, 30, "CYCLES");
+        hud.number(80, 30, game->cycles);
+#endif
     }
 
+    bool cleared() const { return phase == PhaseCleared && timer.done(); }
+    bool lost() const    { return phase == PhaseLost && timer.done(); }
 };
```

The second level is only data: a second map, a faster scroll speed and a denser table of waves:

```cpp
const LevelDef levels[2] = {
    { "SECTOR 1", terrain1, Terrain1Cols, 1.5
      , level1Waves
    }
    , { "SECTOR 2", terrain2, Terrain2Cols, 2.0, level2Waves }
};
```

Finally the scenes. `PlayScene` owns a `World`, and decides what happens when it is over: level clear
makes the *next* `PlayScene` (carrying the score and the lives), the last one or the last life makes an
`EndScene`. The title and end scenes are tiny:

```cpp
class PlayScene : public Scene {
public:
    World world;
    int levelNumber;
    int startScore;
    int startLives;
    bool paused;

    PlayScene(int level = 0, int score = 0, int lives = 3)
        : levelNumber(level), startScore(score), startLives(lives)
        , paused(false)
    {}

    void enter() {
        world.start(game, levelNumber, startScore, startLives);
        theme.play();
    }
    void leave() { theme.stop(); }

    void update();
    void draw() { world.draw(); }
};
```

```cpp
void PlayScene::update() {
    if (game->pad1.pressed(BtnStart)) {
        paused = !paused;
        if (paused) theme.pause(); else theme.resume();
    }
    if (paused) return;
    world.update();
    if (world.cleared()) {
        if (levelNumber + 1 < 2) game->change(new PlayScene(levelNumber + 1, world.score, world.lives));
        else game->change(new EndScene(true, world.score));
    } else if (world.lost()) {
        game->change(new EndScene(false, world.score));
    }
}
```

```cpp
class TitleScene : public Scene {
public:
    Camera camera;
    ParallaxLayer stars;
    ParallaxLayer mountains;
    Text big;
    Text small;

    TitleScene()
        : camera(1.0), stars(Backdrop, RegStars, 640, 0.0, 0.1),
          mountains(Backdrop, RegMountains, 640, 220.0, 0.35), big(color_yellow, 4),
          small(color_white, 1) {}

    void update();
    void draw();
};
```

```cpp
void TitleScene::update() {
    camera.update();
    if (game->pad1.pressed(BtnStart) || game->pad1.pressed(BtnA)) game->change(new PlayScene());
}
```

(`EndScene` is the same shape. The `Start` button pauses the music and the update; one `bool` and two
lines.) This is the answer to "how do I start a level over?" that a heap-owning language makes harder
than assembly does: nothing is reset by hand. When the player loses, the `EndScene` is a fresh object;
pressing Start there makes a fresh `TitleScene`, which makes a fresh `PlayScene`, which makes a fresh
`World`; the old ones were deleted by `Game::change()`, running their destructors on the way. A bug of
the form "I forgot to clear X when restarting" cannot happen, because there is no old X.

![The title screen](images/scroller-title.png)

## Measuring the frame budget

Two budgets, as always: **250,000 CPU cycles** and **2,073,600 GPU pixels** per frame
([chapter 9](09-game-loop-and-scenes.md#the-cycle-budget), [chapter 10](10-graphics.md#the-pixel-budget)).
To measure a game that plays itself, the finished game can be built with `-DGODMODE` (the ship is never
hurt, so a scripted run reaches the end of the level; the macro is in `World::shipHit()`), and run with
the ship firing all the time while moving up and down. The first 300 frames (the BIOS logo and the title)
are left out.

```sh
v32c++ -DGODMODE --silence-unused-args -o obj/scroller.c scroller.cpp && ./Make.sh
v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=2900 \
       --frame-stats=stats.csv --frame-stats-skip=300 --frame-stats-top=3 \
       --input='Start@30-32,A@40-9000,Up@300-340,Down@700-760' bin/scroller.v32 </dev/null
```

```text
[frame-stats] 2600 frames (first 300 skipped), csv /tmp/god/st.csv
[frame-stats] cpu: mean 9.46%  p95 12.57%  max 15.57%  frames at 100%: 0
[frame-stats] gpu: mean 39.54%  p95 41.61%  max 41.77%  frames at 100%: 0
[frame-stats] gpu.draws                73.34      72      96      99     100       190689
[frame-stats] cpu.cycles            23648.91   23305   31430   33760   38921     61487164
[frame-stats] gpu.pixels           819844.53  815096  862856  866008  866120   2131595776
[frame-stats] 37 distinct regions drawn; by pixels charged (of 1832075776):
[frame-stats]   tex:region        draws         pixels   share  dropped
[frame-stats]       1:1            5196     1197158400   65.3%        0
[frame-stats]       1:2            5198      465740800   25.4%        0
[frame-stats]       0:1           44018       70428800    3.8%        0
```

(Some counters are left out.) Reading it:

* **CPU: 9.5% on average, 15.6% at the worst frame.** About 23,600 cycles of 250,000. The game uses a
  tenth of the CPU: virtual calls, `Vec2` arithmetic, floats and a pool scan or two all fit with a great
  deal of room. A C++ design on this machine is affordable, but it is not free: the assembly scroller of
  the sister series, which stores its objects in parallel arrays and does the same job, spends about
  1.3% of the frame.
* **GPU: 39.5%.** And two thirds of it is the backdrop: region `1:1` (the stars, 640 x 360, drawn twice
  whenever the offset is not zero) is 65% of all the pixels charged and `1:2` (the mountains) 25%. The
  tiles (`0:1`, `0:2`, `0:3`), all the sprites and the text are about a tenth of it. The way to buy back
  GPU time is to draw the layer in two slices that together are exactly one screen wide instead of two
  whole pictures: 230,400 pixels instead of 460,800 for the stars.
* **No frame reaches 100%** of either.

**Where the CPU goes.** v32sim can attribute cycles to functions when the program has debug information
(`v32c++ -g --compiler=v32cc --assembler=v32as`, see [chapter 17](17-debugging.md#debugging-with-v32sim)).
The first time this was run, with the straightforward `TileLayer::draw()` of step 2, this was the top of
the list (the v32cc-built cartridge is a little faster than the stock compiler's: 11.1% against 13.2%):

```sh
v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=2900 --profile-event=cycles \
       --profile-by=function --profile-top=9 --input='...' bin/scroller.v32 </dev/null
```

```text
# 72678042 cycles; hottest functions:
    15442970  21.2%  TileMap__at__int_int
    12695541  17.5%  TileLayer__draw__Camera_ref
     9472579  13.0%  World__bulletsVersus__Pool_ref_Pool_ref
     3831157   5.3%  Entity__touches__Entity_ref
     3401301   4.7%  Pool__draw__Camera_ref
     3339927   4.6%  Pool__update__void
     2965914   4.1%  Sprite__draw__void
     2472547   3.4%  Text__draw__int_int_char_ptr
     1983180   2.7%  draw_region_at
```

Look at the top two lines: `TileMap::at()` and `TileLayer::draw()`, together 39% of the CPU of a game with
entities, collisions and sound, to draw a picture that changes by one pixel per frame. 17 x 9 = 153 cells
per frame, each a bounds-checked function call, a comparison, a call to `tileRegion()` and two GPU calls.
The loop was rewritten (this is the version in the finished game; the plain one is step 2's listing):

```cpp
    void draw(const Camera &cam) {
        int camX = (int)cam.x;
        int first = camX / TileSize;
        int last = first + screen_width / TileSize;
        if (last >= map->cols) last = map->cols - 1;
        select_texture(texture);
        for (int row = 0; row < map->rowCount; row++) {
            const char *line = map->rows[row];
            int y = row * TileSize;
            for (int col = first; col <= last; col++) {
                char tile = line[col];
                if (tile == '.') continue;
                if (tile == '=') select_region(RegGrass);
                else if (tile == '#') select_region(RegDirt);
                else select_region(RegRock);
                draw_region_at(col * TileSize - camX, y);
            }
        }
    }
```

It fetches each row's string once, indexes it directly, chooses the region in place, and draws 17
columns instead of 18 (the plain loop drew one column that nobody sees). The picture is byte-for-byte
the same (the screenshots of the two versions compare equal), and:

| | CPU mean | p95 | max |
|---|---|---|---|
| plain tile loop (step 2) | 13.2% | 16.3% | 19.1% |
| the loop above | 9.5% | 12.6% | 15.6% |
| the same, optimized by `v32opt` (`scrollerOpt.v32`) | 8.3% | 11.2% | 13.7% |

That is the lesson of the profile: the cost that matters was not the C++ feature the chapter is about,
but an inner loop that did needless work 153 times a frame. Now the list of the final game:

```text
# 54422438 cycles; hottest functions:
     9472579  17.4%  World__bulletsVersus__Pool_ref_Pool_ref
     9427555  17.3%  TileLayer__draw__Camera_ref
     3831157   7.0%  Entity__touches__Entity_ref
     3401301   6.2%  Pool__draw__Camera_ref
     3339927   6.1%  Pool__update__void
     2965914   5.4%  Sprite__draw__void
     2472547   4.5%  Text__draw__int_int_char_ptr
     1932850   3.6%  draw_region_at
     1915214   3.5%  TileMap__at__int_int
```

The collision loop (`bulletsVersus()` and `touches()`) is now the biggest item at about a quarter, then the
drawing code.

**What a virtual call costs.** [`bench/dispatch.cpp`](examples/scroller/bench/dispatch.cpp) calls a trivial
method (`n += 1`) 640 times through a pointer to a base class, and 640 times directly on the object, with
the console's cycle counter around each loop (the empty loop's 8 cycles are subtracted). The results are
shown on the screen:

```text
cycles per call (640 calls each)

loop alone                     8
virtual tick()                23
plain method                  16
overlap with Rects           163
overlap with floats           54
```

A virtual call costs **7 cycles more** than a direct one for a body this small: it loads the vtable
pointer from the object, the function pointer from the table, and calls through it. (Here each call also
loads the object's pointer from an array; [chapter 7](07-inheritance-and-virtual.md#what-a-virtual-call-costs)
measures a cleaner 4 with the pointer already in hand. The conclusion is the same.) Seven cycles are
nothing next to what the *bodies* do (a drone's `update()` has a `sin()`; a tank's is far more). The
game makes on the order of 100 virtual calls per frame, update and draw together, which is about 700
cycles, 0.3% of the budget; and the profile above shows the same thing: `Pool::update()` and
`Pool::draw()`, which hold the dispatch, cost 6% each, mostly for the loops around it. The conclusion
for this game (and probably for most of the games this machine can run) is that **virtual dispatch is
not worth avoiding.** What would be worth avoiding is a virtual function that does almost nothing and is
called thousands of times, per tile for example: that is why the `Layer` of tiles is one virtual `draw()`
and the loop over tiles is not.

The same benchmark shows the cost of the *other* C++ feature that was kept out of the hot path. The
library's `Rect::overlaps()` is elegant, and testing two boxes with it (building two `Rect`s first) took
**163 cycles**; `Entity::touches()` with four float comparisons took **54**. The difference is the
construction and copying of objects, which the transpiler turns into calls and stores. Value types
are fine in code that runs a few times per frame; in a loop that may run hundreds of times, write the
arithmetic out.

**Drawing.** Every `draw()` in the game ends in one or two GPU commands, and the costs differ by kind:
about 73 draw commands per frame, of which almost all are 40 x 40 tiles and small sprites. What is worth
remembering is the order: the CPU cost of a draw is the work *around* the GPU command (`Sprite::draw()`
selects the texture and the region, tests for scaling and rotation, and restores the tint; a plain
`draw_region_at` call is much cheaper), and the GPU cost is area. A scroller is dominated by the area of
its backdrop and the cycles of its loops, not by the number of sprites.

## The complete listing

The finished game is these files in [`examples/scroller/`](examples/scroller/) (lines of code in
parentheses):

| File | |
|---|---|
| [`scroller.cpp`](examples/scroller/scroller.cpp) | hints, resources, `TitleScene`, `PlayScene`, `EndScene`, `main()` (144) |
| [`world.hpp`](examples/scroller/world.hpp) | `World` (243) |
| [`entity.hpp`](examples/scroller/entity.hpp), [`actors.hpp`](examples/scroller/actors.hpp), [`actors.cpp`](examples/scroller/actors.cpp) | `Entity`, `Pool`, and every class derived from `Entity` (94, 87, 172) |
| [`camera.hpp`](examples/scroller/camera.hpp), [`layers.hpp`](examples/scroller/layers.hpp), [`tilemap.hpp`](examples/scroller/tilemap.hpp) | `Camera`, `Layer`, `ParallaxLayer`, `TileMap`, `TileLayer` (22, 31, 69) |
| [`levels.hpp`](examples/scroller/levels.hpp) | `Wave`, `LevelDef` and the two levels' tables (65) |
| [`make_assets.py`](examples/scroller/make_assets.py) | the pictures, the sound, `layout.hpp` and the terrain headers |

## Build it

```sh
cd examples/scroller
python3 make_assets.py                    # only to regenerate assets/ (they are committed)
v32c++ --silence-unused-args -o obj/scroller.c scroller.cpp && ./Make.sh    # bin/scroller.v32
```

`Make.sh` is written by v32c++; the output goes to `obj/` and `bin/`, so `rm -rf bin obj Make.sh
Make.bat` cleans up. Build with `--compiler=v32cc` to use the community C compiler (`bin/scroller.v32`
is the same game). The steps are built the same way, each from its own folder (`cd steps/step3`).

The step folders are not edited by hand. `steps/src/` has the annotated master of every source file: a
line `//@ N` opens a block that exists from step N on (`//@ N-M`: only in steps N to M), `//@ end`
closes it, and `python3 steps/make_steps.py` writes `steps/step1` to `steps/step4` and the finished
game, with no marker left in them. The listings in this chapter are cut from those files.

## Ideas to extend

* **Slice the backdrop.** Draw the stars as two regions that add up to one screen, as measured above:
  the GPU load drops by a third.
* **A free list for the pools.** `acquire()` scans the slots; a stack of free indices makes it constant.
  Is it worth it at 24 slots? Measure `Pool::acquire` in a profile before deciding.
* **A boss.** An `Enemy` with a few hit points, a pattern in `update()` and no `kill()` until it is done,
  and a `Wave` kind for it. A third class of `Layer` could draw a closer layer of clouds.
* **Power-ups.** A new class derived from `Entity` that the ship's `touches()` test collects; `onHit()` of
  the ship could be the place that handles it.
* **A high score** saved to the memory card, as in [Snake](14-tutorial-snake.md).
* **Cut the cost of collisions.** Skip a pool when nothing in it is alive (`aliveCount()` is there),
  or test enemies against only the shots in front of them.
* **Two players.** `Game` already has `pad2`; a second `Ship` in the world and a second set of shots.

---

← [14. Tutorial: Snake](14-tutorial-snake.md) · [Index](README.md) · [16. Containers, strings and generics](16-containers-strings-and-generics.md) →
