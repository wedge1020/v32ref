**English** | [Español](README.es.md) | [Français](README.fr.md)

# pong: the program of chapter 12

Companion to [chapter 12, Tutorial: Pong](../../12-tutorial-pong.md).

```sh
$ python3 -I make_assets.py                                                      # assets/ (committed)
$ v32csharp pong.cs -o obj/pong.vbin --rom-xml=obj/pong.xml && ./Make.sh
$ v32sim -r --fast --max-frames=10000 --input='UP@20,START@40-41' bin/pong.v32    # a computer-against-computer match
```

| File | What it is |
|---|---|
| `pong1.cs`, `pong2.cs` | the steps: the court and two paddles; a ball, the bounces and the score, for two players |
| `pong.cs` | the finished game: the title screen, a computer player, sound, pause and effects |
| `make_assets.py` | writes `assets/pong.png` and the four WAV files |

Build one program at a time: `Make.sh` is rewritten for each program you translate. Clean with `rm -rf bin obj Make.sh Make.bat`.
