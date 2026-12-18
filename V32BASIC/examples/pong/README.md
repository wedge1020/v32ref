**English** | [Español](README.es.md) | [Français](README.fr.md)

# pong: the program of chapter 10

Companion to [chapter 10, Tutorial: Pong](../../10-tutorial-pong.md).

```sh
$ python3 -I make_assets.py                                                      # assets/ (committed)
$ V32BASIC pong.bas -o obj/pong.vbin --rom-xml=obj/pong.xml && ./Make.sh        # bin/pong.v32
$ v32sim -r --fast --max-frames=8000 --input='UP@20,START@40-41' bin/pong.v32    # a computer-against-computer match
```

| File | What it is |
|---|---|
| `pong1.bas`, `pong2.bas` | the steps: the court and two paddles; a ball, the bounces and the score, for two players |
| `pong.bas` | the finished game: the title screen, a computer player, sound, pause and effects |
| `make_assets.py` | writes `assets/pong.png` and the four WAV files |

Build one program at a time: `Make.sh` is rewritten for each program you translate. Clean with `rm -rf bin obj Make.sh Make.bat`.
