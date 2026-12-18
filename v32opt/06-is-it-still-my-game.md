**English** | [Español](06-is-it-still-my-game.es.md) | [Français](06-is-it-still-my-game.fr.md)

# 6. Is it still my game?

> **Track:** game maker. You need the tools of [chapter 4](04-the-optimized-twin.md) and v32sim. No assembly reading is required.

v32opt's one rule is that the optimized program does what the original did ([chapter 1](01-introduction.md)). This chapter is about checking that for your own game, without reading a line of assembly: play both cartridges, then let v32sim run them side by side with the same buttons and the same clock, and compare what they did, frame by frame. It also shows the one kind of difference that is *expected*: a twin that is fast enough to keep up where the plain cartridge drops frames.

## Contents

- [Play both](#play-both)
- [The same run, twice](#the-same-run-twice)
- [Comparing what was drawn and played](#comparing-what-was-drawn-and-played)
- [Comparing screenshots](#comparing-screenshots)
- [The expected difference: dropped frames](#the-expected-difference-dropped-frames)
- [Input on a game that drops frames](#input-on-a-game-that-drops-frames)
- [A real difference](#a-real-difference)
- [Summary](#summary)

## Play both

The simplest test is the one the build already prepared for: `bin/NAME.v32` and `bin/NAMEOpt.v32` side by side. Load each in the Vircon32 emulator and play the same stretch of the game, the title bar telling you which is which (`... [optimized]`). Look for anything that is not the same: a sprite in the wrong place, a sound that does not play, a score that counts differently, a level that does not end.

Do this; it is how you will notice the things no counter measures, like a game that *feels* different. It has two weaknesses, though: you cannot press the buttons twice at exactly the same moments, and a difference that shows up once in ten minutes is easy to miss. The rest of the chapter removes both. (The emulator itself was not run for this chapter; everything below is v32sim.)

## The same run, twice

v32sim runs a cartridge without a window and can make every run identical:

| Option | Makes the same every time |
|---|---|
| `--input='Start@20-21,Left@100-160'` | the buttons: held on these cartridge frames (frame 0 is the cartridge's first, after the BIOS) |
| `--seed=1` | the console's random number generator |
| `--fixed-clock` | the date and time the cartridge reads |
| `--fast` | nothing, but the run no longer waits for real time |

Run both cartridges with the same options and they get exactly the same inputs at exactly the same frames. If the optimized program does what the plain one does, everything they show and play is the same. [Chapter 5](05-choosing-a-level.md) already used this: the `sig` column of `levels.sh` was a checksum of what each run drew and played, and it was the same for every level of every game.

## Comparing what was drawn and played

A checksum says *whether*; to find *where*, compare the runs frame by frame. [`examples/ch06-compare/compare.sh`](examples/ch06-compare/compare.sh) does that. It runs both cartridges with v32sim's `--frame-stats` (one CSV row per frame), and compares three counts in every frame: things drawn, pixels drawn, sounds started. For the C Pong's demo match ([chapter 5](05-choosing-a-level.md#four-games-five-builds-each)):

```text
$ sh compare.sh bin/pong.v32 bin/pongOpt.v32 10700 'Up@50-50,Start@60-60'
a: bin/pong.v32: 10700 frames, 0 out of cycles
b: bin/pongOpt.v32: 10700 frames, 0 out of cycles
frame by frame: the same in all 10700 frames
```

Three minutes of a computer-against-computer match, with 74 paddle hits, 66 wall bounces and 11 points ([v32cc chapter 10](../v32cc/10-tutorial-pong.md#does-it-really-play-a-scripted-match) counted them), and not one frame differs in what it drew or played. Any change in the ball's path would change when the sounds start, and when the score is drawn, so this is a stronger check than it looks.

The counts cannot see *where* something was drawn, though: a sprite three pixels to the left is the same number of pixels. For that, compare pictures.

> [!TIP]
> Set `V32BIOS=/path/to/StandardBios.v32` before running `compare.sh` (or `levels.sh`) if your v32sim needs to be told where the BIOS is. Both scripts pass it on as `-B`.

## Comparing screenshots

`--screenshot-at` saves the screen at the frames you name (counted from the cartridge's first, like `--input`). Two runs, the same frames, and `cmp` says whether the files are the same:

```sh
$ v32sim -q -r --fast --seed=1 --fixed-clock --max-frames=1000 --input='Start@20-21' \
    --screenshot-at=100,300,500 --screenshot-file=plain-%d.png bin/pong.v32 </dev/null
$ v32sim -q -r --fast --seed=1 --fixed-clock --max-frames=1000 --input='Start@20-21' \
    --screenshot-at=100,300,500 --screenshot-file=opt-%d.png bin/pongOpt.v32 </dev/null
$ for f in 100 300 500; do cmp -s plain-$f.png opt-$f.png && echo "$f same" || echo "$f DIFFERENT"; done
100 same
300 same
500 same
```

(That was the assembly Pong, a one-player match with the player standing still.)

v32sim writes the same PNG for the same screen, so identical files mean identical pictures. Choose frames that show something: the ball in play, a busy moment, the score, the end of the level. When a frame differs, look at the two pictures; most image viewers can show two files side by side, and the difference is usually obvious once you know which frame to look at.

## The expected difference: dropped frames

Here is a program whose two cartridges do *not* match frame by frame, and are both right. [`examples/ch06-compare/busy.c`](examples/ch06-compare/busy.c) moves the letter O across the screen, 4 pixels each time round its loop, and every 30th time round it also does a big calculation:

```c
while( 1 )
{
    if( pass % 30 == 29 )
        big_calculation();

    clear_screen( color_black );
    print_at( x, 170, "O" );
    x = (x + 4) % 640;
    pass++;
    end_frame();
}
```

Build it with the usual recipe, in the example's folder:

```sh
$ v32cc busy.c -o obj/busy.asm --rom-xml obj/busy.xml && ./Make.sh
$ sh compare.sh bin/busy.v32 bin/busyOpt.v32 600
a: bin/busy.v32: 600 frames, 11 out of cycles
b: bin/busyOpt.v32: 600 frames, 0 out of cycles
frame by frame: first difference at frame 280
pass by pass:   the same (up to the shorter of the two): the same frames, shown at different times
```

The plain cartridge **ran out of cycles** 11 times in 600 frames; the twin never did. The frame statistics show why (`v32sim ... --frame-stats=busy.csv bin/busy.v32`, then the rows around frame 280):

```text
frame,cycles,cpu_pct,gpu_pixels,gpu_pct,end
279,117,0.05,115400,5.57,w
280,250000,100.00,0,0.00,b
281,38129,15.25,115400,5.57,w
```

In the plain build the pass with the big calculation needs 288,129 cycles, more than the 250,000 of one frame. Frame 280 ends while the program is still calculating (`end` is `b`, the budget ran out, and nothing was drawn), and the screen is drawn in frame 281 instead. In the twin the same pass needs 204,082 cycles, mostly because `inline` pasted the little `mix` function into the loop that calls it 12,000 times, and the whole pass fits in frame 280. From then on the plain cartridge is one frame behind, and one more after every big calculation.

`compare.sh`'s second line is what tells you that this is not a bug. Besides comparing frame 1 with frame 1, it lines up the *passes*: every frame the program finished, with the work of a frame that ran out added to the frame that finished it. Pass for pass, both cartridges drew and played the same things. They only drew them at different times.

The screenshots show the same thing:

```text
$ v32sim -q -r --fast --fixed-clock --max-frames=500 --screenshot-at=150,155 \
    --screenshot-file=plain-%d.png bin/busy.v32 </dev/null
[screenshot] frame 150: wrote plain-150.png
[screenshot] frame 155: wrote plain-155.png
$ v32sim -q -r --fast --fixed-clock --max-frames=500 --screenshot-at=150 \
    --screenshot-file=opt-%d.png bin/busyOpt.v32 </dev/null
[screenshot] frame 150: wrote opt-150.png
$ cmp plain-150.png opt-150.png
plain-150.png opt-150.png differ: char 334169, line 4
$ cmp plain-155.png opt-150.png && echo identical
identical
```

At frame 150 the O of the plain cartridge is at x = 585, the twin's at x = 601: four passes behind. Five frames later the plain cartridge reaches the twin's picture exactly.

This is the twin doing its job. A game that runs out of cycles stutters, and the optimized build, needing fewer cycles, stutters less or not at all. Two things say it is this and not a bug:

- the plain run has frames that ran out of cycles (`out of cycles` above, `frames at 100%` in v32sim's summary, `b` in the CSV) where the twin's does not, and the first difference is at one of those frames;
- pass by pass, or screenshot against a slightly later screenshot, the two agree.

A game that never runs out of cycles in either build, like every Pong of [chapter 5](05-choosing-a-level.md), has no such excuse: its two runs must agree frame by frame.

## Input on a game that drops frames

Scripted input is given by frame, and that has a consequence for a game like `busy.c`. If the plain cartridge is four frames behind when `--input` presses a button, the button arrives at a different moment of the *game* in the two runs: the twin sees it during one pass, the plain cartridge during another. From there the two games can go genuinely different ways (a jump that started earlier, a shot that hit or missed), and neither is wrong.

So when the plain cartridge drops frames, compare the two runs only up to the first dropped frame, or compare with no input, or measure the comparison against the plain cartridge's *own* behaviour on a second run. (This consequence follows from how `--input` works; it was not tested with a game here, because none of the series' games drops frames.) The same is true when you play both in the emulator: a game that stutters in one build plays a little differently in your hands too.

## A real difference

What a bug in the optimized build looks like is different in kind: not the same frames late, but frames that are not the same at all. A sprite in another place in the pass-by-pass comparison, a sound that one build plays and the other never does, a screen the plain build never shows. In `compare.sh`'s words, `pass by pass: first difference at finished frame N` (with the frame numbers of both runs), and screenshots of those frames that do not match at any nearby frame.

When you see that:

1. Keep the plain cartridge: ship it, or build with `NO_OPT=1`, until you know more.
2. Try a lower level (`V32OPT_FLAGS=-O2 ./Make.sh`, then `-O1`) and compare again. The level at which the difference appears narrows the search to its passes.
3. Read [chapter 7](07-when-something-breaks.md), which goes from that level to the single pass, and from the pass to the single change, with `-fno-NAME`, `--trigger-max` and `-d`, and ends with a bug report the v32opt project can act on.

It is also worth one look at your own code first. A difference can be caused by code that reads memory it never wrote, or depends on how long something takes: the optimizer is allowed to change both, and the plain build only worked by luck. [Chapter 7](07-when-something-breaks.md) shows how to tell the two cases apart.

## Summary

- Play both cartridges; then compare them in v32sim, where the input (`--input`), the random numbers (`--seed`) and the clock (`--fixed-clock`) are the same for both runs.
- `compare.sh A.v32 B.v32 FRAMES 'INPUT'` compares what each frame drew and played, and finds the first frame that differs. The counts cannot see positions: compare screenshots (`--screenshot-at`, then `cmp`) of the frames that matter.
- A game that never runs out of cycles must match frame by frame. The Pong demo match did, for 10,700 frames.
- The expected difference: the plain build runs out of cycles (`b` frames) where the twin does not, and falls behind. Pass by pass, and screenshot against a later screenshot, the two still agree.
- With dropped frames, scripted input reaches the two games at different moments, so compare up to the first dropped frame.
- A real difference is frames that do not match at any time. Keep the plain build, try lower levels, and go to chapter 7.

| You want | Do |
|---|---|
| the same run twice | `v32sim -q -r --fast --seed=1 --fixed-clock --input='...' CART </dev/null` |
| compare two cartridges, frame by frame and pass by pass | `sh compare.sh bin/NAME.v32 bin/NAMEOpt.v32 FRAMES 'INPUT'` |
| compare pictures | `--screenshot-at=100,300 --screenshot-file=a-%d.png`, then `cmp` |
| find frames that ran out of cycles | `end` = `b` in `--frame-stats` CSV; `frames at 100%` in the summary |

Previous: [Choosing a level](05-choosing-a-level.md) · Up: [Index](README.md) · Next: [When something breaks](07-when-something-breaks.md)
