**English** | [Español](11-seeing-the-screen.es.md) | [Français](11-seeing-the-screen.fr.md)

# 11. Seeing the screen

v32sim draws everything a cartridge draws, with a software model of the console's GPU, so the screen can be looked at without an emulator window: as a PNG image, with a grid and outlines to see where things landed, or as text when the program writes with the BIOS font. This chapter covers both, and where the text view stops.

The programs are Pong from the v32as series (graphics and text) and `typer` from [chapter 10](10-input-from-a-script.md), which now shows its BUSY message in red. Commands for Pong are run from `v32as/examples/pong`, the others from their folder in [`examples/`](examples/).

## Contents

- [What the GPU model draws](#what-the-gpu-model-draws)
- [The screenshot command](#the-screenshot-command)
- [Screenshots at chosen frames: --screenshot-at](#screenshots-at-chosen-frames---screenshot-at)
- [Which frame is frame 60](#which-frame-is-frame-60)
- [A grid: screengrid](#a-grid-screengrid)
- [Outlines: highlight](#outlines-highlight)
- [The text screen: console](#the-text-screen-console)
- [Text that the console cannot see](#text-that-the-console-cannot-see)
- [Colours](#colours)
- [Summary](#summary)

## What the GPU model draws

The Vircon32 GPU draws rectangles of texture ("regions") into a 640 × 360 framebuffer: plain, zoomed, rotated, with a multiply colour and a blending mode, and at most about nine screens' worth of pixels per frame (`GPU_RemainingPixels`). v32sim's GPU does the same, with the same nearest-neighbour sampling, blending and pixel budget, so a draw that the console would drop for lack of pixels is dropped in v32sim too. The model is built to give the same result on every host, to the last bit, so a screenshot taken today can be compared byte for byte with one taken next year, or on another machine.

Two things to know:

- v32sim paints lazily: draws are queued and painted when something needs the pixels (a screenshot, a saved state). This changes nothing that can be seen, only the speed. `--gpu-eager` paints each draw at once, if you want to compare.
- `--turbo`, a faster `--fast` for runs that nobody watches (see "Turbo mode" in v32sim's README), may drop queued draws of a program that never clears the screen, and says so in a warning when it takes a screenshot. Use `--fast` for runs that take screenshots.

## The screenshot command

`screenshot [FILE]` writes the screen to a PNG file, as it is at that moment. Without a name, the file is `v32sim.DATESTAMP.png`. Chapter 3 used it on `tally`. In a session, after `run N` or a `continue` that stops at the end of a frame, the screen is the finished frame. After a breakpoint in the middle of a frame, it is what the program has drawn so far: a way to watch a frame being built, one draw at a time, with `next`.

## Screenshots at chosen frames: --screenshot-at

A headless run takes screenshots with `--screenshot-at=FRAMES`, a list of frames separated by commas: `60`, a range `60-90` (every frame of it), or a range with a step `60-120/30`. `--screenshot-file=PATTERN` names the files; `%d` in it becomes the frame number (the default is `v32sim-shot-%05d.png`). Pong's title screen, then three moments of a game:

```text
$ v32sim -r -q -x --fast --max-frames=20 --screenshot-at=10 --screenshot-file=title-%d.png bin/pong.v32 < /dev/null
[screenshot] frame 10: wrote title-10.png
$ v32sim -r -q -x --fast --max-frames=130 --input='START@30,UP@40-80' --screenshot-at=60-120/30 \
      --screenshot-file=play-%d.png bin/pong.v32 < /dev/null
[screenshot] frame 60: wrote play-60.png
[screenshot] frame 90: wrote play-90.png
[screenshot] frame 120: wrote play-120.png
```

![Pong's title screen, cartridge frame 10](images/ch11-pong-title.png)

The `[screenshot]` lines go to stderr. With `-x`, the exit status is 0 when the run reached its frame limit with every screenshot taken. If `--max-frames` is too small, the run goes on until the last screenshot is taken, so a test cannot miss one by miscounting.

**Always give `--max-frames`.** Without it, a game that never halts runs forever: the screenshots are written, and then nothing ends the run.

## Which frame is frame 60

`--screenshot-at`, like `--input`, counts **cartridge frames**: frame 0 is the first frame the cartridge runs ([chapter 1](01-introduction.md#the-bios-and-the-two-frame-counts)). `run N` in a session counts console frames from power-on. With StubBios they differ by two, so the session `run 62` then `screenshot` gives the same picture as `--screenshot-at=60`:

```text
$ v32sim -r -q -x --fast --max-frames=100 --screenshot-at=60 --screenshot-file=stub-%d.png bin/tally.v32 < /dev/null
[screenshot] frame 60: wrote stub-60.png
$ printf 'run 62\nscreenshot run62.png\n' | v32sim -q --fast bin/tally.v32
[screenshot] wrote run62.png
$ cmp run62.png stub-60.png && echo same
same
```

With StandardBios, the cartridge starts after a logo of about 250 frames. The same `--screenshot-at=60` still gives the same picture, which is the point of counting cartridge frames. But `--max-frames` counts console frames, so it must leave room for the logo:

```text
$ v32sim -B /usr/local/Vircon32/Emulator/Bios/StandardBios.v32 -r -q -x --fast --max-frames=200 \
      --screenshot-at=60 --screenshot-file=std-%d.png bin/tally.v32 < /dev/null
[WARNING] --screenshot-at: no screenshot taken: the cartridge never started (the BIOS did not hand over to it before the run ended)
$ v32sim -B /usr/local/Vircon32/Emulator/Bios/StandardBios.v32 -r -q -x --fast --max-frames=300 \
      --screenshot-at=60 --screenshot-file=std-%d.png bin/tally.v32 < /dev/null
[screenshot] frame 60: wrote std-60.png
$ cmp std-60.png stub-60.png && echo same
same
```

## A grid: screengrid

When a sprite is "a few pixels off", the question is: off from where? `screengrid on` mixes a light grid into the screenshots, with the pixel coordinates along the edges. The default is a line every 40 pixels, 16 columns by 9 rows. `screengrid 20` or `screengrid 32 30` change the spacing, and `screengrid color yellow` or `screengrid alpha 30` change the look. `screengrid` alone shows the settings:

```text
screengrid: off, every 40 x 40 pixels (16 columns, 9 rows), #00FF00 at 55%, labels on
noextra: off
```

The grid is painted onto the PNG only. The program's screen, which the program could read back, never contains it. On the command line, `--screengrid` turns it on for every screenshot, and `--screengrid=20x20,color=yellow,alpha=30,nolabels` sets it up.

## Outlines: highlight

`highlight TEXTURE:REGION [COLOUR]` outlines every draw of one texture region in the screenshots: one pixel just outside each quad, zoomed and rotated draws included. `bios:N` is a region of the BIOS texture. It answers "where did this sprite go?" and "how many of them are there?", even for a sprite that is drawn transparent, too small or off the screen.

Pong draws its paddles, its ball and the net with one region: region 256 of the BIOS texture, a single white pixel, zoomed to the size of each rectangle (that is what the v32as series' `lib/draw.asm` does). Outline it in yellow, on a grid:

```text
$ v32sim -q --fast --input='START@30,UP@40-80' bin/pong.v32 <<'EOF'
run 100
screengrid on
highlight bios:256 yellow
run 1
screenshot grid.png
screenshot --plain plain.png
highlight
EOF
[screenshot] wrote grid.png
[screenshot] wrote plain.png
highlight: on, 1 region, 18 outlines on the screen
  texture -1 region 256  #FFFF00
```

![Pong at console frame 101, with a 40-pixel grid and every draw of BIOS region 256 outlined in yellow](images/ch11-pong-grid.png)

Eighteen outlines: 15 dashes of the net, two paddles, the ball. The left paddle is at the top, after 40 frames of Up. The ball is near x = 270, y = 175, on its way to the left. The outlines hold only the quads drawn after the `highlight` command, which is why the script runs one more frame before the screenshot. The score digits are BIOS font characters, a different region, so they are not outlined.

`screenshot --plain` leaves out the grid and the outlines for one picture. `noextra on` does that for every screenshot until `noextra off`, and keeps the settings. On the command line: `--highlight=bios:256:yellow,0:3` (comma separated) and `--noextra`. `highlight off` hides the outlines and `highlight clear` forgets them.

## The text screen: console

[Chapter 4](04-looking-at-the-machine.md#the-text-on-the-screen) introduced `console`: the text the program drew with the BIOS font, read back as text. It is not character recognition. v32sim notes each draw of a font region (region number = character code) and where it was drawn. Chapters 9 and 10 used it in scripts: `until "TEXT"` waits for text, `expect console "TEXT"` checks it, and `--console` prints the text screen at the end of a headless run.

```text
$ v32sim -r -q -x --fast --max-frames=120 --kbd-input=sessions/keys.txt --console bin/typer.v32 < /dev/null

  TYPE A LINE AND PRESS ENTER

  > _

  LAST: from a file

  LINES 1
  KEYS  12
```

`console FILE` writes the text to a file, for `diff` against an expected screen.

## Text that the console cannot see

The BIOS font's characters are 10 × 20 pixels, and the screen holds 64 × 18 of them. The console is that **grid**: a character is seen only if it was drawn at a position on the grid, with x a multiple of 10 and y a multiple of 20, unscaled. `typer` and `tally` print at such positions. Pong centres its text, and the console sees almost nothing of its title screen:

```text
$ v32sim -r -q -x --fast --max-frames=20 --console bin/pong.v32 < /dev/null









                          > 1 PLAYER <
```

Compare with the screenshot above. The v32as text library centres a string at x = 320 − 5 × length:

| Text | Length | x | y | On the grid? |
|---|---|---|---|---|
| `P O N G` | 7 | 285 | 100 | no (x) |
| `> 1 PLAYER <` | 12 | 260 | 180 | yes |
| `  2 PLAYERS  ` | 13 | 255 | 210 | no (x and y) |
| `UP/DOWN: MODE     START: PLAY` | 29 | 175 | 280 | no (x) |

Only "1 PLAYER", with an even length and a y that is a multiple of 20, lands on the grid. During a game, Pong's scores are off the grid too, and `--console` prints nothing at all.

So the console is a tool for programs that write text on the grid: text-mode programs, debug overlays, StubBios's error screen. For other programs, a test looks elsewhere:

- at **RAM**: Pong's state, scores and positions are in its first words (chapters 10 and 12), and `expect` checks them;
- at **pixels**: a screenshot compared with one known to be right (chapter 12);
- at **what was drawn**: `stats` counts the GPU's draws per region, and `expect stats` checks the counts.

## Colours

The console keeps the multiply colour of each character it sees. `console --attrs` adds a grid after the text, with one hex digit per cell: the cell's colour among the 16 ANSI colours (0 black, 1 red, ..., 7 light grey, 8 to F the bright ones, F white), or `.` for a blank. `typer` prints BUSY in red after each line:

![typer after a line, with BUSY in red](images/ch11-typer-busy.png)

```text
$ printf 'run 10\nkbd type "hi\\n"\nrun 12\nconsole --attrs\n' | v32sim -q --fast --v32kbd bin/typer.v32

  TYPE A LINE AND PRESS ENTER

  >

  LAST: hi

  LINES 1
  KEYS  3

  BUSY
-- fg --

..FFFF.F.FFFF.FFF.FFFFF.FFFFF

..F

..FFFFF.FF

..FFFFF.F
..FFFF..F

..9999
```

`9` is bright red: `COLOR_RED` is pure red, and the nearest of the 16 colours is the bright one. A test can now check that a word is red, with `grep` on the grid. `console --attrs=all` adds a `-- bg --` grid for programs that draw a background behind each character (v32c++'s 80 × 24 terminal does).

To *see* the colours, `console color 16` (or `256`, `true`) prints the text with ANSI escape codes, for a terminal; `none` is the default of the command. `--console-color=MODE` does the same for `--console` and `--tty`, and `--tty` picks what the terminal supports. The BIOS font's character 20 is a cursor block; `console cursor COLOUR` or `--cursor-color=COLOUR` recolours it, to tell it apart from text in a terminal.

## Summary

| To... | Use |
|---|---|
| save the screen now | `screenshot [FILE]`, `screenshot --plain FILE` |
| save it at cartridge frames | `--screenshot-at=60,100-120/10 --screenshot-file=shot-%d.png`, with `--max-frames` |
| lay a grid over screenshots | `screengrid on`, `screengrid 20`, `--screengrid[=SPEC]` |
| outline a sprite's draws | `highlight TEX:REGION [COLOUR]`, `highlight bios:N`, `--highlight=T:R[:C]` |
| leave the grid and outlines out | `noextra on`, `--noextra` |
| read the text on the BIOS font grid | `console`, `console FILE`, `--console`, `until`, `expect console` |
| check colours of text | `console --attrs[=fg\|bg\|all]` |
| print the text in colour | `console color 16\|256\|true`, `--console-color=MODE` |

Chapter 12 puts chapters 9 to 11 together into tests for three games.

---

← [10. Input from a script](10-input-from-a-script.md) · [Index](README.md) · [12. Testing a game](12-testing-a-game.md) →
