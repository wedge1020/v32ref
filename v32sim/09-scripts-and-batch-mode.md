**English** | [Español](09-scripts-and-batch-mode.es.md) | [Français](09-scripts-and-batch-mode.fr.md)

# 9. Scripts and batch mode

Every session so far was a file of commands fed to the prompt, and you read the transcript afterwards. This chapter turns that around: the file runs without you, prints only what it was asked to, checks what it finds, and tells the shell (or `make`, or a CI job) whether everything was right through its **exit status**. That is all a test is, and chapter 12 builds a test suite out of it.

The programs are `tally` from [chapter 3](03-first-session.md) and a new one, `lucky`, in [`examples/lucky/`](examples/lucky/). The sessions are in [`examples/tally/sessions/`](examples/tally/sessions/). Build `lucky` like the others:

```sh
$ cd examples/lucky
$ v32as -g --build-scripts -o obj/lucky.vbin lucky.asm && ./Make.sh | tail -n 1
BUILD SUCCESSFUL
```

## Contents

- [From a session to a script: -q](#from-a-session-to-a-script--q)
- [Where the commands come from](#where-the-commands-come-from)
- [stdout and stderr](#stdout-and-stderr)
- [Checking: expect](#checking-expect)
- [When a check fails](#when-a-check-fails)
- [Waiting with a limit: until and timeout](#waiting-with-a-limit-until-and-timeout)
- [Choosing the exit status: quit N](#choosing-the-exit-status-quit-n)
- [Headless runs: -r and -x](#headless-runs--r-and--x)
- [The exit statuses](#the-exit-statuses)
- [Reading RAM at the end: --dump](#reading-ram-at-the-end---dump)
- [Did the program get there: --expect-reach](#did-the-program-get-there---expect-reach)
- [Runs that repeat](#runs-that-repeat)
- [Summary](#summary)

## From a session to a script: -q

[`sessions/check.cmd`](examples/tally/sessions/check.cmd) runs `tally` for two seconds and checks its clock:

```text
# chapter 9: two seconds of tally, checked
label 0x00000001 seconds
run 122
print/d seconds
expect seconds == 2
expect console "TIME    2"
quit
```

`label` names the RAM word `VAR_SECONDS` (chapter 4); `run 122` lets 122 console frames pass from power-on, a little over the 120 cartridge frames of two seconds; `print` shows the word; the two `expect` lines are checks, explained [below](#checking-expect). Fed to the prompt as in the earlier chapters, it gives the usual transcript (here cut short):

```text
$ v32sim bin/tally.v32 < sessions/check.cmd
...
v32sim> run 122
[2000002A] 0A 00 00 00 JMP   _frame
[2000002B] 20 00 00 08
v32sim> print/d seconds
seconds(0x00000001)/d: 2
[2000002A] 0A 00 00 00 JMP   _frame
[2000002B] 20 00 00 08
v32sim> expect seconds == 2
[expect] ok: [0x00000001] == 0x00000002
...
SYSTEM HALTED
```

The same file with `-q` (`--batch`, also `--quiet`):

```text
$ v32sim -q bin/tally.v32 < sessions/check.cmd
seconds(0x00000001)/d: 2
$ echo $?
0
```

One line: what `print` printed. **Batch mode prints only what the script asks for**: no banner, no prompt, no echo of the commands, no instruction line after each stop, no register summary at the end, and a check that passes says nothing. The exit status, 0, says that every check passed.

Batch mode changes a few other things:

- a blank line is skipped (at the prompt, it repeats the last `step`, `next` or `continue`);
- the end of the input ends the run: a script cannot fall into the prompt and wait for you;
- a command that cannot be parsed ends the run with status 4, instead of a message and another prompt:

```text
$ printf 'run 10\nbogus\nrun 5\n' | v32sim -q bin/tally.v32
[ERROR] unknown command 'bogus' (try 'help')
$ echo $?
4
```

The run took two seconds of real time, because v32sim keeps to the console's 60 frames per second unless told otherwise. **Add `--fast` to every script**: it runs frames as quickly as the host can, which is usually hundreds of times faster, and it changes nothing the program can see.

## Where the commands come from

As in [chapter 3](03-first-session.md#sessions-from-a-file), a script is either standard input or `-C FILE`:

```sh
v32sim -q --fast bin/tally.v32 < sessions/check.cmd
v32sim -q --fast -C sessions/check.cmd bin/tally.v32
```

Both give the same output. `-C` leaves standard input free for something else (chapter 10 uses it for keyboard input). In both, a line starting with `#` is a comment, and so is the rest of a line after ` #`.

A script can also come from the shell itself, for a quick question:

```sh
$ printf 'label 0x00000000 frames\nrun 122\nprint/d frames\nprint/d TIM_FrameCounter\n' | v32sim -q --fast bin/tally.v32
frames(0x00000000)/d: 121
0x002/d: 123 (TIM_FrameCounter)
```

(`frames` is 121, not 122, because the cartridge's first frame is console frame 2 and the counter is read during the frame; [chapter 1](01-introduction.md#the-bios-and-the-two-frame-counts) has the two frame counts.)

## stdout and stderr

In batch mode the two output streams have separate jobs:

- **stdout** holds what the script asked for: `print`, `x`, `console`, `bt`, `locals`, `--dump` and `--console` at the end. Nothing else is ever written there, so a script's stdout can be compared with a file, piped to another program or parsed, without filtering.
- **stderr** holds everything else: why the run stopped, acknowledgements (`[save] wrote ...`), warnings, and the messages of checks that failed.

```sh
v32sim -q --fast bin/tally.v32 < sessions/check.cmd > out.txt     # the answers
v32sim -q --fast bin/tally.v32 < sessions/check.cmd 2> log.txt    # the complaints
```

Without `-q` both go to the terminal mixed together, as in the transcripts of the earlier chapters.

## Checking: expect

`expect` is `watch` evaluated once, now: the same left side (a register, port, RAM word or name), the same operators (`==`, `!=`, `<`, `<=`, `>`, `>=`, and `/d` for signed), the same right side. It does not stop anything; it compares, and remembers if the comparison was false.

```text
expect seconds == 2
expect R0 != 0
expect/d [score] >= 0
expect TIM_FrameCounter > 100
```

`expect console "TEXT"` checks the text on the screen, with the same rules as `until` (chapter 5): `TEXT` anywhere in a row, `^` and `$` to anchor it to the start or end of a row, `rows N` to look at the last N rows only, and `regex:` in front for a regular expression:

```text
expect console "TIME    2"
expect console "^  PRESSES 0$"
expect console "regex:TIME +[0-9]+$"
```

At the prompt, a check that passes says `[expect] ok: ...`. In batch mode it says nothing.

## When a check fails

[`sessions/fail.cmd`](examples/tally/sessions/fail.cmd) expects the wrong number of seconds:

```text
label 0x00000001 seconds
run 122
expect seconds == 3
print/d seconds
```

```text
$ v32sim -q --fast bin/tally.v32 < sessions/fail.cmd
[expect] FAILED: [0x00000001] == 0x00000003 (the two sides are 0x00000002 and 0x00000003)
$ echo $?
1
```

The message goes to stderr and shows both sides. **In batch mode the first failed check ends the run**, with exit status 1: the `print` after it never ran. That is deliberate. After a failed check the program is in a state the script did not expect, and later checks would only report the consequences of the first failure. At the prompt a failed check does not end the session, but the exit status still becomes 1 when it ends.

A failed `expect console` prints the screen it looked at, so the log shows what was there instead:

```text
$ printf 'run 122\nexpect console "TIME    9"\n' | v32sim -q --fast bin/tally.v32
[expect] FAILED: console does not show "TIME    9"; the screen is:

  TIME    2

  PRESSES 0
```

## Waiting with a limit: until and timeout

`until "TEXT"` (chapter 5) is the other check. It waits for text to appear, and **if it never appears it gives up after `timeout` frames (default 3600, a minute) and fails** like an `expect`. Nobody presses A in [`sessions/press.cmd`](examples/tally/sessions/press.cmd):

```text
until "PRESSES 1" timeout 300
print/d TIM_FrameCounter
```

```text
$ v32sim -q --fast bin/tally.v32 < sessions/press.cmd
[until] FAILED: "PRESSES 1" did not appear within 300 frames
$ echo $?
1
```

`until` is how a script waits for a program that takes its time: a title screen, a menu, a prompt. Waiting for the text is better than a fixed `run N`, which breaks as soon as the program gets slower or faster. Give `timeout` a value that is generous but finite, so that a broken program fails in seconds instead of hanging a test run.

## Choosing the exit status: quit N

`quit` ends the script. Without a number the exit status says how the run went (0 if every check passed). With one, that number is the status, whatever happened before:

```text
$ printf 'run 10\nquit 7\n' | v32sim -q --fast bin/tally.v32; echo $?
7
```

A script can use this to report something other than pass or fail, for example a 77 that the test runner reads as "skipped".

## Headless runs: -r and -x

A script still starts at the prompt, at the first instruction. A **headless run** has no script at all: `-r` (`--run`) starts the program running, and options say when to stop and what to report.

```text
$ v32sim -r -q -x --fast --max-frames=200 --console bin/tally.v32 < /dev/null

  TIME    3

  PRESSES 0
$ echo $?
2
```

- `-r` runs from power-on without stopping at the first instruction.
- `--max-frames=200` stops after 200 console frames.
- `--console` prints the text screen at the end, on stdout.
- `-x` (`--exit-status`) makes the exit status say how the run ended. 2 means "the frame limit": the program was still running.
- `< /dev/null`: a headless run reads no commands, but if standard input is a terminal, v32sim would offer the prompt when the run stops. An empty input makes the end of the run the end of the session.

`-r` can be combined with a script: `-r -C setup.cmd` starts the program running and takes its commands from the file (needs v32sim 20261213-dev or later). The lines up to the first one that lets the program go on (`continue`, `run N`, `wait`, `until`, `ignore`, `step`, `next`) run before the first instruction: breakpoints, watchpoints, `kbd` and `mouse` set-up. The rest are read one at a time whenever the run stops again, so `run 600`, `break _main`, `continue` sets its breakpoint after 600 frames. A breakpoint or watchpoint that triggers with no lines left brings back the prompt, or, in batch mode, ends the run (with status 0: a stop is not a failure).

## The exit statuses

| Status | Meaning |
|---|---|
| 0 | a normal end: the program executed `hlt`, or `quit`, or the end of the script, and every check passed |
| 1 | a check failed: `expect`, `until` with its timeout, or `--expect-reach` ([below](#did-the-program-get-there---expect-reach)) |
| 2 | with `-x`: the frame limit of `--max-frames` |
| 3 | with `-x`: a CPU error (the run stops before the BIOS error handler, chapter 6) |
| 4 | batch mode: a command could not be parsed |
| 5 | `--dump` could not print what it was asked for |
| 11, 12, 21 | the BIOS, cartridge or memory card cannot be opened, cannot be read, is not a V32 file |
| N | `quit N` |

Without `-x`, the frame limit and a CPU error both end with 0, as if nothing special had happened. **Give `-x` to every unattended run**: it is the difference between "the program crashed at frame 40" and a green test.

A program that is supposed to end, such as a test cartridge that runs its checks and executes `hlt`, ends with 0. `--halt-status=N` makes a `hlt` end with N instead, for cartridges that should never stop, and `--warn-halt` writes a line on stderr when one does.

```text
$ cd ../crash
$ v32sim -r -q -x --fast --max-frames=200 bin/average.v32 < /dev/null
[v32sim] system error 6 at IP=0x2000001A
$ echo $?
3
```

The division by zero of chapter 6, as a test sees it.

## Reading RAM at the end: --dump

`--dump=N` prints N words of RAM from address 0 when the run ends, one signed number per line. `tally` keeps its frames, seconds and presses in the first three words:

```text
$ v32sim -r -q -x --fast --max-frames=200 --dump=3 bin/tally.v32 < /dev/null
199
3
0
```

`--dump=N@ADDRESS` starts somewhere else. The address is hex or a label, and labels of the cartridge work too: `--dump=2@_text_time` prints `84` and `73`, the characters `T` and `I` of the string. For a v32cc program, a global's name works: `--dump=1@score`.

`--dump` can be repeated (needs v32sim 20261213-dev or later): each one prints after the run, in the order given.

```text
$ v32sim -r -q -x --fast --max-frames=200 --dump=3 --dump=2@_text_time bin/tally.v32 < /dev/null
199
3
0
84
73
```

`--dump` is the cheapest check there is: run, dump, compare with what you expected. The output is plain numbers, one per line, so a shell script can read it with `read` or compare it with a file.

## Did the program get there: --expect-reach

Some tests are about where the program goes, not about what it computes: does the game ever start, does the error handler run, does the game-over screen appear. `--expect-reach LABEL` says which code the run must reach. Pong, from the v32as series, calls `_award_point` when a player scores:

```text
$ cd ../../../v32as/examples/pong
$ v32sim -r -q -x --fast --max-frames=600 --expect-reach _award_point bin/pong.v32 < /dev/null
EXPECT MISSED _award_point
$ echo $?
1
```

With nobody pressing START, the game stays on its title screen, and no point is scored in 600 frames: `EXPECT MISSED`, status 1. Chapter 10 presses START from a script:

```text
$ v32sim -r -q -x --fast --max-frames=600 --expect-reach _award_point \
      --input='START@30,UP@40-80' bin/pong.v32 < /dev/null
EXPECT REACHED _award_point frame=158 ip=0x200000A3
$ echo $?
0
```

At the first label reached, v32sim prints `EXPECT REACHED`, the label, the console frame and the address, on stdout, and stops with status 0. Several labels can be given, separated by commas: the first one reached wins. A label that does not exist is an error at start-up, so a typo cannot pass for a missed label. A miss outranks the statuses 2 and 3 of `-x`: a run that crashes before getting there is a miss.

## Runs that repeat

A test is only useful if it gives the same answer every time. A cartridge reads three things that differ from run to run: the clock, the random generator and the cycle counter. [`lucky.asm`](examples/lucky/lucky.asm) shows all three:

```asm
_main:
    in    R0, RNG_CurrentValue      ; a number, before anything seeds the generator
    ...
    in    R0, TIM_CurrentTime
    ...
    out   RNG_CurrentValue, R0      ; seed it from the clock, as most games do
    in    R0, RNG_CurrentValue      ; the dice
    ...
_frame:
    ...                             ; draw the text
    in    R0, TIM_CycleCounter      ; cycles used so far in this frame
```

It shows a lucky number from 1 to 100 (taken before seeding), a dice from 1 to 6 (after seeding from the clock), the date and time it started, and how many cycles the previous frame took to draw its text. `--dump=5` prints the five, in that order:

```text
$ v32sim -r -q --fast --max-frames=60 --dump=5 bin/lucky.v32 | tr '\n' ' '
2 4 132776272 48266 807
$ v32sim -r -q --fast --max-frames=60 --dump=5 bin/lucky.v32 | tr '\n' ' '
2 5 132776272 48267 807
```

A second later, a different dice and time. Three options take the variation away:

- **`--fixed-clock`** starts the clock at a fixed moment, January 1st 2026 at midnight by default (`--fixed-clock=YEAR,DAY,SECONDS` for another; `DAY` 0 is January 1st). The date is the year times 65536 plus the day.
- **`--seed=N`** puts N in the random generator at power-on, as if the BIOS had written it.
- **`--fixed-cycles`** makes every read of `TIM_CycleCounter` return 0.

```text
$ v32sim -r -q --fast --max-frames=60 --fixed-clock --dump=5 bin/lucky.v32 | tr '\n' ' '
2 2 132775936 0 751
$ v32sim -r -q --fast --max-frames=60 --fixed-clock --dump=5 bin/lucky.v32 | tr '\n' ' '
2 2 132775936 0 751
$ v32sim -r -q --fast --max-frames=60 --fixed-clock --fixed-cycles --dump=5 bin/lucky.v32 | tr '\n' ' '
2 2 132775936 0 0
$ v32sim -r -q --fast --max-frames=60 --seed=7 --dump=5 bin/lucky.v32 | tr '\n' ' '
8 6 132776272 48268 807
```

Three things to notice:

- **The lucky number is always 2** without `--seed`. The console's random generator starts at the same value at every power-on, so a program that never seeds it gets the same numbers every time, on the real console too. That is why games seed it from the clock, the frame counter or the moment a button is pressed (Pong seeds it from the frame counter when START is pressed). `--seed` gives such a program a different sequence, to check that it works with other numbers; it does nothing for a program that seeds itself.
- **The dice is fixed by `--fixed-clock`**, because the program seeds the generator from the clock.
- **The cycle count changed with the clock**: 807 against 751. Drawing the time 48266 takes more cycles than drawing 0, one character at a time. Anything that depends on the cycle count, a frame-time display or a program that seeds from `TIM_CycleCounter`, also changes with the program's own data. `--fixed-cycles` fixes the *reading*, not the time the frame takes.

A program that seeds the generator from the moment a button is pressed, or from the clock, is not held still by `--seed`. **`--fixed-rng[=N]`** (needs v32sim 20261224-dev or later) is `--seed=N` (1 without a number), and every seed the program writes to `RNG_CurrentValue` becomes N too. The clock moves between these two runs and the dice stays:

```text
$ v32sim -r -q --fast --max-frames=60 --fixed-rng --dump=5 bin/lucky.v32 | tr '\n' ' '
2 2 132776293 60232 807
$ v32sim -r -q --fast --max-frames=60 --fixed-rng --dump=5 bin/lucky.v32 | tr '\n' ' '
2 2 132776293 60233 807
```

Another thing can differ on a real console: what RAM holds when your cartridge starts. v32sim, like the console at power-on with StandardBios, hands over zeros, but a BIOS that keeps variables of its own leaves them there. **`--dirty-ram[=WORD]`** (needs v32sim 20261224-dev or later) fills RAM below the stack pointer with WORD (`0xFFFFFFFF` without one, `random` for junk that is the same in every run) before the cartridge's first instruction. A program that counts on a variable starting at zero then behaves differently, so run your tests once with it too.

For tests, use **`--fixed-clock --seed=1`** (and `--fixed-cycles` when the program reads the cycle counter) on every run. Remember that a run in v32sim is then a run of the console at one moment, with one sequence of numbers: a bug that shows only at midnight, or with an unlucky seed, needs a test with that clock or that seed.

## Summary

| To... | Use |
|---|---|
| print only what the script asks | `-q` (`--batch`) |
| run without real-time waits | `--fast` |
| run a script | `< FILE` or `-C FILE` |
| check a value or the screen | `expect LOC OP VALUE`, `expect console "TEXT"` |
| wait for text, with a limit | `until "TEXT" timeout N` |
| end with a chosen status | `quit N` |
| run without a prompt | `-r`, `--max-frames=N`, `< /dev/null` |
| get a status that tells how it ended | `-x` (0 end, 1 check failed, 2 frame limit, 3 CPU error) |
| print RAM or the screen at the end | `--dump=N[@ADDR]`, `--console` |
| require that code runs | `--expect-reach LABEL[,LABEL...]` |
| make runs repeat | `--fixed-clock`, `--seed=N`, `--fixed-rng`, `--fixed-cycles` |
| find reliance on zeroed RAM | `--dirty-ram` |

The programs so far had no input. Chapter 10 presses the buttons from the script.

---

← [8. Changing the machine](08-changing-the-machine.md) · [Index](README.md) · [10. Input from a script](10-input-from-a-script.md) →
