[English](README.md) | **Español** | [Français](README.fr.md)

# snake: el programa del capítulo 11

Acompaña al [capítulo 11, Tutorial: Snake](../../11-tutorial-snake.es.md).

```sh
$ python3 make_assets.py                                                      # assets/ (incluidos en el repositorio)
$ v32cc snake.c -o obj/snake.asm --rom-xml obj/snake.xml && ./Make.sh        # bin/snake.v32
$ V32SHOT_CARD=card.memc v32shot $V32_BIOS bin/snake.v32 reload.script obj/B 400   # una captura de pantalla, con una tarjeta de memoria
$ python3 cardtool.py dump card.memc                                          # lo que el juego escribió en la tarjeta
```

| Archivo | Qué es |
|---|---|
| `snake1.c` a `snake3.c` | los pasos: el búfer circular y la dirección; comida, crecimiento y velocidad; el juego completo sin la tarjeta |
| `snake.c` | el juego terminado |
| `scores.h` | la tabla de mejores puntuaciones y el código de la tarjeta de memoria |
| `art.h`, `pad.h`, `sfx.h`, `sounds.h` | la textura y la tabla de regiones, la instantánea del mando (de ../pong), el gestor de sonido (de ../pong), las indicaciones de sonido |
| `make_assets.py` | escribe `assets/snake.png` y los cuatro archivos WAV |
| `cardtool.py` | vuelca un archivo de tarjeta de memoria; crea una tarjeta ajena, dañada o más nueva con la que probar |
| `snake1.script`, `snake2.script`, `wall.script`, `pause.script`, `reload.script` | scripts de `v32shot` |
| `save.script` | la ejecución de guardado: necesita `v32cc -D DEMO_SAVES=1` (las partidas del ordenador entran en la tabla) |

`-D WRAP_WALLS=1` hace que el tablero dé la vuelta por los bordes. Limpia con `rm -rf bin obj Make.sh Make.bat`.
