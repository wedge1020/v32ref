[English](README.md) | **Español** | [Français](README.fr.md)

# pong: el programa del capítulo 10

Acompaña al [capítulo 10, Tutorial: Pong](../../10-tutorial-pong.es.md).

```sh
$ python3 make_assets.py                                                      # assets/ (incluidos en el repositorio)
$ v32cc pong.c -o obj/pong.asm --rom-xml obj/pong.xml && ./Make.sh           # bin/pong.v32
$ v32shot $V32_BIOS bin/pong.v32 twoplayer.script obj/t 440 910             # capturas de pantalla
```

| Archivo | Qué es |
|---|---|
| `pong1.c` a `pong3.c` | los pasos: las palas; una pelota; el juego completo sin sonido, pausa ni efectos |
| `pong.c` | el juego terminado |
| `art.h`, `pad.h`, `sfx.h`, `sounds.h` | la textura y la tabla de regiones, la instantánea del mando (de ch08-input), el gestor de sonido (de ch09-sound) |
| `make_assets.py` | escribe `assets/pong.png` y los cuatro archivos WAV |
| `demo.script`, `oneplayer.script`, `twoplayer.script`, `pong1.script`, `pong2.script` | scripts de `v32shot` |

Limpia con `rm -rf bin obj Make.sh Make.bat`.
