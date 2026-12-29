**English** | [Español](13-data-includes-and-saves.es.md) | [Français](13-data-includes-and-saves.fr.md)

# 13. Data, includes and saves

A game is mostly data: maps, levels, waves, names, tables of numbers. This chapter is about the three places that data lives in a V32BASIC program. `DATA` keeps it inside the program, where the code can read it in order. `'$INCLUDE` keeps it in a file of its own, which a script can write or a person can edit without touching the code. And the memory card keeps what the player made, the high scores and best times, from one run of the cartridge to the next.

Maps drawn in a map editor need no `DATA` at all: see [Tile maps from Tiled](#tile-maps-from-tiled).

The example is a small maze game, [ch13-data/data.bas](examples/ch13-data/data.bas). Its two mazes are `DATA` in an include file, and the best time of each is kept on the memory card.

![FIRST STEPS, a maze of dark corridors between blue walls, a green square at the start and a yellow one at the exit, TIME 0.3, BEST 3.8, and BEST TIMES LOADED FROM THE CARD at the bottom](images/ch13-mazes.png)

## Contents

- [DATA and READ](#data-and-read)
  - [What an item is](#what-an-item-is)
  - [RESTORE and labels](#restore-and-labels)
  - [Reading a table of strings fast](#reading-a-table-of-strings-fast)
  - [Where DATA is kept](#where-data-is-kept)
- [Include files](#include-files)
  - [Generated include files](#generated-include-files)
- [Tile maps from Tiled](#tile-maps-from-tiled)
- [The maze game](#the-maze-game)
- [Saves on the memory card](#saves-on-the-memory-card)
  - [SAVEDATA and LOADDATA](#savedata-and-loaddata)
  - [Whose card it is](#whose-card-it-is)
  - [Designing what goes in a file](#designing-what-goes-in-a-file)
  - [Errors](#errors)
- [Testing saves without a human](#testing-saves-without-a-human)
- [Ideas](#ideas)

## DATA and READ

`DATA` lines are a list of items written into the program. `READ` takes the next one, and the one after that on the next `READ`, wherever the `DATA` lines are:

```basic
READ who$, score
PRINT who$; score
DATA "ADA", 900
```

All the `DATA` lines of a program, include files too, make one list in the order they are written, as if they were on one long line. A `DATA` line inside a `SUB` belongs to that list just the same; it is not run, and where it stands changes nothing but its place in the list. Reading past the last item stops the program with `Out of DATA`.

### What an item is

Items are separated by commas. An item can be:

| Item | Reads into a string as | Reads into a number as |
|---|---|---|
| `12.5`, `-4`, `3E2` | its text, `"12.5"` | the number |
| `&HFF`, `&O17` | its text | 255, 15 |
| `HELLO WORLD` (no quotes) | `"HELLO WORLD"`, spaces around it dropped | `Syntax error` |
| `"A, B"` (quotes) | `"A, B"`: the quotes let it hold commas and spaces at the ends | `Syntax error` |
| nothing, as in `1, , 3` | `""` | 0 |

That is QBasic's behaviour, `Syntax error` included: a word where a number is read is almost always a `DATA` line out of step with its `READ`s, and stopping there is kinder than reading a zero and carrying on. The V32BASIC package's `tests/data_read.bas` tries every row of the table.

### RESTORE and labels

`RESTORE` alone goes back to the first item of the program. `RESTORE label` goes to the first item after the label, so a program can keep several tables and read any of them, as often as it likes, in any order:

```basic
Maze1:
DATA "FIRST STEPS"
DATA "################"
...
Maze2:
DATA "THE LONG WAY"
...

SUB LoadMaze (n)
    IF n = 0 THEN RESTORE Maze1 ELSE RESTORE Maze2
    READ mazeName$
    ...
END SUB
```

The label is a normal label, `name:` at the start of a line, or a line number. It does not have to stand right before a `DATA` line: `RESTORE` goes to the first item written after it. A label in an include file can be used anywhere in the program.

Read a table through a label whenever it is read more than once. Snake reads its five made-up players every time a table is reset, and the scroller reads its level tables at the start of every level ([chapter 11](11-tutorial-snake.md#the-high-score-table), [chapter 12](12-tutorial-scroller.md#loading-a-level)): with a `RESTORE` in front of every reading, it does not matter what was read before.

The table of a level is often a list whose length the code should not have to know. End it with an item that cannot be real, and read until it comes:

```basic
Level1:
DATA "SECTOR 1", 1.5
DATA 700, 0, 4, 150, 50,    1000, 0, 3, 120, 60,    1150, 1, 1, 0, 0
...
DATA -1

    READ levelName$, scroll
    i = 0
    DO
        READ waveX(i)
        IF waveX(i) < 0 THEN EXIT DO
        READ waveKind(i), waveCount(i), waveY(i), waveGap(i)
        i = i + 1
    LOOP
```

### Reading a table of strings fast

A map written as strings, one per row and one character per cell, is easy to draw by eye and to edit. Turning it into numbers is a loop over every character, and the usual way to look at one character, `MID$(row$, c + 1, 1)`, builds a new one-character string each time. On a 640 x 360 screen of 40-pixel tiles that is 144 strings, which is nothing; on the scroller's 900-tile map it is more than a frame's worth of work.

`ASC(s$, n)` is the code of the `n`th character of `s$`, read where it is, without building anything:

```basic
    FOR r = 0 TO ROWS - 1
        READ row$
        FOR c = 0 TO COLS - 1
            ch = ASC(row$, c + 1)               ' the character's code, without making a string
            wall(r, c) = ch = 35                ' "#": -1 for a wall, 0 for the rest
            IF ch = 83 THEN px = c: py = r      ' "S"
            IF ch = 69 THEN ex = c: ey = r      ' "E"
        NEXT
    NEXT
```

The codes are written as numbers, with the character in a comment, because comparing two whole numbers is the cheapest test there is. `wall(r, c) = ch = 35` stores the comparison itself: -1 when it is true, 0 when not ([chapter 5](05-basic-on-vircon32.md#true-false-and-the-logical-operators)).

### Where DATA is kept

V32BASIC turns the whole list into one constant table in the C it writes, every item with its text, its number and whether it is a number at all:

```c
static const bas_datum bas_data_table[] = {
    {11, "FIRST STEPS", 0, 0},
    {16, "################", 0, 0},
    {16, "#S.....#.......#", 0, 0},
    ...
```

The table is built when the program is translated and goes into the cartridge with the code. `READ` moves a position along it and `RESTORE` sets the position; a label is just an index into the table. So `DATA` costs nothing at start-up, a `READ` of a number is a few instructions, and a `READ` into a string copies its characters, like any assignment to a string. A program can have as much `DATA` as the cartridge holds.

`DATA` cannot change while the program runs. What changes goes into arrays, filled from `DATA` once, as the mazes and the scroller's tiles are.

## Include files

`'$INCLUDE: 'file'` reads another source file in the place of the comment, as if its lines were written there:

```basic
'$INCLUDE: 'mazes.bi'
```

- It is a metacommand, a comment that V32BASIC reads, so it also works after `REM`: `REM $INCLUDE: 'mazes.bi'`.
- The path is relative to the file that names it, so an include file can include its neighbours by their own names, wherever the program that uses it is.
- An include file can hold anything a program can: `DATA` and labels, `CONST`, `TYPE`, `DIM SHARED`, `SUB`s and `FUNCTION`s, even code that runs. `.bi`, for *BASIC include*, is the QBasic custom for its name.
- Files can include files, 16 deep. A file that includes itself, directly or through others, is an error, and so is a file that cannot be opened.
- An error inside an include file is reported with that file's name and line: `inc/bad.bi:2: error: ...`.

Where an include goes matters in one way: what it holds is in the program at that place. Constants and `TYPE`s must be defined before they are used, so their includes go near the top; `DATA` and procedures can go anywhere, and the maze game puts its mazes at the end, out of the way.

A `TEXTURE("file")` or `SOUNDFILE("file")` inside an include file names its file relative to the main program, not to the include, because those files are found when the cartridge is packed, from the main program's folder.

### Generated include files

The best include files are the ones nobody writes by hand. The scroller's `make_assets.py` draws the sprite sheet, and while it knows where every picture is, it also writes `layout.bi`: a `CONST` for each picture and a `SPRITEDEF` with its rectangle and hotspot. It writes each level's map as a `.bi` of `DATA` lines too ([chapter 12](12-tutorial-scroller.md#the-assets)). The numbers in the program then cannot disagree with the pictures, and changing the art is running the script again.

Any tool that can write text can do this: a level editor that saves `DATA` lines, a script that turns a tile editor's export into a `.bi`, a spreadsheet saved as text. Put a comment at the top that says the file is generated and by what, so nobody edits it by hand and loses the change the next time it is written.

## Tile maps from Tiled

A level drawn in a map editor does not have to become `DATA` first. `TILEMAP` reads a layer of a map saved by [Tiled](https://www.mapeditor.org) (needs V32BASIC and v32cc `20261224-dev` or later):

```basic
TILEMAP level, "maps/level.tmx"             ' the map's first tile layer
TILEMAP walls, "maps/level.tmx", "walls"    ' the layer called "walls"
```

A `.tmx` can be drawn in Tiled or in the tile map editor of the [v32emu IDE](../v32emu-ide.md). Without a layer's name it is the first tile layer. The statement gives the program:

- `name(row, column)`, the tile in that place. Rows and columns count from 0, the top row first. It is read only: the map stays in the cartridge's ROM, and assigning to a tile is an error. A map that changes during the game is copied into an array of your own.
- The constants `name_WIDTH` and `name_HEIGHT` (the size in tiles) and `name_TILE_WIDTH` and `name_TILE_HEIGHT` (the size of a tile in pixels). They work in `CONST` and as array bounds, so `DIM seen(level_HEIGHT - 1, level_WIDTH - 1)` follows the map.

The numbers are those of the official `tiled2vircon`: tiles count from 0, and **an empty place is also 0**. Leave the first tile of the tileset's picture empty, so that 0 has one meaning. A flipped or rotated tile keeps only its number, with a warning. Layer data may be CSV, XML or Base64 (plain, zlib or gzip); infinite maps and Zstandard are not read. The path is relative to the program's folder, a row or column outside the map is `Subscript out of range`, and a layer that is not there is an error that lists the ones that are:

```text
bad.bas:1: error: TILEMAP: "./assets/room.tmx" has no layer "nope"; it has "scenery", "walls"
```

**A `.vmap` in `TILEMAP`.** `TILEMAP` also takes a `.vmap`, with the map's width in tiles after the file and, optionally, its height (needs V32BASIC and v32cc `20261229-dev` or later): `TILEMAP walls, "maps/walls.vmap", 20, 11`. The file holds nothing but the tile numbers, so the width cannot be left out; `walls_WIDTH` and `walls_HEIGHT` are defined, but not the two tile sizes. Give the height too: it is checked, while a wrong width that happens to divide the number of tiles goes unnoticed and skews the map. If you have the `.tmx`, naming it is simpler. A released `tiled2vircon` (up to v26.11.05) writes a broken `.vmap` when the map's Tile Layer Format is Base64: set it to CSV, or convert with MEDIAtoVIRCON.

[room.bas](examples/ch13-data/room.bas) reads two layers of [assets/room.tmx](examples/ch13-data/assets/room.tmx), a 20 x 11 room: `scenery`, which is only drawn, and `walls`, which also stops the player. Since a tile's number is its sprite's number, drawing is `SPRITE t`. The walls close the room, so the player never asks about a place outside the map.

![A room with brick walls, green bushes and a small yellow player stopped against a wall hanging from the ceiling](images/ch13-room.png)

```basic
' room.bas -- two layers of a Tiled map: one only drawn, one drawn and solid
'$TITLE: 'V32BASIC ROOM'
DEFINT A-Z

CONST SHEET = TEXTURE("assets/room.png")
CONST SPBUSH = 1, SPBRICK = 2, SPPLAYER = 3     ' a tile's number is its sprite's number
CONST SIZE = 24                                 ' the player is 24 x 24 pixels
CONST BLEFT = 0, BRIGHT = 1, BUP = 2, BDOWN = 3

TILEMAP scenery, "assets/room.tmx"              ' the map's first tile layer
TILEMAP walls, "assets/room.tmx", "walls"       ' the layer called "walls"

SPRITEDEF SPBUSH, SHEET, (32, 0)-(63, 31)
SPRITEDEF SPBRICK, SHEET, (64, 0)-(95, 31)
SPRITEDEF SPPLAYER, SHEET, (96, 0)-(119, 23)

px = 64: py = 64
COLOR , RGB(100, 170, 255)
DO
    nx = px + 2 * (PAD(BLEFT) - PAD(BRIGHT))    ' PAD is -1 while the button is held
    ny = py + 2 * (PAD(BUP) - PAD(BDOWN))
    IF IsFree(nx, py) THEN px = nx              ' one axis at a time
    IF IsFree(px, ny) THEN py = ny

    CLS
    FOR row = 0 TO scenery_HEIGHT - 1
        FOR column = 0 TO scenery_WIDTH - 1
            x = column * scenery_TILE_WIDTH
            y = row * scenery_TILE_HEIGHT
            t = scenery(row, column)
            IF t THEN SPRITE t, (x, y)          ' 0 is an empty place
            t = walls(row, column)
            IF t THEN SPRITE t, (x, y)
        NEXT
    NEXT
    SPRITE SPPLAYER, (px, py)
    VSYNC
LOOP

' is the pixel (x, y) in a wall?
FUNCTION WallAt (x, y)
    WallAt = walls(y \ walls_TILE_HEIGHT, x \ walls_TILE_WIDTH) <> 0
END FUNCTION

' can the player stand with the top left corner at (x, y)?
FUNCTION IsFree (x, y)
    r = x + SIZE - 1
    b = y + SIZE - 1
    IsFree = NOT (WallAt(x, y) OR WallAt(r, y) OR WallAt(x, b) OR WallAt(r, b))
END FUNCTION
```

```sh
$ cd examples/ch13-data
$ V32BASIC room.bas -o obj/room.vbin --rom-xml=obj/room.xml && ./Make.sh        # bin/room.v32
```

## The maze game

[data.bas](examples/ch13-data/data.bas) walks through two mazes, one step for each press of the d-pad. Reaching the exit goes to the other maze, and a time better than the best is saved on the card.

The mazes are in [mazes.bi](examples/ch13-data/mazes.bi), a label, a name and nine rows of sixteen characters each:

```basic
' mazes.bi -- the mazes of data.bas, '$INCLUDEd by it. Each maze is a label, a name, then 9 rows of 16
' characters: '#' wall, '.' floor, 'S' the start, 'E' the exit.
Maze1:
DATA "FIRST STEPS"
DATA "################"
DATA "#S.....#.......#"
DATA "#.####.#.#####.#"
...
```

The moves use `PADPRESSED`, which is -1 only on the frame a button goes down, so one press is one step ([chapter 8](08-input.md)):

```basic
DO
    clock = clock + 1
    nx = px + PADPRESSED(BLEFT) - PADPRESSED(BRIGHT)     ' -1 on the frame a button goes down
    ny = py + PADPRESSED(BUP) - PADPRESSED(BDOWN)
    IF NOT wall(ny, nx) THEN px = nx: py = ny
    IF px = ex AND py = ey THEN
        IF clock < best(maze) THEN best(maze) = clock: SaveBest
        maze = (maze + 1) MOD MAZES
        LoadMaze maze
    END IF
    ...
    VSYNC
LOOP
```

Every maze is closed by walls, so `nx` and `ny` can never leave the array. The time is counted in frames, and shown as seconds with one decimal, `frames \ 6` tenths.

## Saves on the memory card

A Vircon32 console has a slot for one memory card, and a card belongs to one game. V32BASIC keeps up to 16 small files on it for the program, each a list of numbers and strings with a name. Text files written with QBasic's `OPEN`, `PRINT #` and `INPUT #` live on the card too and count among the 16 (needs V32BASIC `20261221-dev` or later). `CARDFILE$(n)` names the card's nth file and `CARDFREE` is the number of words still free.

### SAVEDATA and LOADDATA

`SAVEDATA` writes a file; `LOADDATA` reads it back, in the same order:

```basic
SAVEDATA "BEST1", best()                    ' a whole array
LOADDATA "BEST1", best()

SAVEDATA "OPTIONS", volume, difficulty, name$
LOADDATA "OPTIONS", volume, difficulty, name$
```

- An item is any expression to `SAVEDATA`, and any variable, array element or record field to `LOADDATA`. `name()` is a whole array, which must already be `DIM`med to the size that was saved. A record variable is saved and loaded field by field.
- Saving again replaces the file. `KILL "BEST1"` removes it, and `FILEEXISTS("BEST1")` asks whether it is there.
- A file name is 1 to 23 characters.
- `LOADDATA` checks the whole file before it changes anything: either every variable gets its value, or, on an error, none does. A number saved as INTEGER loads into a SINGLE and the other way round; a string where a number is read is `Type mismatch`. A file may hold more items than are read, so a newer version of a game can add items at the end and an older one still reads its part.

The maze game keeps one array of best times, one entry per maze:

```basic
' the best times from the card, if it has them; CARDSTATE says what kind of card is in the slot
SUB LoadBest
    FOR i = 0 TO MAZES - 1: best(i) = NOTIME: NEXT
    SELECT CASE CARDSTATE
    CASE 0
        cardNote$ = "NO MEMORY CARD: TIMES ARE NOT KEPT"
    CASE 1
        IF FILEEXISTS(BESTFILE$) THEN
            LOADDATA BESTFILE$, best()          ' a whole array, as it was saved
            cardNote$ = "BEST TIMES LOADED FROM THE CARD"
        ELSE
            cardNote$ = "THE CARD HAS NO TIMES YET"
        END IF
    CASE 2
        cardNote$ = "NEW CARD: TIMES WILL BE KEPT"
    CASE 3
        cardNote$ = "ANOTHER GAME'S CARD: TIMES ARE NOT KEPT"
    END SELECT
END SUB

' writes the times, when the card is ours or blank (a blank card becomes ours)
SUB SaveBest
    IF CARDSTATE = 1 OR CARDSTATE = 2 THEN
        SAVEDATA BESTFILE$, best()
        cardNote$ = "NEW BEST TIME SAVED ON THE CARD"
    END IF
END SUB
```

Save when something worth keeping has happened, a new best time or the end of a game, not every frame. A save is fast, but there is nothing to gain from writing the same numbers sixty times a second.

### Whose card it is

`CARDSTATE` says what is in the slot:

| `CARDSTATE` | The slot holds | `SAVEDATA` | `LOADDATA` |
|---|---|---|---|
| 0 | no card | `Device unavailable` | `Device unavailable` |
| 1 | this program's card | writes | reads |
| 2 | a blank card | writes, and the card becomes this program's | `File not found`: it has no files |
| 3 | another game's card | `Permission denied` | `File not found`: it is read as empty |

A card is marked as a game's by its **save ID**, a name written on it when the game first saves. The program's save ID is the `'$SAVEID` metacommand:

```basic
'$SAVEID: 'V32BASIC MAZES'
```

Without one, it is the `'$TITLE`, and without that, the program's file name. Only the first 20 characters count. Set a save ID in every game that saves, and keep it the same from one version of the game to the next: change it, and every player's card becomes another game's card, which the new version will never write.

V32BASIC never writes on another game's card, even to replace it: the player may want those saves. A game that finds one should say so, as the maze game and Snake do, and play without saving.

### Designing what goes in a file

A few rules keep saves working as a game grows:

- **Name a file after what is in it, and give it a new name when that changes.** The maze game saves its times in `BEST1`. If a later version stores more per maze, a best path as well as a best time, it saves `BEST2` and reads `BEST1` only to bring the old times over. It never tries to read a file in a layout it does not expect.
- **Add at the end.** A new item at the end of a file does not disturb a version that reads only the items before it.
- **Check what matters.** `LOADDATA` checks that the file is whole and that each item is the kind being read, but not what the numbers mean: a score changed on the card loads like any other. Snake saves a checksum of its table with the table, and starts a new table when the two do not agree ([chapter 11](11-tutorial-snake.md#the-memory-card)).
- **Check numbers that index arrays.** A loaded level number becomes a subscript. With bounds checks on, a wrong one stops the program with `Subscript out of range` the first time it is used; better to check it after the load and fall back to level 1.

### Errors

A card statement that cannot do what it was asked stops the program with QBasic's message, like any run-time error ([chapter 5](05-basic-on-vircon32.md#run-time-errors)):

| Message | Cause |
|---|---|
| `Device unavailable` | no card in the slot |
| `Permission denied` | `SAVEDATA` or `KILL` on another game's card |
| `File not found` | `LOADDATA` or `KILL` of a file that is not there |
| `Disk full` | the card's 256K words, or its 16 files, are used up |
| `Input past end of file` | `LOADDATA` asks for more items than the file holds |
| `Type mismatch` | `LOADDATA` reads a string into a number, or the other way round |
| `Bad file name` | a name that is empty or longer than 23 characters |

There is no `ON ERROR` to catch them. Ask first instead: `CARDSTATE` before any card statement, `FILEEXISTS` before `LOADDATA` and `KILL`, and the same number of items in a `LOADDATA` as in the `SAVEDATA` that wrote the file. The maze game does all three, and no card, a blank card or a stranger's card is never an error.

## Testing saves without a human

v32sim can play the maze game, card and all. `--blank-card` in the V32BASIC package's `tests/mkcart.py` makes an empty card, `-M` puts it in the slot, and `--input` presses the buttons on given frames. A path through the first maze, one press every 8 frames:

```sh
$ python3 .../V32BASIC/tests/mkcart.py --blank-card card.memc
$ v32sim -r -q --fast --max-frames=300 -M card.memc \
      --input='DOWN@20,DOWN@28,DOWN@36,DOWN@44,DOWN@52,DOWN@60,RIGHT@68,...,DOWN@228' \
      --screenshot-at=10,240 bin/data.v32
```

At frame 10 the game reports `NEW CARD: TIMES WILL BE KEPT`; at frame 240 it is in the second maze, with `NEW BEST TIME SAVED ON THE CARD`. v32sim writes the card back to `card.memc` when it stops, so a second run with the same card starts with `BEST TIMES LOADED FROM THE CARD` and the first maze's best time, 3.8 seconds: the picture at the top of the chapter. A run with no `-M` shows the no-card line, and both runs are a test that can go in a script.

## Ideas

- **A third maze.** Add `Maze3:` to `mazes.bi`, raise `MAZES`, and give `LoadMaze` a third `RESTORE`. A `SELECT CASE` reads better than nested `IF`s from three on.
- **Mazes from a drawing.** A short script that turns a black and white PNG into `DATA` lines, one character per pixel, and writes `mazes.bi`.
- **The best path.** Save the moves of the best run as a string, and play it back as a ghost. Give the file a new name, as [above](#designing-what-goes-in-a-file).
- **Options on the card.** The volume and a choice of colours, saved in a file of their own, so the times and the options never wait on each other.

---

← [12. Tutorial: a scroller](12-tutorial-scroller.md) · [Index](README.md) · [14. Memory and assembly](14-memory-and-assembly.md) →
