**English** | [Español](03-hello-world.es.md) | [Français](03-hello-world.fr.md)

# 3. Hello, world: your first cartridge

In this chapter you build three small cartridges, each a little more than
the last,  and follow each  one through  the whole toolchain:  a `main()`
program that  prints text,  a `game_loop()` program  that moves  a square
with the D-pad, and a version that draws a sprite from a PNG image. Along
the way you will read every file the compiler writes.

You  need   the  tools  from  [chapter   2](02-installing.md),  with  the
[checklist](02-installing.md#verify-your-setup) passing.

The  finished  sources  are  in  [examples/hello/](examples/hello/);  the
listings below are the whole programs.

## Contents

- [Set up a folder](#set-up-a-folder)
- [A minimal program: main()](#a-minimal-program-main)
- [Compile it](#compile-it)
- [Look at what the compiler wrote](#look-at-what-the-compiler-wrote)
- [Build the cartridge](#build-the-cartridge)
- [Run it](#run-it)
- [main() versus game_loop()](#main-versus-game_loop)
- [Adding a texture](#adding-a-texture)
- [Where next](#where-next)

## Set up a folder

Make a  folder for  the project  and work inside  it. Everything  in this
chapter happens in  that one folder, which keeps the  first build simple.
([Chapter  4](04-build-pipeline.md#project-layouts) shows  tidier layouts
for larger projects.)

```sh
mkdir hello
cd hello
```

## A minimal program: main()

Create `hello.lua`:

```lua
--#title "Hello Vircon32"
--#version "1.0"

-- The simplest cartridge: a main() that draws a line of text every
-- frame, forever.
function main()
    while true do
        ioports.gpu.clear("black")
        print(260, 170, "Hello, Vircon32!")
        system.wait()               -- end of frame: wait for the next one
    end
end
```

Take it line by line.

- **`--#title "Hello Vircon32"`** and **`--#version "1.0"`** are *hints*:
  ordinary Lua comments to Lua, but v32lua reads them as settings for
  the cartridge. The title and version go into the cartridge's header.
  Both are optional: without a title, v32lua uses the file name
  (`hello`) and the version defaults to `1.0`.
- **`function main()`** is the program's entry point. After the
  console starts your cartridge, the compiler's start-up code sets up
  memory and then *calls `main()`*. When `main()` returns, the CPU
  halts.
- **`while true do ... end`** is the game loop, written by hand. A
  program that returned immediately would show nothing.
- **`ioports.gpu.clear("black")`** wipes the screen to a colour. It
  is an intrinsic: it compiles to two instructions that write the
  GPU's clear-colour port and its command port. The names `"black"`,
  `"white"`, `"red"`, `"green"` and `"blue"` are built in, and other
  forms exist (chapter [7](07-graphics.md)).
- **`print(260, 170, "Hello, Vircon32!")`** draws text at pixel
  position x = 260, y = 170, in the console's built-in BIOS font. Note
  the order: the position comes **first**, then the value. That is
  unlike `print` in standard Lua (and unlike PICO-8's `print`, whose
  order differs again). Anything can be printed: a number is converted
  as `tostring` would.
- **`system.wait()`** executes the CPU's `WAIT` instruction: stop until
  the next frame begins. The console runs at 60 frames per second, so
  this loop runs 60 times a second: clear, draw, wait. Without the
  `wait` the loop would run as fast as it could and the frame would
  not be shown at a steady rate. v32lua even warns if `main()` has no
  `WAIT` in it.

> [!NOTE]
> The screen  is **640 x 360**  pixels with the origin  (0, 0) at
> the top-left; x grows to the right, y grows downward. The text above is
> placed roughly mid-screen; nudge the numbers to taste.

## Compile it

```sh
v32lua hello.lua
```

Without  `-o`, the  output  goes  beside the  source  with the  extension
changed. v32lua  prints nothing when  all is well.  (Add `-v` to  see its
five stages:  lexer, preprocessor,  parser, analyzer, emitter.)  List the
folder:

```sh
ls
```

```text
Make.bat  Make.sh  hello.asm  hello.lua  hello.xml  helloOpt.xml
```

Five  new files  appeared from  one command:  the program,  the cartridge
definition,  its optimiser  twin, and  two build  scripts. Let's  look at
each.

## Look at what the compiler wrote

### `hello.asm`: the program

This is  the program as  Vircon32 **assembly  language**, a text  file of
instructions. At the time of writing, this one is about **3,700 lines and
120 KB** for a three-line program, which surprises people. The reason is
that the compiler appends the pieces of its *runtime library* that the
program uses, as assembly text, to the end of the file: the heap
allocator, number-to-text conversion, string handling, the `print`
machinery and so on. Only the routines your program can reach are kept, as
a linker would do (since v32lua `20261213-dev`; before it, the same file had
12,000 lines). Your own code is a few dozen lines near the top; the rest is
the runtime. The assembled program, `hello.vbin`, is 16 KB.

You do  not need to read  it, but looking once  demystifies the compiler.
The file starts with definitions (the memory map of your globals, and the
tag values for NaN boxing), then the entry vector:

```text
__v32lua_layout_ok:
    CALL  __global_scope_initialization  ; Run top-level setups first
    CALL  __function_main ; Execute main execution cycle
    HLT   ; Safe-guard halt
```

and, further down, your `main()` function translated into instructions:

```text
__function_main:
    PUSH  BP
    MOV   BP, SP
    ISUB  SP, 14 ; Reserve stack for locals + spills
    ...
__main_while_start_0:
    ;; --- Intrinsic: ioports.gpu.clear() ---
    MOV   R2, 0xFF000000 ; Preset color 'black'
    OUT   GPU_ClearColor, R2
    OUT   GPU_Command, GPUCommand_ClearScreen
    ...
    ;; --- Intrinsic: print(x, y, value) ---
    MOV   R2, 0x43820000 ; 260
    CFI   R2 ; Convert X to hardware integer
    ...
    CALL  __builtin_print
    IADD  SP, 3 ; Clean up x, y, and string from the stack
    WAIT
    JMP   __main_while_start_0
```

Compare  it with  the Lua.  `clear("black")` is  two `OUT`  instructions,
and  a  `while true`  loop  is  a jump  back  to  the top.  The  constant
`0x43820000`  is  the  number  260  stored  as  a  `float32`:  every  Lua
number   is   a  float,   and   `CFI`   ("convert  float   to   integer")
turns   it  into   the  integer   the  GPU   port  wants.   The  hardware
reference  explains   the  instruction   set  in   [Vircon32  Instruction
Set](../asmref.md#vircon32-instruction-set-category-overview).

### `hello.xml`: the cartridge definition

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Hello Vircon32" version="1.0" />
<binary path="hello.vbin" />
<textures />
<sounds />
</rom-definition>
```

This is  the file `packrom` reads.  It says what  kind of ROM this  is (a
`cartridge`; the other kind is a `bios`), the title and version from your
hints, the program binary to  include (`hello.vbin`, which does not exist
yet: the assembler  makes it) and the lists of  textures and sounds, here
both empty.

### `helloOpt.xml`: the optimiser's twin

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Hello Vircon32 [optimized]" version="1.0" />
<binary path="helloOpt.vbin" />
<textures />
<sounds />
</rom-definition>
```

The same,  except that it names  `helloOpt.vbin` and its title  ends in `
[optimized]`.  If you  have `v32opt`,  the build  makes a  second, faster
cartridge from  the optimised assembly,  and this file describes  it; the
different title  lets you tell  the two  apart on a  memory card or  in a
menu.  v32lua  writes the  twin  always,  whether  or  not you  have  the
optimiser.  [Chapter 4](04-build-pipeline.md#the-optimized-twin)  has the
details and how to change the title.

### `Make.sh` and `Make.bat`: the build scripts

`Make.sh`  is a  shell  script for  Linux and  macOS;  `Make.bat` is  its
Windows twin. Each repeats the whole build for this project:

```sh
#!/bin/bash
# Generated by v32lua 20270101-release for hello.lua.
# Edit freely: v32lua leaves a Make.sh it did not write alone, and
# --no-build-scripts stops it writing these.

# work from the folder this script is in
cd -- "$(dirname -- "${BASH_SOURCE[0]:-$0}")" || exit 1

...                      # abort_build and need_tool

V32LUA="${V32LUA:-v32lua}"
need_tool "$V32LUA"
ASSEMBLER="${ASSEMBLER:-assemble}"
need_tool "$ASSEMBLER"
PACKROM="${PACKROM:-packrom}"
need_tool "$PACKROM"

...                      # is v32opt there?  (HAVE_OPT)

# create the output folders, since the development tools will not
mkdir -p bin
# an optimized cartridge from an earlier build is not current: it is made again below, or not at all
rm -f bin/helloOpt.v32

echo
echo Compile the Lua code
echo --------------------------
"$V32LUA" --no-build-scripts -o hello.asm hello.lua || abort_build
if [ "$HAVE_OPT" = 1 ]; then
    "$V32OPT" -L lua $V32OPT_FLAGS -o helloOpt.asm hello.asm || { echo "warning: v32opt failed -- skipping the optimized (Opt) build"; HAVE_OPT=0; }
fi

echo
echo Assemble the ASM code
echo --------------------------
"$ASSEMBLER" hello.asm -o hello.vbin || abort_build
if [ "$HAVE_OPT" = 1 ]; then
    "$ASSEMBLER" helloOpt.asm -o helloOpt.vbin || { echo "warning: the optimized code did not assemble -- skipping the optimized (Opt) build"; HAVE_OPT=0; }
fi

echo
echo Pack the ROM
echo --------------------------
"$PACKROM" hello.xml -o bin/hello.v32 || abort_build
if [ "$HAVE_OPT" = 1 ]; then
    "$PACKROM" helloOpt.xml -o bin/helloOpt.v32 || { echo "warning: the optimized cartridge was not packed"; rm -f bin/helloOpt.v32; }
fi

echo
echo BUILD SUCCESSFUL
```

The lines that matter are the three tool calls: `v32lua` again (with
`--no-build-scripts`,  so building  from  the script  never rewrites  the
script), then `"$ASSEMBLER" hello.asm -o hello.vbin` (the assembler is
`assemble` unless you [choose another](04-build-pipeline.md#choosing-the-assembler)),
then `"$PACKROM" hello.xml
-o  bin/hello.v32`. Everything  else is  housekeeping: changing  into the
script's own  folder (so  you can  run it  from anywhere),  checking that
the tools are installed, and creating the `bin/` folder, since `packrom` will
not create it. Each of the three is followed by `|| abort_build` so a failure
stops the build with `BUILD FAILED`.

The lines under `if [ "$HAVE_OPT" = 1 ]` run only if `v32opt` is installed:
they optimise `hello.asm` into `helloOpt.asm`, assemble that, and pack
`helloOpt.xml` into `bin/helloOpt.v32`. A failure there is only a warning,
and the regular cartridge is still built. Without `v32opt` the script says
`note: v32opt not used -- skipping the optimized (Opt) build`. `NO_OPT=1
./Make.sh` skips the twin, and `V32OPT_FLAGS` changes the optimizer's options
(`-O3` by default; `-L lua` is always added): see [chapter
4](04-build-pipeline.md). An old `bin/helloOpt.v32` is deleted first, so a
twin that is there after the build is always the current one.

`Make.bat` does the same with Windows syntax (`where` instead of `command
-v`, `|| goto  :failed` instead of `|| abort_build`,  backslash paths, CR
LF line  ends). [Chapter 4](04-build-pipeline.md#generated-build-scripts)
covers both in depth, including how to keep your own edits.

## Build the cartridge

Run the script:

```sh
./Make.sh            # Linux, macOS
```

```bat
Make.bat             :: Windows
```

(If  the shell  says permission  denied,  use `bash  Make.sh` once.)  You
should see the stage headings the script prints, in this order:

```text
Compile the Lua code
--------------------------

Assemble the ASM code
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
```

with any  messages of the  individual tools in  between. When it  ends in
`BUILD  SUCCESSFUL`, you  have `hello.vbin`  (the assembled  program) and
`bin/hello.v32` (the cartridge), plus `bin/helloOpt.v32` if the optimiser
ran.

If a step  fails, the script stops  at it and prints  `BUILD FAILED`; the
message  from  the  failing tool  is  just  above.  A  few cases  are  in
[Troubleshooting](02-installing.md#troubleshooting).

You can  also do the  three steps yourself, which  is how to  think about
them:

```sh
v32lua hello.lua                  # hello.asm, hello.xml, helloOpt.xml
assemble hello.asm -o hello.vbin  # the program, as a binary
packrom hello.xml -o hello.v32    # the cartridge
```

## Run it

Start  the Vircon32  emulator  and load  `bin/hello.v32`  with its  *load
cartridge*  command (the  menus  differ between  versions and  platforms;
consult the emulator's own documentation).  The console boots through the
BIOS logo  and then your cartridge  starts: a black screen  with the text
"Hello, Vircon32!".

If you installed `v32sim`, the headless alternative is:

```sh
v32sim -r bin/hello.v32
```

which runs  the cartridge in  text mode with  no window, until  you press
Ctrl-C. Its  documentation also  describes a scripted  run that  stops by
itself and saves a screenshot after a given frame, which is a way to look
at the output without the emulator:

```sh
v32sim -r -q --fast --max-frames=600 --screenshot-at=60 bin/hello.v32 </dev/null
```

(The BIOS logo takes about 250 frames, which `--max-frames` also counts,
and the screenshot frame counts from the moment your cartridge starts;
the picture is written as `v32sim-shot-00060.png`.) Chapter
[16](16-advanced-features.md) shows how to use `v32sim` to step through
code.

> [!NOTE]
> The documents describe v32lua version `20270101-release`; check
> `v32lua --version`.

## main() versus game_loop()

The first program used `main()` and its own `while` loop. v32lua has
a second, usually more convenient, way to structure a program.

```lua
--#title "Hello Loop"
--#version "1.0"

-- The same idea with game_loop(): the compiler adds the loop and the
-- WAIT. init() runs once before the first frame.
local x, y
local SPEED = 3

function init()
    x = 312
    y = 172
end

function game_loop()
    if btn(0) then x = x - SPEED end    -- 0 = left
    if btn(1) then x = x + SPEED end    -- 1 = right
    if btn(2) then y = y - SPEED end    -- 2 = up
    if btn(3) then y = y + SPEED end    -- 3 = down

    ioports.gpu.clear(0, 0, 48)         -- dark blue, from components
    rectfill(x, y, x + 15, y + 15, rgba(255, 200, 0))
    print(8, 8, "Use the D-pad.")
    print(8, 24, system.frames)         -- a number prints without any string building
end
```

Save it as `hello_loop.lua` and build it the same way (`v32lua
hello_loop.lua`, then `./Make.sh`). The generated build script is always
called `Make.sh`, so compiling a second program in the same folder
rewrites it for the new program, because it carries v32lua's mark (see
[chapter 4](04-build-pipeline.md#regeneration-rules)). One program per
folder avoids the surprise.

What changed:

- **`game_loop()`** replaces `main()` and the `while`. The compiler
  writes the loop for you: it calls your function, executes `WAIT`, and
  jumps back, forever. You can see it in the generated assembly:

  ```text
  __start:
      CALL  __function_game_loop ; Execute game loop tick
      WAIT
      JMP   __start
  ```

  You write *one frame's worth* of work and never call
  `system.wait()`.
- **`init()`**, if you define it, runs exactly **once**, before the
  first frame, after the globals are set up. It is where one-time
  set-up goes. It works with `main()` too. (Chapter
  [6](06-game-loop-and-timing.md) explains when to prefer which, and
  what happens if a frame takes too long.)
- **State lives outside the function.** `x`, `y` and `SPEED` are
  declared at the top level of the file with `local`. A top-level
  `local` is stored like a global, in a fixed RAM word, so it keeps its
  value from frame to frame; it is the normal place to keep game state.
- **`btn(id)`** is true while a button is held: 0 left, 1 right, 2 up,
  3 down. (The full table, and the once-per-press `btnp()`, are in
  chapter [8](08-input.md).) The emulator maps these to your keyboard
  or controller.
- **`rectfill(x1, y1, x2, y2, color)`** draws a filled rectangle. The
  corners are inclusive, so this is 16 x 16 pixels. **`rgba(r, g, b)`**
  builds the colour the GPU wants from red, green and blue between
  0 and 255.
- **`ioports.gpu.clear(0, 0, 48)`** is the other form of `clear`:
  red, green, blue as components. The screen is cleared every frame,
  because the GPU draws on top of what is already there.
- **`print(8, 24, system.frames)`** prints the frame counter, which the
  hardware keeps. A frame counter is a handy way to see that the loop is
  running.

> [!TIP]
> The score text uses a second `print` rather than
> `"Frame " .. system.frames`. Joining strings with `..` makes a new
> string on the heap every time, and by default v32lua never frees heap
> memory. Printing a plain number does not allocate. Chapter
> [13](13-memory-and-arenas.md) explains this and the remedy.

Nothing keeps the square on the screen: hold left long enough and it
leaves through the edge. Stopping that is the first thing you do in
the [Pong tutorial](10-tutorial-pong.md).

## Adding a texture

Real games draw images. On Vircon32 an image is a **texture**: a PNG
file that is converted to the console's `.vtex` format and stored in
the cartridge. You draw a rectangular **region** of a texture.

### Make an image

You need a PNG. The example folder has a generator, so you do not have
to draw one: [examples/hello/make_assets.py](examples/hello/make_assets.py)
writes a 32 x 32 yellow ship on a transparent background to
`assets/ship.png` (copy it into your folder first). It needs Python 3 and the Pillow library (`pip
install pillow`). Or use any PNG you like; the only rules are that it
be at most 1024 x 1024 pixels, and that PNG transparency becomes
transparency on screen.

```sh
python3 make_assets.py      # creates assets/ship.png; or copy your own PNG there
```

### The program

```lua
--#title "Hello Sprite"
--#version "1.0"
--#texture ship "assets/ship.png"

-- Texture 0 is ship.png. A region is a rectangle of a texture; here
-- region 0 is the whole 32x32 image.
local x, y = 304.0, 164.0

function init()
    ioports.gpu.texture = ship
    ioports.gpu.region  = 0
    ioports.gpu.minX    = 0
    ioports.gpu.minY    = 0
    ioports.gpu.maxX    = 31
    ioports.gpu.maxY    = 31
    -- minX/minY also set the hotspot to (0, 0): spr() positions the
    -- region by its top-left corner.
end

function game_loop()
    if btn(0) then x = x - 3 end
    if btn(1) then x = x + 3 end
    if btn(2) then y = y - 3 end
    if btn(3) then y = y + 3 end

    ioports.gpu.clear(0, 0, 48)
    spr(0, x, y)
    print(8, 8, "Hello, sprite")
end
```

Two new things:

**The `--#texture` hint.** `--#texture ship "assets/ship.png"` tells the
compiler "this cartridge has a texture, called `ship`, made from this
PNG". Three consequences:

1. The compiler adds the texture to the XML (below).
2. `ship` becomes a **constant holding the texture's number**. Textures
   are numbered 0, 1, 2, ... in the order of their hints, so `ship` is
   0. You never write the number; you use the name.
3. The build script learns that `assets/ship.png` must be converted
   with `png2vircon`.

**Defining and drawing a region.** A texture is a big picture and a
cartridge may hold hundreds, so before drawing you describe which
rectangle you want. In `init()`:

- `ioports.gpu.texture = ship` selects the texture to work on;
- `ioports.gpu.region = 0` selects *region slot 0* of that texture
  (each texture has 4096 slots; regions have no contents until you set
  them, so always define a region before you draw it);
- `minX`, `minY` set the region's top-left corner and `maxX`, `maxY`
  its bottom-right, in *texture* pixels, inclusive (so 0 to 31 is 32
  pixels).

Setting `minX`/`minY` also sets the region's *hotspot* (the point of
the region that is placed at the draw position) to the same corner, so
the region is positioned by its top-left. If you want another anchor,
such as the centre, set `hotX` and `hotY` **after** `minX` and `minY`.

In `game_loop()`, **`spr(0, x, y)`** draws region 0 of the selected
texture with its hotspot at screen position (x, y). It is shorthand for
setting the draw position and issuing the draw command, and it also
takes optional scale, rotation, tint and blend arguments. The selected
texture and region persist as GPU state, which is why `init()` can set
them once; `print()` and `rectfill()` temporarily use the BIOS texture
and put your selection back afterwards.

Chapter [7](07-graphics.md) covers textures, regions, hotspots,
`spr()` and the draw modes in depth, and the GPU's pixel budget; the
hardware view is in
[GPU textures and regions](../asmref.md#gpu-textures-and-regions).

### Compile and look at the new files

```sh
v32lua hello_sprite.lua
```

The XML now lists the texture:

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Hello Sprite" version="1.0" />
<binary path="hello_sprite.vbin" />
<textures>
    <texture path="ship.vtex" /> <!-- ship -->
</textures>
<sounds />
</rom-definition>
```

Notice the path: **`ship.vtex`**, not `assets/ship.png`. The XML names
the *converted* file, with the folder dropped, and `packrom` looks for
it **beside the XML**. The comment at the end of the line reminds you
which hint it belongs to. The order of the `<texture>` lines is the
order of the hints, and it is what makes `ship` equal 0.

The build script has a new step between assembling and packing:

```sh
echo
echo Convert the textures and sounds
echo --------------------------
"$TEXCONV" assets/ship.png -o ship.vtex || abort_build
```

`TEXCONV` is `png2vircon` (or [MEDIAtoVIRCON](04-build-pipeline.md#other-media-formats-mediatovircon),
if you have that and no `png2vircon`). `png2vircon` reads your PNG and writes `ship.vtex` beside the XML,
where `packrom` expects it. Run `./Make.sh` and the whole chain
produces `bin/hello_sprite.v32`. Load it: a dark blue screen with a
small ship you can move with the D-pad.

> [!TIP]
> If you change the picture, run `Make.sh` again; it converts the PNG
> every time. A Makefile that only rebuilds what changed is shown in
> [chapter 4](04-build-pipeline.md#writing-your-own-makefile).

## Where next

You have now been through the entire loop: write Lua with hints,
compile, convert assets, assemble, pack, run. The rest of the series
fills in each part.

- Want to understand every hint and build-script detail? Chapter
  [4](04-build-pipeline.md).
- Want to know exactly what Lua you can write? Chapter
  [5](05-lua-on-vircon32.md).
- Want to start making a game? Chapters [6](06-game-loop-and-timing.md)
  to [9](09-sound.md) teach the parts, and
  [10](10-tutorial-pong.md) puts them together.

---

← [2. Installing](02-installing.md) · [Index](README.md) · [4. The build pipeline](04-build-pipeline.md) →
