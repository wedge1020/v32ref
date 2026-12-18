[English](README.md) | **Español** | [Français](README.fr.md)

# ch06-loop: los programas del capítulo 6

Acompaña al [capítulo 6, Bucle de juego y temporización](../../06-game-loop-and-timing.es.md).

```sh
$ python3 make_assets.py                                                    # assets/sprites.png, para ball.c
$ v32cc ball.c -o obj/ball.asm --rom-xml obj/ball.xml && ./Make.sh          # bin/ball.v32
$ v32orun --bios StandardBios.v32 --cart bin/ball.v32 -f 600 -b             # ciclos por fotograma
```

| Archivo | Qué muestra |
|---|---|
| `hud.h` | dos funciones auxiliares de texto (`draw_int`, `draw_float`) |
| `loop.c` | la forma de un bucle de juego: actualizar, dibujar, `end_frame()` |
| `budget.c` | el contador de ciclos, y una carga de trabajo que cambias con UP y DOWN |
| `overrun.c` | más trabajo del que cabe en un fotograma: dos fotogramas por pasada |
| `timers.c` | fotogramas y segundos, una cuenta atrás, texto parpadeante, la fecha y la hora |
| `random.c` | `rand` y `srand`: los primeros valores, semillas, rangos, un histograma de dados |
| `states.c` | una máquina de estados título / juego / fin de partida con un enum y switches |
| `states_table.c` | lo mismo, con una tabla de punteros a función |
| `ball.c`, `make_assets.py` | la demo completa: una pelota que rebota con título, pausa con START, una cuenta atrás y fin de partida |
| `noendframe.c`, `afterframe.c`, `busywait.c` | los errores habituales: un `end_frame()` que falta, dibujar después de él, una espera activa |

Limpia con `rm -rf bin obj Make.sh Make.bat`.
