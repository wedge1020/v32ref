**English** | [Español](README.es.md) | [Français](README.fr.md)

# ch14-multifile: the programs of chapter 14

Companion to [chapter 14, Multi-file projects and libraries](../../14-multi-file-projects.md): a small game library, `libgame`, and a tiny game, Catch, that uses it.

```sh
$ python3 make_assets.py                    # assets/ (committed)
$ make                                      # bin/catch.v32 (and bin/catchOpt.v32 when v32opt is installed)
$ make lib                                  # only the library: obj/libgame.v32a
$ make size                                 # the linked program against the whole library
$ make DEFS=-DSTAR_SPEED=5 clean all        # a faster fall: -D belongs to the compile
```

| Path | What it is |
|---|---|
| `lib/` | `libgame`: `pad.c` (the gamepad snapshot), `text.c` (BIOS-font text), `sprite.c` (sprite sheets), `rng.c` (a random number generator), each with its header; `util.h` (`static inline` helpers); `libgame.h` (all of it in one include). No cartridge hints |
| `src/` | the game: `cartridge.h` (the hints, the one place), `rules.c` and `rules.h` (the rules and the drawing), `main.c` (the loop) |
| `assets/` | `sheet.png` and `catch.wav`, written by `make_assets.py` |
| `Makefile` | the hand-written build: one object per source, the library as an archive, the link, the dependency files |
| `demos/` | small files that the chapter compiles to look at objects, archives and link errors; most are not meant to build into a cartridge (see the chapter) |

The controls: LEFT and RIGHT on gamepad 0 move the ship; A starts a new game after GAME OVER.

Clean with `rm -rf bin obj Make.sh Make.bat`.
