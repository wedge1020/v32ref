**English** | [Español](14-speed.es.md) | [Français](14-speed.fr.md)

# 14. Speed

Chapter 13 measured the *game*: how much of the console's frame it uses. This chapter measures *v32sim*: how long it takes, in your own time, to run that frame. The two are unrelated. A game that uses 3% of the console's CPU can still take v32sim seconds per minute of play, and how many seconds depends on options that change nothing the game can see.

That matters as soon as runs are long or many: a test suite of a hundred scripts (chapter 12), a profile over ten minutes of play, a smoke test of every cartridge. The program is Starfall again, from `v32as/examples/scroller`, with START at frame 30 and the gun held from frame 60 to 2990. All times are from one ordinary Linux machine; yours will differ, but the ratios will not differ much.

## Contents

- [Real time, the default](#real-time-the-default)
- [Another speed: --frame-us](#another-speed---frame-us)
- [As fast as possible: --fast](#as-fast-as-possible---fast)
- [Where v32sim's time goes: --time-breakdown](#where-v32sims-time-goes---time-breakdown)
- [Painting, deferred](#painting-deferred)
- [Turbo](#turbo)
- [Same results, every mode](#same-results-every-mode)
- [Choosing a mode](#choosing-a-mode)
- [Summary](#summary)

## Real time, the default

Unless told otherwise, v32sim runs at the console's speed, 60 frames a second, like the emulator. It runs each frame as quickly as it can, then sleeps until the frame's 16,666 microseconds are up:

```sh
$ time v32sim -r -q --max-frames=300 --input='START@30,A@60-2990' bin/scroller.v32 </dev/null
real    0m5.61s
```

300 frames, five seconds, as on the console. The same is true in a session: `run 120` in a command file takes two seconds unless `--fast` is on the command line, which is why chapter 9 told you to add `--fast` to every script.

Real time is right when something *outside* the simulator lives by the clock: you, typing at a v32io keyboard with `--tty` (chapter 10, where Ctrl-\ lifts and restores the limit while the program runs); a v32dev host in another process, or a program at the other end of a `serial:tcp` connection (chapter 15). For everything else it is waiting for nothing.

## Another speed: --frame-us

`--frame-us=N` sets the length of a frame in microseconds. Twice the default plays at half speed, which is easier to follow when watching the console or a serial terminal:

```sh
$ time v32sim -r -q --max-frames=150 --frame-us=33333 --input='START@30,A@60-2990' bin/scroller.v32 </dev/null
real    0m5.02s
```

150 frames in five seconds: 30 frames a second. A smaller number runs faster than real time, and `--frame-us=0` is the same as `--fast`.

## As fast as possible: --fast

`--fast` never sleeps. Ten times as many frames:

```sh
$ time v32sim -r -q --fast --max-frames=3000 --input='START@30,A@60-2990' bin/scroller.v32 </dev/null
real    0m7.00s
```

3000 frames are 50 seconds of play on the console, done in 7 seconds, about seven times real time. That is a disappointing speed-up for a game that uses 3% of the console's CPU: the CPU of 3000 frames is only 24 million instructions. Something other than the CPU must be taking the time.

## Where v32sim's time goes: --time-breakdown

`--time-breakdown` measures v32sim itself. At the end of the run it says how many microseconds of *your* machine's time each frame took, divided into the parts of the console being simulated:

```sh
$ v32sim -r -q --fast --max-frames=3000 --input='START@30,A@60-2990' \
    --time-breakdown --frame-log=flog.csv bin/scroller.v32 </dev/null
```

```text
[time] 2999 frames (first 0 skipped); v32sim's own wall-clock time per frame, microseconds (relative: not the DesktopEmulator's)
[time]                  mean        p95        max      share
[time] cpu_us           94.5      128.6      234.9       4.2%
[time] gpu_us         2166.4       11.9   614363.9      95.7%
[time] spu_us            1.6        2.5       21.2       0.1%
[time] output_us         0.3        0.3       15.0       0.0%
[time] sleep_us          0.0        0.1        0.3
[time] work_us        2262.8      141.7   614443.0
[time] late_us           0.0        0.0        0.0
```

| Line | What it is |
|---|---|
| `cpu_us` | running the program's instructions |
| `gpu_us` | executing GPU commands and painting the frame buffer |
| `spu_us` | the sound chip (v32sim has no live audio; this is keeping its state and, with `--audio`, mixing the samples) |
| `output_us` | writing output files: frame statistics, traces, screenshots |
| `sleep_us` | waiting for the frame's time to be up (0 with `--fast`) |
| `work_us` | everything but the sleep: the frame's real cost |
| `late_us` | how far a frame ended after its time was up (only in real time) |

These are times on your machine, not the console's: they say nothing about whether the game fits its budget (that is chapter 13), and they change from one run to the next.

The GPU takes 96% of the time. Yet its 95th percentile is 12 microseconds: almost every frame costs it nothing, and a few cost a great deal. `--frame-log=FILE` has every frame's numbers, with the same columns; sorted by `gpu_us`:

```sh
$ sort -t, -k3,3nr flog.csv | head -4
2408,74.3,614363.9,1.7,3.1,0.2,614443.0,0.0
2678,136.5,600386.8,2.0,2.3,0.2,600527.6,0.0
270,98.3,559207.1,1.4,2.6,0.1,559309.3,0.0
2116,91.1,527828.3,1.1,2.9,0.2,527923.3,0.0
$ awk -F, 'NR > 1 && $3 > 100000' flog.csv | wc -l
13
```

Thirteen frames of 3000 took more than a tenth of a second of GPU time each, and together they are almost all of the run.

## Painting, deferred

The reason is in how v32sim paints. Nothing reads the frame buffer while a game runs: only a screenshot or a saved state needs the pixels. So v32sim does not paint a draw command when the program issues it. It counts it (the counters of chapter 13 are always exact), puts it in a queue, and paints the queue when the pixels are needed. A clear screen with an opaque colour makes everything queued before it invisible, so the queue is emptied there without painting. A game that clears every frame is painted only when you take a screenshot.

Starfall never clears: it paints its star field over the whole screen instead. Its draws pile up in the queue, and when 16,384 of them are waiting, v32sim paints them all at once. With about 80 draws a frame, that is every 200 frames or so, and each time it paints 16,384 draws, two of them full screen in every frame's worth. Those are the thirteen slow frames.

`--gpu-eager` turns the queue off and paints every command when it is issued, as the console does:

```text
[time] cpu_us          113.0      160.5      420.6       4.9%
[time] gpu_us         2202.0     2508.6     4146.7      95.0%
```

The same total, spread evenly: the work is the same, and the run takes about as long (7.4 seconds). `--gpu-eager` gives the same pictures; it exists to compare against, and to time the painting itself. For a game that clears its screen, deferred painting is the big saving; for Starfall, there is a bigger one.

## Turbo

`--turbo` is `--fast` plus two shortcuts for runs where nobody looks at the pixels or the clock. `--turbo=report` says what they skipped:

```sh
$ time v32sim -r -q --turbo=report --max-frames=3000 --input='START@30,A@60-2990' bin/scroller.v32 </dev/null
[turbo] fast-forwarded 0 spin-loop cycles, dropped 212992 queued GPU draws
real    0m0.37s
```

From 7 seconds to 0.37. The shortcuts:

- **A full GPU queue is dropped, not painted.** When the 16,384 draws pile up, turbo throws away the oldest instead of painting them. The program cannot tell: the draw counters, the pixel budget, the text console and the GPU traces all work from the commands, not from the pixels. Only a screenshot or a saved state can show the difference, and they warn when they might:

  ```text
  [screenshot] warning: --turbo skipped 212992 draws that did not fit the pending queue; the picture may be incomplete
  [screenshot] frame 2900: wrote tshot.png
  ```

  Here the picture is complete all the same (it is byte for byte the `--fast` one), because Starfall paints its whole screen every frame. In a program that draws once and leaves the picture, the dropped draws would be missing.

- **Spin loops are fast-forwarded.** A program that waits for the next frame by polling (reading `TIM_FrameCounter` or a button in a loop) burns the rest of its 250,000 cycles one trip round the loop at a time. When turbo sees a loop repeat exactly (the same registers, nothing stored that changes anything, no port written, nothing volatile read) it skips whole trips at once and runs the last ones for real. The cycle counter and the instruction counts advance as if every trip had run, and the frame ends at the same instruction. Starfall ends its frames with `wait`, so there was nothing to skip (`0 spin-loop cycles`). A cartridge from the stock C compiler, whose `end_frame()` is a `wait`, has none either; a program with its own polling loop gains the most.

The fast-forward is off while anything watches individual instructions (breakpoints, watchpoints, stepping, the profiler of chapter 13, `-v`), so turbo never makes those wrong. The clock is never touched: frame counter, cycle counter, date and time advance as in a normal run.

## Same results, every mode

None of these options is allowed to change what the program computes, and that is easy to check. The last eight RAM words after 3000 frames, turbo and fast (`--dump=8`, chapter 9):

```sh
$ v32sim -r -q --turbo --max-frames=3000 --input='START@30,A@60-2990' --dump=8 bin/scroller.v32 </dev/null | tr '\n' ' '
1 -1 2999 3700 1 1 0 0
$ v32sim -r -q --fast --max-frames=3000 --input='START@30,A@60-2990' --dump=8 bin/scroller.v32 </dev/null | tr '\n' ' '
1 -1 2999 3700 1 1 0 0
```

The same RAM: Starfall's state (1, playing), its own frame count (2999), the score (3700), one life left, level 1. Screenshots at frame 250 taken in real time, `--fast`, `--fast --gpu-eager` and `--turbo` are identical files, and so are the frame statistics. The runs are repeatable (chapter 12), so any difference would be a bug in v32sim; the project's own turbo tests check exactly this.

Not even the clock tells the modes apart. The console's date and time start from your computer's clock (or from `--fixed-clock`, chapter 9) and then advance with the frames, 60 to a second, in every mode: a run of 3000 frames sees 50 seconds pass whether it took 50 seconds, 7 or 0.37.

## Choosing a mode

```mermaid
flowchart TD
    q1{Does something outside v32sim<br/>need the console's pace?<br/>a person typing, a TCP client,<br/>an external v32dev host} -->|yes| rt[real time<br/>or --frame-us=N]
    q1 -->|no| q2{Do you need every<br/>screenshot complete, or<br/>are you timing the painting?}
    q2 -->|no| turbo[--turbo]
    q2 -->|yes| q3{Comparing with<br/>eager painting?}
    q3 -->|no| fast[--fast]
    q3 -->|yes| eager[--fast --gpu-eager]
```

In practice: `--fast` for tests that take screenshots, `--turbo` for long runs that check RAM, counters or the exit status, real time only when a person or another program is on the other end. The tests of chapter 12 use `--fast` because some of them compare screenshots; the smoke test could use `--turbo`.

## Summary

| To... | Use |
|---|---|
| run at the console's speed | nothing (the default), in sessions too |
| run slower or faster than the console | `--frame-us=N` (microseconds per frame; 16666 is real time) |
| run as fast as possible | `--fast` (`--frame-us=0`) |
| also skip work nobody sees | `--turbo`, `--turbo=report` |
| paint every command at once | `--gpu-eager` |
| see where v32sim's time goes | `--time-breakdown`, `--frame-log=FILE` |
| check that a mode changed nothing | `--dump=N` or screenshots, compared between two runs |

Chapter 15 is about the memory card: card files, a high score that survives a power-off, and v32dev, which lets a cartridge reach files and terminals of the computer it runs on.

---

← [13. Performance](13-performance.md) · [Index](README.md) · [15. The memory card and v32dev](15-the-memory-card-and-v32dev.md) →
