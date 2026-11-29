# 3. Hello, world

In this chapter you build four small cartridges, each a little more than the last, and follow the first one through the whole toolchain **by hand**: assemble it, write the cartridge's XML definition yourself, pack it, look at every file that comes out. Then you let `v32as` do the paperwork (`--rom-xml`, then `--build-scripts`), and carry on with the others: text drawn with the console's built-in font, a square you move with the D-pad, and a sprite from a PNG image.

You need the tools from [chapter 2](02-installing.md), with the [checklist](02-installing.md#verify-your-setup) passing. You will read some assembly before chapter [4](04-assembly-essentials.md) has explained it properly: every instruction is explained where it first appears, and chapter 4 gathers the ideas.

The finished sources are in [examples/hello/](examples/hello/); the listings below are the whole programs. They were tested in `v32sim`, not in the official emulator; the screenshots come from `v32sim`.

## Contents

- [Set up a folder](#set-up-a-folder)
- [A first program: clearing the screen](#a-first-program-clearing-the-screen)
  - [The program, line by line](#the-program-line-by-line)
  - [Assemble it](#assemble-it)
  - [Inside the .vbin file](#inside-the-vbin-file)
  - [A listing with -T](#a-listing-with--t)
  - [The ROM definition, by hand](#the-rom-definition-by-hand)
  - [Pack it](#pack-it)
  - [The cartridge file](#the-cartridge-file)
  - [Run it](#run-it)
  - [Let v32as write the XML](#let-v32as-write-the-xml)
  - [Let v32as write the build script](#let-v32as-write-the-build-script)
- [Text with the BIOS font](#text-with-the-bios-font)
- [Moving a square with the gamepad](#moving-a-square-with-the-gamepad)
- [Adding a texture](#adding-a-texture)
- [Where next](#where-next)

## Set up a folder

Everything in this chapter happens in one folder, with the sources in it and everything the tools make kept in two folders beside them: **`obj/`** for the byproducts (the `.vbin`, the XML, converted textures and sounds) and **`bin/`** for the finished cartridge. Cleaning up is then just `rm -rf bin obj`. ([Chapter 5](05-build-pipeline.md#project-layouts) discusses this and other layouts.) The programs of this chapter share three small include files that live in [examples/lib/](examples/lib/); the simplest way to follow along is to work inside a copy of the `examples` tree, in its `hello` folder:

```sh
cd examples/hello
```

The first program includes nothing, so you could also type it into an empty folder.

## A first program: clearing the screen

The smallest cartridge that visibly does something: it fills the screen with one colour. Create `clear.asm` (or open [examples/hello/clear.asm](examples/hello/clear.asm)):

```asm
; clear.asm: the smallest useful cartridge, a screen of one colour
;
; Nothing is included: the port names (GPU_ClearColor, GPU_Command, ...)
; and GPUCommand_ClearScreen are known to the assembler itself.
;
; The next two lines describe the cartridge. They change nothing in the program;
; v32as reads them only when it is asked for the ROM definition (--rom-xml).
%title   "Clear"
%version 1.0

_main:
    mov   R0, 0xFF400000            ; colour 0xAABBGGRR: opaque, blue = 0x40
    out   GPU_ClearColor, R0        ; remember it as "the clear colour"

_frame:
    out   GPU_Command, GPUCommand_ClearScreen   ; fill the screen with it
    wait                            ; stop until the next frame begins
    jmp   _frame                    ; and do it all again
```

### The program, line by line

- **Comments** start with `;` and run to the end of the line.
- **`%title` and `%version`** start with `%`, so they are *directives for the assembler's preprocessor*, not instructions: they produce no code. They say what this cartridge is called. Ignore them until [Let v32as write the XML](#let-v32as-write-the-xml). (The official `assemble` rejects them: `unsupported preprocessor directive "title"`. They are a `v32as` extension.)
- **`_main:`** is a *label*: a name for a place in the program. Labels begin with an underscore and end, where defined, with a colon. `_main` is not special to the CPU; the CPU starts at the first word of the program, wherever that is. It is a convention for "where the program starts", and a first label there makes the code easier to read.
- **`mov R0, 0xFF400000`** copies the number `0xFF400000` into register `R0`. The CPU has 16 general registers, `R0` to `R15`; think of them as the CPU's own variables. The number is a *colour*: the GPU reads colours as `0xAABBGGRR`, four bytes for alpha (opacity), blue, green and red. `FF` alpha is fully opaque, `40` is a dark blue, the rest is zero. (Hexadecimal, `0x...`, is how you write bit patterns.)
- **`out GPU_ClearColor, R0`** writes `R0` to an *I/O port*. A port is a numbered socket on the console through which the CPU talks to its other chips. `GPU_ClearColor` is a name for the number of the GPU's "clear colour" port; the assembler knows all the port names. Writing here only *remembers* the colour; it draws nothing.
- **`_frame:`** another label, the top of the per-frame loop.
- **`out GPU_Command, GPUCommand_ClearScreen`** writes a *command* to the GPU's command port. `GPUCommand_ClearScreen` is a constant naming command number `0x10`. This is how almost everything is done on this console: set up values in ports, then write the command that uses them. The screen is filled with the clear colour.
- **`wait`** stops the CPU until the next frame begins. The console runs at 60 frames per second, so everything between two `wait`s is one frame's work. Without it, the loop would spin as fast as it could and the picture would not be shown at a steady rate. (Chapter [7](07-game-loop-and-timing.md) is about this.)
- **`jmp _frame`** jumps back to the label. The program never ends, as a game does not.

Notice what is missing: no `main` that something calls, no set-up, no library. The BIOS finished its logo and jumped to the first instruction of your cartridge.

### Assemble it

```sh
v32as -o obj/clear.vbin clear.asm
ls -l obj/clear.vbin
```

```text
-rw-r--r-- 1 root root 44 Nov 28 14:40 obj/clear.vbin
```

`v32as` prints nothing when all is well. `-o` names the output (without it the file would be `clear.vbin` next to the source); `v32as` creates the `obj/` folder if it is missing. A *VBIN* is "the assembled program", and nothing else: no textures, no title. It is 44 bytes: eleven 32-bit words.

> [!TIP]
> To check that nothing special happened, ask the official assembler for the same file. `v32as` writes the same bytes as `assemble`, but `assemble` cannot read the two `%` lines, so strip them first:
>
> ```sh
> grep -v '^%' clear.asm > pure.asm
> assemble pure.asm -o official.vbin
> cmp official.vbin obj/clear.vbin && echo identical
> ```
>
> ```text
> identical
> ```

### Inside the .vbin file

Look at the words, four bytes each, with `od`:

```sh
od -A d -t x4 obj/clear.vbin
```

```text
0000000 2d323356 4e494256 00000008 4e000000
0000016 ff400000 60000202 62000200 00000010
0000032 04000000 0a000000 20000003
0000044
```

(`od` prints each 32-bit word with the least significant byte first; the first word, `2d323356`, is the bytes `56 33 32 2d` = `V32-`.) Reading it:

| Words | Value | Meaning |
|---|---|---|
| 1-2 | `2d323356 4e494256` | the text `V32-VBIN`: a signature |
| 3 | `00000008` | the number of program words that follow: 8 |
| 4... | `4e000000 ff400000` | `mov R0, 0xFF400000`: an instruction word, then its constant (the *immediate*) |
|  | `60000202` | `out GPU_ClearColor, R0` |
|  | `62000200 00000010` | `out GPU_Command, GPUCommand_ClearScreen`: instruction and immediate `0x10` |
|  | `04000000` | `wait` |
|  | `0a000000 20000003` | `jmp _frame`: instruction and immediate, the *address* of `_frame` |

So an instruction is **one word, or two if it has a constant** (an immediate), and the program is just those words in order. The address in the last line, `0x20000003`, is the address of `_frame`: cartridge memory starts at `0x20000000`, `mov` takes words 0 and 1, `out GPU_ClearColor, R0` word 2, so `_frame` is at word 3. *Addresses are word numbers*: the next address after one instruction is the current address plus its size in words.

### A listing with -T

`-T` asks `v32as` for a *listing* instead of a file: the encoding of every instruction, with its address when you say where the program is loaded (`-c` for a cartridge):

```sh
v32as -T -c clear.asm | head -n 12
```

```text
OFFSET:      0x20000000
instruction: 0x4E000000
immediate:   0xFF400000
-----------------------
OFFSET:      0x20000002
instruction: 0x60000202
-----------------------
OFFSET:      0x20000003
instruction: 0x62000200
immediate:   0x00000010
-----------------------
```

Take the first two to see how the instruction word is built (the layout is in the [instruction format](../asmref.md#instruction-format) table: bits 31-26 opcode, bit 25 "has an immediate", bits 24-21 destination register, bits 20-17 source register, bits 13-0 the port number for `in` and `out`):

- `0x4E000000` in binary starts `010011 1 0000...`: opcode `010011` is `mov`, the next bit (1) says "an immediate word follows", and the destination register field is 0, so `R0`. The immediate, `0xFF400000`, is the colour.
- `0x60000202` starts `011000 0 ...`: opcode `011000` is `out`, no immediate (the value comes from a register, source register field 0, `R0`), and the low 14 bits, `0x202`, are the port number: **`GPU_ClearColor` is port `0x202`**. The [GPU port table](../asmref.md#gpu) lists every port.

The listing also shows that `out GPU_Command, GPUCommand_ClearScreen` is two words, `0x62000200` (opcode `out`, immediate flag set, port `0x200`) and the immediate `0x10`: `out` can send either a register or a constant. You will use `-T` again in chapter [15](15-debugging.md).

### The ROM definition, by hand

A cartridge is more than a program. It also holds the textures and sounds, and a title. The tool that puts them together, `packrom`, reads a small XML file that lists the parts. Write it yourself (it is [examples/hello/clear.romdef](examples/hello/clear.romdef)):

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Clear" version="1.0" />
    <binary path="obj/clear.vbin" />
    <textures />
    <sounds />
</rom-definition>
```

(I gave it the extension `.romdef` so that it is not mistaken for, or deleted with, the `.xml` files that `v32as` will write for the same program in a moment. `packrom` does not care what the file is called.)

- **`<rom type="cartridge" ...>`**: what kind of ROM. A `cartridge` is a game; the other kind, `bios`, is the console's start-up program. `title` is the name stored in the cartridge (up to 63 characters). `version` is the cartridge's own version, `MAJOR.MINOR`.
- **`<binary path="obj/clear.vbin" />`**: the program. (The file is in the folder `obj/`, and this XML sits beside `clear.asm`.) The path is **relative to the XML file**, and the file must exist: the assembler makes it.
- **`<textures />`, `<sounds />`**: the lists of textures and sounds. Both are empty for now. For each entry you would write `<texture path="ship.vtex" />`: the *converted* file, not the PNG. Order matters: the first texture is number 0.

### Pack it

```sh
mkdir -p bin
packrom -v clear.romdef -o bin/clear.v32
```

```text
loading ROM definition from input file
packing ROM contents into output file
packing successful
```

(`-v` is "verbose"; without it `packrom` prints nothing.) `packrom` does not create the `bin/` folder, which is why the `mkdir` is there: **none of the official tools create folders**. Now there is a cartridge:

```sh
ls -l bin
```

```text
-rw-r--r-- 1 root root 172 Nov 28 09:49 clear.v32
```

### The cartridge file

172 bytes: a 128-byte header, then the program, byte for byte the `.vbin` file of 44 bytes. Here is the header, 32 words:

```sh
od -A d -t x4 -w16 -N 128 bin/clear.v32
```

```text
0000000 2d323356 54524143 00000001 00000000
0000016 61656c43 00000072 00000000 00000000
0000032 00000000 00000000 00000000 00000000
*
0000080 00000001 00000000 00000000 00000000
0000096 00000080 0000002c 000000ac 00000000
0000112 000000ac 00000000 00000000 00000000
```

| Offset (bytes) | Value | Meaning |
|---|---|---|
| 0 | `V32-CART` | signature of a cartridge (`V32-BIOS` for a BIOS) |
| 8, 12 | `1`, `0` | the Vircon32 version and revision the cartridge was made for |
| 16 | `Clear` | the title, as text, 64 bytes, zero-padded (here the bytes `43 6c 65 61 72`, shown reversed by `od`: `61656c43 00000072`) |
| 80, 84 | `1`, `0` | the cartridge's own version and revision (`<rom version="1.0">`) |
| 88, 92 | `0`, `0` | number of textures and number of sounds |
| 96, 100 | `0x80`, `0x2c` | **where the program is** (byte 128, right after the header) and **how big** (44 bytes) |
| 104, 108 | `0xac`, `0` | where the textures are (right after the program) and their size: none |
| 112, 116 | `0xac`, `0` | where the sounds are, and their size: none |

The whole layout is `[header][program][textures...][sounds...]` with no gaps, and it is described in [Packed V32 ROM](../asmref.md#packed-v32-rom). That is all a cartridge is.

### Run it

**In the official emulator.** Start it (the program is called `Vircon32`), then use *Cartridge, Load cartridge...* to open `bin/clear.v32` and *Console, Power ON*; or pass the file on the command line and it powers on by itself:

```sh
Vircon32 bin/clear.v32
```

The console boots through the BIOS logo and then your cartridge starts: a screen of dark blue. (I could not run the official emulator here; its behaviour is described from its source and release notes. If something looks different on yours, tell the v32as project.)

**In v32sim, headless.** If you installed `v32sim`, you can run the cartridge with no window and have it save a screenshot:

```sh
BIOS=/usr/local/Vircon32/Emulator/Bios/StandardBios.v32      # or wherever yours is
v32sim -B $BIOS --fast -q -r -x --max-frames=700 --screenshot-at=30 --screenshot-file=shot-%d.png bin/clear.v32 </dev/null
```

```text
[screenshot] frame 30: wrote shot-30.png
```

What the options mean: `-B` names the BIOS file; `--fast` runs as fast as possible instead of in real time; `-q` is "quiet, for scripts"; `-r` runs instead of waiting for debugger commands; `-x` makes the exit status tell how the program ended (2 means "stopped at the frame limit", which is what we asked for with `--max-frames`); `--screenshot-at=30` takes a picture after the cartridge's 30th frame; `</dev/null` gives it no input. **Frame 0 is the cartridge's first frame**, after the BIOS logo (which takes about 250 frames, and `--max-frames` counts them too, so `--max-frames=700` leaves room). The picture is a plain 640 x 360 PNG: a screen of `0xFF400000`.

### Let v32as write the XML

You have written an XML file once, so you know what is in it. Writing it by hand for every game, and keeping it in step with the assembly, would be a chore, and an easy place for mistakes (the number of a texture in the program must match its position in the XML). `v32as` can write it from the source: that is what the `%title` and `%version` lines of `clear.asm` are for.

```sh
v32as --rom-xml obj/clear.xml -o obj/clear.vbin clear.asm
cat obj/clear.xml
```

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Clear" version="1.0" />
    <binary path="clear.vbin" />
    <textures>
    </textures>
    <sounds>
    </sounds>
</rom-definition>
```

It is the same as yours, apart from white space and the path: the generated XML lives in `obj/` beside the `.vbin`, so the path is just `clear.vbin` (paths are relative to the XML). The title and version come from the directives, the binary is the file the assembler just wrote, and the empty lists are empty because the source has no `%texture` or `%sound` lines. `packrom obj/clear.xml -o bin/clear.v32` would now produce the same cartridge.

### Let v32as write the build script

One more step of the same kind. `--build-scripts` writes a script that does the entire build, so that you type one command whenever the source changes:

```sh
v32as --build-scripts -o obj/clear.vbin clear.asm
ls . obj
```

```text
.:
Make.bat  Make.sh  clear.asm  clear.romdef  obj

obj:
clear.vbin  clear.xml  clearOpt.xml
```

`Make.sh` is a shell script for Linux and macOS; `Make.bat` is its twin for Windows; both are written beside the source. (There is also `clearOpt.xml`, the definition of an *optimized* twin cartridge; chapter [5](05-build-pipeline.md#the-optimized-opt-build) explains it.) Run the script:

```sh
./Make.sh        # Linux, macOS; on Windows:  Make.bat
```

```text
Optimize the ASM code
--------------------------

Assemble the ASM code
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
```

(If the shell says "permission denied", use `bash Make.sh` once.) The "optimize" step does something only if `v32opt` is installed; otherwise a note says so. `Make.sh` creates `bin/` and `obj/` if needed, assembles again, writes the XML again and packs `bin/clear.v32`. If a step fails, the script stops at it and prints `BUILD FAILED`, with the failing tool's message just above. Chapter [5](05-build-pipeline.md#generated-build-scripts) reads the script line by line. For now, remember that the script is regenerated by `v32as --build-scripts`, so *one program per folder* avoids surprises: building another program with `--build-scripts` in the same folder replaces `Make.sh` with the other program's.

From here on, the programs are built with exactly this recipe:

```sh
v32as --build-scripts -o obj/NAME.vbin NAME.asm && ./Make.sh
```

and run with `bin/NAME.v32`. `rm -rf bin obj Make.sh Make.bat` puts the folder back to just sources and assets.

## Text with the BIOS font

Text on Vircon32 is just drawing. The BIOS carries a texture (number **-1**) that holds a font, one 10 x 20 pixel picture for every character, and the pictures are numbered by the character code: region `65` is `A`, region `48` is `0`. To print `Hi`, you draw region 72 (`H`) at some position, then region 105 (`i`) ten pixels to the right. There is no "print" instruction. A **region** is a rectangle of a texture; [chapter 8](08-graphics.md#regions-and-hotspots) is about them.

Here is a program that prints two lines, one of them with a counter. It uses three include files from [examples/lib/](examples/lib/): [hw.inc](examples/lib/hw.inc) (names and small macros) at the top, and [text.asm](examples/lib/text.asm) (routines that draw strings and numbers) at the end. They are explained in chapters [6](06-preprocessor-and-macros.md#a-game-library) and [8](08-graphics.md#text); for now just use them. Create `hello.asm`:

```asm
; hello.asm: text on the screen with the BIOS font
%include "../lib/hw.inc"
%title   "Hello, text"
%version 1.0

_main:
_frame:
    CLEAR COLOR_DARKBLUE            ; wipe the previous frame

    mov   R1, 150                   ; y of the first line
    mov   R2, _greeting
    call  _print_centered           ; centred on the 640-pixel screen

    mov   R0, 200                   ; x of the second line
    mov   R1, 200                   ; y
    mov   R2, _frames_label
    call  _print_string             ; returns R0 = the x after the text
    in    R2, TIM_FrameCounter      ; the number of frames since the cartridge started
    call  _print_int                ; draw it at (R0, R1), right after the label

    wait
    jmp   _frame

_greeting:
    string "Hello, Vircon32!"
_frames_label:
    string "frame counter: "

%include "../lib/text.asm"
```

Build and run it:

```sh
v32as --build-scripts -o obj/hello.vbin hello.asm && ./Make.sh
v32sim -B $BIOS --fast -q -r -x --max-frames=400 --screenshot-at=30 --screenshot-file=shot-%d.png bin/hello.v32 </dev/null
```

![Hello, Vircon32! and a frame counter](images/hello-text.png)

What is new:

- **`%include "../lib/hw.inc"`** pastes another file in at this point. The path is relative to this file. `hw.inc` holds no code of its own, only names (`COLOR_DARKBLUE`, `SCREEN_W`, ...) and *macros*. A **macro** is a name the assembler replaces with several lines; here `CLEAR COLOR_DARKBLUE` becomes the three lines of the previous program. You can see what a macro does with `-E -P`, which prints the source after preprocessing:

  ```sh
  v32as -E -P hello.asm | grep -v '^ *;' | grep -v '^$' | head -n 5
  ```

  ```text
  _main:
  _frame:
      mov   R0, 0xFF400000
      out   GPU_ClearColor, R0
      out   GPU_Command, GPUCommand_ClearScreen
  ```

  (Chapter [6](06-preprocessor-and-macros.md) is about writing your own. Macro names are written in capitals, so they stand out from instructions.)

- **Two labels on one place.** `_main:` and `_frame:` name the same address. `_main` marks "where the program starts", `_frame` "the top of the loop", and nothing needs to run before the loop yet.

- **`call _print_centered`** jumps to a routine and remembers where to come back to; the routine ends with `ret`. A routine is where you put code that several places need. How `call` and `ret` work is the subject of chapter [4](04-assembly-essentials.md#subroutines-and-the-stack); for now, a routine takes its **arguments in registers**: `_print_string` wants `R0` = x, `R1` = y, `R2` = the address of the string, and `_print_int` wants the number in `R2`. Each routine's header comment in `text.asm` says which. (This is the series' *register convention*: arguments in `R0`, `R1`, `R2`...; a result in `R0`; a routine keeps every register it does not return.)

- **`string "Hello, Vircon32!"`** is a *data directive*: it puts the characters in the program, **one 32-bit word per character**, followed by a zero word that marks the end. There are no bytes on this machine, so a character takes a whole word. A label in front (`_greeting:`) gives the data a name, and `mov R2, _greeting` loads the *address* of the first character. Data lives *after* the code: the CPU would try to execute it if the program ran into it, and here the `jmp _frame` makes sure it does not.

- **`in R2, TIM_FrameCounter`** is the opposite of `out`: it *reads* a port into a register. `TIM_FrameCounter` is the number of frames since power-on, **including the BIOS logo**, which is why the screenshot says 281 at cartridge frame 30 rather than 30.

Here is the heart of `text.asm`, so that "there is no print instruction" is not a mystery. This is `_print_string`:

```asm
_print_string:
    push  R2
    push  R3
    mov   R3, -1
    out   GPU_SelectedTexture, R3       ; the BIOS texture holds the font
    out   GPU_DrawingPointY, R1
_print_string_loop:
    mov   R3, [R2]                      ; the next character
    jf    R3, _print_string_done        ; 0 ends the string
    out   GPU_SelectedRegion, R3        ; BIOS font: region number = character code
    out   GPU_DrawingPointX, R0
    out   GPU_Command, GPUCommand_DrawRegion
    iadd  R0, 10                        ; each character is 10 pixels wide
    iadd  R2, 1                         ; next word = next character
    jmp   _print_string_loop
_print_string_done:
    pop   R3
    pop   R2
    ret
```

Select the BIOS texture; remember the line's y; then, for each character: read it (`mov R3, [R2]`: the square brackets mean "the word at the address in `R2`"); stop at zero (`jf` is "jump if false", that is if the register is 0); select the region with that number; set x; command the GPU to draw it; move 10 pixels right and to the next word. The `push`/`pop` pairs save and restore the registers the routine borrows, so that the caller does not lose them. That is the whole of text rendering on this console, and chapter [8](08-graphics.md#text) builds on it.

## Moving a square with the gamepad

A game reads input, updates its state, draws, and waits. Here is the smallest one: a square that follows the D-pad. Create `square.asm`:

```asm
; square.asm: a square that you move with the d-pad of gamepad 0
%include "../lib/hw.inc"
%title   "Hello, square"
%version 1.0

; RAM variables (one word each, from address 0 upward)
%define VAR_X       0x00            ; left edge of the square, in pixels
%define VAR_Y       0x01            ; top edge

; constants
%define SIZE        40              ; the square is 40 x 40 pixels
%define SPEED       4               ; pixels per frame
%define MAX_X       600             ; SCREEN_W - SIZE
%define MAX_Y       320             ; SCREEN_H - SIZE

_main:
    mov   R0, 300                   ; start roughly in the middle
    mov   [VAR_X], R0
    mov   R0, 160
    mov   [VAR_Y], R0

_frame:
    ; ---- update ----
    SELECT_PAD 0                    ; the INP_Gamepad* ports now describe pad 0
    mov   R5, [VAR_X]               ; R5 = x, R6 = y for the rest of the frame
    mov   R6, [VAR_Y]

    in    R0, INP_GamepadLeft
    igt   R0, 0                     ; R0 = 1 while Left is held, else 0
    jf    R0, _no_left
    isub  R5, SPEED
_no_left:
    in    R0, INP_GamepadRight
    igt   R0, 0
    jf    R0, _no_right
    iadd  R5, SPEED
_no_right:
    in    R0, INP_GamepadUp
    igt   R0, 0
    jf    R0, _no_up
    isub  R6, SPEED
_no_up:
    in    R0, INP_GamepadDown
    igt   R0, 0
    jf    R0, _no_down
    iadd  R6, SPEED
_no_down:

    imax  R5, 0                     ; keep the square on the screen
    imin  R5, MAX_X
    imax  R6, 0
    imin  R6, MAX_Y
    mov   [VAR_X], R5
    mov   [VAR_Y], R6

    ; ---- draw ----
    CLEAR COLOR_DARKBLUE
    mov   R0, R5                    ; _fill_rect: R0 = x, R1 = y, R2 = w, R3 = h, R4 = colour
    mov   R1, R6
    mov   R2, SIZE
    mov   R3, SIZE
    mov   R4, COLOR_YELLOW
    call  _fill_rect

    wait
    jmp   _frame

%include "../lib/draw.asm"
```

Build it, then run it in v32sim with a scripted gamepad (Right held from frame 10 to 40, then Down from 50 to 70):

```sh
v32as --build-scripts -o obj/square.vbin square.asm && ./Make.sh
v32sim -B $BIOS --fast -q -r -x --max-frames=400 --screenshot-at=100 --screenshot-file=shot-%d.png --input='Right@10-40,Down@50-70' bin/square.v32 </dev/null
```

![the yellow square after moving right and down](images/hello-square.png)

In the official emulator, hold the arrow keys. What is new:

- **Variables.** The square's position has to be remembered from frame to frame, and registers are not enough (every routine uses them). Variables live in **RAM**: the first few words of RAM, `0x00` and `0x01`, which the program names with `%define VAR_X 0x00`. A `%define NAME value` makes the assembler replace `NAME` with the value wherever it appears. `mov [VAR_X], R0` stores `R0` into the RAM word at address 0; `mov R5, [VAR_X]` loads it back. **RAM is cleared to zero at power-on**, and the stack sits at the *top* of RAM, so low addresses are safe. Why a label in the program cannot be the variable (the cartridge is read-only) is in chapter [4](04-assembly-essentials.md#memory-ram-rom-and-variables).

- **Reading the gamepad.** Four gamepads share one set of ports, so you first *select* one (`SELECT_PAD 0` writes the port `INP_SelectedGamepad`) and then read the ports `INP_GamepadLeft`, `INP_GamepadUp` and so on. A read returns not 0 or 1 but a signed *count of frames*: positive while the button is held (1 on the first frame), zero or negative while it is released. So "is Left held?" is "is the number greater than zero?", which is `igt R0, 0` (integer greater-than: it replaces `R0` with 1 if `R0 > 0`, else 0). [Chapter 9](09-input.md#what-a-read-returns) explains the counts.

- **Deciding.** `jf R0, _no_left` is "jump if `R0` is false (zero) to `_no_left`": skip the next instruction when Left is not held. Otherwise `isub R5, SPEED` subtracts, as integers, 4 from x. A two-line `if`.

- **Clamping.** `imax R5, 0` makes `R5` at least 0; `imin R5, MAX_X` makes it at most 600. Together they keep the square inside the screen. (`MAX_X` is written out as 600: the assembler has no arithmetic on constants in operands, so `SCREEN_W - SIZE` cannot be written there. Chapter [6](06-preprocessor-and-macros.md#defines-and-expressions) shows how to have the preprocessor compute it.)

- **A filled rectangle** is drawn by `_fill_rect` from [draw.asm](examples/lib/draw.asm), which takes x, y, width, height and colour in `R0` to `R4`. (How it does that with a one-pixel region of the BIOS texture, stretched, is in chapter [8](08-graphics.md#rectangles).)

- **The frame order**: read input, update, `CLEAR`, draw, `wait`. The screen must be cleared every frame, because the GPU draws on top of whatever is already there.

The 4 in `SPEED` is pixels per frame, so the square crosses the screen's width in 2.5 seconds. The numbers in the screenshot come out exactly as the program says: 31 frames of Right at 4 pixels from x = 300 puts the left edge at 424, and 21 frames of Down from y = 160 puts the top at 244. That is the kind of check that `v32sim` makes easy.

## Adding a texture

Real games draw images. On Vircon32 an image is a **texture**: a PNG file that is converted to the console's `.vtex` format and stored in the cartridge. You then define **regions** (rectangles) of it and draw them.

### Make an image

You need a PNG. The example folder has a generator, so you do not have to draw one: [examples/hello/make_assets.py](examples/hello/make_assets.py) writes the sprite sheet, a 64 x 32 image with a small ship and the same ship with its engine flame lit, side by side, to `assets/ship.png`. It uses only Python 3's standard library (the PNG is written with `zlib` and `struct`). The generated PNG is committed too, so this step is optional.

```sh
python3 make_assets.py
```

```text
wrote assets/ship.png (64 x 32)
```

Use any PNG you like instead; the rules are that it is at most 1024 x 1024 pixels, and that PNG transparency becomes transparency on screen.

### The program

`sprite.asm` is `square.asm` with a sprite instead of a rectangle. These are the parts that changed:

```asm
%title   "Hello, sprite"
%version 1.0
%texture TEX_SHIP "assets/ship.png"     ; TEX_SHIP becomes texture number 0

; regions of TEX_SHIP
%define REGION_PLAIN    0           ; the ship
%define REGION_FLAME    1           ; the ship with its engine lit

_main:
    ; define the two regions once; they stay defined for the whole run
    SELECT_TEXTURE TEX_SHIP
    DEFINE_REGION REGION_PLAIN, 0,  0, 31, 31, 16, 16   ; left half of the image
    DEFINE_REGION REGION_FLAME, 32, 0, 63, 31, 16, 16   ; right half
    ...

    ; (the update part is unchanged, but the limits are now MIN_X 16 ... MAX_X 624, MIN_Y 16 ... MAX_Y 344)

    ; the engine burns while Up is held: "held" is 1 or 0, which is the region number
    in    R7, INP_GamepadUp
    igt   R7, 0                     ; R7 = 0 (REGION_PLAIN) or 1 (REGION_FLAME)

    ; ---- draw ----
    CLEAR COLOR_DARKBLUE
    SELECT_TEXTURE TEX_SHIP         ; (CLEAR does not change it; kept for clarity)
    out   GPU_SelectedRegion, R7
    DRAW  R5, R6
```

The whole program is in [examples/hello/sprite.asm](examples/hello/sprite.asm). Build and run it, flying right and then up:

```sh
v32as --build-scripts -o obj/sprite.vbin sprite.asm && ./Make.sh
v32sim -B $BIOS --fast -q -r -x --max-frames=400 --screenshot-at=60 --screenshot-file=shot-%d.png --input='Right@10-30,Up@40-70' bin/sprite.v32 </dev/null
```

![the ship, with its engine lit](images/hello-sprite.png)

Three new things:

**The `%texture` directive.** `%texture TEX_SHIP "assets/ship.png"` tells `v32as` "this cartridge has a texture, called `TEX_SHIP`, made from this PNG". Three consequences:

1. The assembler adds the texture to the XML it writes (below).
2. `TEX_SHIP` becomes a **constant holding the texture's number**. Textures are numbered 0, 1, 2, ... in the order of their directives, so `TEX_SHIP` is 0. You never write the number; you use the name, so the program and the cartridge always agree.
3. The build script learns that `assets/ship.png` must be converted with `png2vircon`.

**Defining a region.** A texture is a big picture, and a cartridge may hold hundreds of sprites in it, so before drawing you describe which rectangle you want. `DEFINE_REGION id, minx, miny, maxx, maxy, hotx, hoty` (a macro from `hw.inc`) writes the seven GPU ports that do it, for the *selected* texture. You can see them with `-E -P`:

```text
    mov   R0, 0
    out   GPU_SelectedTexture, R0
    mov   R0, 0
    out   GPU_SelectedRegion, R0
    mov   R0, 0
    out   GPU_RegionMinX, R0
    ...
    mov   R0, 16
    out   GPU_RegionHotspotY, R0
```

Region 0 is the rectangle from (0, 0) to (31, 31) of the texture, in *texture* pixels, **inclusive** (0 to 31 is 32 pixels). Region 1 is the right half. The **hotspot**, (16, 16), is the point of the region that is placed at the drawing position: the middle of the sprite, so `DRAW R5, R6` puts the ship's centre at (x, y) and the limits (16 to 624) keep the whole sprite on screen. Regions have no contents when the cartridge starts, so *always define a region before drawing it*; they stay defined until you change them. [Chapter 8](08-graphics.md#regions-and-hotspots) covers regions and hotspots, and the GPU view is in [GPU textures and regions](../asmref.md#gpu-textures-and-regions).

**A trick worth noticing.** `igt R7, 0` leaves 0 or 1 in `R7`, which are exactly the numbers of the two regions, so `out GPU_SelectedRegion, R7` picks the plain ship or the one with a flame, depending on whether Up is held. There is no `if` at all. Spotting that a comparison already produces the number you want is typical of assembly programming.

### The files it makes

```sh
v32as --build-scripts -o obj/sprite.vbin sprite.asm
cat obj/sprite.xml
```

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Hello, sprite" version="1.0" />
    <binary path="sprite.vbin" />
    <textures>
        <texture path="ship.vtex" />
    </textures>
    <sounds>
    </sounds>
</rom-definition>
```

Notice the path: **`ship.vtex`**, not `assets/ship.png`. The XML names the *converted* file, with the folder dropped, and `packrom` looks for it **beside the XML**. The script has a new step, between assembling and packing, that makes it (in `obj/`, beside the XML):

```sh
"$PNG2VIRCON" assets/ship.png -o obj/ship.vtex || abort_build
```

(`png2vircon` reads the PNG and writes the `.vtex`: a small header, then one 32-bit colour word per pixel.) Run `./Make.sh` and the chain produces `bin/sprite.v32`. [Chapter 5](05-build-pipeline.md#the-rom-definition-xml) has all the path rules.

## Where next

You have been through the entire loop: write assembly with directives, assemble, convert assets, write the definition, pack, run, first by hand and then with the build script.

- Want the language in a nutshell: registers, memory, jumps, routines? Chapter [4](04-assembly-essentials.md).
- Want to understand every directive, the XML and the build script? Chapter [5](05-build-pipeline.md).
- Want to start making a game? Chapters [7](07-game-loop-and-timing.md) to [10](10-sound.md) teach the parts, and [11](11-tutorial-pong.md) puts them together.

---

← [2. Installing](02-installing.md) · [Index](README.md) · [4. Assembly essentials](04-assembly-essentials.md) →
