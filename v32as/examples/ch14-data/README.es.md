[English](README.md) | **Español** | [Français](README.fr.md)

# Ejemplos del capítulo 14: datos, mapas de tiles y partidas guardadas

Los programas del [capítulo 14](../../14-data-tilemaps-and-saves.es.md). Ejecutados en v32sim (con
entrada por script). Compila cualquiera de ellos desde esta carpeta:

```sh
v32as --build-scripts -o obj/NAME.vbin NAME.asm
./Make.sh
v32sim -B StandardBios.v32 bin/NAME.v32
```

| Programa | Sección | Qué muestra |
|---|---|---|
| `tables.asm` | Tablas en ROM | registros con `integer`/`float`/`pointer`/`string`, una tabla de punteros |
| `regions.asm` | Tablas en ROM | una tabla de regiones leída por un bucle |
| `datafile.asm` | Archivos binarios con datafile | `assets/scores.bin` (enteros y flotantes) |
| `sine.asm` | Tablas generadas | `%rep` + `%eval`: una tabla de senos, cuadrados, una curva de suavizado |
| `tilemap.asm` | Mapas de tiles | caminar por un mapa en ROM, cámara, descarte de lo no visible, colisión con tiles |
| `tiled.asm` | Un mapa de Tiled | `%tilemap`: dos capas de `assets/level.tmx`, dibujadas y con colisión (necesita v32as `20261224-dev` o posterior) |
| `flowers.asm`, `copycost.asm` | Copiar a la RAM | el mapa copiado con `movs` y editado; lo que cuesta una copia |
| `savecard.asm` | La tarjeta de memoria | firma, versión, suma de comprobación; `make_card.py` crea archivos de tarjeta |

Compartidos por los tres programas de mapas de tiles: `maplib.inc` (nombres, variables en RAM) y `maplib.asm`
(rutinas). `make_assets.py` escribe todo lo que hay en `assets/` (Python 3, solo la biblioteca
estándar); los archivos generados están incluidos en el repositorio. `assets/level.tmx`, el mapa de `tiled.asm`, no es uno de ellos: edítalo en un editor de mapas.

## El formato del mapa de tiles

Este es el formato que define el capítulo y que lee el scroller del capítulo 13.

* Un mapa de tiles es un **archivo binario** incluido con `datafile`: **palabras de 32 bits en
  little-endian**, sin cabecera ni relleno. El tamaño en bytes es `4 * width * height`.
* Las palabras están **por filas**: la fila 0 (la de arriba) de izquierda a derecha, luego la fila 1,
  y así sucesivamente. La palabra de la columna `x`, fila `y` es la palabra número `y * width + x`.
* Una palabra por tile: **0 significa vacío** (no se dibuja nada) y **n > 0 significa "dibuja la
  región n"** de la textura de tiles. Por tanto, la región 0 nunca se dibuja; deja sin usar la celda 0
  de la hoja de tiles.
* El archivo no guarda su propio tamaño. Pon `%define MAP_W` / `%define MAP_H` justo al lado de la
  línea `datafile` y mantenlos sincronizados con el script que escribió el archivo.
* En el programa, el mapa de tiles son datos normales de la ROM: `_map:` seguido de la línea `datafile`.
  El tile en (x, y) está en la dirección `_map + y * MAP_W + x`. Para editar un mapa, cópialo primero a
  la RAM con `movs`.
* `make_assets.py` lo escribe a partir de una lista de cadenas y una leyenda (`.` 0, `#` 1, ...).
