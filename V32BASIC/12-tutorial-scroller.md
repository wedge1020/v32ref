**English** | [Español](12-tutorial-scroller.es.md) | [Français](12-tutorial-scroller.fr.md)

# 12. Tutorial: Scroller

The third game is **Starfall**, a side-scrolling shooter: a world 4,000 pixels wide that slides past at its own speed, a ship that flies over it and fires, saucers that weave through the sky, tanks that drive along the ground and shoot back, explosions, two levels, music and a pause. It is the biggest program of the series, and the one where the way data is laid out matters most: a world wider than the screen, maps read from `DATA`, and pools of records for everything that comes and goes.

It is the same game as the [assembly](../v32as/13-tutorial-scroller.md), [C](../v32cc/12-tutorial-scroller.md), [C++](../v32cxx/15-tutorial-scroller.md) and [Lua](../v32lua/12-tutorial-scroller.md) scrollers. Its rules, numbers, waves, art and sounds are agreed in [`starfall.md`](../starfall.md), and the V32BASIC version follows them so closely that, given the same buttons, it draws the same picture as the C build on every frame that was compared ([below](#checking-it-against-the-c-build)). The sources are in [examples/scroller/](examples/scroller/).

![STARFALL in yellow over the starry backdrop, with the controls and PRESS START](images/ch12-title.png)

## Contents

- [How to read this chapter](#how-to-read-this-chapter)
- [The design](#the-design)
  - [The world and the camera](#the-world-and-the-camera)
  - [Whole numbers and SINGLE](#whole-numbers-and-single)
- [The assets](#the-assets)
- [Step 1: the camera, the backdrop and the ground](#step-1-the-camera-the-backdrop-and-the-ground)
  - [The tile map](#the-tile-map)
  - [Parallax](#parallax)
  - [Drawing only what is on the screen](#drawing-only-what-is-on-the-screen)
- [Step 2: the ship and its shots](#step-2-the-ship-and-its-shots)
  - [A ship that rides the camera](#a-ship-that-rides-the-camera)
  - [Pools of records](#pools-of-records)
  - [Hitting the ground](#hitting-the-ground)
- [Step 3: waves, enemies and the rules](#step-3-waves-enemies-and-the-rules)
  - [Levels as DATA](#levels-as-data)
  - [Loading a level](#loading-a-level)
  - [Drones on a sine wave](#drones-on-a-sine-wave)
  - [Tanks on the ground](#tanks-on-the-ground)
  - [Aiming a shot](#aiming-a-shot)
  - [Boxes that overlap](#boxes-that-overlap)
  - [Damage, lives and the end of a level](#damage-lives-and-the-end-of-a-level)
  - [The order of a frame](#the-order-of-a-frame)
- [Step 4: the whole game](#step-4-the-whole-game)
  - [Music and effects](#music-and-effects)
  - [Screens and pause](#screens-and-pause)
  - [Two levels](#two-levels)
- [Checking it against the C build](#checking-it-against-the-c-build)
- [What it costs](#what-it-costs)
- [Build it and run it](#build-it-and-run-it)
- [Ideas to extend it](#ideas-to-extend-it)

## How to read this chapter

| File | What it is |
|---|---|
| `scroller1.bas` | step 1: the camera, two parallax layers and the ground from the tile map |
| `scroller2.bas` | step 2: the ship, its shots, and the ground that hits it |
| `scroller3.bas` | step 3: waves, drones, tanks, enemy shots, explosions, damage, lives, score: the game on one level, without sound or screens |
| `scroller.bas` | the finished game: music and effects, the title, the pause, level 2 and the end screen |
| `assets/layout.bi` | written by `make_assets.py`: the map's size, the two textures and a sprite for every picture |
| `assets/terrain1.bi`, `terrain2.bi` | written by `make_assets.py`: the two maps, as `DATA` |
| `make_assets.py` | writes the pictures, the sounds and the three `.bi` files |

The steps are cut from the finished program, procedure by procedure, so a procedure reads the same in every step that has it. Build a step as any other program:

```sh
$ cd examples/scroller
$ V32BASIC scroller2.bas -o obj/scroller2.vbin --rom-xml=obj/scroller2.xml && ./Make.sh
```

## The design

### The world and the camera

The world is a map of 100 x 9 tiles of 40 x 40 pixels: 4,000 x 360. The screen shows 640 of it. Which 640 is one number, the **camera**: the world x of the screen's left edge. Everything in the game has a world position, and is drawn at its world x minus the camera:

```basic
' a sprite of the world, at world (x, y); an enemy is red while it flashes
SUB PutWorld (n, x AS SINGLE, y AS SINGLE, flash)
    IF flash > 0 THEN
        SPRITE n, (FIX(x - camera), FIX(y)), , , , colHit
    ELSE
        SPRITE n, (FIX(x - camera), FIX(y))
    END IF
END SUB
```

The camera moves right at the level's speed, 1.5 pixels a frame on level 1 and 2 on level 2, and stops at 3,360, where the screen shows the last 640 pixels of the world. There is no scrolling of the screen itself: moving the camera *is* the scroll.

### Whole numbers and SINGLE

The program starts with `DEFINT A-Z` like Snake, so counters, indexes, timers and the map are whole numbers. Anything that moves by fractions of a pixel is declared `AS SINGLE`: the camera, the positions and speeds in the records, and the parameters that take them. Where a position becomes a pixel or a tile, it goes through `FIX`, which drops the fraction the way C's `(int)` does. `x \ TILE` alone would first *round* x to a whole number, and a point at 39.6 would land in the next tile ([chapter 5](05-basic-on-vircon32.md#arithmetic-and-rounding)). That one detail decides whether a shot hits the ground on the same frame as in the other builds.

## The assets

`make_assets.py` draws the pictures and writes the sounds, and also writes three include files, so the BASIC never has to know where a picture lies in its sheet:

- `assets/sheet.png`, 256 x 160: the three terrain tiles, the ship's three flame frames, two frames each of a drone and a tank, the two shots, five frames of an explosion and the life icon.
- `assets/backdrop.png`, 640 x 500: the starry sky (640 x 360) above a band of mountains (640 x 140).
- `theme.wav`, `shoot.wav`, `boom.wav`, `hurt.wav`, `clear.wav`.
- `assets/layout.bi`: the map's size, the textures and a `SPRITEDEF` for every picture.
- `assets/terrain1.bi` and `terrain2.bi`: the maps.

`layout.bi` starts like this:

```basic
CONST MAPROWS = 9, MAPCOLS = 100     ' every map: rows and columns of tiles
CONST TILE = 40                       ' a tile is 40 x 40 pixels

CONST SHEET = TEXTURE("assets/sheet.png")         ' terrain tiles, ship, enemies, shots, explosion
CONST BACKDROP = TEXTURE("assets/backdrop.png")   ' the stars (640 x 360) above the mountains (640 x 140)

CONST RGRASS = 1
CONST RDIRT = 2
CONST RROCK = 3
CONST RSHIP0 = 4
...
SPRITEDEF RGRASS, SHEET, (0, 0)-(39, 39), (0, 0)
SPRITEDEF RDIRT, SHEET, (40, 0)-(79, 39), (0, 0)
SPRITEDEF RROCK, SHEET, (80, 0)-(119, 39), (0, 0)
SPRITEDEF RSHIP0, SHEET, (0, 40)-(39, 63), (20, 12)
...
SPRITEDEF BSTARS, BACKDROP, (0, 0)-(639, 359), (0, 0)
SPRITEDEF BMOUNTAINS, BACKDROP, (0, 360)-(639, 499), (0, 0)
```

The sprite numbers 1 to 18 are the region numbers of the other builds, so a number means the same picture in every language. Tiles are placed by their top left corners; everything else by its centre. Every program includes it near the top:

```basic
'$INCLUDE: 'assets/layout.bi'
```

`'$INCLUDE` pastes a file in where it stands ([chapter 13](13-data-includes-and-saves.md#include-files)). Its path is relative to the including file, and the `TEXTURE` paths inside it are relative to the main program, which is in the same folder here. A generated file has two advantages over writing the numbers by hand: they cannot disagree with the picture, and changing the art is running the script again.

## Step 1: the camera, the backdrop and the ground

[scroller1.bas](examples/scroller/scroller1.bas) moves the camera across level 1 and draws the backdrop and the ground; at the end of the world it starts again.

![The night sky with a large purple moon, mountains low on the horizon, grass at the bottom, a ceiling of grey rock at the top right, and CAMERA 0675 in the corner](images/ch12-step1.png)

```basic
LoadMap
DO
    camera = camera + SCROLLSPEED
    IF camera >= CAMERAEND THEN camera = 0
    CLS
    DrawBackdrop camera
    DrawGround
    DRAWTEXT (10, 6), "CAMERA " + RIGHT$("000" + LTRIM$(STR$(FIX(camera))), 4)
    VSYNC
LOOP
```

### The tile map

(A map drawn in Tiled can be read directly instead, with [`TILEMAP`](13-data-includes-and-saves.md#tile-maps-from-tiled).) A map is written as text, one string per row of tiles, one character per tile, so that it can be read and edited by eye. `terrain1.bi` holds it as `DATA` under a label:

```basic
Terrain1:
DATA ".........................RRRRRRRRRRRRRRRRRRRRRRRRR.....RRRR.....RR.......RRRRRR....................."
DATA "............................RR......................................................................"
...
DATA "............=..=.....................============..................................................."
DATA "..........==#==#=............========############=.............================.......=......==....."
...
```

`.` is empty, `=` grass (the top of the ground), `#` dirt and `R` rock, the ceiling. The game does not read these strings while it plays: it turns them once into a grid of tile codes, `tiles(row, col)`. A tile's code is the number of its sprite, `RGRASS`, `RDIRT` or `RROCK`, and 0 for empty, so drawing a tile is `SPRITE tiles(row, col)` and asking whether a tile is solid is asking whether its code is not 0:

```basic
' is the world point (x, y) inside a tile that is not empty? Outside the map nothing is solid. FIX
' truncates as C's (int) does; \ alone would round x first
FUNCTION Solid (x AS SINGLE, y AS SINGLE)
    col = FIX(x) \ TILE
    row = FIX(y) \ TILE
    IF col >= 0 AND col < MAPCOLS AND row >= 0 AND row < MAPROWS THEN Solid = tiles(row, col) <> 0
END FUNCTION
```

The same pass also works out the top of the ground in every column, `groundTop(col)`, which tanks need on every frame. How the strings become the grid is in [Loading a level](#loading-a-level).

### Parallax

The backdrop is two pictures as wide as the screen: the stars, far away, and the mountains, nearer. Each slides left by a fraction of the camera's movement, the stars by a tenth and the mountains by a little over a third, and the difference in speed is what makes them look far away:

```basic
CONST STARSFACTOR! = .1             ' of the camera's movement: far away
CONST MOUNTAINSFACTOR! = .35        ' nearer

' one backdrop picture, shifted left by its share of the camera. The picture is 640 wide and repeats:
' when the shift is more than 0, a second copy fills the gap on the right
SUB DrawLayer (n, top, factor AS SINGLE, cam AS SINGLE)
    offset = FIX(cam * factor) MOD LAYERW       ' 0 .. 639
    SPRITE n, (-offset, top)
    IF offset > 0 THEN SPRITE n, (LAYERW - offset, top)
END SUB
```

Each layer repeats every 640 pixels. Shifted left by `offset`, the picture leaves a gap of `offset` pixels on the right, which a second copy fills. Two draws per layer, whatever the camera.

### Drawing only what is on the screen

The map has 900 tiles; the screen shows 16 columns of them, 17 when the camera is between two columns. `DrawGround` works out which columns those are and draws only them, skipping the empty tiles:

```basic
SUB DrawGround
    camX = FIX(camera)
    first = camX \ TILE
    last = first + 640 \ TILE                   ' 16 columns further: 17 cover the screen at any offset
    IF last >= MAPCOLS THEN last = MAPCOLS - 1
    FOR row = 0 TO MAPROWS - 1
        y = row * TILE
        FOR col = first TO last
            t = tiles(row, col)
            IF t THEN SPRITE t, (col * TILE - camX, y)      ' the tile code is its sprite
        NEXT
    NEXT
END SUB
```

The camera is turned into a whole number once, so every tile is drawn at a whole pixel and the tiles never shimmer against each other.

## Step 2: the ship and its shots

[scroller2.bas](examples/scroller/scroller2.bas) adds the ship, flown with the d-pad, and its shots, fired while A is held. The ground and the ceiling send it back to its starting place.

![The ship low over the grass, firing a stream of yellow shots; the stream bends upwards where the ship climbed while firing](images/ch12-step2.png)

### A ship that rides the camera

The ship has a world position like everything else, but the player thinks of it as a position on the screen. So every frame it first moves with the camera, then by the d-pad, and is then kept within the screen:

```basic
SUB ShipUpdate
    dx = PAD(BLEFT) - PAD(BRIGHT)           ' PAD is -1 when a button is down: left gives -1, right 1
    dy = PAD(BUP) - PAD(BDOWN)
    ship.x = ship.x + scroll + dx * SHIPSPEED       ' it rides the camera, and moves on top of it
    ship.y = ship.y + dy * SHIPSPEED

    IF ship.x < camera + SHIPMARGINX THEN ship.x = camera + SHIPMARGINX
    IF ship.x > camera + 640 - SHIPMARGINX THEN ship.x = camera + 640 - SHIPMARGINX
    IF ship.y < SHIPMINY THEN ship.y = SHIPMINY
    IF ship.y > SHIPMAXY THEN ship.y = SHIPMAXY

    ship.anim = (ship.anim + 1) MOD (SHIPFRAMES * SHIPFRAMETICKS)

    IF ship.cooldown > 0 THEN ship.cooldown = ship.cooldown - 1
    IF PAD(BA) AND ship.cooldown = 0 THEN
        ShotFire ship.x + SHIPMUZZLEX, ship.y
        ship.cooldown = SHIPCOOLDOWN
    END IF

    IF ship.protection > 0 THEN ship.protection = ship.protection - 1
END SUB
```

`dx` and `dy` are whole numbers, -1, 0 or 1, and `ship.x` is SINGLE, so the sum is worked out in SINGLE. A shot every 7 frames while A is held: the cooldown is a counter, as every timer in the game is. `anim` counts round the twelve frames of the flame, three pictures of four frames each; the picture is `RSHIP0 + ship.anim \ SHIPFRAMETICKS`.

### Pools of records

A shot appears, flies for a second and goes. There may be twenty of them at once, or none. The way a game keeps such things on a small machine is a **pool**: an array of records, big enough for the most there can be, each with an `alive` flag. Firing finds a free slot; a shot that leaves the screen frees its own:

```basic
' one of the player's shots: it flies right
TYPE ShotT
    alive AS INTEGER                ' a slot with 0 is free
    x AS SINGLE
    y AS SINGLE
END TYPE

DIM SHARED shots(MAXSHOTS - 1) AS ShotT

' launches one of the player's shots from (x, y); with every slot alive it does nothing
SUB ShotFire (x AS SINGLE, y AS SINGLE)
    FOR i = 0 TO MAXSHOTS - 1
        IF NOT shots(i).alive THEN
            shots(i).alive = -1
            shots(i).x = x
            shots(i).y = y
            EXIT SUB
        END IF
    NEXT
END SUB

' moves every shot; one that has left the screen on the right, or is inside the ground, is gone
SUB ShotsUpdate
    FOR i = 0 TO MAXSHOTS - 1
        IF shots(i).alive THEN
            shots(i).x = shots(i).x + SHOTSPEED + scroll
            IF shots(i).x > camera + 640 + 20 THEN
                shots(i).alive = 0
            ELSEIF Solid(shots(i).x, shots(i).y) THEN
                shots(i).alive = 0
            END IF
        END IF
    NEXT
END SUB
```

Why not create and destroy them? Because there is nothing to gain and much to lose. A pool's memory is all there from the start, so nothing can run out halfway through a level; nothing is ever freed, so nothing is ever fragmented; and a full pool has a simple, visible meaning: the 25th shot is not fired. V32BASIC has no garbage collector to tidy up after short-lived things ([chapter 5](05-basic-on-vircon32.md#strings-without-a-garbage-collector)), and with pools the game never needs one. Every kind of thing in Starfall is a pool: 24 shots, 12 drones, 6 tanks, 12 enemy shots, 12 explosions.

A record's fields are reached with a dot, `shots(i).x`, and a whole array of records is declared with `AS` ([chapter 5](05-basic-on-vircon32.md#records)). Each kind has its own `TYPE`, so a tank has a `reload` and a drone a `phase`, and neither carries the other's.

### Hitting the ground

The ship is not a box for the ground: it is a dart. Five points of its outline are tested, the nose, the two back corners, and the middle of its top and bottom:

```basic
FUNCTION ShipInTerrain
    x! = ship.x
    y! = ship.y
    ShipInTerrain = Solid(x! + 18, y!) OR Solid(x! - 18, y! - 8) OR Solid(x! - 18, y! + 8) OR Solid(x!, y! + 11) OR Solid(x!, y! - 11)
END FUNCTION
```

In step 2 a crash just puts the ship back at the start, protected for two seconds and blinking: `DrawShip` skips every other group of four frames while `protection` counts down.

## Step 3: waves, enemies and the rules

[scroller3.bas](examples/scroller/scroller3.bas) is the game on one level, without sound or screens: waves of enemies, explosions, damage, three lives, a score and the HUD. A lost or cleared level starts again.

![The ship firing a stream of shots, an explosion where a drone was, two tanks on the ground, the score 002100 and one life icon](images/ch12-step3.png)

### Levels as DATA

A level is its name, its scroll speed and a table of **waves**: at which x a wave appears, whether it is drones or tanks, how many, at which height (drones only: a tank stands on the ground) and how far apart. All of it is `DATA`, one wave per group of five numbers, ended by -1:

```basic
' each level: its name and scroll speed, then its waves as x, kind, count, y, gap (a tank's y is not
' used: it stands on the ground), then -1
Level1:
DATA "SECTOR 1", 1.5
DATA 700, 0, 4, 150, 50,    1000, 0, 3, 120, 60,    1150, 1, 1, 0, 0
DATA 1400, 0, 5, 180, 45,   1700, 1, 1, 0, 0,       1800, 0, 4, 130, 55
...
DATA 3400, 1, 2, 0, 160
DATA -1
```

These are the numbers of `starfall.md`, written down once. Making the game harder is editing this table; nothing in the code knows how many waves there are.

The table is sorted by x, so launching is a matter of watching the next wave only. A wave is launched when the screen's right edge comes within 60 pixels of it, so its enemies fly in from off the screen:

```basic
' launches every wave that is due: the table is sorted, so only the next one needs asking
SUB WavesUpdate
    DO WHILE waveX(nextWave) >= 0
        IF camera + 640 + WAVELEAD < waveX(nextWave) THEN EXIT DO
        Launch nextWave
        nextWave = nextWave + 1
    LOOP
END SUB
```

### Loading a level

`LoadLevel` reads a level's table and its map. `RESTORE` with a label moves the `DATA` pointer to that label, so the order in which the levels and maps were written does not matter:

```basic
SUB LoadLevel (n)
    IF n = 1 THEN RESTORE Level1 ELSE RESTORE Level2
    READ levelName$, scroll
    i = 0
    DO
        READ waveX(i)
        IF waveX(i) < 0 THEN EXIT DO
        READ waveKind(i), waveCount(i), waveY(i), waveGap(i)
        i = i + 1
    LOOP

    IF n = 1 THEN RESTORE Terrain1 ELSE RESTORE Terrain2
    FOR row = 0 TO MAPROWS - 1
        READ line$
        FOR col = 0 TO MAPCOLS - 1
            SELECT CASE ASC(line$, col + 1)
            CASE 61                         ' =
                tiles(row, col) = RGRASS
            CASE 35                         ' #
                tiles(row, col) = RDIRT
            CASE 82                         ' R
                tiles(row, col) = RROCK
            CASE ELSE
                tiles(row, col) = 0
            END SELECT
        NEXT
    NEXT
    FOR col = 0 TO MAPCOLS - 1
        groundTop(col) = MAPROWS * TILE         ' no grass: the bottom of the world
        FOR row = MAPROWS - 1 TO 0 STEP -1      ' the first grass from the top is the last one found
            IF tiles(row, col) = RGRASS THEN groundTop(col) = row * TILE
        NEXT
    NEXT
END SUB
```

`ASC(line$, col + 1)` reads the code of one character of the row. The usual way, `ASC(MID$(line$, col + 1, 1))`, makes a new one-character string for every tile and then reads it; 900 tiles of that cost about 395,000 cycles, more than a whole frame (250,000), and the game would stutter for a frame when a level starts. `ASC` with a position reads the character where it is, and the load fits in the frame ([What it costs](#what-it-costs)). The codes are written as numbers because `SELECT CASE` compares whole numbers fastest; the comment says which character each is.

`groundTop` is worked out from the bottom up, so the value left is the highest grass of the column.

### Drones on a sine wave

A drone flies left at 1.2 pixels a frame and up and down on a sine wave around the height it was launched at:

```basic
SUB DronesUpdate
    FOR i = 0 TO MAXDRONES - 1
        IF drones(i).alive THEN
            IF drones(i).flash > 0 THEN drones(i).flash = drones(i).flash - 1
            drones(i).phase = drones(i).phase + DRONEPHASESTEP     ' before it is used
            drones(i).x = drones(i).x - DRONESPEED
            drones(i).y = drones(i).baseY + DRONEAMPLITUDE * SIN(drones(i).phase)
            drones(i).anim = (drones(i).anim + 1) MOD (DRONEFRAMES * DRONEFRAMETICKS)
            IF drones(i).x < camera - 40 THEN drones(i).alive = 0
        END IF
    NEXT
END SUB
```

The phase starts from the drone's x (`x * DRONEPHASESKEW` in `DroneSpawn`), so the drones of a wave, launched 50 pixels apart, are out of step with each other and the wave looks like a snake rather than a marching line.

### Tanks on the ground

A tank drives slowly left, and every frame its height is set from the ground under it, so it climbs and drops with the map:

```basic
            tanks(i).x = tanks(i).x - TANKSPEED
            tanks(i).y = GroundAt(tanks(i).x) - TANKHALFH  ' on the ground, every frame
```

That is what `groundTop` is for: one array look-up per tank per frame, instead of a search down the column.

### Aiming a shot

A tank fires at the ship when it has reloaded, is on the screen and the ship is at least 100 pixels in front of it. The shot flies straight at where the ship was, at 2.5 pixels a frame whatever the distance. The direction is the difference between the two positions; dividing it by its length makes it 1 pixel long, and multiplying by the speed makes it the velocity:

```basic
' fires an enemy shot from (x, y) in the direction (dx, dy), which need not have length 1
SUB EnemyFire (x AS SINGLE, y AS SINGLE, dx AS SINGLE, dy AS SINGLE)
    length! = SQR(dx * dx + dy * dy)
    IF length! = 0 THEN EXIT SUB
    FOR i = 0 TO MAXENEMYSHOTS - 1
        IF NOT eshots(i).alive THEN
            eshots(i).alive = -1
            eshots(i).x = x
            eshots(i).y = y
            eshots(i).vx = dx / length! * ENEMYSHOTSPEED
            eshots(i).vy = dy / length! * ENEMYSHOTSPEED
            EXIT SUB
        END IF
    NEXT
END SUB
```

### Boxes that overlap

Every hit in the game, except the ground's, is two boxes placed by their centres, as in Pong: they overlap when the centres are closer than the two half sizes added together, across and down.

```basic
' do two hit boxes overlap? Two centres, and the sums of the two half sizes
FUNCTION Overlap (ax AS SINGLE, ay AS SINGLE, bx AS SINGLE, by AS SINGLE, halfW, halfH)
    Overlap = ABS(ax - bx) < halfW AND ABS(ay - by) < halfH
END FUNCTION
```

A shot is tested against each live drone and tank; the first it overlaps takes one point of damage and the shot is spent:

```basic
SUB ShotCollide (s)
    x! = shots(s).x
    y! = shots(s).y
    FOR i = 0 TO MAXDRONES - 1
        IF drones(i).alive THEN
            IF Overlap(x!, y!, drones(i).x, drones(i).y, SHOTHALFW + DRONEHALFW, SHOTHALFH + DRONEHALFH) THEN
                DroneHit i, 1
                shots(s).alive = 0
                EXIT SUB
            END IF
        END IF
    NEXT
    ...
END SUB
```

The two `IF`s are nested on purpose. `Overlap` reads the drone's position, and there is no point reading a free slot's; the outer `IF` skips the call for every free slot, which is most of them.

### Damage, lives and the end of a level

A drone takes two hits and a tank five. A hit turns the enemy red for four frames; the last one frees its slot, starts an explosion and pays its score:

```basic
SUB DroneHit (i, damage)
    drones(i).hp = drones(i).hp - damage
    drones(i).flash = HITFLASH
    IF drones(i).hp <= 0 THEN
        drones(i).alive = 0
        Explode drones(i).x, drones(i).y
        score = score + DRONESCORE
    END IF
END SUB
```

The ship running into an enemy does five damage to it, which destroys either kind, and costs the ship a life. A hit ship explodes and starts again protected, unless that was its last life:

```basic
SUB ShipHit
    IF NOT ship.alive OR ship.protection > 0 THEN EXIT SUB
    Explode ship.x, ship.y
    Effect FXHURT
    lives = lives - 1
    IF lives <= 0 THEN
        ship.alive = 0
        levelPhase = PHLOST
        endTimer = LOSTFRAMES
    ELSE
        ShipSpawn                           ' back to the start position, protected for a while
    END IF
END SUB
```

A level is **cleared** when the camera reaches the end of the world, and **lost** with the last life. Either way it goes on for a few seconds, 3 after a clear and 2.5 after a loss, while the explosions finish, and only then does the game move on. `levelPhase` says which, and `endTimer` counts the seconds.

### The order of a frame

The rules of `starfall.md` say in which order things happen in a frame, because the order decides close calls: does a shot that reaches a drone on the same frame as the drone leaves the screen hit it? Every build does it in this order:

```basic
' one frame of the level, in the order of the rules: timer, camera, waves, movers, collisions
SUB WorldUpdate
    IF levelPhase <> PHPLAYING AND endTimer > 0 THEN endTimer = endTimer - 1
    CameraUpdate
    WavesUpdate
    IF ship.alive THEN ShipUpdate
    TanksUpdate
    DronesUpdate
    ShotsUpdate
    EnemyShotsUpdate
    BlastsUpdate
    WorldCollide
END SUB
```

and draws back to front: the backdrop, the ground, tanks, drones, shots, enemy shots, explosions, the ship and the HUD.

## Step 4: the whole game

[scroller.bas](examples/scroller/scroller.bas), about 880 lines, adds sound, the title and end screens, the pause and the second level.

![Level 1 in play: a drone exploding, a drone and a tank, rock hanging from the ceiling, the score 000600 and two lives](images/ch12-play.png)

### Music and effects

The music loops on channel 15, a channel of its own, so effects never cut it off; the effects take any free channel, and are simply not heard when all the others are busy ([chapter 9](09-sound.md#effects-on-any-free-channel)):

```basic
CONST MUSICCHANNEL = 15             ' the music has a channel of its own; effects take any free one

' an effect on the first free channel, at its volume; with every channel busy it is not heard
SUB Effect (fx)
    SELECT CASE fx
    CASE FXSHOOT
        PLAYSOUND SNDSHOOT, , .35
    CASE FXBOOM
        PLAYSOUND SNDBOOM, , .6
    ...
    END SELECT
END SUB
```

The music starts from its first note at the start of each level, looping:

```basic
    PLAYSOUND SNDTHEME, MUSICCHANNEL, MUSICVOLUME, 1, 1
```

### Screens and pause

Three screens, `STTITLE`, `STPLAY` and `STEND`, with a `ChangeState` like the other games. The pause is not a screen of its own, but a flag of the play screen: START freezes the world and pauses the music, and START again resumes both:

```basic
SUB UpdatePlay
    IF PADPRESSED(BSTART) THEN
        paused = NOT paused
        IF paused THEN PAUSESOUND MUSICCHANNEL ELSE RESUMESOUND MUSICCHANNEL
    END IF
    IF paused THEN EXIT SUB

    WorldUpdate
    IF levelPhase = PHCLEARED AND endTimer <= 0 THEN
        IF level < LEVELCOUNT THEN
            LevelBegin level + 1, score, lives      ' the next level, with the score and the lives so far
        ELSE
            won = -1
            ChangeState STEND
        END IF
    ELSEIF levelPhase = PHLOST AND endTimer <= 0 THEN
        won = 0
        ChangeState STEND
    END IF
END SUB
```

A paused frame draws the world exactly as the last frame did, so nothing moves: in the run [below](#checking-it-against-the-c-build), the frames from 702 to 759 are the same picture, pixel for pixel. `PAUSESOUND` keeps the music's place, where `STOPSOUND` would lose it ([chapter 9](09-sound.md#pause-resume-stop)).

![The game held at frame 705 by the pause: the ship with a row of shots in front of it, an enemy shot in the air and a tank on the ground, all still, the score 000900 and three lives](images/ch12-paused.png)

### Two levels

Level 2 is the same art with a different map, a faster scroll and busier waves. `LevelBegin` loads a level and clears every pool, and takes the score and the lives the player brings from the level before:

```basic
SUB LevelBegin (n, startScore, startLives)
    LoadLevel n
    level = n
    nextWave = 0
    camera = 0
    score = startScore
    lives = startLives
    levelPhase = PHPLAYING
    endTimer = 0
    FOR i = 0 TO MAXSHOTS - 1: shots(i).alive = 0: NEXT
    FOR i = 0 TO MAXDRONES - 1: drones(i).alive = 0: NEXT
    ...
    ShipSpawn
    PLAYSOUND SNDTHEME, MUSICCHANNEL, MUSICVOLUME, 1, 1
END SUB
```

![SECTOR 2: a lower, bumpier ground of short grass columns, three shots in the air, the score 002600 and one life left](images/ch12-sector2.png)

## Checking it against the C build

Starfall has no random numbers, so two builds given the same buttons on the same frames must draw the same pictures. The V32BASIC cartridge and the C one from [the C series](../v32cc/12-tutorial-scroller.md) were run on v32sim with the same scripted input: START on the title at frame 100, A held from frame 110 to the end, and a pause from frame 700 to frame 760:

```sh
$ v32sim -r -q --fast --max-frames=6000 \
      --input='START@100-102,A@110-6000,START@700-701,START@760-761' \
      --screenshot-at=100-5900/50,705,740 --screenshot-file=bas-%d.png bin/scroller.v32
```

and the same for the C cartridge. All 119 pairs of screenshots, from the title through level 1, the pause, level 2 (reached at frame 2583 with 2600 points) and the game over screen (with 4300), are identical pixel for pixel. Every rule is checked by that: every wave on its frame, every hit, every tank's height, every score.

## What it costs

From the frame statistics of the same 6,000-frame run:

| | V32BASIC | V32BASIC, `--no-bounds-check` | C (v32cc) |
|---|---|---|---|
| CPU per frame while playing, mean | 24.5% | 15.7% | 7.3% |
| 95% of the playing frames under | 31.4% | 20.6% | 8.9% |
| the frame that loads level 1 | 74% | 40% | under 11% |
| the frame that loads level 2 | 81% | 44% | under 11% |

The game never drops a frame. A playing frame is about a quarter of the CPU, against a little over 7% for the C build of the same game, which leaves a wide margin either way. The heavy frames are the two that load a level: 900 characters turned into tiles, then the 900 tiles searched for the ground.

The difference with C is mostly in the arrays. V32BASIC checks every subscript, as QBasic does, so that `a(i)` with a wrong `i` stops with `Subscript out of range` instead of writing over something else; in Starfall, nearly every line reads a record in a pool. `--no-bounds-check` drops the checks, and with them a third of the playing cost and half of the load. Develop with the checks, and drop them only for a game that has been played through, since a wrong subscript then goes unnoticed ([chapter 6](06-game-loop-and-timing.md#making-a-frame-cheaper)).

## Build it and run it

```sh
$ cd examples/scroller
$ python3 make_assets.py                                     # assets/: already there
$ V32BASIC scroller.bas -o obj/scroller.vbin --rom-xml=obj/scroller.xml && ./Make.sh
$ Vircon32 bin/scroller.v32
```

The d-pad flies, A fires, START pauses.

## Ideas to extend it

- **A third level.** Draw a map in `make_assets.py` (or write `terrain3.bi` by hand), add a `Level3:` table, and raise `LEVELCOUNT`. Only `LoadLevel`'s two `IF`s need a third case.
- **Power-ups.** A new pool of records that drift left; touching one shortens `SHIPCOOLDOWN` for a while.
- **A boss.** A record of its own with many hit points, launched by a new wave kind at the end of level 2.
- **High scores on the card,** as in [chapter 11](11-tutorial-snake.md#the-memory-card).
- **Store the maps as tile codes.** `make_assets.py` could write the maps as numbers instead of characters; `LoadLevel` would then `READ` each code straight into `tiles()`. Measure the load frame before and after.

---

← [11. Tutorial: Snake](11-tutorial-snake.md) · [Index](README.md) · [13. Data, includes and saves](13-data-includes-and-saves.md) →
