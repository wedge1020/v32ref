**English** | [Español](README.es.md) | [Français](README.fr.md)

# snake: the program of chapter 13

Companion to [chapter 13, Tutorial: Snake](../../13-tutorial-snake.md).

```sh
$ python3 -I make_assets.py                                                      # assets/ (committed)
$ v32csharp snake.cs -o obj/snake.vbin --rom-xml=obj/snake.xml && ./Make.sh
$ v32sim -M card.memc bin/snake.v32    # play, with the high scores kept (card.memc: see the chapter)
```

| File | What it is |
|---|---|
| `snake1.cs`, `snake2.cs` | the steps: a snake that steers; food, the occupancy grid, the score and the speed |
| `snake.cs` | the finished game: menus, a computer player, name entry, high scores on the memory card, sound |
| `make_assets.py` | writes `assets/snake.png` and the four WAV files |

Build one program at a time: `Make.sh` is rewritten for each program you translate. Clean with `rm -rf bin obj Make.sh Make.bat card.memc`.
