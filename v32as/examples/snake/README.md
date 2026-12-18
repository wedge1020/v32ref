**English** | [Español](README.es.md) | [Français](README.fr.md)

# Snake (v32as)

The program of [chapter 12](../../12-tutorial-snake.md).

| File | What |
|---|---|
| `snake.asm` | the finished game |
| `steps/step1.asm` .. `steps/step7.asm` | the intermediate programs of the chapter; every one builds and runs (step 8 is `snake.asm`) |
| `make_assets.py` | writes `assets/snake.png` (Python 3, standard library only) |
| `assets/snake.png` | the sprite sheet: 7 tiles of 20 x 20 pixels in a row |

Build and run (from this folder, or from `steps/` for a step):

```sh
v32as --build-scripts -o obj/snake.vbin snake.asm
./Make.sh
v32sim -B StandardBios.v32 bin/snake.v32
```

D-pad steers, START begins. The best score is kept on the memory card: give v32sim one
with `-M card.bin` (make a blank one with `python3 ../ch14-data/make_card.py card.bin`).
Run in v32sim with scripted input (`--input`).
