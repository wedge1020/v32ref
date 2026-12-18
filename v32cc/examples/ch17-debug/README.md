**English** | [Español](README.es.md) | [Français](README.fr.md)

# ch17-debug: the programs of chapter 17

Companion to [chapter 17, Debugging](../../17-debugging.md). No assets: the programs draw with the BIOS font.

```sh
$ v32cc -g catch.c -o obj/catch.asm --rom-xml obj/catch.xml && NO_OPT=1 ./Make.sh       # bin/catch.v32 and the debug files in obj/
$ v32cc -g -DBUG=1 -DDEBUG=1 catch.c -o obj/catch.asm --rom-xml obj/catch.xml && NO_OPT=1 ./Make.sh   # the bug, with the toolbox
$ v32sim -q -L C --source --fast --seed=1 -C session.cmd bin/catch.v32                  # a debugger session (the commands are in the chapter)
$ v32sim -r --fast --max-frames=150 --screenshot-at=100 --screenshot-file=shot-%d.png bin/bug_null.v32
```

| File | What it is |
|---|---|
| `catch.c` | the running example: drops fall, a basket catches them. `-D BUG=1` (a drop with speed 0), `-D DEBUG=1` (the toolbox) |
| `dbg.h`, `say.h` | the toolbox (overlay, `ASSERT`, L pauses and R steps a frame, cycle meter); a tiny text console for the bug programs |
| `bug_null.c` | a global pointer nobody set is 0, not NULL (-1). `-D FIXED=1`, `-D CRASH=1` |
| `bug_uninit.c` | three reads of uninitialised locals. `-D FIXED=1` |
| `bug_offbyone.c` | `<=` writes the next global. `-D FIXED=1` |
| `bug_signed.c` | shifts, `/`, `%`, signed against unsigned, a countdown that never ends. `-D FIXED=1` |
| `bug_float.c` | integer division in a float expression, `(int)` against `floor`, a missing prototype. `-D FIXED=1` |
| `bug_stack.c` | recursion with no exit; press A (`--input='A@50-52'`). `-D FIXED=1` |
| `bug_heap.c` | a level that is never freed; press A 30 times. `-D FIXED=1` |
| `trace.c` | debugging by printing: build with `v32cc --hosted -g trace.c ...` |
| `err_syntax.c`, `err_names.c`, `err_link.c`, `badrom.c` | made to fail (the first line of the first three is `// v32ref: expect-fail`); `badrom.c` builds with two `rom-hint` warnings that `packrom` would turn into a stop |
| `kinds.c` | builds, with ten kinds of warning: `v32cc -Wall -Wimplicit-int kinds.c -o /tmp/kinds.asm` |
| `ramsize.c` | `-D HUGE=4190000` warns (`ram-size`), `-D HUGE=5000000` is an error |

The screenshots of the chapter came from `--input=` runs such as `--input='RIGHT@50-100'` (catch), `--input='L@20-21'` (the overlay, with `-D DEBUG=1`) and 30 presses of A (`bug_heap`). Clean with `rm -rf bin obj Make.sh Make.bat`.
