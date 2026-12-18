**English** | [Español](README.es.md) | [Français](README.fr.md)

# pong: the program of chapter 10

Companion to [chapter 10, Tutorial: Pong](../../10-tutorial-pong.md).

```sh
$ python3 make_assets.py                                                      # assets/ (committed)
$ v32cc pong.c -o obj/pong.asm --rom-xml obj/pong.xml && ./Make.sh           # bin/pong.v32
$ v32shot $V32_BIOS bin/pong.v32 twoplayer.script obj/t 440 910             # screenshots
```

| File | What it is |
|---|---|
| `pong1.c` to `pong3.c` | the steps: paddles; a ball; the whole game without sound, pause and effects |
| `pong.c` | the finished game |
| `art.h`, `pad.h`, `sfx.h`, `sounds.h` | the texture and region table, the gamepad snapshot (from ch08-input), the sound manager (from ch09-sound) |
| `make_assets.py` | writes `assets/pong.png` and the four WAV files |
| `demo.script`, `oneplayer.script`, `twoplayer.script`, `pong1.script`, `pong2.script` | `v32shot` scripts |

Clean with `rm -rf bin obj Make.sh Make.bat`.
