**English** | [Español](README.es.md) | [Français](README.fr.md)

# Chapter 14 examples: data, tilemaps and saves

The programs of [chapter 14](../../14-data-tilemaps-and-saves.md). Run in v32sim (with
scripted input). Build any of them from this folder:

```sh
v32as --build-scripts -o obj/NAME.vbin NAME.asm
./Make.sh
v32sim -B StandardBios.v32 bin/NAME.v32
```

| Program | Section | What it shows |
|---|---|---|
| `tables.asm` | Tables in ROM | records with `integer`/`float`/`pointer`/`string`, a table of pointers |
| `regions.asm` | Tables in ROM | a region table read by a loop |
| `datafile.asm` | Binary files with datafile | `assets/scores.bin` (integers and floats) |
| `sine.asm` | Generated tables | `%rep` + `%eval`: a sine table, squares, an easing curve |
| `tilemap.asm` | Tilemaps | walk on a map in ROM, camera, culling, tile collision |
| `tiled.asm` | A map from Tiled | `%tilemap`: two layers of `assets/level.tmx`, drawn and collided with (needs v32as `20261224-dev` or later) |
| `flowers.asm`, `copycost.asm` | Copying to RAM | the map copied with `movs` and edited; what a copy costs |
| `savecard.asm` | The memory card | signature, version, checksum; `make_card.py` makes card files |

Shared by the three tilemap programs: `maplib.inc` (names, RAM variables) and `maplib.asm`
(routines). `make_assets.py` writes everything in `assets/` (Python 3, standard library
only); the generated files are committed. `assets/level.tmx`, the map of `tiled.asm`, is not one of them: edit it in a map editor.

## The tilemap format

This is the format the chapter defines and the scroller of chapter 13 reads.

* A tilemap is a **binary file** included with `datafile`: **little-endian 32-bit words**,
  no header, no padding. The size in bytes is `4 * width * height`.
* The words are in **row-major order**: row 0 (the top) left to right, then row 1, and so on.
  The word for column `x`, row `y` is word number `y * width + x`.
* One word per tile: **0 means empty** (draw nothing), and **n > 0 means "draw region n"** of
  the tile texture. Region 0 is therefore never drawn; leave cell 0 of the tile sheet unused.
* The file does not hold its own size. Put `%define MAP_W` / `%define MAP_H` right beside the
  `datafile` line and keep them in step with the script that wrote the file.
* In the program the tilemap is ordinary ROM data: `_map:` followed by the `datafile` line.
  The tile at (x, y) is at address `_map + y * MAP_W + x`. To edit a map, copy it to RAM with
  `movs` first.
* `make_assets.py` writes it from a list of strings and a legend (`.` 0, `#` 1, ...).
