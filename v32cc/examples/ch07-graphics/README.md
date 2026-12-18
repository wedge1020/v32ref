**English** | [Español](README.es.md) | [Français](README.fr.md)

# ch07-graphics: the programs of chapter 7

Companion to [chapter 7, Graphics](../../07-graphics.md).

```sh
$ python3 make_assets.py                                                    # assets/sheet.png, tiles.png, font.png
$ v32cc demo.c -o obj/demo.asm --rom-xml obj/demo.xml && ./Make.sh          # bin/demo.v32
$ v32orun --bios StandardBios.v32 --cart bin/budget.v32 -f 400 -g           # GPU commands; STATUS has gpu_dropped
```

| File | What it shows |
|---|---|
| `make_assets.py` | writes the three textures into `assets/` |
| `gfx.h` | the `#texture` hints, the region tables, rectangle and text helpers, `get_remaining_pixels` |
| `sprite.h` | a `Sprite` struct, the table, `add_sprite`, `move_sprite`, `draw_sprite` |
| `regions.c` | a texture, one big region and twelve small ones |
| `hotspot.c` | three hotspots on the same pixels, plain and rotated |
| `transforms.c` | the four draw commands, flips, what each command ignores |
| `anim.c` | animation by cycling regions |
| `color.c` | multiply color, the blending modes, rectangles |
| `text.c` | `print_at`, numbers, centred and enlarged text, a font texture, the BIOS font table |
| `layers.c` | draw order |
| `sprites.c` | a table of sprites |
| `budget.c` | running out of GPU pixels (UP / DOWN change the load) |
| `demo.c` | everything together: a tile map, sprites, tint, a flash, two kinds of text |

Clean with `rm -rf bin obj Make.sh Make.bat`.
