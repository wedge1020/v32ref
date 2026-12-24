[English](README.md) | **Español** | [Français](README.fr.md)

# Ejemplos

El código fuente de todos los programas de los capítulos de v32as. Compila uno como lo hacen los capítulos, desde su carpeta:

```sh
v32as --build-scripts -o obj/NAME.vbin NAME.asm     # escribe Make.sh / Make.bat junto a NAME.asm
./Make.sh                                           # obj/ recibe los archivos intermedios, bin/ los cartuchos
```

Una carpeta con un `Makefile` propio (capítulos 5 y 16) se compila con `make`. Desde la raíz del repositorio, `make examples` los compila todos, y `make clean` elimina los productos de la compilación (`bin/`, `obj/`, `Make.sh`, `Make.bat`), de modo que las carpetas contienen solo fuentes y recursos.

Un archivo cuya primera línea termina en `; v32ref: expect-fail` es una demostración de diagnósticos pensada para no ensamblar, y un módulo que otro programa de su carpeta incluye por nombre con `%include` (`scroller/game.asm`) forma parte de ese programa; `make examples` se salta ambos.

| Carpeta | Qué contiene | Capítulo |
|---|---|---|
| [`lib/`](lib/README.es.md) | los archivos de inclusión compartidos: `hw.inc` (nombres y macros), `text.asm`, `draw.asm` | [6](../06-preprocessor-and-macros.es.md#una-biblioteca-de-juego), usados por la mayoría de los programas |
| [`hello/`](hello/) | los primeros cartuchos: borrar la pantalla, texto, un cuadrado que se mueve, un sprite a partir de un PNG | [3](../03-hello-world.es.md) |
| [`ch04-essentials/`](ch04-essentials/) | pequeños programas sobre registros, números, memoria, puertos, decisiones y rutinas | [4](../04-assembly-essentials.es.md) |
| [`ch05-build/`](ch05-build/) | un proyecto con `src/`, recursos y un Makefile; se recorre el `Make.sh` generado | [5](../05-build-pipeline.es.md) |
| [`ch06-macros/`](ch06-macros/) | `demos/` para `-E -P` (definiciones, macros, etiquetas locales, `%rep`, macros de control, diagnósticos) y un programa con la biblioteca de juego | [6](../06-preprocessor-and-macros.es.md) |
| [`ch07-loop/`](ch07-loop/) | el bucle principal, el presupuesto de ciclos, pasarse de un fotograma, el RNG | [7](../07-game-loop-and-timing.es.md) |
| [`ch08-graphics/`](ch08-graphics/) | texturas, regiones (también con el TextureRegionEditor), dibujo, tintado, mezcla | [8](../08-graphics.es.md) |
| [`ch09-input/`](ch09-input/) | monitor y registrador del mando; botones mantenidos, pulsados y soltados | [9](../09-input.es.md) |
| [`ch10-sound/`](ch10-sound/) | un efecto de sonido, canales, música en bucle, sondear la SPU, notas de V32SYNTH frente a una grabación (`synth/`, `make`) | [10](../10-sound.es.md) |
| [`pong/`](pong/) | Pong: el juego terminado y `steps/` (un programa completo por paso) | [11](../11-tutorial-pong.es.md) |
| [`snake/`](snake/README.es.md) | Snake: el juego terminado y `steps/` | [12](../12-tutorial-snake.es.md) |
| [`scroller/`](scroller/) | el juego de desplazamiento lateral, dividido en módulos, y `steps/` | [13](../13-tutorial-scroller.es.md) |
| [`ch14-data/`](ch14-data/README.es.md) | tablas, `datafile`, tablas generadas, mapas de tiles, `%tilemap` con un mapa de Tiled, `movs`, la tarjeta de memoria | [14](../14-data-tilemaps-and-saves.es.md) |
| [`ch15-debugging/`](ch15-debugging/) | programas con fallos a propósito, `diagnostics/` (archivos que no ensamblan), `sessions/` de v32sim | [15](../15-debugging.es.md) |
| [`ch16-advanced/`](ch16-advanced/) | `two-files/` (objetos, archivo de biblioteca), `standard/`, `selfpatch/`, `optimize/`, `mixed/` (C y ensamblador), `mybios/`, `hex/` (código máquina para `v32as --hex`), `perf/` | [16](../16-advanced-features.es.md) |
