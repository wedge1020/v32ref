**English** | [Español](README.es.md) | [Français](README.fr.md)

# Chapter 3: a first optimization

| File | What it is |
|---|---|
| `loops.c` | the C program |
| `loops.asm` | what v32cc wrote for it, with debug information and optimizer hints (`;@` lines) |

Both come unchanged from v32opt's own test suite (`testing/vars/loops.c` and
`testing/vars/loops.asm`), so that the chapter needs no compiler. To make the
outputs of the chapter:

```sh
for L in O0 O1 O2 O3 Os; do v32opt loops.asm -$L -o obj/loops$L.asm; done
v32opt loops.asm -O2 -v -o obj/loopsO2.asm      # what it did
v32opt loops.asm -O2 -d -g0 -o obj/debug.asm    # every change, marked
```

`obj/` and `loopsOpt.asm` are outputs; `make clean` at the top of v32ref
removes them.
