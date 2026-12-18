**English** | [Español](README.es.md) | [Français](README.fr.md)

# ch14-memory: the programs of chapter 14

Companion to [chapter 14, Memory and assembly](../../14-memory-and-assembly.md).

```sh
$ V32BASIC memory.bas -o obj/memory.vbin --rom-xml=obj/memory.xml && ./Make.sh  # bin/memory.v32
$ V32BASIC -g bug.bas -o obj/bug.vbin --rom-xml=obj/bug.xml && ./Make.sh        # bin/bug.v32, with debug files
$ printf 'break bas_error\nrun 10\nbt\nframe 2\nlocals\nquit\n' > s.cmd
$ v32sim -q -L C --source --fast -C s.cmd bin/bug.v32                            # where it stopped, and why
```

| File | What it is |
|---|---|
| `memory.bas` | `VARPTR`, `PEEK`, `POKE`, `SADD`, a SINGLE's bits, `ASM`, an I/O port and a `FUNCTION` in assembly, printed on the text screen |
| `bug.bas` | one element too far: it stops with `Subscript out of range`, for the debugger to find |

Build one program at a time: `Make.sh` is rewritten for each program you translate. Clean with `rm -rf bin obj Make.sh Make.bat s.cmd`.
