**English** | [Español](README.es.md) | [Français](README.fr.md)

# snake: the program of chapter 11

Companion to [chapter 11, Tutorial: Snake](../../11-tutorial-snake.md).

```sh
$ python3 -I make_assets.py                                                      # assets/ (committed)
$ V32BASIC snake.bas -o obj/snake.vbin --rom-xml=obj/snake.xml && ./Make.sh     # bin/snake.v32
$ python3 .../V32BASIC/tests/mkcart.py --blank-card card.memc                    # an empty memory card
$ v32sim -M card.memc bin/snake.v32                                              # play, with the high scores kept
```

| File | What it is |
|---|---|
| `snake1.bas` | step 1: the grid, the snake as a ring buffer, steering |
| `snake2.bas` | step 2: an occupancy grid, food, growth, the score and the speed |
| `snake.bas` | the finished game: menus, a computer player, name entry, high scores on the memory card, sound |
| `make_assets.py` | writes `assets/snake.png` and the four WAV files |

Build one program at a time: `Make.sh` is rewritten for each program you translate. Clean with `rm -rf bin obj Make.sh Make.bat card.memc`.
