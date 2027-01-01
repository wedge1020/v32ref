**English** | [Español](18-quick-reference.es.md) | [Français](18-quick-reference.fr.md)

# 18. Quick reference

This chapter gathers everything the series teaches on a few pages: the session commands, the command-line options, the formats, the environment, the files and the exit statuses. Each row points to the chapter that explains it. It follows v32sim `20270101-release`. For the tool's own complete reference, see `v32sim --help`, `help COMMAND` at the prompt, `man v32sim` and the [USAGE](https://github.com/wedge1020/v32sim/blob/main/docs/USAGE.md) page.

## Contents

- [Starting v32sim](#starting-v32sim)
- [Session commands](#session-commands)
- [Abbreviations](#abbreviations)
- [Locations, values and formats](#locations-values-and-formats)
- [Settings](#settings)
- [The gamepad](#the-gamepad)
- [Statistics names](#statistics-names)
- [Command-line options](#command-line-options)
- [Environment](#environment)
- [Files](#files)
- [Exit statuses](#exit-statuses)
- [The toolbox](#the-toolbox)
- [Recipes](#recipes)

## Starting v32sim

```text
v32sim [OPTION]... [CARTFILE.v32]
```

| Way of working | Typical command | Chapter |
|---|---|---|
| a debugger session | `v32sim bin/game.v32` (stops at the first instruction of the BIOS) | 3 |
| run, then stop at a breakpoint | `v32sim -r -b main bin/game.v32` | 5 |
| a script | `v32sim -q -C session.cmd bin/game.v32` or `... < session.cmd` | 9 |
| a headless run | `v32sim -r --fast --max-frames=600 -x bin/game.v32` | 9, 14 |
| a text program on this terminal | `v32sim --tty bin/shell.v32` (Ctrl-] for the debugger, Ctrl-\ for speed) | 10 |

The BIOS is `-B FILE`, else `$V32BIOS`, else the installed StandardBios, else the bundled StubBios (chapter 2). The cartridge's first frame is **cartridge frame 0**, after the BIOS hands over; `--max-frames` and `run N` count from power-on (chapter 1).

## Session commands

### Running and stopping

| Command | What it does | Chapter |
|---|---|---|
| `step`, `next` | one instruction (`next` steps over a `CALL`); by source line in the source modes | 3, 7 |
| *(blank line)* | repeat the last `step`, `next` or `continue` | 3 |
| `continue` | resume until something stops the run | 3 |
| `run N` (`wait N`) | resume for N frames | 3 |
| `finish` | run until the current function returns | 7 |
| `until [LINE \| FILE:LINE]` | run to a later source line (out of a loop), or to that line | 7 |
| `until "TEXT" [timeout N] [rows N]` | run until the text console shows TEXT (`^`, `$` anchor it to a row; 3600 frames by default) | 5, 10 |
| `break [0xMEM \| LABEL \| FILE:LINE]` | set a breakpoint, or list them | 5 |
| `tbreak ...` | a one-shot breakpoint | 3 |
| `unbreak #` | remove breakpoint # | 5 |
| `watch[/d] LOC OP VALUE [LABEL]` | stop when the comparison *becomes* true (edge-triggered; `/d` signed) | 5 |
| `watchlist`, `unwatch # \| LABEL` | list or remove watchpoints | 5 |
| `ignore` | skip the current instruction (at an `-e` stop too) | 6, 8 |
| Ctrl-C | stop a running session at the prompt | 3 |
| `quit [N]` | leave, with exit status N | 3, 9 |

### Looking

| Command | What it does | Chapter |
|---|---|---|
| `print[/F] LOC` | show a value once | 4 |
| `x[/F] LOC [COUNT]` | COUNT words from LOC, one per line (`/D` decodes instructions; a C array shows whole) | 4 |
| `display[/F] LOC [LABEL]`, `undisplay #` | show LOC at every stop | 4 |
| `label [0xMEM LABEL]`, `unlabel #` | list or add labels | 4 |
| `backtrace` (`bt`) | the calls, with source lines when known | 7 |
| `frame \| up \| down [N]` | select a stack frame | 7 |
| `locals [NAME]` | the selected frame's local variables | 7 |
| `list [FILE:LINE \| FUNC]` | the source around a line | 7 |
| `console [FILE]` | the BIOS-font text on the screen, as text | 4, 11 |
| `inventory` | RAM, BIOS, cartridge and memory card, with their textures and sounds | 4 |
| `mailbox [CHANNEL]` | the v32dev mailbox of the memory card | 15 |
| `version`, `help [COMMAND]`, `?` | | 3 |

### Changing

| Command | What it does | Chapter |
|---|---|---|
| `set R3=5`, `set 0x20000010=-1`, `set GPU_ClearColor=0xFF000000` | a register, a memory word, a port (setting `IP` is a jump) | 8 |
| `asm [@ADDR \| -x] INSTR` | assemble an instruction into memory, or run it once (`-x`) | 8 |
| `replace IP:X IR:Y IV:Z` | patch an instruction word | 8 |
| `save [FILE]`, `restore FILE` | the whole machine state | 8 |
| `load cart\|memc:FILE`, `unload bios\|cart\|memc` | swap a component | 8, 15 |
| `gamepad [#] [COMMAND]` | see or press the gamepads ([below](#the-gamepad)) | 4, 10 |
| `kbd SUBCOMMAND`, `mouse SUBCOMMAND` | the v32io keyboard and mouse | 10 |
| `dev SUBCOMMAND` | the native v32dev host: attach, detach, swap, format, info | 15 |
| `mark [NOTE]` | V32TRACE: split the report here | 16 |

### Checking and measuring

| Command | What it does | Chapter |
|---|---|---|
| `expect[/d] LOC OP VALUE` | fail (exit status 1; with `-q` the run ends) unless it holds | 9 |
| `expect console "TEXT" [rows N]` | fail unless the screen shows TEXT now | 9, 11 |
| `expect stats NAME[.AGG] OP VALUE` | fail unless a frame statistic holds | 13 |
| `stats [show]` | the last frame's counters, with mean, p95 and maximum | 13 |
| `stats regions [N]` | the regions charged the most GPU pixels | 13 |
| `stats reset \| on \| off`, `stats save FILE [json]` | | 13 |
| `profile` | the instruction profile (with `-p` or `set profile=true`) | 13 |
| `screenshot [FILE]` | the screen as a PNG | 11 |
| `screengrid [ARGS]`, `highlight [ARGS]`, `noextra [on\|off]` | the grid and region outlines over screenshots | 11 |

Lines starting with `#` are comments, in a session and in a command file.

## Abbreviations

Any unambiguous start of a command works; where several commands share the first letters, the first in the `help` table wins.

| Letter | Command | | Letter | Command |
|---|---|---|---|---|
| `b` | break | | `n` | next |
| `c` | continue | | `p` | print |
| `d` | display | | `q` | quit |
| `g` | gamepad | | `r` | **replace** (run is `ru`) |
| `h`, `?` | help | | `s` | step |
| `i` | ignore | | `w` | watch |
| `l` | label | | `x` | x |

Longer ones: `se` set, `pro` profile, `in` inventory, `lo` load, `ru` run. Type the whole name in scripts.

## Locations, values and formats

| Location | Means | Chapter |
|---|---|---|
| `R0`–`R15`, `BP`, `SP`, `CR`, `SR`, `DR`, `IP`, `IR`, `IV`; `reg` | registers (`reg` = R0–R15) | 4 |
| `0x500`, `GPU_ClearColor` | an I/O port: hex with **up to 3 digits**, or its name | 4 |
| `0x20000010` | a memory word: hex with more digits; `ram:0x75` for a low RAM word | 4 |
| `0xA-0xB` | a range of words | 4 |
| `[...]` | the word at a location; `[[SYMBOL]]` the word a pointer variable points to | 4 |
| `SYMBOL[+N]`, `&SYMBOL` | a label or C global, its address | 4, 7 |
| `NAME.member.member` | a struct member (with debug types) | 7 |

Values: `0xHEX`, `0bBINARY`, `0OCTAL`, `+/-SIGNED`, `UNSIGNED`, `F.LOAT`. Comparison operators (`watch`, `expect`): `=` `==` `!=` `<` `>` `<=` `>=`; unsigned 32-bit unless `/d`.

| Format | Shows | | Format | Shows |
|---|---|---|---|---|
| `/X` | upper-case hex (default) | | `/d` | signed decimal |
| `/x` | lower-case hex | | `/u` | unsigned decimal |
| `/b` | binary | | `/f` | float |
| `/o` | octal | | `/s` | string |
| `/B` | boolean (TRUE/FALSE) | | `/D` | decoded instruction |

## Settings

`set NAME=VALUE` (values `true/false`, `on/off`, `yes/no`, `1/0`); `set` alone lists them.

| Setting | Same as option | What it does | Chapter |
|---|---|---|---|
| `color` | `-c` | coloured output | 3 |
| `deref` | `-d` | show the address of a dereference | 4 |
| `profile` | `-p` | count instructions for `profile` | 13 |
| `errorchk` | `-e` | stop *before* an instruction that would raise a CPU error | 6 |
| `verbose` | `-v` | the instruction trace | 6 |
| `source` | `--source` | show the source line at each stop | 7 |
| `mode` | `-L` | `asm`, `src`, `C` or `lua`: which source is shown, and how `step` and `next` go | 7, 16 |
| `debug` | `-D` | the simulator's own debug output | |

## The gamepad

| Command | Does |
|---|---|
| `gamepad` | show every gamepad's state |
| `gamepad 1` | select gamepad 1 and show it |
| `gamepad 0 connect`, `disconnect` | plug in, unplug (**gamepads start unplugged**) |
| `gamepad 0 start`, `up`, `A`, ... | **toggle** a button: once to press, again to release |

A pressed button reads as a positive number of frames held, a released one as a negative number. From the command line, `--input='START@0-3,UP@30-80'` holds buttons by cartridge frame and connects the gamepad itself (chapter 10).

## Statistics names

For `expect stats`, `stats save` and the `--frame-stats` JSON (chapter 13):

| Group | Names |
|---|---|
| GPU | `gpu.draws` `gpu.dropped` `gpu.clears` `gpu.pixels` `gpu.tex_switches` `gpu.region_switches` `gpu.regions` `gpu.region_defs` `gpu.scaled_draws` `gpu.rotated_draws` `gpu.color_changes` `gpu.blend_changes` |
| SPU | `spu.cmds` `spu.plays` `spu.assignments` `spu.param_writes` `spu.channels_playing` |
| bus | `bus.movs_words` `bus.sets_words` `bus.gamepad_reads` `bus.memcard_accesses` |
| CPU | `cpu.instructions` `cpu.cycles` |

Aggregates (`NAME.AGG`): `last` (default), `mean`, `min`, `max`, `p50`, `p95`, `p99`, `total`. `gpu.pixels` counts clears too (115,200 pixels each).

## Command-line options

### The session

| Option | Does | Chapter |
|---|---|---|
| `-B FILE`, `--biosfile` | the BIOS | 2 |
| `-M FILE`, `--memcfile` | the memory card | 15 |
| `-C FILE`, `--command-file` | commands from a file | 9 |
| `-r`, `--run` | start running, not single-stepping | 5 |
| `-b SPEC`, `--break` | a breakpoint (repeatable): label, hex address or `FILE:LINE` | 5 |
| `-w OPCODE`, `--watch-for` | run until that instruction word | 5 |
| `-E OFFSET`, `--entry-point`; `-S` | where to start (`-S`: the BIOS start, the default) | |
| `-e`, `-c`, `-d`, `-p`, `-v`, `-D` | see [Settings](#settings) | |
| `-q`, `--batch`, `--quiet` | for scripts: no prompt, no echo; stdout holds only what commands print | 9 |
| `-x`, `--exit-status` | the exit status tells how the program ended | 9 |
| `-V`, `-h` | version, help | 2 |

### Debug information and languages

| Option | Does | Chapter |
|---|---|---|
| `-n`, `--no-debug` | read no debug files | 7 |
| `--debug-dir=DIR` | look for debug files in DIR first | 7 |
| `--cart-asm-debug`, `--cart-c-debug`, `--bios-asm-debug`, `--bios-c-debug` `=FILE` | name a debug file | 7 |
| `--symbol-file=FILE` | more data symbols | 7 |
| `--source`; `-L C\|lua\|src` | source lines at each stop; the source mode | 7, 16 |
| `--heap[=PROG.asm]` | v32lua heap at every frame end | 16 |
| `--v32trace=PREFIX` (and `--v32trace-meta`, `--v32trace-labels`, `--v32trace-norestart`) | V32TRACE (spec 2.5) for a translated cartridge | 16 |

### Running unattended

| Option | Does | Chapter |
|---|---|---|
| `--max-frames=N` | stop after N frames (from power-on) | 9 |
| `--dump=N[@ADDR]` | print N RAM words after the run (a label works; `NAME` also tries `global_NAME`; repeatable) | 9 |
| `--expect-reach LABELS` | exit 0 when one is reached, else `EXPECT MISSED` and 1 | 9, 12 |
| `--warn-halt`, `--halt-status=N` | say so at HLT; its exit status | 9 |
| `--fixed-clock[=Y,D,S]`, `--seed=N`, `--fixed-cycles` | reproducible date, RNG and cycle counter | 9 |
| `--fixed-rng[=N]` | as `--seed=N` (1), and the program's own seeds become N | 9 |
| `--dirty-ram[=WORD\|random]` | fill RAM with WORD (`0xFFFFFFFF`) when the cartridge starts | 9 |
| `--host-math` | floats and rotation as this computer does them | 1, 17 |
| `--input=SCRIPT`, `--input2=SCRIPT`, `--input-port=N` | buttons by cartridge frame (`BUTTON[+BUTTON]@A-B,...` or `@FILE`) | 10 |
| `--v32kbd[=PORT]`, `--kbd-input=SOURCE`, `--kbd-sync` | the v32io keyboard (default port 2) | 10 |
| `--v32mouse[=PORT]` | the v32io mouse (default port 3) | 10 |
| `--tty`, `--console-color=MODE`, `--cursor-color=COLOR` | full-screen text mode | 10, 11 |
| `--console` | print the text screen at the end | 11 |

### Screenshots

| Option | Does | Chapter |
|---|---|---|
| `--screenshot-at=FRAMES` | after these cartridge frames (`N`, `A-B`, `A-B/STEP`, comma separated) | 11 |
| `--screenshot-file=PAT` | file names, `%d` the frame (default `v32sim-shot-%05d.png`) | 11 |
| `--screengrid[=SPEC]`, `--highlight=T:R[:COLOR]`, `--noextra` | grid and outlines | 11 |

### Measuring

| Option | Does | Chapter |
|---|---|---|
| `--frame-stats=FILE` (`--stats`) | a CSV row per frame and a summary on stderr | 13 |
| `--stats-format=json` | the same as JSON Lines | 13 |
| `--frame-stats-skip=N`, `--frame-stats-top=N` | leave out the BIOS logo; regions in the summary | 13 |
| `--profile-top=N`, `--profile-by=function` | the hottest addresses or functions on stderr | 13 |
| `--profile-out=FILE`, `--profile-format=text\|bin` | every address's count | 13 |
| `--profile-event=KIND` | count `instr`, `gpu-draw`, `gpu-portwrite`, `spu-write` or `cycles` | 13 |
| `--gpu-trace=FILE`, `--spu-trace=FILE`, `--trace-dump=FILE` | record and print port traces | 16, 17 |
| `--audio=FILE` | the sound of the run as a WAV file | 16 |
| `--time-breakdown`, `--frame-log=FILE` | where v32sim's own time goes | 14 |

> [!TIP]
> Give output options their file with `=`: `--frame-stats=out.csv`. With a space, a forgotten file name makes the option take the next argument. Since `20261204-dev` v32sim refuses to write over a Vircon32 file and stops with exit status 1 (chapter 13).

### Speed

| Option | Does | Chapter |
|---|---|---|
| `--fast` (`--frame-us=0`) | no real-time throttle | 14 |
| `--frame-us=N` | microseconds per frame (16666) | 14 |
| `--turbo[=report]` | `--fast` plus skipping idle spins and dropping a full GPU queue | 14 |
| `--gpu-eager` | paint every GPU command at once | 14 |

### The memory card and v32dev

| Option | Does | Chapter |
|---|---|---|
| `--v32dev-host=N=SPEC` | serve mailbox channel N: `storage:FILE[,...]` or `serial:stdio\|echo\|tcp=PORT[,...]` | 15 |
| `--v32dev-host-force` | format over other data | 15 |
| `--v32dev-doorbell[=MS]` | the doorbell protocol | 15 |

## Environment

| Variable | Used for | Chapter |
|---|---|---|
| `V32BIOS` | the BIOS when `-B` is not given (the tool scripts read it too) | 2, 17 |
| `V32_INPUT`, `V32_INPUT2` | gamepad scripts when `--input`, `--input2` are not given | 10 |
| `V32DEV_SERVER`, `V32DEV_CH0`..`V32DEV_CH3` | the built-in v32dev server and its channels | 15 |
| `V32DEV_DISABLE` | no v32dev mailbox on the card | 15 |
| `NO_COLOR`, `COLORTERM`, `TERM` | what `--console-color=auto` chooses | 11 |
| `V32SIM`, `V32SIM_FLAGS`, `V32TC`, `V32SIM_HOME` | read by the scripts in `tools/` | 17 |

## Files

| Read | |
|---|---|
| `NAME.vbin.debug`, `NAME.asm.debug` | labels and line table: beside the cartridge, in `obj/`, `../obj/` or `--debug-dir` |
| `NAME.asm.sym`, `NAME.vbin.sym`, `NAME.asm` | data symbols |
| `NAME.vbin.vars` | local variables for `locals` |

| Written | |
|---|---|
| `v32sim.YYYYMMDD-HHMMSS.png`, `.sav` | default names for `screenshot` and `save` |
| `v32sim-shot-NNNNN.png` | `--screenshot-at` |
| the memory card | at the end of each frame |
| `PREFIX.traps.txt`, `.blocks.txt`, `.trace.txt` | `--v32trace` |

## Exit statuses

| Status | Meaning | Chapter |
|---|---|---|
| 0 | normal end: HLT, `quit`, end of input; with `-x`, the frame limit after every `--screenshot-at` shot | 9 |
| 1 | a check failed (`expect`, `until` timed out, `EXPECT MISSED`), or a start-up problem: a bad option, a `-C` file that cannot be opened, `--tty` without a terminal, an output option naming a Vircon32 file | 9, 13 |
| 2 | the frame limit (`-x` only) | 9 |
| 3 | a CPU error (`-x` only: the run stops instead of entering the BIOS handler) | 6, 9 |
| 4 | `--batch` could not parse a command, or a `dev` command failed | 9, 15 |
| 5 | `--dump` could not print what was asked | 9 |
| 11, 12, 21 | start-up: a BIOS, cartridge or card file cannot be opened, cannot be read, is not a V32 file | 2 |
| N | `quit N`; `--halt-status=N` at HLT | 9 |

## The toolbox

In `tools/v32sim/` of a release (chapter 17):

| Script | Does |
|---|---|
| `v32mkcart.sh [-o DIR] [-O LEVEL] [--cc-opt OPT] SRC` | build a cartridge with all its debug files, any language |
| `v32sim-selfcheck.sh [--oracle] CART...` | run self-checking cartridges (`test_errors`) |
| `v32sim-peek.sh [-F N] [-t] CART SYMBOL [COUNT]` | read a global after N frames |
| `v32sim-corpus.py [-F N] [-o CSV] [--shots DIR] CART...` | run many cartridges: OK, HALT, CPU_ERROR, TRAP, TIMEOUT, SIM_ERROR |
| `v32sim-statdiff.py`, `v32sim-addrprof.py` | compare frame statistics; profile by function |
| `v32sim-statediff.py` | compare two saved states |
| `vprof2cmd.py`, `v32io-script.py` | convert input scripts |
| `v32sim-session.py`, `v32sim-golden.sh` | typed sessions against a text program, with golden screens |
| `oracle/build.sh COMPUTERSOFTWARE [OUT]` | build the oracle tools: `v32orun`, `refrun`, `v32shot`, `v32gpureplay`, `v32peek`, `v32prof`, ... |

## Recipes

| To | Do |
|---|---|
| find where a CPU error happened | `v32sim -r -x bin/game.v32`, then `break 0xFAULT` gives the line (chapter 6) |
| stop *before* it | `-e`, then `ignore` to skip it (chapter 6) |
| catch a variable going wrong | `watch/d [hp] < 0` (chapter 5) |
| test a game unattended | `-q -C test.cmd` with `gamepad`, `run`, `expect`, `quit` (chapters 9, 12) |
| prove a label is reached | `--expect-reach _game_over --max-frames=3000` (chapter 12) |
| a picture at cartridge frame 120 | `--screenshot-at=120` (chapter 11) |
| what a frame costs | `--frame-stats=out.csv --frame-stats-skip=250` (chapter 13) |
| a long run quickly | `--turbo` (chapter 14) |
| keep a high score across runs | `-M card.memc` (chapter 15) |
| check v32sim against the console | the oracle tools (chapter 17) |

---

← [17. The toolbox and the oracle](17-the-toolbox-and-the-oracle.md) · [Index](README.md)
