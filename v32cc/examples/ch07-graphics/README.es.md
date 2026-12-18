[English](README.md) | **Español** | [Français](README.fr.md)

# ch07-graphics: los programas del capítulo 7

Acompaña al [capítulo 7, Gráficos](../../07-graphics.es.md).

```sh
$ python3 make_assets.py                                                    # assets/sheet.png, tiles.png, font.png
$ v32cc demo.c -o obj/demo.asm --rom-xml obj/demo.xml && ./Make.sh          # bin/demo.v32
$ v32orun --bios StandardBios.v32 --cart bin/budget.v32 -f 400 -g           # órdenes de la GPU; STATUS tiene gpu_dropped
```

| Archivo | Qué muestra |
|---|---|
| `make_assets.py` | escribe las tres texturas en `assets/` |
| `gfx.h` | las indicaciones `#texture`, las tablas de regiones, funciones auxiliares de rectángulos y texto, `get_remaining_pixels` |
| `sprite.h` | un struct `Sprite`, la tabla, `add_sprite`, `move_sprite`, `draw_sprite` |
| `regions.c` | una textura, una región grande y doce pequeñas |
| `hotspot.c` | tres puntos de anclaje sobre los mismos píxeles, sin rotar y rotados |
| `transforms.c` | las cuatro órdenes de dibujo, volteos, lo que ignora cada orden |
| `anim.c` | animación recorriendo regiones |
| `color.c` | color de multiplicación, los modos de mezcla, rectángulos |
| `text.c` | `print_at`, números, texto centrado y ampliado, una textura de fuente, la tabla de la fuente de la BIOS |
| `layers.c` | orden de dibujo |
| `sprites.c` | una tabla de sprites |
| `budget.c` | quedarse sin píxeles de la GPU (UP / DOWN cambian la carga) |
| `demo.c` | todo junto: un mapa de tiles, sprites, tinte, un destello, dos tipos de texto |

Limpia con `rm -rf bin obj Make.sh Make.bat`.
