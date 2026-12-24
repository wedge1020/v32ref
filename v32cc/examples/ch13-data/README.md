**English** | [Español](README.es.md) | [Français](README.fr.md)

# ch13-data: the programs of chapter 13

Companion to [chapter 13, Data, tilemaps and the memory card](../../13-data-tilemaps-and-saves.md).

```sh
$ python3 make_assets.py                     # assets/tiles.png, tiled_tiles.png and level.txt (committed)
$ python3 maptool.py assets/level.txt        # assets/level.bin, level.csv, level_rows.h, level_packed.h, level_rle.h (committed)
$ v32cc tilemap.c -o obj/tilemap.asm --rom-xml obj/tilemap.xml && ./Make.sh     # bin/tilemap.v32
$ v32cc -D MAP_FORMAT=2 tilemap.c -o obj/tilemap.asm --rom-xml obj/tilemap.xml && ./Make.sh
$ v32cc tiled.c -o obj/tiled.asm --rom-xml obj/tiled.xml && ./Make.sh         # a Tiled map, assets/level.tmx, read by #tilemap (needs v32cc 20261224-dev or later)
$ v32cc --hosted files.c -o obj/files.asm --rom-xml obj/files.xml && ./Make.sh  # the one hosted program here
$ python3 cardtool.py dump card.memc         # what a memory card file holds (the layout of save.h)
```

`Make.sh` is rewritten for each program you compile, so build and run one program at a time ([chapter 10](../../10-tutorial-pong.md#how-to-read-this-chapter) says why).

| File | What it is |
|---|---|
| `where.c` | prints the address of one object of every kind: `const` data, `embedded`, globals, a `static` local, a local, `malloc` |
| `tables.c` | tables in ROM at work: an animation as a table of (width, frames), a jump curve, a list of levels as a table of structs |
| `embed.c` | `embedded` and `#embed` side by side, on the same level, with a check that they agree |
| `tilemap.c` | a platformer on a 100 x 9 tile map: tile attributes, collision by lookup, only the visible columns drawn, coins taken in a one-word-per-column RAM overlay |
| `tiled.c` | a map drawn in a map editor (`assets/level.tmx`, two layers) used through `#tilemap`: one layer drawn, one drawn and solid |
| `maps.h` | the map in four formats behind one function, `tile_at( col, row )`; pick one with `-D MAP_FORMAT=0` to `3` |
| `pad.h`, `show.h` | the gamepad snapshot (copied from `../snake`) and the text console of chapter 5 (copied from `../ch05-language`) |
| `save.h` | the save library: a signature, three slots, per-slot version, length and checksum, migration from version 1 to 2 |
| `slots.c` | a slot list and a tiny game that saves to it; `-D TEST_HOOKS=1` adds keys that write an old-format slot and damage one |
| `files.c` | the same job through the C library's files on the card (`--hosted`, `<v32card.h>`) |
| `cardtool.py` | looks inside a card file written with `save.h`'s layout and makes awkward ones: a version 1 slot, a damaged slot, a newer slot, another game's card, an unknown layout |
| `make_assets.py`, `maptool.py` | the art and the level; the level converter (text or CSV to the four formats) |
| `assets/` | `tiles.png`, `level.txt` (the map you edit) and what `maptool.py` makes from it; `level.tmx` (the map of `tiled.c`, for a map editor) and its picture `tiled_tiles.png` |

Clean with `rm -rf bin obj Make.sh Make.bat`.
