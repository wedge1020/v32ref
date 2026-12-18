**English** | [Español](README.es.md) | [Français](README.fr.md)

# snake: the program of chapter 11

Companion to [chapter 11, Tutorial: Snake](../../11-tutorial-snake.md).

```sh
$ python3 make_assets.py                                                      # assets/ (committed)
$ v32cc snake.c -o obj/snake.asm --rom-xml obj/snake.xml && ./Make.sh        # bin/snake.v32
$ V32SHOT_CARD=card.memc v32shot $V32_BIOS bin/snake.v32 reload.script obj/B 400   # a screenshot, with a memory card
$ python3 cardtool.py dump card.memc                                          # what the game wrote on the card
```

| File | What it is |
|---|---|
| `snake1.c` to `snake3.c` | the steps: the ring buffer and steering; food, growth and speed; the whole game without the card |
| `snake.c` | the finished game |
| `scores.h` | the high-score table and the memory-card code |
| `art.h`, `pad.h`, `sfx.h`, `sounds.h` | the texture and region table, the gamepad snapshot (from ../pong), the sound manager (from ../pong), the sound hints |
| `make_assets.py` | writes `assets/snake.png` and the four WAV files |
| `cardtool.py` | dumps a memory card file; makes a foreign, damaged or newer card to test with |
| `snake1.script`, `snake2.script`, `wall.script`, `pause.script`, `reload.script` | `v32shot` scripts |
| `save.script` | the save run: needs `v32cc -D DEMO_SAVES=1` (the computer's games enter the table) |

`-D WRAP_WALLS=1` makes the board wrap round. Clean with `rm -rf bin obj Make.sh Make.bat`.
