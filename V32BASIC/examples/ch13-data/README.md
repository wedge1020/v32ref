**English** | [Español](README.es.md) | [Français](README.fr.md)

# ch13-data: the program of chapter 13

Companion to [chapter 13, Data, includes and saves](../../13-data-includes-and-saves.md).

```sh
$ V32BASIC data.bas -o obj/data.vbin --rom-xml=obj/data.xml && ./Make.sh        # bin/data.v32
$ python3 .../V32BASIC/tests/mkcart.py --blank-card card.memc                    # an empty memory card
$ v32sim -M card.memc bin/data.v32
```

| File | What it is |
|---|---|
| `data.bas` | two mazes walked with the d-pad; the best time of each is kept on the memory card |
| `mazes.bi` | the mazes, as `DATA` under a label each; `data.bas` includes it with `'$INCLUDE` |

Clean with `rm -rf bin obj Make.sh Make.bat card.memc`.
