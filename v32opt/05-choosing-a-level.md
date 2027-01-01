**English** | [Español](05-choosing-a-level.es.md) | [Français](05-choosing-a-level.fr.md)

# 5. Choosing a level

> **Track:** game maker. You need the tools of [chapter 4](04-the-optimized-twin.md) and v32sim (the [v32sim series](../v32sim/README.md), chapters 1 to 3, is enough). No assembly reading is required; the boxes marked *for assembly readers* can be skipped.

The generated scripts optimize at `-O3` unless you say otherwise, and [chapter 4](04-the-optimized-twin.md) showed that `-O3` is not always the smallest twin. This chapter measures what each level does to four games, in size and in time, and ends with a table that tells you which level to try first. It also gives you a script that makes the same measurements for your own game, so you can stop guessing.

## Contents

- [The levels in one table](#the-levels-in-one-table)
- [Two things to measure](#two-things-to-measure)
- [A script that measures every level](#a-script-that-measures-every-level)
- [Four games, five builds each](#four-games-five-builds-each)
- [What the numbers say](#what-the-numbers-say)
- [The average frame and the worst frame](#the-average-frame-and-the-worst-frame)
- [Does size matter?](#does-size-matter)
- [Which level?](#which-level)
- [Summary](#summary)

## The levels in one table

Each level does everything the one before it does, and more ([chapter 1](01-introduction.md) has the one-sentence version of each; Part III shows the passes at work):

| Level | What it adds | In one phrase |
|---|---|---|
| `-O0` | nothing | v32opt's own default: nothing is optimized |
| `-O1` | 17 peephole passes: small, local rewrites of a few neighbouring instructions | safe and quick |
| `-O2` | whole-function analysis: common values computed once, dead code removed, constants folded, frame pointers omitted, variables kept in registers | the usual choice for compiler output |
| `-O3` | inlining small functions, and loop transformations (inverting, unrolling, strength reduction, moving repeated work out) | the fastest, and can be bigger |
| `-Os` | `-O3` without the loop passes and `peephole-repeat-imm` | as small as possible, nearly as fast |

`-L lua` adds the passes that know v32lua's runtime; it is not a level, and v32lua's scripts always add it.

## Two things to measure

**Size** is the program, the `.vbin` file the console loads. It is easy to measure (`ls -l obj/*.vbin`) and it is what [chapter 4](04-the-optimized-twin.md) compared.

**Time** on Vircon32 is cycles. The CPU runs one instruction per cycle and has 250,000 cycles for each frame, sixty frames a second. A game that needs more than that in a frame misses it, and the player sees a stutter. v32sim counts the cycles of every frame exactly, so the time a build takes is not an estimate:

```sh
$ v32sim -q -r --fast --seed=1 --fixed-clock --max-frames=2026 \
    --frame-stats=fs.csv --input='Start@20-21' bin/pong.v32 </dev/null
```

`--frame-stats` writes one CSV row per frame, with the cycles in the second column. `--input` presses the buttons, by frame, so that the game actually plays (here START on the cartridge's 20th frame, which begins a one-player match with nobody touching the paddle); `--seed` and `--fixed-clock` make the run the same every time. Without input you would be measuring the title screen.

Two numbers come out of the CSV: the **mean** cycles per frame, which says how much work the game does in general, and the **max**, the busiest frame, which says how close it ever gets to the 250,000 limit.

## A script that measures every level

[`examples/ch05-levels/levels.sh`](examples/ch05-levels/levels.sh) does all of that for one game: it builds the plain cartridge and the twin at each level (`V32OPT_FLAGS=LEVEL ./Make.sh`), runs every build in v32sim with the same input, and prints a line per build. Run it in the game's folder, after the compiler has written `Make.sh`:

```text
$ cd pong-cc                                           # a copy of ../v32cc/examples/pong
$ v32cc pong.c -o obj/pong.asm --rom-xml obj/pong.xml
$ sh ../levels.sh pong 'Up@50-50,Start@60-60' 10655
plain      18972 bytes   mean   2538   max   5361   sig 3364446670
-O1        18320 bytes   mean   2499   max   5322   sig 3364446670
-O2        17988 bytes   mean   2398   max   5214   sig 3364446670
-O3        17412 bytes   mean   1738   max   3827   sig 3364446670
-Os        17248 bytes   mean   1766   max   3975   sig 3364446670
```

The three arguments are the cartridge's name, the input (here: UP on frame 50 turns the title's menu to DEMO, START on frame 60 begins a match between two computer players), and the last frame to measure, counted from power-on (this demo match ends around frame 10,655). The first 260 frames, the BIOS logo, are left out of the averages. If your v32sim needs to be told where the BIOS is, set `V32BIOS=/path/to/StandardBios.v32` first.

The last column, `sig`, is a checksum of what each run did, frame by frame: how many things it drew, how many pixels, how many sounds it started. All five are the same, so all five builds played the same match. [Chapter 6](06-is-it-still-my-game.md) is about that column; for now it is enough to know that a different signature at some level is a reason to look closer before you use that level.

## Four games, five builds each

The three Pongs of the language series, and the scroller of the v32cc series, a bigger game with scrolling layers, enemies and shots. Each was measured with `levels.sh` and input that plays a whole match or level:

| Game | Input | Frames |
|---|---|---|
| Pong in assembly ([v32as](../v32as/examples/pong/)) | `Start@20-21`: one player, who never moves; the computer wins 7–0 | 261–2025 |
| Pong in Lua ([v32lua](../v32lua/examples/pong/)) | the same | 261–2025 |
| Pong in C ([v32cc](../v32cc/examples/pong/)) | `Up@50-50,Start@60-60`: the demo, computer against computer | 261–10655 |
| Scroller in C ([v32cc](../v32cc/examples/scroller/)) | `START@100-102,A@110-1500,RIGHT@150-400,UP@420-470,DOWN@500-540`: fire all the time, move about | 261–1500 |

**Size** (`.vbin` bytes):

| Game | plain | `-O1` | `-O2` | `-O3` | `-Os` |
|---|---|---|---|---|---|
| Pong, assembly | 4464 | 4460 | 4460 | 4468 | 4460 |
| Pong, Lua | 71380 | 66400 | 66168 | **67376** | 66364 |
| Pong, C | 18972 | 18320 | 17988 | 17412 | **17248** |
| Scroller, C | 28680 | 27976 | 27652 | 27320 | **26848** |

**Time** (cycles per frame, mean / max):

| Game | plain | `-O1` | `-O2` | `-O3` | `-Os` |
|---|---|---|---|---|---|
| Pong, assembly | 834 / 1438 | 834 / 1438 | 834 / 1438 | 833 / 1316 | 834 / 1438 |
| Pong, Lua | 4406 / 5463 | 4141 / 5135 | 4064 / 5053 | 4049 / 5003 | 4064 / 5046 |
| Pong, C | 2538 / 5361 | 2499 / 5322 | 2398 / 5214 | **1738 / 3827** | 1766 / 3975 |
| Scroller, C | 12509 / 20739 | 11933 / 19839 | 11852 / 19741 | **10281 / 17604** | 10690 / 18200 |

Every build of every game had the same signature as its plain cartridge. (The assembly and the Lua Pong also have the same signature as each other: they are ports of one design and draw the same frames.)

All of this was run with v32opt `20270101-release`, v32as `20270101-release`, v32cc `20270101-release`, v32lua `20270101-release` and v32sim `20270101-release`.

## What the numbers say

**For C, `-O3` is the level that counts.** `-O1` and `-O2` take 1% to 6% off the cycles. `-O3` takes off 31% for Pong and 18% for the scroller. The difference is one pass more than any other, `inline`, which pastes small functions into the places that call them. A C game calls a lot of small functions (draw this, read that pad, clamp this value), and on Vircon32 each call costs a `call`, a `ret`, and the work of setting up and taking down a frame. You can see the passes at work with `-t`, which prints how many changes each pass made; for the C Pong:

```text
$ v32opt -O2 -t obj/pong.asm -o /tmp/p.asm | tail -1
total:209
$ v32opt -O3 -t obj/pong.asm -o /tmp/p.asm | grep -E 'inline|loop|total'
inline:82
loop-invert:12
total:333
```

**`-Os` is nearly as fast, and the smallest.** It keeps the inlining and drops the loop passes, and for these games the loops were not where the time went: `-Os` needs about 2% (Pong) to 4% (scroller) more cycles than `-O3` and is the smallest build of all.

**For Lua, `-O2` already gets nearly everything.** The three upper levels are within 0.4% of each other in cycles, and `-O3` is the *largest* twin, 1.2 KB more than `-O2`. Most of a v32lua program is its runtime (tables, strings, the memory allocator), and most of `-O3`'s extra changes are to the runtime's loops (`loop-invert:71` in its `-t`, which counts rewritten instructions), loops that Pong hardly runs. A Lua game that does run them heavily, sorting a big table every frame say, may see more from `-O3`; measure it.

**For hand-written assembly, the level hardly matters.** The assembly Pong was written with the costs in mind, and there is little for v32opt to find. `-O3`'s one change that shows is in the busiest frame (1438 → 1316 cycles), from the loop it rewrote ([chapter 4](04-the-optimized-twin.md#pong-three-ways)). That is the usual result for careful hand-written assembly, and [chapter 17](17-writing-assembly-for-the-optimizer.md) is about writing assembly that v32opt *can* help with.

> [!NOTE]
> **For assembly readers.** `inline` replaces a `call` to a function short enough (and not recursive) with the function's body. What makes it pay so well here is what follows: once the body sits in the caller, the frame set-up of the callee disappears, `omit-frame-pointers` and the peephole passes clean up the argument moves, and `dce` removes callees that are no longer called by anyone. That is why the `-O3` and `-Os` totals jump by more than the inline count. [Chapter 13](13-inlining-and-loops.md#inlining-inline) takes a call apart before and after.

## The average frame and the worst frame

The mean says how much work the game does; the max says whether it fits. A game whose mean is 120,000 cycles but whose busiest frame is 260,000 drops a frame now and then, every time that busy moment comes round: an explosion, a screen full of enemies, a level loading.

The optimizer usually takes off a similar share of both, as in the C rows above (Pong: −31% mean, −29% max). But look at both, and when a game is close to the limit, look at the max first: it is the frame the player will notice. `--frame-stats` prints a `frames at 100%` count in its summary, the frames that ran out of cycles ([v32sim chapter 13](../v32sim/13-performance.md)); if a twin brings that count to zero, that level fixed a stutter.

None of the four games here is anywhere near the limit: the scroller's busiest frame uses 8% of the budget, and Pong's 2%. For them the honest answer is that any level will do, which is worth knowing too. The level starts to matter when your own game's `max` column approaches 250,000.

## Does size matter?

Less than you might think, on this console. Vircon32 has no cache and no slow memory: an instruction costs one cycle wherever it is, so a bigger program is not slower for being bigger, and the program ROM has room for far more than any of these games. A larger `-O3` twin that runs fewer cycles is simply the faster one.

Size is worth watching in two cases. The first is when you are measuring and the levels tie on cycles, as Lua's do: then the smaller build is the better one, because it gains nothing for its extra bytes. The second is when the size changes a lot, which [chapter 9](09-reading-the-output.md) shows how to investigate: an unexpectedly large `-O3` usually means unrolled loops, and an unexpectedly small build at any level can mean that v32opt removed code it believed was never reached, which is worth a test in v32sim ([chapter 7](07-when-something-breaks.md)).

## Which level?

| Your game is | Try first | Then |
|---|---|---|
| C, compiled by v32cc or the stock `compile` | `-O3` (the default) | `-Os` if you want it smaller and the cycles barely change |
| Lua, compiled by v32lua | `-O2` (`V32OPT_FLAGS=-O2`) | `-O3` only if `levels.sh` shows it saves cycles in *your* game |
| hand-written assembly | `-O1` or none | measure: gains are small, and the risk with hand-written tricks is higher ([chapter 7](07-when-something-breaks.md)) |
| any, and something looks wrong in the twin | `-O1` | then the levels above it, one at a time ([chapter 7](07-when-something-breaks.md)) |
| any, and you only want the smallest cartridge | `-Os` | |

And the rule that goes with every line of the table: **measure your own game.** These four games are small and were not written to stress the optimizer. `levels.sh` with an input script that plays your game for a minute takes less time to run than to read this chapter, and it tells you about the program you will ship.

> [!TIP]
> For `levels.sh` to mean something, the input has to reach the part of the game that works hardest: start the game, get to the busy level, fire. v32sim's `--screenshot-at` ([the v32sim series](../v32sim/README.md)) lets you check that the script got where you meant it to.

## Summary

- A level is a set of passes: `-O1` peephole, `-O2` adds whole-function analysis, `-O3` adds inlining and loop passes, `-Os` is `-O3` without the loop passes.
- Measure size with the `.vbin` and time with v32sim's `--frame-stats` and scripted `--input`: the mean cycles per frame, and the busiest frame.
- `levels.sh` builds and measures every level in one command; the `sig` column shows whether every build did the same thing.
- In these games: for C, `-O3` saved 18–31% of the cycles and `-Os` almost as much at the smallest size; for Lua, `-O2` got nearly everything and `-O3` only added size; for hand-written assembly, nothing much changed.
- On Vircon32 a bigger program is not a slower one; choose by cycles, and by size only when the cycles tie.

| You want | Do |
|---|---|
| build and measure every level | `sh levels.sh NAME 'INPUT' LASTFRAME` in the game's folder |
| one level, one run | `V32OPT_FLAGS=-O2 ./Make.sh`, then `v32sim -q -r --fast --frame-stats=fs.csv --input='...' bin/NAMEOpt.v32` |
| how many changes each pass made | `v32opt -O3 -t obj/NAME.asm -o /tmp/x.asm` |
| frames that ran out of cycles | `frames at 100%` in the `--frame-stats` summary |

Previous: [The optimized twin](04-the-optimized-twin.md) · Up: [Index](README.md) · Next: [Is it still my game?](06-is-it-still-my-game.md)
