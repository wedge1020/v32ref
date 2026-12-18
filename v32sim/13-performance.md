**English** | [Español](13-performance.es.md) | [Français](13-performance.fr.md)

# 13. Performance

A Vircon32 frame has two budgets. The CPU gets **250,000 cycles** a frame; a program that has not reached `wait` by then is cut off, and the frame ends without it ([How a frame runs](../asmref.md#how-a-frame-runs)). The GPU gets **2,073,600 pixels** a frame, nine screens' worth; a draw that does not fit in what is left is dropped ([GPU pixel budget](../asmref.md#gpu-pixel-budget)). A game that stays inside both runs at 60 frames a second on every emulator. One that does not stutters or loses sprites, and often only in the busiest moment of the busiest level.

The official emulator cannot tell you how close a game is to either limit. v32sim counts both, frame by frame, and can say which code the CPU's cycles went to. This chapter measures the v32as series' **Starfall** (the scroller) and the v32cc series' scroller, and compares a plain build with its v32opt twin.

The commands are run from the game's folder, `v32as/examples/scroller` (built as in chapter 12, `bin/scroller.v32` and the optimized `bin/scrollerOpt.v32`), and they all play the same input: START at frame 30, then A, the gun, held from frame 60 to 1190. The session and the comparison script are in [`examples/perf/`](examples/perf/).

## Contents

- [Frame statistics](#frame-statistics)
- [Reading the summary](#reading-the-summary)
- [What the GPU spends its pixels on](#what-the-gpu-spends-its-pixels-on)
- [The CSV file](#the-csv-file)
- [The counters in a session](#the-counters-in-a-session)
- [Where the cycles go: the profiler](#where-the-cycles-go-the-profiler)
- [Counting other events](#counting-other-events)
- [Saving a profile](#saving-a-profile)
- [Comparing two builds](#comparing-two-builds)
- [Summary](#summary)

## Frame statistics

`--frame-stats=FILE` counts what every frame did, writes one CSV row per frame to FILE, and prints a summary on stderr when the run ends:

```sh
$ v32sim -r -q --fast --max-frames=1200 --input='START@30,A@60-1190' \
    --frame-stats=sf.csv bin/scroller.v32 </dev/null
```

`-r -q --fast --max-frames` is the unattended run of chapter 9: no prompt, no waiting for real time (chapter 14), stop after 1200 frames.

> [!NOTE]
> `--frame-stats FILE` with a space works too, but leave out the file name and the option takes the *next argument* as its file. Before v32sim `20261204-dev`, `--frame-stats bin/scroller.v32` wrote the CSV over the cartridge and ran the BIOS alone. Now v32sim refuses to write any output over a Vircon32 file, and stops before running:
>
> ```text
> $ v32sim -r -q --fast --max-frames=10 --frame-stats bin/scroller.v32
> [ERROR] --frame-stats 'bin/scroller.v32': that is a Vircon32 file (cartridge, BIOS, memory card, ROM, texture or sound), not an output file. Did you leave out the output file name? (--frame-stats=FILE)
> $ echo $?
> 1
> ```
>
> Writing `--frame-stats=FILE`, with the `=`, makes the mistake impossible to make, which is why the chapters write output options that way.

## Reading the summary

```text
[frame-stats] 1200 frames (first 0 skipped), csv sf.csv
[frame-stats] cpu: mean 3.01%  p95 4.05%  max 4.52%  frames at 100%: 0
[frame-stats] gpu: mean 34.30%  p95 36.16%  max 36.27%  frames at 100%: 0
[frame-stats] counter per frame         mean     p50     p95     p99     max        total
[frame-stats] gpu.draws                81.07      81     105     107     108        97281
[frame-stats] gpu.dropped               0.00       0       0       0       0            0
[frame-stats] gpu.clears                0.00       0       0       0       1            1
[frame-stats] gpu.tex_switches          2.97       3       3       3       3         3566
[frame-stats] gpu.region_switches      55.12      57      76      77      78        66149
[frame-stats] gpu.regions              19.85      20      22      23      24        23824
[frame-stats] spu.cmds                  0.15       0       1       1       3          184
[frame-stats] spu.plays                 0.15       0       1       1       3          183
[frame-stats] gpu.scaled_draws          0.21       0       0       8       8          248
[frame-stats] gpu.rotated_draws         0.00       0       0       0       0            0
[frame-stats] gpu.region_defs         455.29     444     588     594    3186       546342
[frame-stats] gpu.color_changes         4.11       4       6       6       7         4927
[frame-stats] gpu.blend_changes         0.00       0       0       0       0            0
[frame-stats] spu.assignments           0.15       0       1       1       3          184
[frame-stats] spu.param_writes          0.30       0       2       2       6          366
[frame-stats] bus.movs_words            0.00       0       0       0       0            0
[frame-stats] bus.sets_words            0.28       0       0       0     340          340
[frame-stats] bus.gamepad_reads         5.08       5       6       6       6         6101
[frame-stats] cpu.instructions       7522.78    7660   10133   10709   11311      9027336
[frame-stats] bus.memcard_accesses      0.00       0       0       0       0            0
[frame-stats] spu.channels_playing      2.14       2       4       5       6         2563
[frame-stats] cpu.cycles             7522.78    7660   10133   10709   11311      9027336
[frame-stats] gpu.pixels           711230.38  713768  749752  751096  752120    853476456
[frame-stats] 47 distinct regions drawn; by pixels charged (of 853361256):
...
```

The first two lines are the answer to "does it fit?". The CPU line is the frame's cycles as a share of 250,000, the GPU line its pixels as a share of 2,073,600. Each gives the **mean**, the **95th percentile** (95% of the frames cost this much or less) and the **maximum**, then how many frames hit 100%. Starfall uses about 3% of its CPU and a third of its GPU, and even its worst frame is far from either limit. On a game near the edge, the maximum and the frames at 100% are the numbers to watch: an average can look healthy while one frame in a hundred overruns.

The table below them is every counter, per frame: mean, median (p50), p95, p99, maximum, and the total over the run. The ones you will use most:

| Counter | What it counts |
|---|---|
| `cpu.cycles` | cycles the CPU ran this frame. Every Vircon32 instruction takes one cycle, so it always equals `cpu.instructions` |
| `gpu.pixels` | pixels charged to the frame's draws and clears (a draw costs its region's area, 15% more zoomed, 25% more rotated), against the 9-screen capacity |
| `gpu.draws` | `GPUCommand_DrawRegion` commands |
| `gpu.dropped` | draws the GPU skipped because the pixel budget was spent. Anything but 0 is a visible bug |
| `gpu.clears` | `GPUCommand_ClearScreen` commands. Starfall clears once, then paints its background over the whole screen each frame instead |
| `gpu.region_defs` | writes to the ports that define a region (`GPU_RegionMinX` and the others). The 3186 of the first frame is Starfall defining all its regions at start-up |
| `gpu.tex_switches`, `gpu.region_switches` | changes of the selected texture and region |
| `gpu.scaled_draws`, `gpu.rotated_draws` | draws with zoom or rotation on (the 8 scaled draws are large text, drawn with the zoomed command) |
| `spu.plays`, `spu.channels_playing` | sounds started this frame, and channels playing at its end |
| `bus.movs_words`, `bus.sets_words` | words copied by `movs` and filled by `sets` (the 340 is the `sets` in `_play_enter` that clears the level's RAM when a game starts) |
| `bus.gamepad_reads`, `bus.memcard_accesses` | reads of the gamepad ports, and accesses to the memory card |

The full list, with the exact definitions, is in the v32sim project's [PROFILING](https://github.com/wedge1020/v32sim/blob/main/docs/PROFILING.md) document.

`--frame-stats-skip=N` leaves the first N frames out of the summary (StandardBios's logo, about 250 frames, is not part of your game; StubBios has none, which is why nothing is skipped here). The CSV file still has every frame.

## What the GPU spends its pixels on

The summary ends with the regions charged the most pixels, eight by default (`--frame-stats-top=N` for more, `0` for none):

```text
[frame-stats] 47 distinct regions drawn; by pixels charged (of 853361256):
[frame-stats]   tex:region        draws         pixels   share  dropped
[frame-stats]       1:1            2383      549043200   64.3%        0
[frame-stats]       1:2            2395      214592000   25.1%        0
[frame-stats]       0:1           19856       31769600    3.7%        0
[frame-stats]       0:2           17320       27712000    3.2%        0
[frame-stats]       0:3           12003       19204800    2.3%        0
[frame-stats]      -1:48           5707        1141400    0.1%        0
[frame-stats]       0:8            1072         840448    0.1%        0
[frame-stats]       0:7            1048         821632    0.1%        0
```

A region is named by its texture and its number (`-1` is the BIOS font). Texture 1 region 1 is Starfall's star field: 549,043,200 pixels in 2383 draws is 230,400 each, a whole 640 × 360 screen. Region 2 is the mountains, a 640 × 140 strip. Each layer scrolls and repeats, so `_draw_layer` draws it twice, side by side, in most frames. Together the two layers are **89%** of everything the GPU does, while the ship, the enemies, the shots and the ground tiles (texture 0) share the rest.

That is where to look if Starfall ever needs GPU room: not at the sprites, but at the two full-width backgrounds. Every pixel of a region counts, transparent or not, so a layer with large transparent parts costs its whole rectangle each time it is drawn.

## The CSV file

```text
$ head -3 sf.csv
frame,cycles,cpu_pct,gpu_pixels,gpu_pct,end,draws,dropped,clears,tex_switches,region_switches,regions,spu_cmds,spu_plays,scaled_draws,rotated_draws,region_defs,color_changes,blend_changes,spu_assigns,spu_params,movs_words,sets_words,gamepad_reads,instructions,memcard_accesses,spu_playing
1,4587,1.83,115200,5.56,w,0,0,1,0,0,0,0,0,0,0,3186,0,0,1,0,0,0,0,4587,0,0
2,1873,0.75,359040,17.31,w,58,0,0,2,50,17,0,0,8,0,636,7,0,0,0,0,0,2,1873,0,0
```

One row per frame: the cycles and their share, the pixels and their share, and `end`, which is `w` for a frame that the program ended with `wait` and `b` for one where the **budget ran out** first. A `b` is the CPU's version of a dropped draw: the program was still working when the frame ended. Then come the counters, under their short CSV names.

Any spreadsheet or plotting tool reads it, and a few lines of shell answer most questions. The three most expensive frames, by cycles:

```sh
$ tail -n +2 sf.csv | sort -t, -k2,2nr | head -3 | cut -d, -f1-7
932,11311,4.52,750072,36.17,w,105
938,11103,4.44,751032,36.22,w,106
945,11064,4.43,747832,36.06,w,104
```

`--stats-format=json` writes JSON Lines instead: one object per frame with the dotted names of the summary (`gpu.draws`, `cpu.cycles`), and a last line with `"type":"summary"`.

## The counters in a session

The same counters are kept in a session, where you can look at them at any moment. `stats` shows the last frame and the run so far; `stats regions N` the costliest regions; `stats reset` starts counting again. [`perf/budget.cmd`](examples/perf/budget.cmd) runs the title and the start of a game, looks, then counts 60 frames of play alone:

```sh
$ v32sim -q --fast -C ../../../v32sim/examples/perf/budget.cmd \
    --input='START@30,A@60-1190' bin/scroller.v32
```

```text
stats: 300 frames; the last frame's counters, then the run's mean, p95 and maximum
  gpu.draws                    69   mean     61.44   p95      67   max      69
  gpu.dropped                   0   mean      0.00   p95       0   max       0
  ...
  cpu.cycles                 7458   mean   5539.53   p95    7358   max    7458
  gpu.pixels               693160   mean 673610.85   p95  690840   max  693160
  total_pixels          201968056   (pixels charged to the draws that were rendered)
39 distinct regions drawn; by pixels charged (of 201968056):
  tex:region        draws         pixels   share  dropped
      1:1             583      134323200   66.5%        0
      1:2             595       53312000   26.4%        0
      0:1            4556        7289600    3.6%        0
```

After the reset, three `expect stats` lines check the 60 frames of play: no draw dropped, the 95th percentile of the cycles under 25,000 (a tenth of the budget), more than 60 draws a frame on average. `expect stats NAME.AGG OP VALUE` takes any counter, by its dotted or its CSV name, and an aggregate: `last` (the default), `mean`, `min`, `max`, `p50`, `p95`, `p99` or `total`. A check that does not hold fails like any `expect` (chapter 9), with the value it found:

```text
[expect] FAILED: stats gpu.draws.mean > 100 (is 68.8833)
```

This is how chapter 12's Starfall test guards the budget, with `expect stats gpu.dropped.max == 0`. `stats save FILE` writes the per-frame counters of the session as CSV (`stats save FILE json` as JSON Lines), the same file `--frame-stats` writes.

## Where the cycles go: the profiler

The counters say how much; the profiler says *where*. `--profile-top=N` counts how many times each instruction address ran, and prints the N busiest when the run ends:

```sh
$ v32sim -r -q --fast --max-frames=1200 --input='START@30,A@60-1190' \
    --profile-top=8 bin/scroller.v32 </dev/null
```

```text
# 9027336 instructions executed; hottest addresses:
0x20000EEC     210516   2.3%  _shots_vs_pool__enemy
0x20000EED     210516   2.3%  _shots_vs_pool__enemy
0x20000F0D     210490   2.3%  _shots_vs_pool__next_enemy
0x20000F0F     210490   2.3%  _shots_vs_pool__next_enemy
0x20000F11     210490   2.3%  _shots_vs_pool__next_enemy
0x20000F12     210490   2.3%  _shots_vs_pool__next_enemy
0x20000F13     210490   2.3%  _shots_vs_pool__next_enemy
0x200008C9     178704   2.0%  _draw_ground__tile
```

Every instruction of a loop runs the same number of times, so a hot loop shows up as a run of addresses with the same count. The label is the closest one before the address, from the debug files; v32as writes a local label such as `.enemy` inside `_shots_vs_pool` as `_shots_vs_pool__enemy`.

A list of addresses is precise but hard to read. `--profile-by=function` adds up the addresses that share a label:

```sh
$ v32sim -r -q --fast --max-frames=1200 --input='START@30,A@60-1190' \
    --profile-by=function --profile-top=10 bin/scroller.v32 </dev/null
```

```text
# 9027336 instructions executed; hottest functions:
     1121784  12.4%     24 addresses  _touches  (from 0x20000E9D)
     1052450  11.7%      5 addresses  _shots_vs_pool__next_enemy  (from 0x20000F0D)
      992800  11.0%     10 addresses  _draw_ground__empty  (from 0x200008D1)
      840888   9.3%     18 addresses  _shots_vs_pool__enemy  (from 0x20000EEC)
      554124   6.1%      6 addresses  _draw_ground__tile  (from 0x200008C9)
      540860   6.0%     20 addresses  _tile_at  (from 0x200008EC)
      262515   2.9%     15 addresses  _sees  (from 0x20000939)
      249952   2.8%     15 addresses  _shots_vs_pool__next_shot  (from 0x20000F15)
      182826   2.0%     13 addresses  _draw_shots__next  (from 0x20000BB0)
      162258   1.8%     11 addresses  _update_shots__next  (from 0x20000B83)
```

Two pieces of code take nearly 60% of the CPU:

- **Collisions** (`collide.asm`): `_shots_vs_pool` tests every live shot against every live enemy of a kind, and `_touches` is the box test it calls for each pair. With the gun held down there are always shots in the air, so the pairs add up: together the `_shots_vs_pool` labels and `_touches` are about 36% of all instructions. Sorting the enemies by x, or testing a shot only against the enemies near it, would cut that most.
- **The ground** (`video.asm`): `_draw_ground` walks 17 columns of the tile map from top to bottom, every frame. `__empty` is the step for an empty tile, which costs no GPU command but still costs instructions; there are more of them (11.0%) than of the tiles drawn (`__tile`, 6.1%). `_tile_at`, the map lookup that the collision code and the enemies use, adds 6%.

Both are fine at 3% of the budget. Profiling a game that does fit is still worth doing: it tells you which code will be the problem when a level gets busier, before it is one.

The functions here are the v32as series' own labels. A cartridge built by v32cc, v32lua or v32c++ has the source's function names (`draw_ground`, `shot_collide` in the v32cc scroller below); one built by the stock tools has whatever labels its debug file gives (chapter 7).

## Counting other events

The profiler counts instructions by default. `--profile-event=KIND` counts something else and charges it to the instruction that caused it:

| KIND | Counts |
|---|---|
| `instr` | instructions executed (the default) |
| `cycles` | CPU cycles (the same numbers as `instr` on this machine) |
| `gpu-draw` | GPU draw commands |
| `gpu-portwrite` | writes to any GPU port |
| `spu-write` | writes to SPU ports |

Which code issues the draws?

```sh
$ v32sim -r -q --fast --max-frames=1200 --input='START@30,A@60-1190' \
    --profile-by=function --profile-event=gpu-draw --profile-top=6 bin/scroller.v32 </dev/null
```

```text
# 97281 gpu-draw; hottest functions:
       49179  50.6%      1 addresses  _draw_ground__tile  (from 0x200008CF)
       16909  17.4%      1 addresses  _draw_text__char  (from 0x20000983)
       11430  11.7%      1 addresses  _draw_shots__next  (from 0x20000BC5)
        7008   7.2%      1 addresses  _draw_number__draw  (from 0x200009BB)
        4778   4.9%      2 addresses  _draw_layer  (from 0x20000881)
        3014   3.1%      1 addresses  _draw_hud__life  (from 0x20001095)
```

Half the draw commands are ground tiles, and the HUD's text and numbers are another quarter. Set that beside the region table: the two `_draw_layer` draws a frame are 5% of the commands and 89% of the pixels. Commands and pixels are different costs, and a game can run out of either.

## Saving a profile

`--profile-out=FILE` writes the whole profile when the run ends (it needs no `--profile-top`):

```sh
$ v32sim -r -q --fast --max-frames=1200 --input='START@30,A@60-1190' \
    --profile-out=prof.txt bin/scroller.v32 </dev/null
$ head -4 prof.txt
# v32sim address profile v1
# cycles 9027336 frames 1200
0x10000004 1 __boot
0x10000006 1 __boot
```

One line per address that ran (1573 of them here, BIOS included): the address, the count, the label. `--profile-by=function` sums the lines by label in this file too, and `--profile-format=bin` writes a compact binary form instead (`V32PROF1`, then pairs of 32-bit address and count). Sorted by the second column, the file is the `--profile-top` list without a length limit:

```sh
$ sort -k2,2nr prof.txt | head -3
0x20000EEC 210516 _shots_vs_pool__enemy
0x20000EED 210516 _shots_vs_pool__enemy
0x20000F0D 210490 _shots_vs_pool__next_enemy
```

For a program whose code is not all in the cartridge, such as a program that loads modules into RAM or one where the BIOS's share matters, the helper script `v32sim-addrprof.py` (chapter 2 says where the scripts are installed) names a profile's addresses with several debug files, one per region of memory. In a session, `-p` turns the profiler on and the `profile` command shows it at any moment (`help profile`).

## Comparing two builds

v32opt rewrites a program's assembly to run in fewer cycles, and should change nothing else. The counters can check both halves of that claim. Run each build with the same input, then compare the two CSV files with `v32sim-statdiff.py`, another of the helper scripts:

```sh
$ v32sim -r -q --fast --max-frames=1200 --input='START@30,A@60-1190' \
    --frame-stats=sfo.csv --frame-stats-top=0 bin/scrollerOpt.v32 </dev/null
$ v32sim-statdiff.py sf.csv sfo.csv --columns cycles,cpu_pct,gpu_pixels,draws,region_defs
frames: before 1200, after 1200
                             before: mean p95 max        after: mean p95 max      mean
cycles                    7522.78   10133   11311    7173.59    9308   10325     -4.6%
cpu_pct                      3.01       4       5       2.87       4       4     -4.6%
gpu_pixels              711230.38  749752  752120  711230.38  749752  752120     +0.0%
draws                       81.07     105     108      81.07     105     108     +0.0%
region_defs                455.29     588    3186     455.29     588    3186     +0.0%
```

4.6% fewer cycles, and the same draws, pixels and region definitions to the last one: the optimized game draws exactly what the plain one draws. (A difference there would mean the two builds behave differently. The tests of chapter 12, run on both builds, are the check for that.) Starfall is hand-written assembly with little left for an optimizer to find.

C gives v32opt more to work with. The v32cc series' scroller, in `v32cc/examples/scroller`, with its own input (START, then A held, with some steering) for 1500 frames:

```text
cycles                   10740.32   20185   20739    8773.79   17105   17604    -18.3%
draws                       62.36     101     105      62.36     101     105     +0.0%
gpu_pixels              636613.05  864754  866306  636613.05  864754  866306     +0.0%
```

The function profiles of the two builds show where the 18% came from:

```text
plain build                                         optimized build
  3585792  22.3%  80 addresses  draw_ground           3321123  25.2%  83 addresses  draw_ground
  2312063  14.4%  91 addresses  shot_collide          2096566  15.9%  93 addresses  shot_collide
   988295   6.1%  50 addresses  text_at               1122490   8.5%  61 addresses  text_at
   717147   4.5%  35 addresses  overlap                668253   5.1%  33 addresses  overlap
   639772   4.0%   7 addresses  select_region          532141   4.0%  56 addresses  shots_update
   615771   3.8%  59 addresses  shots_update           503429   3.8%  49 addresses  shots_draw
   569150   3.5%  10 addresses  draw_region_at         454791   3.5% 130 addresses  ship_collide
   551045   3.4%  48 addresses  shots_draw             410145   3.1%  50 addresses  world_collide
```

(The two `--profile-top=8` lists, side by side.) `select_region` and `draw_region_at`, small functions called for every draw, are gone from the optimized list: v32opt inlined them into their callers, which is why `text_at` grew more addresses and a larger share. Every function also got cheaper in absolute terms; `draw_ground` went from 3.59 to 3.32 million instructions.

[`perf/compare.sh`](examples/perf/compare.sh) does the two runs and the comparison in one command, and `--fail-over` makes the comparison a test: it exits with status 1 when the mean of the cycles rose by more than the given percentage. Run it with the builds swapped, as if the optimized one were the old build and the plain one a change to it:

```sh
$ ../../../v32sim/examples/perf/compare.sh bin/scrollerOpt.v32 bin/scroller.v32
frames: before 1200, after 1200
                             before: mean p95 max        after: mean p95 max      mean
cycles                    7173.59    9308   10325    7522.78   10133   11311     +4.9%
gpu_pixels              711230.38  749752  752120  711230.38  749752  752120     +0.0%
draws                       81.07     105     108      81.07     105     108     +0.0%
[statdiff] FAILED: mean cycles rose 4.9% (limit 2.0%)
$ echo $?
1
```

In a build script, that line stops a change that makes the game slower before anyone has to notice it by playing. The runs are repeatable (chapter 12), so the same build gives the same numbers every time, and any difference is the change's.

## Summary

| To... | Use |
|---|---|
| measure every frame | `--frame-stats=FILE`: CSV per frame, summary on stderr |
| see CPU and GPU load | the summary's `cpu:` and `gpu:` lines (share of 250,000 cycles, of 2,073,600 pixels) |
| find frames over budget | `end` = `b` in the CSV; `frames at 100%`; `gpu.dropped` |
| find the costly regions | the summary's region table, `--frame-stats-top=N`, `stats regions N` |
| leave the BIOS logo out | `--frame-stats-skip=250` with StandardBios |
| check the budget in a test | `expect stats gpu.dropped.max == 0`, `expect stats cpu.cycles.p95 < N` |
| find the hot code | `--profile-top=N`, `--profile-by=function` |
| find who draws or plays | `--profile-event=gpu-draw`, `spu-write` |
| keep a profile | `--profile-out=FILE`, `sort -k2,2nr` |
| compare two builds | `--frame-stats` for each, `v32sim-statdiff.py`, `--fail-over PCT` |

All of these runs were `--fast`. Chapter 14 is about speed: how fast v32sim runs a game, and how to make long runs short without changing what they compute.

---

← [12. Testing a game](12-testing-a-game.md) · [Index](README.md) · [14. Speed](14-speed.md) →
