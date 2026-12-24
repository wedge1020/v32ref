[English](README.md) | **Español** | [Français](README.fr.md)

# ch13-data: los programas del capítulo 13

Acompaña al [capítulo 13, Datos, mapas de tiles y la tarjeta de memoria](../../13-data-tilemaps-and-saves.es.md).

```sh
$ python3 make_assets.py                     # assets/tiles.png, tiled_tiles.png y level.txt (incluidos en el repositorio)
$ python3 maptool.py assets/level.txt        # assets/level.bin, level.csv, level_rows.h, level_packed.h, level_rle.h (incluidos en el repositorio)
$ v32cc tilemap.c -o obj/tilemap.asm --rom-xml obj/tilemap.xml && ./Make.sh     # bin/tilemap.v32
$ v32cc -D MAP_FORMAT=2 tilemap.c -o obj/tilemap.asm --rom-xml obj/tilemap.xml && ./Make.sh
$ v32cc tiled.c -o obj/tiled.asm --rom-xml obj/tiled.xml && ./Make.sh         # un mapa de Tiled, assets/level.tmx, leído con #tilemap (requiere v32cc 20261224-dev o posterior)
$ v32cc --hosted files.c -o obj/files.asm --rom-xml obj/files.xml && ./Make.sh  # el único programa hosted de aquí
$ python3 cardtool.py dump card.memc         # lo que contiene un archivo de tarjeta de memoria (la disposición de save.h)
```

`Make.sh` se reescribe para cada programa que compilas, así que compila y ejecuta un programa cada vez (el [capítulo 10](../../10-tutorial-pong.es.md#cómo-leer-este-capítulo) explica por qué).

| Archivo | Qué es |
|---|---|
| `where.c` | imprime la dirección de un objeto de cada tipo: datos `const`, `embedded`, globales, una local `static`, una local, `malloc` |
| `tables.c` | tablas en ROM en acción: una animación como tabla de (ancho, fotogramas), una curva de salto, una lista de niveles como tabla de structs |
| `embed.c` | `embedded` y `#embed` lado a lado, sobre el mismo nivel, con una comprobación de que coinciden |
| `tilemap.c` | un juego de plataformas sobre un mapa de tiles de 100 x 9: atributos de tile, colisión por consulta, solo se dibujan las columnas visibles, monedas recogidas en una capa en RAM de una palabra por columna |
| `tiled.c` | un mapa dibujado en un editor de mapas (`assets/level.tmx`, dos capas) usado con `#tilemap`: una capa se dibuja, la otra se dibuja y es sólida |
| `maps.h` | el mapa en cuatro formatos tras una sola función, `tile_at( col, row )`; elige uno con `-D MAP_FORMAT=0` a `3` |
| `pad.h`, `show.h` | la instantánea del mando (copiada de `../snake`) y la consola de texto del capítulo 5 (copiada de `../ch05-language`) |
| `save.h` | la biblioteca de guardado: una firma, tres ranuras, versión, longitud y suma de comprobación por ranura, migración de la versión 1 a la 2 |
| `slots.c` | una lista de ranuras y un juego diminuto que guarda en ella; `-D TEST_HOOKS=1` añade teclas que escriben una ranura en el formato antiguo y dañan una |
| `files.c` | la misma tarea mediante los archivos de la biblioteca de C en la tarjeta (`--hosted`, `<v32card.h>`) |
| `cardtool.py` | examina un archivo de tarjeta escrito con la disposición de `save.h` y crea casos difíciles: una ranura de la versión 1, una ranura dañada, una ranura más nueva, la tarjeta de otro juego, una disposición desconocida |
| `make_assets.py`, `maptool.py` | los gráficos y el nivel; el conversor de niveles (de texto o CSV a los cuatro formatos) |
| `assets/` | `tiles.png`, `level.txt` (el mapa que editas) y lo que `maptool.py` crea a partir de él; `level.tmx` (el mapa de `tiled.c`, para un editor de mapas) y su imagen `tiled_tiles.png` |

Limpia con `rm -rf bin obj Make.sh Make.bat`.
