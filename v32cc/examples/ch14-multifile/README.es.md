[English](README.md) | **Español** | [Français](README.fr.md)

# ch14-multifile: los programas del capítulo 14

Acompaña al [capítulo 14, Proyectos de varios archivos y bibliotecas](../../14-multi-file-projects.es.md): una pequeña biblioteca de juegos, `libgame`, y un juego diminuto, Catch, que la usa.

```sh
$ python3 make_assets.py                    # assets/ (incluidos en el repositorio)
$ make                                      # bin/catch.v32 (y bin/catchOpt.v32 cuando v32opt está instalado)
$ make lib                                  # solo la biblioteca: obj/libgame.v32a
$ make size                                 # el programa enlazado frente a la biblioteca completa
$ make DEFS=-DSTAR_SPEED=5 clean all        # una caída más rápida: -D pertenece a la compilación
```

| Ruta | Qué es |
|---|---|
| `lib/` | `libgame`: `pad.c` (la instantánea del mando), `text.c` (texto con la fuente de la BIOS), `sprite.c` (hojas de sprites), `rng.c` (un generador de números aleatorios), cada uno con su cabecera; `util.h` (funciones auxiliares `static inline`); `libgame.h` (todo en una sola inclusión). Sin indicaciones de cartucho |
| `src/` | el juego: `cartridge.h` (las indicaciones, en un solo lugar), `rules.c` y `rules.h` (las reglas y el dibujo), `main.c` (el bucle) |
| `assets/` | `sheet.png` y `catch.wav`, escritos por `make_assets.py` |
| `Makefile` | la compilación escrita a mano: un objeto por fuente, la biblioteca como archivo de biblioteca, el enlazado, los archivos de dependencias |
| `demos/` | pequeños archivos que el capítulo compila para examinar objetos, archivos de biblioteca y errores de enlazado; la mayoría no están pensados para convertirse en un cartucho (consulta el capítulo) |

Los controles: LEFT y RIGHT en el mando 0 mueven la nave; A empieza una partida nueva tras GAME OVER.

Limpia con `rm -rf bin obj Make.sh Make.bat`.
