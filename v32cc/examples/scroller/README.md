**English** | [Español](README.es.md) | [Français](README.fr.md)

# scroller: the program of chapter 12

Companion to [chapter 12, Tutorial: a scroller](../../12-tutorial-scroller.md). It is **Starfall**, the game specified in [starfall.md](../../../starfall.md), written the way plain C suggests.

```sh
$ python3 -I make_assets.py                                                   # assets/ (committed)
$ mkdir -p obj
$ v32cc scroller.c -o obj/scroller.asm --rom-xml obj/scroller.xml && ./Make.sh   # bin/scroller.v32
$ v32sim -r --fast --max-frames=1500 --input='START@100-102,A@110-1500,RIGHT@150-400,UP@420-470,DOWN@500-540' \
         --screenshot-at=300,500 --screenshot-file=/tmp/shot-%d.png bin/scroller.v32 </dev/null
```

| File | What it is |
|---|---|
| `scroller1.c` to `scroller8.c` | the steps: camera and parallax; the ground; the ship; shots; levels, waves and drones; tanks and enemy shots; collisions and damage; sound and music |
| `scroller.c` | the finished game: step 8 plus the screens (title, play with pause, end) |
| `levels.h` | the waves, the two levels: constant tables |
| `art.h`, `pad.h`, `sfx.h`, `sounds.h` | textures and sprite and text helpers; the gamepad snapshot (from ../snake); the sound manager (adapted from ../pong and ../ch09-sound: free effect channels, looping music with pause); the five sound hints |
| `layouts.c` | not part of the game: three layouts of a pool and two ways to pass a slot, compiled so that the chapter can count their instructions |
| `make_assets.py` | writes `assets/`: `sheet.png`, `backdrop.png` and the five WAV files (byte for byte those of the C++ build), and the generated `layout.h`, `terrain1.h`, `terrain2.h` |

Steps 1 to 7 make no sound and leave `sounds.h` out. Build and run one step at a time: `Make.sh` is rewritten for each program you compile. Clean with `rm -rf bin obj Make.sh Make.bat`.
